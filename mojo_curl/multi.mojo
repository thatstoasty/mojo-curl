"""Run many transfers at once on one thread."""

from mojo_curl.callbacks import NoHandler, TransferHandler, TransferProgress, _HandlerState
from mojo_curl.curl.functions import (
    curl_easy_pause,
    curl_multi_add_handle,
    curl_multi_cleanup,
    curl_multi_info_read,
    curl_multi_init,
    curl_multi_perform,
    curl_multi_poll,
    curl_multi_remove_handle,
    curl_multi_setopt,
    curl_multi_strerror,
    curl_multi_wakeup,
)
from mojo_curl.curl.types import (
    CURL_WAIT_POLLIN,
    CURL_WAIT_POLLOUT,
    CURLM,
    CURLM_OK,
    CURLMOPT_MAX_CONCURRENT_STREAMS,
    CURLMOPT_MAX_HOST_CONNECTIONS,
    CURLMOPT_MAX_TOTAL_CONNECTIONS,
    CURLMOPT_MAXCONNECTS,
    CURLMOPT_PIPELINING,
    CURLMSG_DONE,
    CURLPAUSE_CONT,
    CURLPAUSE_RECV,
    CURLPAUSE_SEND,
    CURLPIPE_MULTIPLEX,
    CURLPIPE_NOTHING,
    CURLMcode,
    CURLMoption,
    curl_socket_t,
    curl_waitfd,
)
from mojo_curl.easy import Easy
from mojo_curl.error import CurlError, OutOfMemoryError, TransferError
from mojo_curl.http import HTTPVersion
from mojo_curl.info import Info
from mojo_curl.result import Result
from std.atomic import Atomic
from std.collections.string.string import CStringSpan
from std.ffi import c_int, c_long, c_short, c_uint
from std.memory import ArcPointer, OwnedPointer
from std.utils.lock import SpinWaiter


comptime MultiHandler = TransferHandler & Movable & Deinitable
"""What a handler must be for a `Multi` to own it."""


@fieldwise_init
struct MultiError(Copyable, Writable):
    """A multi handle call failed with a `CURLMcode`.

    This is about the `Multi` itself. How each transfer ended is in `FinishedTransfer.error`.
    """

    var code: CURLMcode
    """The `CURLMcode` libcurl returned, such as `CURLM_OUT_OF_MEMORY`."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the code and libcurl's description of it.

        Args:
            writer: The writer to write to.
        """
        writer.write("MultiError(", self.code, "): ", CStringSpan(unsafe_from_ptr=curl_multi_strerror(self.code)))


@fieldwise_init
struct TransferId(Equatable, Hashable, ImplicitlyCopyable, Writable):
    """Identifies a transfer within the `Multi` that returned it. A `Multi` never uses an ID twice."""

    var value: Int
    """The number of the transfer, counting from 0."""


@fieldwise_init
struct TransferTimes(ImplicitlyCopyable, Writable):
    """When a transfer reached each step, in seconds. A step it has not reached yet, or skipped, is 0.

    Except for `total` and `redirect`, each is counted from the start of the transfer.
    """

    var total: Float64
    """How long the transfer has taken so far."""
    var name_lookup: Float64
    """Until the host name was resolved."""
    var connect: Float64
    """Until the connection to the host, or the proxy, was made."""
    var app_connect: Float64
    """Until the TLS or SSH handshake was done."""
    var pre_transfer: Float64
    """Until the transfer was about to begin."""
    var start_transfer: Float64
    """Until the first byte was received."""
    var redirect: Float64
    """How long all redirects took, before the final request."""


