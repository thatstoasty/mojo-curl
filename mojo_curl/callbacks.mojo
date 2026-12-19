"""Safe Mojo callbacks, and the C functions that let libcurl call them."""

from mojo_curl.curl.types import (
    CURL,
    CURL_READFUNC_ABORT,
    CURL_READFUNC_PAUSE,
    CURL_SEEKFUNC_CANTSEEK,
    CURL_SEEKFUNC_FAIL,
    CURL_SEEKFUNC_OK,
    CURL_WRITEFUNC_ERROR,
    CURL_WRITEFUNC_PAUSE,
    CURLINFO_DATA_IN,
    CURLINFO_DATA_OUT,
    CURLINFO_HEADER_IN,
    CURLINFO_HEADER_OUT,
    CURLINFO_SSL_DATA_IN,
    CURLINFO_SSL_DATA_OUT,
    MutExternalPointer,
    curl_off_t,
)
from std.ffi import c_char, c_int, c_size_t


comptime WriteCallback = def(body: Span[UInt8, _]) raises -> None
"""A closure that receives a response body piece by piece, as taken by `Easy.perform_with`.

Each piece is only valid during the call, so the closure must copy what it wants to keep.
Raising aborts the transfer.
"""


enum SeekResult(Equatable, ImplicitlyCopyable, Writable):
    """What `TransferHandler.on_seek` did."""

    case ok
    """The next `on_read` continues from the requested position."""

    case cannot_seek
    """Seeking is not supported. libcurl works around it where it can, and otherwise fails the transfer."""

    def code(self) -> c_int:
        """Returns the raw `CURL_SEEKFUNC_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .ok:
                return CURL_SEEKFUNC_OK
            case .cannot_seek:
                return CURL_SEEKFUNC_CANTSEEK

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .ok:
                writer.write("CURL_SEEKFUNC_OK")
            case .cannot_seek:
                writer.write("CURL_SEEKFUNC_CANTSEEK")


enum DebugKind(Equatable, ImplicitlyCopyable, Writable):
    """What kind of data `TransferHandler.on_debug` received."""

    case text
    """An informational message from libcurl."""

    case header_in
    """Header data received from the server."""

    case header_out
    """Header data sent to the server."""

    case data_in
    """Body data received from the server."""

    case data_out
    """Body data sent to the server."""

    case ssl_data_in
    """TLS data received from the server."""

    case ssl_data_out
    """TLS data sent to the server."""

    @staticmethod
    def _from_code(code: c_int) -> Self:
        """Convert a `curl_infotype`. The cases above are all the values libcurl defines.

        Args:
            code: The value libcurl passed to the debug callback.

        Returns:
            The matching case, or `text` if there is none.
        """
        if code == CURLINFO_HEADER_IN:
            return Self.header_in
        if code == CURLINFO_HEADER_OUT:
            return Self.header_out
        if code == CURLINFO_DATA_IN:
            return Self.data_in
        if code == CURLINFO_DATA_OUT:
            return Self.data_out
        if code == CURLINFO_SSL_DATA_IN:
            return Self.ssl_data_in
        if code == CURLINFO_SSL_DATA_OUT:
            return Self.ssl_data_out
        return Self.text

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .text:
                writer.write("CURLINFO_TEXT")
            case .header_in:
                writer.write("CURLINFO_HEADER_IN")
            case .header_out:
                writer.write("CURLINFO_HEADER_OUT")
            case .data_in:
                writer.write("CURLINFO_DATA_IN")
            case .data_out:
                writer.write("CURLINFO_DATA_OUT")
            case .ssl_data_in:
                writer.write("CURLINFO_SSL_DATA_IN")
            case .ssl_data_out:
                writer.write("CURLINFO_SSL_DATA_OUT")


@fieldwise_init
struct TransferProgress(ImplicitlyCopyable, Writable):
    """How many bytes a transfer has moved, as passed to `TransferHandler.on_progress`."""

    var download_total: Int64
    """The expected size of the download, or 0 if it is not known yet."""
    var downloaded: Int64
    """The bytes downloaded so far."""
    var upload_total: Int64
    """The expected size of the upload, or 0 if it is not known yet."""
    var uploaded: Int64
    """The bytes uploaded so far."""


trait TransferHandler:
    """Receives the callbacks of a transfer run with `Easy.perform_with` or `Multi`.

    The methods share state through the handler's fields. Each one has a default, so a handler only
    defines those it needs. Every method except `on_body` must also be switched on, or it is never
    called: set the `wants_*` constant its documentation names to `True`. `on_body` is on unless
    `wants_body` is set to `False`. Match each signature
    exactly, because a method that differs is a separate overload that is never called either.

    Raising from any method aborts the transfer, and `Easy.perform_with` raises that error. With a
    `Multi`, it is in `FinishedTransfer.error`, and the other transfers go on. No method is called
    again after one has raised.
    """

    comptime wants_body: Bool = True
    """Whether libcurl should call `on_body`. If not, the handle keeps its own `write_function`."""
    comptime wants_header: Bool = False
    """Whether libcurl should call `on_header`."""
    comptime wants_read: Bool = False
    """Whether libcurl should call `on_read` and `on_seek`."""
    comptime wants_progress: Bool = False
    """Whether libcurl should call `on_progress`."""
    comptime wants_debug: Bool = False
    """Whether libcurl should call `on_debug`."""

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        """Receive a piece of the response body. By default it is discarded.

        Args:
            chunk: The data, of any size. It is only valid during the call.

        Raises:
            Error: To abort the transfer.
        """
        pass

    def ready_to_receive(mut self, size: Int) raises -> Bool:
        """Say whether `on_body` can take more data now. By default it always can.

        This is called before each `on_body`. Returning `False` pauses receiving: libcurl keeps the data,
        and asks again after `Multi.resume`, possibly with a different size. So for a handler with a
        limited buffer, return `True` at least when the buffer is empty. The transfer's `timeout` keeps
        counting.

        Only a `Multi` can resume a transfer, so with `Easy.perform_with`, returning `False` fails it.

        Args:
            size: How many bytes `on_body` would get.

        Returns:
            Whether to call `on_body` with the data now.

        Raises:
            Error: To abort the transfer.
        """
        return True

    def ready_to_send(mut self) raises -> Bool:
        """Say whether `on_read` can provide data now. By default it always can. Needs `wants_read`.

        This is called before each `on_read`. Return `False` when the next data is not there yet, which
        pauses sending, and call `Multi.resume` when it is. At the end of the data, return `True`, and 0
        from `on_read`. The transfer's `timeout` keeps counting.

        Only a `Multi` can resume a transfer, so with `Easy.perform_with`, returning `False` fails it.

        Returns:
            Whether to call `on_read` now.

        Raises:
            Error: To abort the transfer.
        """
        return True

    def on_header(mut self, line: Span[UInt8, _]) raises:
        """Receive one complete response header line. Needs `wants_header`.

        This includes status lines, the blank line that ends the headers, and the headers of every
        response on the way, such as redirects.

        Args:
            line: The line, including its line ending. It is only valid during the call.

        Raises:
            Error: To abort the transfer.
        """
        pass

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        """Provide the next piece of the data to upload. Needs `wants_read`.

        By default there is no data.

        Args:
            buffer: Where to write the data. It is only valid during the call.

        Returns:
            How many bytes were written to the start of `buffer`. 0 ends the upload.

        Raises:
            Error: To abort the transfer.
        """
        return 0

    def on_seek(mut self, position: Int) raises -> SeekResult:
        """Move to another position in the data to upload. Needs `wants_read`.

        libcurl calls this to send the data again, such as after a redirect or when the server asks
        for authentication, and to resume an upload. By default seeking is not supported.

        Args:
            position: The offset from the start of the data that the next `on_read` should begin at.

        Returns:
            Whether the handler moved there.

        Raises:
            Error: To abort the transfer.
        """
        return SeekResult.cannot_seek

    def on_progress(mut self, progress: TransferProgress) raises:
        """Receive the transfer's progress. Needs `wants_progress`.

        libcurl calls this about once a second, and more often while data moves.

        Args:
            progress: The current byte counts.

        Raises:
            Error: To abort the transfer.
        """
        pass

    def on_debug(mut self, kind: DebugKind, data: Span[UInt8, _]) raises:
        """Receive libcurl's verbose output. Needs `wants_debug`.

        libcurl does not let this callback abort a transfer, so after an error the transfer stops at
        the next call to another method, or runs to its end if there is none.

        Args:
            kind: What `data` is.
            data: The data, which may be binary. It is only valid during the call.

        Raises:
            Error: To have `Easy.perform_with` raise it.
        """
        pass


struct NoHandler(Defaultable, Movable, TransferHandler):
    """Leaves the callbacks set on a handle as they are.

    This is what a `Multi` uses when it is not given a type of handler.
    """

    comptime wants_body = False
    """Keep the handle's own write callback."""

    def __init__(out self):
        """Creates the handler."""
        pass