@fieldwise_init
struct TransferInfo(Copyable, Writable):
    """What is known about a transfer so far, as returned by `Multi.info`.

    This is a copy, which does not change when the transfer goes on. `None` means there is no such value,
    or not yet.
    """

    var effective_url: String
    """The last URL used, such as after a redirect."""
    var response_code: Int
    """The last response code received, such as an HTTP status, or 0 if there is none yet."""
    var http_connect_code: Int
    """The last response code of a proxy to a `CONNECT` request, or 0 if there is none."""
    var http_version: HTTPVersion
    """The HTTP version of the last connection, or `none` if it is not known."""
    var content_type: Optional[String]
    """The `Content-Type` of the response."""
    var progress: TransferProgress
    """How many bytes of body data the transfer has moved."""
    var times: TransferTimes
    """When the transfer reached each step."""
    var redirect_count: Int
    """How many redirects were followed."""
    var redirect_url: Optional[String]
    """Where a redirect that was not followed leads."""
    var header_size: Int
    """The size of all headers received, in bytes."""
    var request_size: Int
    """The size of all requests sent, in bytes, without their bodies."""
    var num_connects: Int
    """How many connections were opened, or 0 if an open one was reused."""
    var primary_ip: Optional[String]
    """The IP address of the other end of the connection."""
    var primary_port: Int
    """The port of the other end of the connection, or 0 if there is none yet."""
    var local_ip: Optional[String]
    """The IP address of this end of the connection."""
    var local_port: Int
    """The port of this end of the connection, or 0 if there is none yet."""
    var file_time: Optional[Int64]
    """When the document was last changed, as a Unix time, if `Easy.fetch_file_time` is on."""
    var time_condition_unmet: Bool
    """Whether the document was not sent because `Easy.time_condition` was not met."""
    var os_errno: Int
    """The `errno` of the last failed connection, or 0."""

    def __init__(out self, mut easy: Easy) raises CurlError:
        """Read the information of a handle.

        Args:
            easy: The handle.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        self.effective_url = _info_text(easy, Info.EFFECTIVE_URL).or_else("")
        self.response_code = Int(easy.response_code())
        self.http_connect_code = Int(easy.http_connect_code())
        self.http_version = easy.negotiated_http_version()
        self.content_type = _info_text(easy, Info.CONTENT_TYPE)
        # libcurl reports an unknown size as -1, and `TransferProgress` as 0.
        self.progress = TransferProgress(
            download_total=max(easy.download_size(), 0),
            downloaded=easy.bytes_downloaded(),
            upload_total=max(easy.upload_size(), 0),
            uploaded=easy.bytes_uploaded(),
        )
        self.times = TransferTimes(
            total=easy.total_time(),
            name_lookup=easy.name_lookup_time(),
            connect=easy.connect_time(),
            app_connect=easy.app_connect_time(),
            pre_transfer=easy.pre_transfer_time(),
            start_transfer=easy.start_transfer_time(),
            redirect=easy.redirect_time(),
        )
        self.redirect_count = Int(easy.redirect_count())
        self.redirect_url = _info_text(easy, Info.REDIRECT_URL)
        self.header_size = Int(easy.header_size())
        self.request_size = Int(easy.request_size())
        self.num_connects = Int(easy.num_connects())
        self.primary_ip = _info_text(easy, Info.PRIMARY_IP)
        # libcurl reports an unknown port as -1 in some versions.
        self.primary_port = max(Int(easy.primary_port()), 0)
        self.local_ip = _info_text(easy, Info.LOCAL_IP)
        self.local_port = max(Int(easy.local_port()), 0)
        var file_time = easy.file_time()
        self.file_time = Optional(file_time) if file_time != -1 else None
        self.time_condition_unmet = easy.time_condition_unmet() != 0
        self.os_errno = Int(easy.get_info_long(Info.OS_ERRNO))


def _info_text(mut easy: Easy, info: Info) raises CurlError -> Optional[String]:
    """Read text, or `None` if libcurl has no value for it or an empty one."""
    try:
        var text = easy.get_info(info)
        if text:
            return text^
        return None
    except e:
        match e:
            case .curl(error):
                raise error.copy()
            case .unavailable(_):
                return None


struct WaitSocket(ImplicitlyCopyable, Writable):
    """A socket, or another file descriptor, for `Multi.poll` to wait for along with the transfers.

    `poll` does not close it.
    """

    var fd: curl_socket_t
    """The file descriptor."""
    var wait_read: Bool
    """Whether to wait until it can be read."""
    var wait_write: Bool
    """Whether to wait until it can be written."""
    var can_read: Bool
    """Whether it could be read when `poll` returned. Only set if `wait_read` is."""
    var can_write: Bool
    """Whether it could be written when `poll` returned. Only set if `wait_write` is."""

    def __init__(out self, fd: curl_socket_t, *, wait_read: Bool = False, wait_write: Bool = False):
        """Creates a socket to wait for.

        Args:
            fd: The file descriptor.
            wait_read: Whether to wait until it can be read.
            wait_write: Whether to wait until it can be written.
        """
        self.fd = fd
        self.wait_read = wait_read
        self.wait_write = wait_write
        self.can_read = False
        self.can_write = False


struct FinishedTransfer[H: MultiHandler](Movable):
    """A transfer that has ended, as returned by `Multi.next_finished`.

    It is no longer part of the `Multi`, so `easy` can be changed, performed or added again.

    Parameters:
        H: The handler's type.
    """

    var id: TransferId
    """The ID `Multi.add` returned."""
    var easy: Easy
    """The handle, for reading `response_code()`, `headers()` and so on. The handler's callbacks are no longer set."""
    var handler: Self.H
    """The handler, with whatever it collected."""
    var error: Optional[TransferError]
    """Why the transfer failed, or `None` if it succeeded."""

    def __init__(out self, id: TransferId, var easy: Easy, var handler: Self.H, var error: Optional[TransferError]):
        """Creates the result of a transfer.

        Args:
            id: The transfer's ID.
            easy: The handle.
            handler: The handler.
            error: Why the transfer failed, if it did.
        """
        self.id = id
        self.easy = easy^
        self.handler = handler^
        self.error = error^

    def raise_if_error(self) raises TransferError:
        """Raise if the transfer failed.

        Raises:
            TransferError: `callback` with the handler's own error if it raised, or `curl` if the
                transfer failed for another reason.
        """
        if case .some(error) = self.error:
            raise error.copy()

    def into_parts(deinit self) -> Tuple[Easy, Self.H]:
        """Take the handle and the handler out.

        For example, to add them to a `Multi` again:

        ```mojo
        var easy, handler = done^.into_parts()
        _ = multi.add(easy^, handler^)
        ```

        Returns:
            The handle and the handler.
        """
        return (self.easy^, self.handler^)


struct CancelledTransfer[H: MultiHandler](Movable):
    """A transfer that was stopped with `Multi.cancel`.

    Parameters:
        H: The handler's type.
    """

    var easy: Easy
    """The handle. The handler's callbacks are no longer set."""
    var handler: Self.H
    """The handler, with whatever it collected."""

    def __init__(out self, var easy: Easy, var handler: Self.H):
        """Creates a cancelled transfer.

        Args:
            easy: The handle.
            handler: The handler.
        """
        self.easy = easy^
        self.handler = handler^

    def into_parts(deinit self) -> Tuple[Easy, Self.H]:
        """Take the handle and the handler out.

        For example, to add them to a `Multi` again:

        ```mojo
        var easy, handler = done^.into_parts()
        _ = multi.add(easy^, handler^)
        ```

        Returns:
            The handle and the handler.
        """
        return (self.easy^, self.handler^)


struct _Attached[H: MultiHandler](Movable):
    """A handle that is part of a `Multi`, and what its callbacks use.

    libcurl holds pointers to the state, and the state to the handler, for as long as the transfer is
    attached. Both are on the heap so they stay put when this value moves.
    """

    var easy: Easy
    """The handle."""
    var handler: OwnedPointer[Self.H]
    """The handler."""
    var state: OwnedPointer[_HandlerState[Self.H, MutUntrackedOrigin]]
    """What libcurl's callbacks get. It points at `handler`."""

    def __init__(out self, var easy: Easy, var handler: Self.H):
        """Take ownership of a handle and its handler, and connect the two.

        Args:
            easy: The handle.
            handler: The handler.
        """
        self.easy = easy^
        self.handler = OwnedPointer(handler^)
        # SAFETY: `handler` is only moved out or destroyed together with `state`, in this struct.
        ref pinned = Pointer(to=self.handler[]).unsafe_origin_cast[MutUntrackedOrigin]()[]
        self.state = OwnedPointer(_HandlerState(pinned, can_resume=True))
        self.easy._clear_error_detail()
        self.easy._use_handler(self.state[])

    def __deinit__(deinit self):
        """Close the handle before freeing what its callbacks use."""
        self.easy^.close()
        _ = self.state^
        _ = self.handler^

    def finish(deinit self, id: TransferId, code: Result) -> FinishedTransfer[Self.H]:
        """Disconnect the handle from its handler, and work out how the transfer ended.

        Args:
            id: The transfer's ID.
            code: The result libcurl reported.

        Returns:
            The finished transfer.
        """
        self.easy._clear_handler[Self.H]()
        var error: Optional[TransferError] = None
        # An error from `on_debug` does not fail the transfer, so check even if it succeeded.
        if self.state[].error:
            error = TransferError.callback(self.state[].error.take())
        elif code != Result.OK:
            error = TransferError.curl(CurlError(code, self.easy._error_detail()))
        _ = self.state^
        return FinishedTransfer[Self.H](id, self.easy^, self.handler^.into_inner(), error^)

    def cancel(deinit self) -> CancelledTransfer[Self.H]:
        """Disconnect the handle from its handler.

        Returns:
            The handle and the handler.
        """
        self.easy._clear_handler[Self.H]()
        _ = self.state^
        return CancelledTransfer[Self.H](self.easy^, self.handler^.into_inner())