struct _ClosureHandler[F: WriteCallback, origin: ImmOrigin](TransferHandler):
    """Passes the body to a closure."""

    var callback: Pointer[Self.F, Self.origin]
    """The caller's closure."""

    def __init__(out self, ref[Self.origin] callback: Self.F):
        """Borrow a closure.

        Args:
            callback: The caller's closure.
        """
        self.callback = Pointer(to=callback)

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        """Pass a piece of the body to the closure.

        Args:
            chunk: The data.

        Raises:
            Error: Whatever the closure raises.
        """
        self.callback[](chunk)


struct _HandlerState[H: TransferHandler, origin: MutOrigin]:
    """What libcurl's user data pointers point at while a transfer uses a handler."""

    var handler: Pointer[Self.H, Self.origin]
    """The caller's handler."""
    var error: Optional[Error]
    """The error the handler raised, if any. It cannot pass through libcurl, so it is kept here."""
    var can_resume: Bool
    """Whether the transfer can be resumed, so that the handler may pause it."""

    def __init__(out self, ref[Self.origin] handler: Self.H, *, can_resume: Bool):
        """Start with no error.

        Args:
            handler: The caller's handler.
            can_resume: Whether the transfer can be resumed, so that the handler may pause it.
        """
        self.handler = Pointer(to=handler)
        self.can_resume = can_resume
        self.error = None

    def check_can_pause(self) raises:
        """Raise if the handler asked to pause a transfer that nothing can resume."""
        if not self.can_resume:
            raise Error("The handler paused the transfer, but only a Multi can resume it")