struct _WakeTarget(Movable):
    """The multi handle its wakers wake up, shared by all of them and the `Multi`.

    This counts the wakeups in progress instead of using a lock. With a lock, threads that keep waking the
    `Multi` up could keep it from being destroyed for a long time.
    """

    comptime CLOSED: Int64 = 1 << 32
    """Added to `state` once the `Multi` is being destroyed."""

    var handle: CURLM
    """The multi handle. Only valid until `close`."""
    var state: Atomic[Int64]
    """How many wakeups are in progress, plus `CLOSED`."""

    def __init__(out self, handle: CURLM):
        """Creates the target.

        Args:
            handle: The multi handle.
        """
        self.handle = handle
        self.state = Atomic[Int64](0)

    def wakeup(mut self) -> Optional[CURLMcode]:
        """Wake the multi handle up.

        Returns:
            The result, or `None` if the handle is gone.
        """
        var result: Optional[CURLMcode] = None
        # SAFETY: either this sees `CLOSED`, or `close` sees this wakeup and waits for it.
        if self.state.fetch_add(1) < Self.CLOSED:
            result = curl_multi_wakeup(self.handle)
        _ = self.state.fetch_sub(1)
        return result

    def close(mut self):
        """Turn new wakeups away, and wait for those in progress. None uses the handle afterwards."""
        _ = self.state.fetch_add(Self.CLOSED)
        # A wakeup only writes to a non-blocking socket or pipe, so this does not take long.
        var waiter = SpinWaiter()
        while self.state.load() != Self.CLOSED:
            waiter.wait()


struct MultiWaker(ImplicitlyCopyable, Movable):
    """Makes `Multi.poll` return early, from any thread. `Multi.waker` creates it.

    Unlike the `Multi`, this can be copied, and each copy can be given to another thread. It may outlive
    the `Multi`.
    """

    var _target: ArcPointer[_WakeTarget]
    """What to wake up."""

    def __init__(out self, *, _target: ArcPointer[_WakeTarget]):
        """Creates a waker.

        Args:
            _target: What to wake up.
        """
        self._target = _target

    def wakeup(self) raises MultiError -> Bool:
        """Make the current call to `poll` return, or the next one if there is none.

        Several calls before `poll` returns may count as one. This does not carry any data, so put
        what the other thread needs to know somewhere it can read safely before calling this.

        Do not call this from a signal handler.

        This corresponds to `curl_multi_wakeup`.

        Returns:
            Whether the `Multi` still exists. If not, this did nothing.

        Raises:
            MultiError: If libcurl cannot wake it up, such as `CURLM_WAKEUP_FAILURE`.
        """
        guard case .some(code) = self._target[].wakeup() else:
            return False
        _check(code)
        return True