# SAFETY: the functions below cast their user data to `_HandlerState[H, origin]`. `Easy._use_handler`
# sets each of them together with a state of exactly that type. Its callers, `Easy.perform_with` and
# `Multi`, replace both with `Easy._clear_handler`, or close the handle, before the state is destroyed.
# libcurl never calls one callback from inside another, so each has the state to itself.


def _receive[
    H: TransferHandler, origin: MutOrigin, //, header: Bool
](mut state: _HandlerState[H, origin], ptr: MutExternalPointer[c_char], count: c_size_t) -> c_size_t:
    """Pass received data to `on_header` or `on_body`, and return what libcurl expects."""
    if state.error:
        return CURL_WRITEFUNC_ERROR
    var data = Span[UInt8, ImmUntrackedOrigin](unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(count))
    try:
        comptime if header:
            state.handler[].on_header(data)
        else:
            if not state.handler[].ready_to_receive(len(data)):
                state.check_can_pause()
                return CURL_WRITEFUNC_PAUSE
            state.handler[].on_body(data)
        return count
    except e:
        state.error = e^
        return CURL_WRITEFUNC_ERROR


def _body_trampoline[
    H: TransferHandler, origin: MutOrigin
](
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """The `curl_write_callback` that calls `on_body`."""
    guard case .some(data) = userdata else:
        return CURL_WRITEFUNC_ERROR
    return _receive[header=False](data.unsafe_bitcast[_HandlerState[H, origin]]()[], ptr, size * nmemb)


def _header_trampoline[
    H: TransferHandler, origin: MutOrigin
](
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """The `curl_write_callback` that calls `on_header`."""
    guard case .some(data) = userdata else:
        return CURL_WRITEFUNC_ERROR
    return _receive[header=True](data.unsafe_bitcast[_HandlerState[H, origin]]()[], ptr, size * nmemb)


def _read_trampoline[
    H: TransferHandler, origin: MutOrigin
](
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nitems: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """The `curl_read_callback` that calls `on_read`."""
    guard case .some(data) = userdata else:
        return CURL_READFUNC_ABORT
    ref state = data.unsafe_bitcast[_HandlerState[H, origin]]()[]
    if state.error:
        return CURL_READFUNC_ABORT
    var capacity = Int(size * nitems)
    var buffer = Span[UInt8, MutUntrackedOrigin](unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=capacity)
    try:
        if not state.handler[].ready_to_send():
            state.check_can_pause()
            return CURL_READFUNC_PAUSE
        var count = state.handler[].on_read(buffer)
        if count < 0 or count > capacity:
            raise Error("on_read returned ", count, ", but the buffer holds ", capacity, " bytes")
        return c_size_t(count)
    except e:
        state.error = e^
        return CURL_READFUNC_ABORT


def _seek_trampoline[
    H: TransferHandler, origin: MutOrigin
](userdata: Optional[MutExternalPointer[NoneType]], offset: curl_off_t, whence: c_int) abi("C") -> c_int:
    """The `curl_seek_callback` that calls `on_seek`."""
    guard case .some(data) = userdata else:
        return CURL_SEEKFUNC_FAIL
    ref state = data.unsafe_bitcast[_HandlerState[H, origin]]()[]
    if state.error:
        return CURL_SEEKFUNC_FAIL
    # libcurl only ever seeks from the start (`SEEK_SET`, 0).
    if whence != 0:
        return CURL_SEEKFUNC_CANTSEEK
    try:
        return state.handler[].on_seek(Int(offset)).code()
    except e:
        state.error = e^
        return CURL_SEEKFUNC_FAIL


def _progress_trampoline[
    H: TransferHandler, origin: MutOrigin
](
    userdata: Optional[MutExternalPointer[NoneType]],
    download_total: curl_off_t,
    downloaded: curl_off_t,
    upload_total: curl_off_t,
    uploaded: curl_off_t,
) abi("C") -> c_int:
    """The `curl_xferinfo_callback` that calls `on_progress`."""
    guard case .some(data) = userdata else:
        return 1
    ref state = data.unsafe_bitcast[_HandlerState[H, origin]]()[]
    if state.error:
        return 1
    try:
        state.handler[].on_progress(
            TransferProgress(Int64(download_total), Int64(downloaded), Int64(upload_total), Int64(uploaded))
        )
        return 0
    except e:
        state.error = e^
        return 1


def _debug_trampoline[
    H: TransferHandler, origin: MutOrigin
](
    handle: CURL,
    kind: c_int,
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_int:
    """The `curl_debug_callback` that calls `on_debug`."""
    guard case .some(data) = userdata else:
        return 0
    ref state = data.unsafe_bitcast[_HandlerState[H, origin]]()[]
    if state.error:
        return 0
    var message = Span[UInt8, ImmUntrackedOrigin](unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size))
    try:
        state.handler[].on_debug(DebugKind._from_code(kind), message)
    except e:
        state.error = e^
    # libcurl requires 0 here.
    return 0


def _discard_body(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """Accept received data and drop it, without reading `userdata`."""
    return size * nmemb


def _refuse_read(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nitems: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """Abort an upload that has no data source, without reading `userdata`."""
    return CURL_READFUNC_ABORT