struct Multi[H: MultiHandler = NoHandler](Movable, Sized):
    """Runs many transfers at once on one thread.

    Give each transfer's `Easy` and its handler to `add`. The `Multi` owns both until the transfer ends,
    then hands them back:

    ```mojo
    from mojo_curl import Easy, Multi, TransferHandler

    struct Download(Movable, TransferHandler):
        var body: List[UInt8]

        def __init__(out self):
            self.body = List[UInt8]()

        def on_body(mut self, chunk: Span[UInt8, _]) raises:
            self.body.extend(chunk)

    def main() raises:
        var multi = Multi[Download]()
        for path in ["get", "uuid", "ip"]:
            var easy = Easy()
            _ = easy.url(String("https://httpbin.org/", path))
            _ = multi.add(easy^, Download())

        while len(multi) > 0:
            _ = multi.perform()
            while True:
                var next = multi.next_finished()
                if not next:
                    break
                var done = next.take()
                done.raise_if_error()
                print(done.easy.effective_url(), len(done.handler.body), "bytes")
            if len(multi) > 0:
                _ = multi.poll(1000)
    ```

    `run` is a shorter way to write that loop.

    `Multi()`, without a type of handler, leaves the callbacks set on each handle as they are. See
    `add(easy)`.

    Everything happens inside the calls to this type, on the calling thread, so a slow handler holds
    up every transfer. Use a `Multi` from one thread at a time. Other threads can interrupt `poll` with
    a `waker`.

    Transfers added to the same `Multi` share its connections and DNS cache. Connections stay open after a
    transfer ends, so that later ones can reuse them, until the `Multi` is destroyed.

    Destroying a `Multi` stops the transfers that are still part of it, and destroys their handles and
    handlers.

    This wraps libcurl's multi interface (`curl_multi_init`).

    Parameters:
        H: The type of the handlers. All transfers of one `Multi` have the same type of handler. By default
            there is no handler, and each handle uses the callbacks set on it.
    """

    var _handle: CURLM
    """The libcurl multi handle."""
    var _transfers: Dict[Int, _Attached[Self.H]]
    """The transfers that are part of this `Multi`, by ID."""
    var _ids: Dict[Int, Int]
    """The ID of each transfer, by the address of its libcurl easy handle."""
    var _next_id: Int
    """The ID of the next transfer."""
    var _failure: CURLMcode
    """The error that stopped `perform`, or `CURLM_OK`."""
    var _wake_target: ArcPointer[_WakeTarget]
    """What this shares with its wakers."""

    def __init__(out self) raises OutOfMemoryError:
        """Creates a `Multi` with no transfers.

        Raises:
            OutOfMemoryError: If libcurl cannot create the multi handle.
        """
        guard case .some(handle) = curl_multi_init() else:
            raise OutOfMemoryError("curl_multi_init")
        self._handle = handle
        self._transfers = Dict[Int, _Attached[Self.H]]()
        self._ids = Dict[Int, Int]()
        self._next_id = 0
        self._failure = CURLM_OK
        self._wake_target = ArcPointer(_WakeTarget(handle))

    def __deinit__(deinit self):
        """Stop every transfer and free the multi handle."""
        # libcurl requires this order: remove the easy handles, close them, then free the multi handle.
        _remove_all(self._handle, self._transfers)
        # A waker on another thread must not use the handle from here on.
        self._wake_target[].close()
        _ = curl_multi_cleanup(self._handle)

    def __len__(self) -> Int:
        """Returns how many transfers are part of this `Multi`.

        That includes finished ones `next_finished` has not returned yet.

        Returns:
            The number of transfers.
        """
        return len(self._transfers)

    def unsafe_ptr(self) -> CURLM:
        """Returns the libcurl multi handle (`CURLM *`).

        Do not add or remove easy handles with it, or read its messages: this type keeps track of them.

        Returns:
            The handle. It stays valid until this `Multi` is destroyed.
        """
        return self._handle

    def add(mut self, var easy: Easy, var handler: Self.H) raises MultiError -> TransferId:
        """Add a transfer. It starts at the next call to `perform`.

        This replaces the matching callbacks and data pointers set on the handle, like
        `Easy.perform_with` does. Any other pointer set on the handle, such as with `open_socket_data`,
        must stay valid while the transfer is part of this `Multi`. The one given to `close_socket_data`
        must outlive the `Multi`, which may keep the connection open after the transfer.

        This corresponds to `curl_multi_add_handle`.

        Args:
            easy: The handle, with its options set.
            handler: The handler that receives the transfer's callbacks.

        Returns:
            The transfer's ID.

        Raises:
            MultiError: If libcurl cannot add the handle, or `perform` failed before and transfers from
                that time are left. The handle and the handler are destroyed.
        """
        self._raise_if_failed()
        var attached = _Attached[Self.H](easy^, handler^)
        var handle = attached.easy.inner.easy
        _check(curl_multi_add_handle(self._handle, handle))
        var id = self._next_id
        self._next_id += 1
        self._ids[Int(handle)] = id
        self._transfers[id] = attached^
        return TransferId(id)

    def add(mut self, var easy: Easy) raises MultiError -> TransferId where Self.H == NoHandler:
        """Add a transfer that uses the callbacks set on its handle, such as with `write_function`.

        Without a write callback, libcurl writes the body to stdout.
        A write callback can return `CURL_WRITEFUNC_PAUSE` to pause the transfer until `resume`.

        Only a `Multi` without a type of handler has this method. Prefer a handler when a callback needs
        data of its own: nothing keeps the pointers given to `write_data` and similar methods alive. They
        must stay valid until the transfer is finished or cancelled, or this `Multi` is destroyed. Mojo
        destroys a value right after its last use, so keep the data alive past that point, for example
        with `_ = data^`.

        The handle keeps its callbacks afterwards. The other rules of `add(easy, handler)` apply too.

        Args:
            easy: The handle, with its options and callbacks set.

        Returns:
            The transfer's ID.

        Raises:
            MultiError: If libcurl cannot add the handle, or `perform` failed before and transfers from
                that time are left. The handle is destroyed.
        """
        return self.add(easy^, rebind_var[Self.H](NoHandler()))

    def perform(mut self) raises MultiError -> Int:
        """Move every transfer forward as far as possible without waiting.

        This is where the handlers are called. Call `next_finished` afterwards, until it returns `None`.

        This corresponds to `curl_multi_perform`.

        Returns:
            How many transfers are still running.

        Raises:
            MultiError: If the `Multi` itself fails, which says nothing about single transfers. None of
                its transfers can go on then: this raises the same error again until all of them are
                removed, for example with `cancel_all`.
        """
        self._raise_if_failed()
        var running: c_int = 0
        var code = curl_multi_perform(self._handle, Pointer(to=running))
        if code != CURLM_OK:
            self._failure = code
            raise MultiError(code)
        return Int(running)

    def poll(mut self, timeout_ms: Int) raises MultiError -> Int:
        """Wait until a transfer has something to do, or the timeout passes.

        This returns earlier when libcurl has something to do before that, such as a retry, or when a
        `waker` is used. If there is nothing to wait for, it waits for the whole timeout. Call `perform`
        afterwards.

        This corresponds to `curl_multi_poll`.

        Args:
            timeout_ms: The longest time to wait, in milliseconds. It must not be negative.

        Returns:
            How many file descriptors had activity. 0 means the time passed, or a `waker` was used.

        Raises:
            MultiError: If libcurl cannot wait, for example `CURLM_BAD_FUNCTION_ARGUMENT` for a negative
                timeout.
        """
        var none = List[WaitSocket]()
        return self.poll(timeout_ms, none)

    def poll(mut self, timeout_ms: Int, mut sockets: List[WaitSocket]) raises MultiError -> Int:
        """Wait until a transfer has something to do, one of `sockets` is ready, or the timeout passes.

        This is like `poll(timeout_ms)`, and also sets `can_read` and `can_write` of each socket.

        Args:
            timeout_ms: The longest time to wait, in milliseconds. It must not be negative.
            sockets: The sockets to wait for. They must be open.

        Returns:
            How many file descriptors had activity, both of transfers and in `sockets`.

        Raises:
            MultiError: If libcurl cannot wait.
        """
        var raw = List[curl_waitfd](capacity=len(sockets))
        for socket in sockets:
            var events: c_short = 0
            if socket.wait_read:
                events |= CURL_WAIT_POLLIN
            if socket.wait_write:
                events |= CURL_WAIT_POLLOUT
            raw.append(curl_waitfd(socket.fd, events, 0))
        var active: c_int = 0
        var timeout = c_int(max(-1, min(timeout_ms, Int(c_int.max))))
        _check(curl_multi_poll(self._handle, Optional(raw.unsafe_ptr()), c_uint(len(raw)), timeout, Pointer(to=active)))
        for i in range(len(raw)):
            sockets[i].can_read = raw[i].revents & CURL_WAIT_POLLIN != 0
            sockets[i].can_write = raw[i].revents & CURL_WAIT_POLLOUT != 0
        return Int(active)

    def handler[origin: Origin, //](ref[origin] self, id: TransferId) -> Optional[Pointer[Self.H, origin]]:
        """Look at the handler of a transfer that is still part of this `Multi`, or change it.

        ```mojo
        if case .some(handler) = multi.handler(id):
            print(len(handler[].body), "bytes so far")
        ```

        Use the pointer at once and do not keep it: it is no longer valid when the transfer leaves this
        `Multi`, with `next_finished`, `cancel`, `cancel_all` or `run`. The compiler does not check that.

        Parameters:
            origin: The origin of this `Multi`.

        Args:
            id: The ID `add` returned.

        Returns:
            A pointer to the handler, or `None` if the transfer is not part of this `Multi` any more.
        """
        guard case .some(attached) = self._find(id) else:
            return None
        # SAFETY: this type owns the handler like any other part of itself. libcurl only uses it inside
        # calls to this type, so never while the caller uses the pointer.
        return Pointer(to=attached[].handler[]).unsafe_mut_cast[origin.mut]().unsafe_origin_cast[origin]()

    def _find[origin: Origin, //](ref[origin] self, id: TransferId) -> Optional[Pointer[_Attached[Self.H], origin]]:
        """Look up a transfer. The pointer is only valid until a transfer is added or removed."""
        try:
            ref attached = self._transfers[id.value]
            return Pointer(to=attached).unsafe_mut_cast[origin.mut]().unsafe_origin_cast[origin]()
        except:
            return None

    def info(mut self, id: TransferId) raises CurlError -> Optional[TransferInfo]:
        """Get what is known so far about a transfer that is still part of this `Multi`.

        That includes how far it has come. This reads every value and copies the text, so to check often on
        many transfers, let the handler keep count instead.

        Args:
            id: The ID `add` returned.

        Returns:
            The information as of the last call to `perform`, or `None` if the transfer is not part of this
            `Multi` any more.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        guard case .some(attached) = self._find(id) else:
            return None
        return TransferInfo(attached[].easy)

    def pause(mut self, id: TransferId, *, receive: Bool = True, send: Bool = True) raises CurlError -> Bool:
        """Stop moving a transfer's data until `resume`.

        The other transfers go on. A handler that cannot take or provide more data for now can also do this
        itself, with `TransferHandler.ready_to_receive` and `ready_to_send`. The connection stays open, and the transfer's `timeout` keeps counting.

        Each call replaces the one before: a direction that is not paused by this call goes on.

        `run` does not return while a transfer is paused. Resume or cancel it in the closure, or write
        the loop yourself.

        This corresponds to `curl_easy_pause`.

        Args:
            id: The ID `add` returned.
            receive: Whether to pause receiving.
            send: Whether to pause sending.

        Returns:
            Whether this had an effect. It has none if the transfer has no connection yet, has finished,
            or is not part of this `Multi` any more.

        Raises:
            CurlError: If libcurl fails to pause it.
        """
        return self._pause(id, (CURLPAUSE_RECV if receive else 0) | (CURLPAUSE_SEND if send else 0))

    def resume(mut self, id: TransferId) raises CurlError -> Bool:
        """Continue a transfer stopped with `pause` or by its handler, in both directions.

        If the handler is still not ready, it stays paused.

        This may call the handler at once, with data that arrived in the meantime. If the handler raises,
        the transfer fails as usual, and `next_finished` returns the error. Call `perform` before the next
        `poll`.

        This corresponds to `curl_easy_pause` with `CURLPAUSE_CONT`.

        Args:
            id: The ID `add` returned.

        Returns:
            Whether this had an effect. It has none if the transfer has no connection yet, has finished,
            or is not part of this `Multi` any more.

        Raises:
            CurlError: If libcurl fails to continue it.
        """
        return self._pause(id, CURLPAUSE_CONT)

    def _pause(mut self, id: TransferId, action: c_int) raises CurlError -> Bool:
        """Set which directions of a transfer are paused."""
        guard case .some(attached) = self._find(id) else:
            return False
        var code = Result(curl_easy_pause(attached[].easy.inner.easy, action))
        # The handle and the action are valid, so this means that the transfer has no connection.
        if code == Result.BAD_FUNCTION_ARGUMENT:
            return False
        # An error of the handler is reported when the transfer ends.
        if code != Result.OK and not attached[].state[].error:
            raise CurlError(code, attached[].easy._error_detail())
        return True

    def waker(self) -> MultiWaker:
        """Create a waker, which makes `poll` return early from any thread.

        For example, to tell this thread that there are more transfers to add:

        ```mojo
        var waker = multi.waker()
        # On another thread, after putting work in a queue:
        _ = waker.wakeup()
        ```

        `run` polls too, but a wakeup does not make it call its closure. To react to wakeups, write the
        loop yourself.

        Returns:
            The waker. It can be copied, and stays safe to use after this `Multi` is destroyed.
        """
        return MultiWaker(_target=self._wake_target)

    def next_finished(mut self) -> Optional[FinishedTransfer[Self.H]]:
        """Take the next finished transfer out of this `Multi`.

        Returns:
            The transfer, whether it succeeded or failed, or `None` if no other has finished yet.
        """
        # This corresponds to `curl_multi_info_read` and `curl_multi_remove_handle`.
        while True:
            var remaining: c_int = 0
            guard case .some(message) = curl_multi_info_read(self._handle, Pointer(to=remaining)) else:
                return None
            if message[].msg != CURLMSG_DONE:
                continue
            # Removing the handle frees the message, so read all of it first.
            var address = Int(message[].easy_handle)
            var code = Result(message[].result())
            guard case .some(id) = self._ids.get(address) else:
                continue
            var attached = self._detach(id)
            if attached:
                return attached.take().finish(TransferId(id), code)

    def cancel(mut self, id: TransferId) -> Optional[CancelledTransfer[Self.H]]:
        """Stop a transfer and take it out of this `Multi`.

        This may close its connection. If the transfer had finished, its result is dropped.

        Args:
            id: The ID `add` returned.

        Returns:
            The handle and the handler, or `None` if the transfer is not part of this `Multi` any more.
        """
        var attached = self._detach(id.value)
        if not attached:
            return None
        return attached.take().cancel()

    def cancel_all(mut self):
        """Stop every transfer, and destroy their handles and handlers."""
        _remove_all(self._handle, self._transfers)
        self._ids.clear()

    def run[
        F: def(mut multi: Multi[Self.H], var finished: FinishedTransfer[Self.H]) raises -> None
    ](mut self, on_finished: F) raises:
        """Run every transfer to its end, passing each one to a closure as it finishes.

        The closure also gets this `Multi`, so it can add transfers, such as a retry, or cancel others.
        `run` returns once no transfer is left:

        ```mojo
        def on_finished(mut multi: Multi[Download], var done: FinishedTransfer[Download]) raises:
            if done.error:
                var easy, handler = done^.into_parts()
                _ = multi.add(easy^, handler^)
        ```

        To do other work while transfers run, call `perform`, `next_finished` and `poll` in a loop instead.

        Parameters:
            F: The closure's type.

        Args:
            on_finished: The closure, called once for each transfer, whether it succeeded or failed.

        Raises:
            Error: A `MultiError`, or whatever the closure raises. The remaining transfers stay part of
                this `Multi`.
        """
        while len(self) > 0:
            _ = self.perform()
            while True:
                var finished = self.next_finished()
                if not finished:
                    break
                on_finished(self, finished.take())
            if len(self) > 0:
                _ = self.poll(1000)

    def max_total_connections[
        origin: MutOrigin, //
    ](ref[origin] self, count: Int) raises MultiError -> ref[origin] Self:
        """Limit how many connections are open at once. Transfers over the limit wait for one.

        By default there is no limit. This corresponds to `CURLMOPT_MAX_TOTAL_CONNECTIONS`.

        Args:
            count: The limit, or 0 for none.

        Returns:
            A reference to this `Multi`, for chaining.

        Raises:
            MultiError: If libcurl rejects the option.
        """
        return self._set(CURLMOPT_MAX_TOTAL_CONNECTIONS, c_long(count))

    def max_host_connections[origin: MutOrigin, //](ref[origin] self, count: Int) raises MultiError -> ref[origin] Self:
        """Limit how many connections are open to one host and port at once. Transfers over the limit wait for one.

        The wait counts towards the transfer's `timeout`.

        By default there is no limit. This corresponds to `CURLMOPT_MAX_HOST_CONNECTIONS`.

        Args:
            count: The limit, or 0 for none.

        Returns:
            A reference to this `Multi`, for chaining.

        Raises:
            MultiError: If libcurl rejects the option.
        """
        return self._set(CURLMOPT_MAX_HOST_CONNECTIONS, c_long(count))

    def max_cached_connections[
        origin: MutOrigin, //
    ](ref[origin] self, count: Int) raises MultiError -> ref[origin] Self:
        """Set how many connections may be kept open for reuse after their transfers end.

        By default libcurl adapts this to the number of transfers. This corresponds to
        `CURLMOPT_MAXCONNECTS`.

        Args:
            count: The number of connections, or 0 for the default.

        Returns:
            A reference to this `Multi`, for chaining.

        Raises:
            MultiError: If libcurl rejects the option.
        """
        return self._set(CURLMOPT_MAXCONNECTS, c_long(count))

    def max_concurrent_streams[
        origin: MutOrigin, //
    ](ref[origin] self, count: Int) raises MultiError -> ref[origin] Self:
        """Set how many transfers may share one HTTP/2 or HTTP/3 connection at once.

        By default it is 100. This corresponds to `CURLMOPT_MAX_CONCURRENT_STREAMS`.

        Args:
            count: The number of transfers, at least 1.

        Returns:
            A reference to this `Multi`, for chaining.

        Raises:
            MultiError: If libcurl rejects the option.
        """
        return self._set(CURLMOPT_MAX_CONCURRENT_STREAMS, c_long(count))

    def multiplex[origin: MutOrigin, //](ref[origin] self, enabled: Bool = True) raises MultiError -> ref[origin] Self:
        """Choose whether transfers may share one HTTP/2 or HTTP/3 connection.

        To have a transfer wait for a connection it can share instead of opening another, use
        `Easy.pipe_wait`.

        By default this is on. This corresponds to `CURLMOPT_PIPELINING`.

        Args:
            enabled: Whether to share connections.

        Returns:
            A reference to this `Multi`, for chaining.

        Raises:
            MultiError: If libcurl rejects the option.
        """
        return self._set(CURLMOPT_PIPELINING, CURLPIPE_MULTIPLEX if enabled else CURLPIPE_NOTHING)

    def _set[
        origin: MutOrigin, //
    ](ref[origin] self, option: CURLMoption, value: c_long) raises MultiError -> ref[origin] Self:
        """Set an integer option."""
        _check(curl_multi_setopt(self._handle, option, value))
        return self

    def _raise_if_failed(mut self) raises MultiError:
        """Raise the error that stopped `perform`, unless every transfer from that time is gone."""
        if len(self) == 0:
            self._failure = CURLM_OK
        _check(self._failure)

    def _detach(mut self, id: Int) -> Optional[_Attached[Self.H]]:
        """Remove a transfer from libcurl's multi handle and from this one, if it is here."""
        try:
            var attached = self._transfers.pop(id)
            var handle = attached.easy.inner.easy
            # This only fails for a handle that is not in this multi handle.
            _ = curl_multi_remove_handle(self._handle, handle)
            _ = self._ids.pop(Int(handle), -1)
            return attached^
        except:
            return None


def _remove_all[H: MultiHandler](handle: CURLM, mut transfers: Dict[Int, _Attached[H]]):
    """Remove every transfer from a multi handle and destroy it."""
    while len(transfers) > 0:
        try:
            var item = transfers.popitem()
            _ = curl_multi_remove_handle(handle, item.value.easy.inner.easy)
        except:
            # `popitem` only raises when the dictionary is empty.
            return


def _check(code: CURLMcode) raises MultiError:
    if code != CURLM_OK:
        raise MultiError(code)
