"""CURL easy interface for performing HTTP requests."""

from mojo_curl._easy import InnerEasy
from mojo_curl.auth import Auth, GSSAPIDelegation, HTTPSigAlgorithm, SSHAuth
from mojo_curl.callbacks import (
    TransferHandler,
    WriteCallback,
    _body_trampoline,
    _ClosureHandler,
    _debug_trampoline,
    _discard_body,
    _HandlerState,
    _header_trampoline,
    _progress_trampoline,
    _read_trampoline,
    _refuse_read,
    _seek_trampoline,
)
from mojo_curl.curl.types import (
    CURL_ERROR_SIZE,
    CURLOPTTYPE_FUNCTIONPOINT,
    CURLOPTTYPE_OFF_T,
    MutExternalPointer,
    curl_certinfo,
    curl_chunk_bgn_callback,
    curl_chunk_end_callback,
    curl_closesocket_callback,
    curl_debug_callback,
    curl_fnmatch_callback,
    curl_hstsread_callback,
    curl_hstswrite_callback,
    curl_opensocket_callback,
    curl_prereq_callback,
    curl_read_callback,
    curl_resolver_start_callback,
    curl_seek_callback,
    curl_socket_t,
    curl_sockopt_callback,
    curl_sshhostkeycallback,
    curl_sshkeycallback,
    curl_ssl_ctx_callback,
    curl_tlssessioninfo,
    curl_trailer_callback,
    curl_write_callback,
    curl_xferinfo_callback,
)
from mojo_curl.error import CurlError, EasyInitError, HeaderError, InfoError, OutOfMemoryError, TransferError
from mojo_curl.ftp import FTPSSLCCC, FTPCreateDirs, FTPFileMethod, FTPSSLAuth
from mojo_curl.header import HeaderOrigin
from mojo_curl.http import AltSvcControl, HeaderOption, HSTSControl, HTTPVersion, TimeCondition, WSOption
from mojo_curl.info import Info
from mojo_curl.list import CurlList
from mojo_curl.mail import UploadFlag
from mojo_curl.mime import Mime, MimeOption
from mojo_curl.network import IPResolve, NetRC, ProxyError, ProxyType
from mojo_curl.option import Option
from mojo_curl.result import Result
from mojo_curl.rtsp import RTSPRequest
from mojo_curl.share import Share
from mojo_curl.ssl import SSLVersion, UseSSL
from mojo_curl.ssl_options import SSLOption
from mojo_curl.url import URL
from std.collections.string.string import CStringSpan
from std.ffi import ErrNo, c_char, c_long, c_ulong
from std.pathlib import Path


def _c_long_bool(condition: Bool) -> c_long:
    """Convert a boolean to a c_long parameter.

    Args:
        condition: Boolean parameter.

    Returns:
        1 if True, else 0.
    """
    return c_long(1) if condition else c_long(0)


def _set_list_option(mut inner: InnerEasy, option: Option, list: CurlList) -> Result:
    """Point a `CURLOPTTYPE_SLISTPOINT` option at `list`, or clear it if `list` is empty.

    libcurl does not copy the list, so `list` must outlive every transfer that uses it.

    Args:
        inner: The easy handle.
        option: The list option to set.
        list: The list to pass.

    Returns:
        A `Result` indicating success or failure of the operation.
    """
    var param: Optional[MutExternalPointer[NoneType]] = None
    if case .some(ptr) = list.data:
        param = ptr.unsafe_bitcast[NoneType]()
    return inner.set_option(option, param)


struct _OwnedLists(Movable):
    """The `curl_slist` lists an `Easy` handle has passed to libcurl, one per list option.

    libcurl does not copy these lists and reads them during every transfer, so the
    handle keeps each one alive until it is replaced, the handle is reset, or the
    handle is closed. `CurlList` must be freed explicitly, so the lists are fields
    here rather than entries in a collection.
    """

    var http_headers: CurlList
    """The list set for `Option.HTTP_HEADER`."""
    var resolve: CurlList
    """The list set for `Option.RESOLVE`."""
    var connect_to: CurlList
    """The list set for `Option.CONNECT_TO`."""
    var proxy_header: CurlList
    """The list set for `Option.PROXY_HEADER`."""
    var http200_aliases: CurlList
    """The list set for `Option.HTTP200_ALIASES`."""
    var mail_rcpt: CurlList
    """The list set for `Option.MAIL_RCPT`."""
    var quote: CurlList
    """The list set for `Option.QUOTE`."""
    var prequote: CurlList
    """The list set for `Option.PREQUOTE`."""
    var post_quote: CurlList
    """The list set for `Option.POST_QUOTE`."""
    var telnet_options: CurlList
    """The list set for `Option.TELNET_OPTIONS`."""

    def __init__(out self):
        """Start with every list empty."""
        self.http_headers = CurlList()
        self.resolve = CurlList()
        self.connect_to = CurlList()
        self.proxy_header = CurlList()
        self.http200_aliases = CurlList()
        self.mail_rcpt = CurlList()
        self.quote = CurlList()
        self.prequote = CurlList()
        self.post_quote = CurlList()
        self.telnet_options = CurlList()

    def __deinit__(deinit self):
        """Free every list."""
        self^.free()

    def free(deinit self):
        """Free every list."""
        self.http_headers^.free()
        self.resolve^.free()
        self.connect_to^.free()
        self.proxy_header^.free()
        self.http200_aliases^.free()
        self.mail_rcpt^.free()
        self.quote^.free()
        self.prequote^.free()
        self.post_quote^.free()
        self.telnet_options^.free()

    def replace[option: Option](mut self, var list: CurlList):
        """Store `list` for `option`, freeing the list stored for it before.

        Parameters:
            option: The list option, which must be one this struct has a field for.

        Args:
            list: The list libcurl now points at.
        """
        comptime if option.value == Option.HTTP_HEADER.value:
            self.http_headers^.free()
            self.http_headers = list^
        elif option.value == Option.RESOLVE.value:
            self.resolve^.free()
            self.resolve = list^
        elif option.value == Option.CONNECT_TO.value:
            self.connect_to^.free()
            self.connect_to = list^
        elif option.value == Option.PROXY_HEADER.value:
            self.proxy_header^.free()
            self.proxy_header = list^
        elif option.value == Option.HTTP200_ALIASES.value:
            self.http200_aliases^.free()
            self.http200_aliases = list^
        elif option.value == Option.MAIL_RCPT.value:
            self.mail_rcpt^.free()
            self.mail_rcpt = list^
        elif option.value == Option.QUOTE.value:
            self.quote^.free()
            self.quote = list^
        elif option.value == Option.PREQUOTE.value:
            self.prequote^.free()
            self.prequote = list^
        elif option.value == Option.POST_QUOTE.value:
            self.post_quote^.free()
            self.post_quote = list^
        elif option.value == Option.TELNET_OPTIONS.value:
            self.telnet_options^.free()
            self.telnet_options = list^
        else:
            comptime assert False, "_OwnedLists has no field for this option"


struct Easy(Movable):
    """A handle for performing file transfers with libcurl."""

    var inner: InnerEasy
    """The inner easy handle that manages the libcurl resources."""
    var _lists: _OwnedLists
    """The lists passed to list options. libcurl reads them during every transfer, so the handle owns them."""
    var _mime: Mime
    """The body passed to `mime_post`. libcurl reads it during every transfer, so the handle owns it."""
    var _share: Optional[Share]
    """The share passed to `share`. libcurl uses it until the handle is closed, so the handle keeps it alive."""
    var _url: Optional[URL]
    """The URL passed to `curlu`. libcurl reads it during every transfer, so the handle owns it."""
    var _error_buffer: List[c_char]
    """The buffer libcurl writes its detailed error messages into (`CURLOPT_ERRORBUFFER`).

    libcurl keeps pointing at it, so the handle owns it. A list's storage stays at the
    same address when the handle moves.
    """

    def __init__(out self) raises EasyInitError:
        """Initialize an Easy handle for performing HTTP requests.

        Raises:
            EasyInitError: If libcurl cannot create the easy handle.
        """
        self.inner = InnerEasy()
        self._lists = _OwnedLists()
        self._mime = Mime()
        self._share = None
        self._url = None
        self._error_buffer = List[c_char](length=Int(CURL_ERROR_SIZE), fill=0)
        self._use_error_buffer()

    def __deinit__(deinit self):
        """Destructor to ensure resources are cleaned up."""
        self^.close()

    def close(deinit self):
        """Explicitly clean up the easy handle, and the lists it owns."""
        # Free the handle first: libcurl may use the lists, the share, the URL and the error
        # buffer until it is gone.
        self.inner^.close()
        self._lists^.free()
        self._mime^.free()
        _ = self._share^
        _ = self._url^
        _ = self._error_buffer^

    def _use_error_buffer(mut self):
        """Point libcurl at this handle's error buffer."""
        var buffer = self._error_buffer.unsafe_ptr().unsafe_bitcast[NoneType]()
        # This option only stores the pointer, so it cannot fail.
        _ = self.inner.set_option(Option.ERROR_BUFFER, Optional(buffer))

    def _clear_error_detail(mut self):
        """Empty the error buffer, so a failure that writes no message does not show an earlier one."""
        # Zero the bytes but keep the length: libcurl keeps writing into this storage.
        Span(self._error_buffer).fill(0)

    def _error_detail(self) -> String:
        """Return libcurl's detailed message for the last failure, or an empty string if it wrote none."""
        return String(CStringSpan(unsafe_from_ptr=self._error_buffer.unsafe_ptr()))

    def _set_list[
        origin: MutOrigin, //, option: Option
    ](ref[origin] self, var list: CurlList) raises CurlError -> ref[origin] Self:
        """Point the list option `option` at `list`, and keep `list` alive for libcurl.

        Parameters:
            option: The list option to set.

        Args:
            list: The list to set. On success the handle owns it and frees the list it replaces;
                on error it is freed and the earlier list stays in effect.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var result = _set_list_option(self.inner, option, list)
        if result != Result.OK:
            list^.free()
            raise CurlError(result)
        # libcurl now points at `list`, so the previous list can be freed.
        self._lists.replace[option](list^)
        return self

    def set_option[
        origin: MutOrigin, //
    ](ref[origin] self, option: Option, parameter: CStringSpan) raises CurlError -> ref[origin] Self:
        """Set a string option for a curl easy handle using safe wrapper.

        Args:
            option: The option to set.
            parameter: The string parameter to set for the option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option(option.value, parameter).raise_if_error()
        return self

    def set_option[
        origin: MutOrigin, //
    ](ref[origin] self, option: Option, parameter: c_long) raises CurlError -> ref[origin] Self:
        """Set a long/integer option for a curl easy handle using safe wrapper.

        Args:
            option: The option to set.
            parameter: The long/integer parameter to set for the option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option(option.value, parameter).raise_if_error()
        return self

    def set_option[
        origin: MutOrigin, //
    ](ref[origin] self, option: Option, parameter: Optional[Pointer[NoneType, _]]) raises CurlError -> ref[origin] Self:
        """Set a pointer option for a curl easy handle using safe wrapper.

        Args:
            option: The option to set.
            parameter: The pointer parameter to set for the option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option(option.value, parameter).raise_if_error()
        return self

    def set_option[
        origin: MutOrigin, //
    ](ref[origin] self, option: Option, parameter: Span[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Set a bytes option for a curl easy handle using safe wrapper.

        Args:
            option: The option to set.
            parameter: The bytes parameter to set for the option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option(option.value, parameter).raise_if_error()
        return self

    def set_callback[
        origin: MutOrigin, F: RegisterPassable, //, option: Option
    ](ref[origin] self, callback: F) raises CurlError -> ref[origin] Self:
        """Set a callback option, such as `Option.WRITE_FUNCTION`.

        Use this for callback options that have no method of their own. The callback
        must be a C function (`abi("C")`) of the type libcurl documents for `option`,
        such as `curl_write_callback`; libcurl cannot check it.

        Parameters:
            origin: The origin of this handle.
            F: The callback's function type.
            option: The callback option to set. It must be a function pointer option
                (`CURLOPTTYPE_FUNCTIONPOINT`), which is checked at compile time.

        Args:
            callback: The callback function.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        comptime assert (
            option.value >= CURLOPTTYPE_FUNCTIONPOINT and option.value < CURLOPTTYPE_OFF_T
        ), "set_callback takes a callback option (CURLOPTTYPE_FUNCTIONPOINT)"
        self.inner.set_callback(option, callback).raise_if_error()
        return self

    def set_option[
        origin: MutOrigin, //
    ](ref[origin] self, option: Option, parameter: Path) raises CurlError -> ref[origin] Self:
        """Set a callback function for a curl easy handle using safe wrapper.

        Args:
            option: The option to set.
            parameter: The callback function to set for the option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var path = String(parameter)
        return self.set_option(option, path.as_c_string_span())

    def get_info(mut self, info: Info) raises InfoError -> String:
        """Get string information from the curl handle.

        Args:
            info: The info type to retrieve.

        Returns:
            The requested string information.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return String(self.inner.get_info(info))

    def get_info_long(mut self, info: Info) raises CurlError -> c_long:
        """Get long/integer information from the curl handle.

        Args:
            info: The info type to retrieve.

        Returns:
            The requested long/integer information.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.inner.get_info_long(info)

    def get_info_off_t(mut self, info: Info) raises CurlError -> Int64:
        """Get `curl_off_t` information (the `CURLINFO_*_T` values) from the curl handle.

        Args:
            info: The info type to retrieve.

        Returns:
            The requested 64-bit integer information.

        Raises:
            CurlError: If retrieving the info fails.
        """
        # `curl_off_t` and `long` are both 64 bits on the platforms mojo_curl supports;
        # `pixi run cabi_check` verifies it.
        return Int64(self.inner.get_info_long(info))

    def get_info_float(mut self, info: Info) raises CurlError -> Float64:
        """Get floating-point information from the curl handle.

        Args:
            info: The info type to retrieve.

        Returns:
            The requested floating-point information.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.inner.get_info_float(info)

    def get_info_ptr(mut self, info: Info) raises InfoError -> MutExternalPointer[NoneType]:
        """Get pointer information from the curl handle.

        Args:
            info: The info type to retrieve.

        Returns:
            The requested pointer.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.inner.get_info_ptr(info)

    def get_info_curl_slist(mut self, info: Info) raises CurlError -> CurlList:
        """Get curl slist information from the curl handle.

        Args:
            info: The info type to retrieve.

        Returns:
            The requested curl slist as a CurlList.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.inner.get_info_curl_slist(info)

    def perform(mut self) raises CurlError:
        """Perform a blocking file transfer.

        Raises:
            CurlError: If the transfer fails. Its `detail` holds libcurl's detailed message,
                such as which host could not be resolved.
        """
        self._clear_error_detail()
        var result = self.inner.perform()
        if result != Result.OK:
            raise CurlError(result, self._error_detail())

    def perform_with[F: WriteCallback](mut self, callback: F) raises TransferError:
        """Perform a blocking file transfer, passing the response body to a closure.

        The closure captures whatever it needs, so there is no user data pointer to set or cast,
        and everything it captures stays alive until the transfer ends:

        ```mojo
        from mojo_curl import Easy

        def main() raises:
            var body = List[UInt8]()

            def on_body(chunk: Span[UInt8, _]) raises {mut body}:
                body.extend(chunk)

            var easy = Easy()
            _ = easy.url("https://httpbin.org/get")
            easy.perform_with(on_body)
        ```

        The closure is called with each piece of the body as it arrives. A piece may be of any size,
        and is only valid during the call. To abort the transfer, raise an error from the closure. A
        closure with captures must be marked `raises`, even if it never raises.

        This replaces the callback and data set with `write_function` and `write_data`. Afterwards
        neither is set, and a plain `perform()` discards the body until `write_function` is called
        again or the handle is `reset`.

        If `header_data` is set without `header_function`, libcurl passes headers and that pointer
        to the write callback, which would misread it. Set both or neither.

        Parameters:
            F: The closure's type.

        Args:
            callback: The closure that receives the body.

        Raises:
            TransferError: `callback` with the closure's own error if it raised, or `curl` if the
                transfer failed for another reason.
        """
        var handler = _ClosureHandler(callback)
        self.perform_with(handler)

    def perform_with[H: TransferHandler](mut self, mut handler: H) raises TransferError:
        """Perform a blocking file transfer, passing its callbacks to a handler.

        Use this when more than one callback is needed. They share state through the handler's
        fields, which stays alive until the transfer ends:

        ```mojo
        from mojo_curl import Easy, TransferHandler

        struct Download(TransferHandler):
            comptime wants_header = True
            var lines: Int
            var bytes: Int

            def __init__(out self):
                self.lines = 0
                self.bytes = 0

            def on_header(mut self, line: Span[UInt8, _]) raises:
                self.lines += 1

            def on_body(mut self, chunk: Span[UInt8, _]) raises:
                self.bytes += len(chunk)

        def main() raises:
            var download = Download()
            var easy = Easy()
            _ = easy.url("https://httpbin.org/get")
            easy.perform_with(download)
            print(download.lines, "header lines,", download.bytes, "bytes")
        ```

        This replaces the matching callbacks and data pointers set on the handle: the write callback,
        unless `wants_body` is `False`, and the others the handler asks for with its `wants_*` constants. Afterwards they
        are not set. Until they are set again, or the handle is `reset`, a plain `perform()` discards
        the body, and fails an upload whose data came from `on_read` with
        `Result.ABORTED_BY_CALLBACK`. `wants_progress` and `wants_debug` also turn on `progress` and
        `verbose` for the transfer, and turn them off afterwards.

        If `header_data` is set without `header_function`, and the handler does not set
        `wants_header`, libcurl passes headers and that pointer to the write callback, which would
        misread it. Set both or neither.

        Parameters:
            H: The handler's type.

        Args:
            handler: The handler that receives the callbacks.

        Raises:
            TransferError: `callback` with the handler's own error if it raised, or `curl` if the
                transfer failed for another reason.
        """
        var state = _HandlerState(handler, can_resume=False)
        self._use_handler(state)
        try:
            self.perform()
        except e:
            if not state.error:
                raise TransferError.curl(e^)
        finally:
            self._clear_handler[H]()
        # An error from `on_debug` does not fail the transfer, so check even if it succeeded.
        if state.error:
            raise TransferError.callback(state.error.take())

    def _use_handler[H: TransferHandler, origin: MutOrigin, //](mut self, mut state: _HandlerState[H, origin]):
        """Make libcurl pass its callbacks to a handler.

        libcurl keeps a pointer to `state`, so it must stay at the same address until `_clear_handler`
        is called or the handle is closed. These options only store a value, so they cannot fail.

        Parameters:
            H: The handler's type.
            origin: The origin of the handler.

        Args:
            state: The state the callbacks use.
        """
        var data = Optional(Pointer(to=state).unsafe_bitcast[NoneType]())
        comptime if H.wants_body:
            _ = self.inner.set_callback(Option.WRITE_FUNCTION, _body_trampoline[H, origin])
            _ = self.inner.set_option(Option.WRITE_DATA, data)
        comptime if H.wants_header:
            _ = self.inner.set_callback(Option.HEADER_FUNCTION, _header_trampoline[H, origin])
            _ = self.inner.set_option(Option.HEADER_DATA, data)
        comptime if H.wants_read:
            _ = self.inner.set_callback(Option.READ_FUNCTION, _read_trampoline[H, origin])
            _ = self.inner.set_option(Option.READ_DATA, data)
            _ = self.inner.set_callback(Option.SEEK_FUNCTION, _seek_trampoline[H, origin])
            _ = self.inner.set_option(Option.SEEK_DATA, data)
        comptime if H.wants_progress:
            _ = self.inner.set_callback(Option.XFER_INFO_FUNCTION, _progress_trampoline[H, origin])
            _ = self.inner.set_option(Option.XFER_INFO_DATA, data)
            _ = self.inner.set_option(Option.NO_PROGRESS, _c_long_bool(False))
        comptime if H.wants_debug:
            _ = self.inner.set_callback(Option.DEBUG_FUNCTION, _debug_trampoline[H, origin])
            _ = self.inner.set_option(Option.DEBUG_DATA, data)
            _ = self.inner.set_option(Option.VERBOSE, _c_long_bool(True))

    def _clear_handler[H: TransferHandler](mut self):
        """Make libcurl forget the callbacks and data that `_use_handler` set for a handler.

        These options only store a value, so they cannot fail.

        Parameters:
            H: The handler's type.
        """
        comptime null = Optional[MutExternalPointer[NoneType]](None)
        # Setting the write or read function to null would bring back libcurl's `fwrite` or `fread`,
        # which crash on null data.
        comptime if H.wants_body:
            _ = self.inner.set_callback(Option.WRITE_FUNCTION, _discard_body)
            _ = self.inner.set_option(Option.WRITE_DATA, null)
        comptime if H.wants_header:
            _ = self.inner.set_option(Option.HEADER_FUNCTION, null)
            _ = self.inner.set_option(Option.HEADER_DATA, null)
        comptime if H.wants_read:
            _ = self.inner.set_callback(Option.READ_FUNCTION, _refuse_read)
            _ = self.inner.set_option(Option.READ_DATA, null)
            _ = self.inner.set_option(Option.SEEK_FUNCTION, null)
            _ = self.inner.set_option(Option.SEEK_DATA, null)
        comptime if H.wants_progress:
            _ = self.inner.set_option(Option.NO_PROGRESS, _c_long_bool(True))
            _ = self.inner.set_option(Option.XFER_INFO_FUNCTION, null)
            _ = self.inner.set_option(Option.XFER_INFO_DATA, null)
        comptime if H.wants_debug:
            _ = self.inner.set_option(Option.VERBOSE, _c_long_bool(False))
            _ = self.inner.set_option(Option.DEBUG_FUNCTION, null)
            _ = self.inner.set_option(Option.DEBUG_DATA, null)

    def upkeep(mut self) raises CurlError:
        """Send keep-alive messages on this handle's idle connections, if any are due.

        Call this now and then while the handle is idle to keep its connections alive.
        How often messages are sent is set with `upkeep_interval`. Today only HTTP/2
        connections send them, as `PING` frames.

        This corresponds to `curl_easy_upkeep`.

        Raises:
            CurlError: If sending a keep-alive message fails.
        """
        self._clear_error_detail()
        var result = self.inner.upkeep()
        if result != Result.OK:
            raise CurlError(result, self._error_detail())

    def reset(mut self):
        """Reset all options of this handle to their default value.

        This also frees the lists given to list options such as `http_headers`,
        and the body given to `mime_post`. A share given to `share` stays in use.
        """
        self.inner.reset()
        # `curl_easy_reset` forgets the error buffer too.
        self._clear_error_detail()
        self._use_error_buffer()
        self._lists^.free()
        self._lists = _OwnedLists()
        self._mime^.free()
        self._mime = Mime()
        self._url = None

    def describe_error(self, code: Result) -> String:
        """Return string describing error code.

        Args:
            code: The result code to describe.

        Returns:
            A human-readable description of the error code.
        """
        return String(self.inner.describe_error(code))

    # Behavior options
    def verbose[origin: MutOrigin, //](ref[origin] self, *, verbose: Bool = True) raises CurlError -> ref[origin] Self:
        """Configures this handle to have verbose output to help debug protocol
        information.

        The output goes to stderr. To receive it instead, along with all protocol
        data sent and received, set `debug_function`.

        By default, this option is `false`.

        Args:
            verbose: Whether to enable verbose output.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.VERBOSE, _c_long_bool(verbose))

    def show_header[origin: MutOrigin, //](ref[origin] self, *, show: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicates whether header information is streamed to the output body of
        this request.

        This option is only relevant for protocols which have header metadata
        (like http or ftp). It's not generally possible to extract headers
        from the body if using this method, that use case should be intended for
        the `header_function` method.

        To set HTTP headers, use the `http_headers` method.

        By default, this option is `false` and corresponds to
        `CURLOPT_HEADER`.

        Args:
            show: Whether to show header data in the output body.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HEADER, _c_long_bool(show))

    def progress[
        origin: MutOrigin, //
    ](ref[origin] self, *, progress: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicates whether a progress meter will be shown for requests done with
        this handle.

        This will also prevent the `progress_function` from being called.

        By default this option is `false` and corresponds to
        `CURLOPT_NOPROGRESS`.

        Args:
            progress: Whether to show a progress meter.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NO_PROGRESS, _c_long_bool(not progress))

    def progress_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_xferinfo_callback) raises CurlError -> ref[origin] Self:
        """Set the progress callback.

        libcurl calls it about once a second during a transfer, and more often while data moves, with the total and current byte counts for the download and the upload, in that order. A total is 0 when it is not known yet. Return 0 to continue, `CURL_PROGRESSFUNC_CONTINUE` to continue and also show libcurl's own progress meter, or any other value to abort the transfer with `Result.ABORTED_BY_CALLBACK`.

        libcurl only calls it when `progress` is on (`CURLOPT_NOPROGRESS` is off).

        By default this option is not set and corresponds to `CURLOPT_XFERINFOFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_xferinfo_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.XFER_INFO_FUNCTION](callback)

    def progress_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `progress_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_XFERINFODATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.XFER_INFO_DATA, data)

    def signal[origin: MutOrigin, //](ref[origin] self, *, signal: Bool = True) raises CurlError -> ref[origin] Self:
        """Inform libcurl whether or not it should install signal handlers or
        attempt to use signals to perform library functions.

        If this option is disabled then timeouts during name resolution will not
        work unless libcurl is built against c-ares. Note that enabling this
        option, however, may not cause libcurl to work with multiple threads.

        By default this option is `false` and corresponds to `CURLOPT_NOSIGNAL`.
        Note that this default is **different than libcurl** as it is intended
        that this library is threadsafe by default. See the [libcurl docs] for
        some more information.

        [libcurl docs]: https://curl.se/libcurl/c/threadsafe.html

        Args:
            signal: Whether to allow signal handling.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NO_SIGNAL, _c_long_bool(not signal))

    def wildcard_match[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicates whether multiple files will be transferred based on the file
        name pattern.

        The last part of a file name uses fnmatch-like pattern matching.

        By default this option is `false` and corresponds to
        `CURLOPT_WILDCARDMATCH`.

        Args:
            enable: Whether to enable wildcard matching.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.WILDCARD_MATCH, _c_long_bool(enable))

    def chunk_begin_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_chunk_bgn_callback) raises CurlError -> ref[origin] Self:
        """Set the callback called before each file of a wildcard transfer (see `wildcard_match`).

        It gets a `curl_fileinfo` describing the file and the number of files left. Return `CURL_CHUNK_BGN_FUNC_OK` to download it, `CURL_CHUNK_BGN_FUNC_SKIP` to skip it, or `CURL_CHUNK_BGN_FUNC_FAIL` to abort the transfer.

        By default this option is not set and corresponds to `CURLOPT_CHUNK_BGN_FUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_chunk_bgn_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.CHUNK_BGN_FUNCTION](callback)

    def chunk_end_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_chunk_end_callback) raises CurlError -> ref[origin] Self:
        """Set the callback called after each file of a wildcard transfer (see `wildcard_match`).

        Return `CURL_CHUNK_END_FUNC_OK`, or `CURL_CHUNK_END_FUNC_FAIL` to abort the transfer.

        By default this option is not set and corresponds to `CURLOPT_CHUNK_END_FUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_chunk_end_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.CHUNK_END_FUNCTION](callback)

    def chunk_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `chunk_begin_function` and `chunk_end_function` callback as its last argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_CHUNK_DATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CHUNK_DATA, data)

    def fnmatch_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_fnmatch_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that matches file names against the pattern in a wildcard transfer (see `wildcard_match`).

        It gets the pattern and a file name, and returns `CURL_FNMATCHFUNC_MATCH`, `CURL_FNMATCHFUNC_NOMATCH` or `CURL_FNMATCHFUNC_FAIL`. Without it, libcurl uses its own matching.

        By default this option is not set and corresponds to `CURLOPT_FNMATCH_FUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_fnmatch_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.FN_MATCH_FUNCTION](callback)

    def fnmatch_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `fnmatch_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_FNMATCH_DATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FN_MATCH_DATA, data)

    def fail_on_error[
        origin: MutOrigin, //
    ](ref[origin] self, *, fail: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicates whether this library will fail on HTTP response codes >= 400.

        This method is not fail-safe especially when authentication is involved.

        By default this option is `false` and corresponds to
        `CURLOPT_FAILONERROR`.

        Args:
            fail: Whether to fail on HTTP errors >= 400.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FAIL_ON_ERROR, _c_long_bool(fail))

    # =========================================================================
    # Network options

    def url[origin: MutOrigin, //](ref[origin] self, var url: String) raises CurlError -> ref[origin] Self:
        """Provides the URL which this handle will work with.

        The string provided must be URL-encoded with the format:

        ```text
        scheme://host:port/path
        ```

        The syntax is not validated as part of this function and that is
        deferred until later.

        By default this option is not set and `perform` will not work until it
        is set. This option corresponds to `CURLOPT_URL`.

        Args:
            url: The URL string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.URL, url.as_c_string_span())

    def curlu[origin: MutOrigin, //](ref[origin] self, var url: URL) raises CurlError -> ref[origin] Self:
        """Set the URL to transfer from a parsed `URL`, instead of a string.

        When both are set, this takes precedence over `url()`. The handle keeps `url`, so
        changing it means calling this again.

        This corresponds to `CURLOPT_CURLU`.

        Args:
            url: The URL to transfer.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var ptr = url.unsafe_ptr()
        _ = self.set_option(Option.CURLU, Optional(ptr))
        # libcurl now points at `url`, so the previous one can be freed.
        self._url = url^
        return self

    def share[origin: MutOrigin, //](ref[origin] self, share: Share) raises CurlError -> ref[origin] Self:
        """Share data such as cookies, the DNS cache or TLS sessions with other handles that use `share`.

        The handle keeps a reference to `share` until it is closed, or given another share.

        This corresponds to `CURLOPT_SHARE`.

        Args:
            share: The share to use. Choose what it shares with `Share.share()` first.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var ptr = share.unsafe_ptr()
        _ = self.set_option(Option.SHARE, Optional(ptr))
        # libcurl now points at `share`, so the previous one can be released.
        self._share = share.copy()
        return self

    def port[origin: MutOrigin, //](ref[origin] self, port: Int) raises CurlError -> ref[origin] Self:
        """Configures the port number to connect to, instead of the one specified
        in the URL or the default of the protocol.

        Args:
            port: The port number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PORT, c_long(port))

    # =========================================================================
    # Connection options

    def connect_to[origin: MutOrigin, //](ref[origin] self, var list: CurlList) raises CurlError -> ref[origin] Self:
        """Connect to a specific host and port.

        Each single string should be written using the format
        `HOST:PORT:CONNECT-TO-HOST:CONNECT-TO-PORT` where `HOST` is the host of
        the request, `PORT` is the port of the request, `CONNECT-TO-HOST` is the
        host name to connect to, and `CONNECT-TO-PORT` is the port to connect
        to.

        The first string that matches the request's host and port is used.

        By default, this option is empty and corresponds to
        `CURLOPT_CONNECT_TO`.

        Args:
            list: A `CurlList` of strings specifying hosts and ports to connect to. The handle
                takes ownership and frees it when the handle is closed, reset, or given another list.
                An empty list removes the mappings set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.CONNECT_TO](list^)

    def path_as_is[origin: MutOrigin, //](ref[origin] self, *, as_is: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicates whether sequences of `/../` and `/./` will be squashed or not.

        By default this option is `false` and corresponds to
        `CURLOPT_PATH_AS_IS`.

        Args:
            as_is: Whether to leave the path as-is without squashing.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PATH_AS_IS, _c_long_bool(as_is))

    def proxy[origin: MutOrigin, //](ref[origin] self, var url: String) raises CurlError -> ref[origin] Self:
        """Provide the URL of a proxy to use.

        By default this option is not set and corresponds to `CURLOPT_PROXY`.

        Args:
            url: The URL string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY, url.as_c_string_span())

    def proxy_port[origin: MutOrigin, //](ref[origin] self, port: Int) raises CurlError -> ref[origin] Self:
        """Provide port number the proxy is listening on.

        By default this option is not set (the default port for the proxy
        protocol is used) and corresponds to `CURLOPT_PROXYPORT`.

        Args:
            port: The port number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_PORT, c_long(port))

    def no_proxy[origin: MutOrigin, //](ref[origin] self, var skip: String) raises CurlError -> ref[origin] Self:
        """Provide a list of hosts that should not be proxied to.

        This string is a comma-separated list of hosts which should not use the
        proxy specified for connections. A single `*` character is also accepted
        as a wildcard for all hosts.

        By default this option is not set and corresponds to
        `CURLOPT_NOPROXY`.

        Args:
            skip: A comma-separated list of hosts that should not be proxied.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NO_PROXY, skip.as_c_string_span())

    def http_proxy_tunnel[
        origin: MutOrigin, //
    ](ref[origin] self, *, tunnel: Bool = True) raises CurlError -> ref[origin] Self:
        """Inform curl whether it should tunnel all operations through the proxy.

        This essentially means that a `CONNECT` is sent to the proxy for all
        outbound requests.

        By default this option is `false` and corresponds to
        `CURLOPT_HTTPPROXYTUNNEL`.

        Args:
            tunnel: Whether to tunnel through the proxy.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTP_PROXY_TUNNEL, _c_long_bool(tunnel))

    def interface[origin: MutOrigin, //](ref[origin] self, var interface: String) raises CurlError -> ref[origin] Self:
        """Tell curl which interface to bind to for an outgoing network interface.

        The interface name, IP address, or host name can be specified here.

        By default this option is not set and corresponds to
        `CURLOPT_INTERFACE`.

        Args:
            interface: The interface name, IP address, or host name to bind to.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.INTERFACE, interface.as_c_string_span())

    def unix_socket_path[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Connect through a Unix domain socket instead of a TCP connection.

        The URL is still used for the `Host` header and the request path, so set it
        as usual (for example `http://localhost/containers/json` for the Docker API).
        libcurl copies the path.

        By default this option is not set and corresponds to
        `CURLOPT_UNIX_SOCKET_PATH`.

        Args:
            path: The path of the socket file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.UNIX_SOCKET_PATH, path)

    def abstract_unix_socket[
        origin: MutOrigin, //
    ](ref[origin] self, var name: String) raises CurlError -> ref[origin] Self:
        """Connect through an abstract Unix domain socket instead of a TCP connection.

        Abstract sockets exist only on Linux. They have a name rather than a path
        in the file system. Setting this replaces any `unix_socket_path`.

        By default this option is not set and corresponds to
        `CURLOPT_ABSTRACT_UNIX_SOCKET`.

        Args:
            name: The socket's name, without the leading NUL byte.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ABSTRACT_UNIX_SOCKET, name.as_c_string_span())

    def set_local_port[origin: MutOrigin, //](ref[origin] self, port: Int) raises CurlError -> ref[origin] Self:
        """Indicate which port should be bound to locally for this connection.

        By default this option is 0 (any port) and corresponds to
        `CURLOPT_LOCALPORT`.

        Args:
            port: The port number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.LOCAL_PORT, c_long(port))

    def local_port_range[origin: MutOrigin, //](ref[origin] self, range: Int) raises CurlError -> ref[origin] Self:
        """Indicates the number of attempts libcurl will perform to find a working
        port number.

        By default this option is 1 and corresponds to
        `CURLOPT_LOCALPORTRANGE`.

        Args:
            range: The number of attempts.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.LOCAL_PORT_RANGE, c_long(range))

    def dns_servers[origin: MutOrigin, //](ref[origin] self, var servers: String) raises CurlError -> ref[origin] Self:
        """Sets the DNS servers that will be used.

        Provide a comma separated list, for example: `8.8.8.8,8.8.4.4`.

        By default this option is not set and the OS's DNS resolver is used.
        This option can only be used if libcurl is linked against
        c-ares, otherwise setting it will return an error.

        Args:
            servers: A comma-separated list of DNS servers.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DNS_SERVERS, servers.as_c_string_span())

    def dns_cache_timeout[origin: MutOrigin, //](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Sets the timeout of how long name resolves will be kept in memory.

        This is distinct from DNS TTL options and is entirely speculative.

        By default this option is 60s and corresponds to
        `CURLOPT_DNS_CACHE_TIMEOUT`.

        Args:
            seconds: The time in seconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DNS_CACHE_TIMEOUT, c_long(seconds))

    def dns_interface[
        origin: MutOrigin, //
    ](ref[origin] self, var interface: String) raises CurlError -> ref[origin] Self:
        """Set the network interface that DNS requests are sent from.

        Only available when libcurl uses c-ares for name resolution.

        By default this option is not set and corresponds to `CURLOPT_DNS_INTERFACE`.

        Args:
            interface: The interface name, such as `eth0`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DNS_INTERFACE, interface.as_c_string_span())

    def dns_local_ip4[
        origin: MutOrigin, //
    ](ref[origin] self, var address: String) raises CurlError -> ref[origin] Self:
        """Set the local IPv4 address that DNS requests are sent from.

        Only available when libcurl uses c-ares for name resolution.

        By default this option is not set and corresponds to `CURLOPT_DNS_LOCAL_IP4`.

        Args:
            address: The IPv4 address, such as `192.168.0.2`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DNS_LOCAL_IP4, address.as_c_string_span())

    def dns_local_ip6[
        origin: MutOrigin, //
    ](ref[origin] self, var address: String) raises CurlError -> ref[origin] Self:
        """Set the local IPv6 address that DNS requests are sent from.

        Only available when libcurl uses c-ares for name resolution.

        By default this option is not set and corresponds to `CURLOPT_DNS_LOCAL_IP6`.

        Args:
            address: The IPv6 address.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DNS_LOCAL_IP6, address.as_c_string_span())

    def dns_shuffle_addresses[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Shuffle the addresses a host name resolves to before trying them.

        This spreads connections over hosts that publish several addresses.

        By default this option is `false` and corresponds to `CURLOPT_DNS_SHUFFLE_ADDRESSES`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DNS_SHUFFLE_ADDRESSES, _c_long_bool(enable))

    def alt_svc[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Read and write the `Alt-Svc` cache in this file.

        libcurl loads it when the option is set and saves it when the handle is closed, unless `alt_svc_ctrl` includes `AltSvcControl.READ_ONLY_FILE`.

        By default this option is not set and corresponds to `CURLOPT_ALTSVC`.

        Args:
            path: The path of the cache file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ALT_SVC, path)

    def alt_svc_ctrl[
        origin: MutOrigin, //
    ](ref[origin] self, control: AltSvcControl) raises CurlError -> ref[origin] Self:
        """Enable `Alt-Svc` handling, which lets a server move later requests to another host, port or HTTP version.

        Set at least one of `AltSvcControl.H1`, `H2` or `H3` to turn it on.

        By default `Alt-Svc` headers are ignored and corresponds to `CURLOPT_ALTSVC_CTRL`.

        Args:
            control: The HTTP versions to accept, and whether the cache file is read-only.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ALT_SVC_CTRL, c_long(control.bits))

    def hsts[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Read and write the HSTS cache in this file.

        libcurl loads it when the option is set and saves it when the handle is closed, unless `hsts_ctrl` includes `HSTSControl.READ_ONLY_FILE`. Setting this also enables HSTS.

        By default this option is not set and corresponds to `CURLOPT_HSTS`.

        Args:
            path: The path of the cache file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HSTS, path)

    def hsts_ctrl[origin: MutOrigin, //](ref[origin] self, control: HSTSControl) raises CurlError -> ref[origin] Self:
        """Enable HSTS (HTTP Strict Transport Security).

        With `HSTSControl.ENABLE`, `http://` URLs for hosts that sent a `Strict-Transport-Security` header are switched to `https://`.

        By default HSTS is off and corresponds to `CURLOPT_HSTS_CTRL`.

        Args:
            control: Whether HSTS is on, and whether the cache file is read-only.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HSTS_CTRL, c_long(control.bits))

    def doh_url[origin: MutOrigin, //](ref[origin] self, var url: String) raises CurlError -> ref[origin] Self:
        """Provide the DNS-over-HTTPS URL.

        The parameter must be URL-encoded in the following format:
        `https://host:port/path`. It **must** specify a HTTPS URL.

        libcurl does not validate the syntax or use this variable until the
        transfer is issued. Even if you set a crazy value here, this method will
        still return `Ok`.

        curl sends `POST` requests to the given DNS-over-HTTPS URL.

        To find the DoH server itself, which might be specified using a name,
        libcurl will use the default name lookup function. You can bootstrap
        that by providing the address for the DoH server with
        `Easy.resolve`.

        Disable DoH use again by setting this option to `None`.

        By default this option is not set and corresponds to `CURLOPT_DOH_URL`.

        Args:
            url: The URL string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DOH_URL, url.as_c_string_span())

    def doh_ssl_verify_peer[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """This option tells curl to verify the authenticity of the DoH
        (DNS-over-HTTPS) server's certificate. A value of `true` means curl
        verifies; `false` means it does not.

        This option is the DoH equivalent of `Easy.ssl_verify_peer` and only
        affects requests to the DoH server.

        When negotiating a TLS or SSL connection, the server sends a certificate
        indicating its identity. Curl verifies whether the certificate is
        authentic, i.e. that you can trust that the server is who the
        certificate says it is. This trust is based on a chain of digital
        signatures, rooted in certification authority (CA) certificates you
        supply. curl uses a default bundle of CA certificates (the path for that
        is determined at build time) and you can specify alternate certificates
        with the `Easy.ca_info` option or the `Easy.ca_path` option.

        When `doh_ssl_verify_peer` is enabled, and the verification fails to
        prove that the certificate is authentic, the connection fails. When the
        option is zero, the peer certificate verification succeeds regardless.

        Authenticating the certificate is not enough to be sure about the
        server. You typically also want to ensure that the server is the server
        you mean to be talking to. Use `Easy.doh_ssl_verify_host` for that.
        The check that the host name in the certificate is valid for the host
        name you are connecting to is done independently of the
        `doh_ssl_verify_peer` option.

        **WARNING:** disabling verification of the certificate allows bad guys
        to man-in-the-middle the communication without you knowing it. Disabling
        verification makes the communication insecure. Just having encryption on
        a transfer is not enough as you cannot be sure that you are
        communicating with the correct end-point.

        By default this option is set to `true` and corresponds to
        `CURLOPT_DOH_SSL_VERIFYPEER`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DOH_SSL_VERIFY_PEER, _c_long_bool(verify))

    def doh_ssl_verify_host[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Tells curl to verify the DoH (DNS-over-HTTPS) server's certificate name
        fields against the host name.

        This option is the DoH equivalent of `Easy.ssl_verify_host` and only
        affects requests to the DoH server.

        When `doh_ssl_verify_host` is `true`, the SSL certificate provided by
        the DoH server must indicate that the server name is the same as the
        server name to which you meant to connect to, or the connection fails.

        Curl considers the DoH server the intended one when the Common Name
        field or a Subject Alternate Name field in the certificate matches the
        host name in the DoH URL to which you told Curl to connect.

        When the verify value is set to `false`, the connection succeeds
        regardless of the names used in the certificate. Use that ability with
        caution!

        See also `Easy.doh_ssl_verify_peer` to verify the digital signature
        of the DoH server certificate. If libcurl is built against NSS and
        `Easy.doh_ssl_verify_peer` is `false`, `doh_ssl_verify_host` is also
        set to `false` and cannot be overridden.

        By default this option is set to `true` and corresponds to
        `CURLOPT_DOH_SSL_VERIFYHOST`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DOH_SSL_VERIFY_HOST, _c_long_bool(verify))

    def proxy_ca_info[
        origin: MutOrigin, //
    ](ref[origin] self, var ca_info: String) raises CurlError -> ref[origin] Self:
        """Set CA certificate to verify peer against for proxy.

        By default this value is not set and corresponds to
        `CURLOPT_PROXY_CAINFO`.

        Args:
            ca_info: The path to the CA certificate bundle.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_CAINFO, ca_info.as_c_string_span())

    def proxy_ca_path[origin: MutOrigin, //](ref[origin] self, var path: String) raises CurlError -> ref[origin] Self:
        """Specify a directory holding CA certificates for proxy.

        The specified directory should hold multiple CA certificates to verify
        the HTTPS proxy with. If libcurl is built against OpenSSL, the
        certificate directory must be prepared using the OpenSSL `c_rehash`
        utility.

        By default this value is not set and corresponds to
        `CURLOPT_PROXY_CAPATH`.

        Args:
            path: The directory path string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_CAPATH, path.as_c_string_span())

    def proxy_ssl_cert[
        origin: MutOrigin, //
    ](ref[origin] self, var sslcert: String) raises CurlError -> ref[origin] Self:
        """Set client certificate for proxy.

        By default this value is not set and corresponds to
        `CURLOPT_PROXY_SSLCERT`.

        Args:
            sslcert: The client certificate string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_CERT, sslcert.as_c_string_span())

    def proxy_ssl_cert_type[
        origin: MutOrigin, //
    ](ref[origin] self, var kind: String) raises CurlError -> ref[origin] Self:
        """Set the type of client certificate for proxy.

        By default this value is not set and corresponds to
        `CURLOPT_PROXY_SSLCERTTYPE`.

        Args:
            kind: The certificate or key format type string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_CERT_TYPE, kind.as_c_string_span())

    def proxy_sslkey[origin: MutOrigin, //](ref[origin] self, var sslkey: String) raises CurlError -> ref[origin] Self:
        """Set private key for HTTPS proxy.

        By default this value is not set and corresponds to
        `CURLOPT_PROXY_SSLKEY`.

        Args:
            sslkey: The private key file path string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_KEY, sslkey.as_c_string_span())

    def proxy_ssl_key_type[
        origin: MutOrigin, //
    ](ref[origin] self, var kind: String) raises CurlError -> ref[origin] Self:
        """Set type of the private key file for HTTPS proxy.

        The string should be the format of your private key. Supported formats
        are "PEM", "DER" and "ENG".

        The format "ENG" enables you to load the private key from a crypto
        engine. In this case `ssl_key` is used as an identifier passed to
        the engine. You have to set the crypto engine with `ssl_engine`.
        "DER" format key file currently does not work because of a bug in
        OpenSSL.

        By default this option is "PEM" and corresponds to
        `CURLOPT_PROXY_SSLKEYTYPE`.

        Args:
            kind: The certificate or key format type string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_KEY_TYPE, kind.as_c_string_span())

    def proxy_key_password[
        origin: MutOrigin, //
    ](ref[origin] self, var password: String) raises CurlError -> ref[origin] Self:
        """Set passphrase to private key for HTTPS proxy.

        This will be used as the password required to use the `ssl_key`.
        You never needed a pass phrase to load a certificate but you need one to
        load your private key.

        By default this option is not set and corresponds to
        `CURLOPT_PROXY_KEYPASSWD`.

        Args:
            password: The passphrase string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_KEYPASSWD, password.as_c_string_span())

    def proxy_type[origin: MutOrigin, //](ref[origin] self, kind: ProxyType) raises CurlError -> ref[origin] Self:
        """Indicates the type of proxy being used.

        By default this option is `ProxyType.http` and corresponds to
        `CURLOPT_PROXYTYPE`.

        Args:
            kind: The proxy type value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_TYPE, kind.code())

    def pre_proxy[origin: MutOrigin, //](ref[origin] self, var proxy: String) raises CurlError -> ref[origin] Self:
        """Connect through this SOCKS proxy before connecting to the proxy set with `proxy`.

        Only SOCKS proxies can be used here.

        By default this option is not set and corresponds to `CURLOPT_PRE_PROXY`.

        Args:
            proxy: The SOCKS proxy URL, such as `socks5://localhost:1080`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PRE_PROXY, proxy.as_c_string_span())

    def suppress_connect_headers[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Hide the proxy's response to `CONNECT` from the header callback and the output.

        Only the headers of the response from the server are then passed on.

        By default this option is `false` and corresponds to `CURLOPT_SUPPRESS_CONNECT_HEADERS`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SUPPRESS_CONNECT_HEADERS, _c_long_bool(enable))

    def proxy_transfer_mode[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Add `;type=a` or `;type=i` to FTP URLs sent through an HTTP proxy, following `transfer_text`.

        By default this option is `false` and corresponds to `CURLOPT_PROXY_TRANSFER_MODE`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_TRANSFER_MODE, _c_long_bool(enable))

    def proxy_service_name[
        origin: MutOrigin, //
    ](ref[origin] self, var name: String) raises CurlError -> ref[origin] Self:
        """Set the service name to use when authenticating with the proxy using Kerberos, SPNEGO or GSS-API.

        By default this is `HTTP` and corresponds to `CURLOPT_PROXY_SERVICE_NAME`.

        Args:
            name: The service name.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SERVICE_NAME, name.as_c_string_span())

    def service_name[origin: MutOrigin, //](ref[origin] self, var name: String) raises CurlError -> ref[origin] Self:
        """Set the service name to use when authenticating with the server using Kerberos, SPNEGO, GSS-API or SASL.

        By default this depends on the protocol, such as `HTTP` or `imap` and corresponds to `CURLOPT_SERVICE_NAME`.

        Args:
            name: The service name.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SERVICE_NAME, name.as_c_string_span())

    def haproxy_protocol[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Send an HAProxy PROXY protocol v1 header at the start of the connection.

        The header tells a server behind a proxy which address the client connected from.

        By default this option is `false` and corresponds to `CURLOPT_HAPROXYPROTOCOL`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HAPROXY_PROTOCOL, _c_long_bool(enable))

    def haproxy_client_ip[
        origin: MutOrigin, //
    ](ref[origin] self, var address: String) raises CurlError -> ref[origin] Self:
        """Send this client address in the HAProxy PROXY protocol header instead of the real one.

        Setting this also turns on `haproxy_protocol`.

        By default this option is not set and corresponds to `CURLOPT_HAPROXY_CLIENT_IP`.

        Args:
            address: The client IP address to send.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HAPROXY_CLIENT_IP, address.as_c_string_span())

    def socks5_auth[origin: MutOrigin, //](ref[origin] self, auth: Auth) raises CurlError -> ref[origin] Self:
        """Set which authentication methods to allow with a SOCKS5 proxy.

        By default this is `Auth.BASIC | Auth.NEGOTIATE` and corresponds to `CURLOPT_SOCKS5_AUTH`.

        Args:
            auth: The methods to allow: `Auth.BASIC`, `Auth.NEGOTIATE` (GSS-API), both, or `Auth.NONE`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SOCKS5_AUTH, c_long(auth.bits))

    def socks5_gssapi_nec[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Use the unprotected exchange of the GSS-API protection mode that the NEC SOCKS5 server uses.

        By default this option is `false` and corresponds to `CURLOPT_SOCKS5_GSSAPI_NEC`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SOCKS5_GSSAPI_NEC, _c_long_bool(enable))

    def doh_ssl_verify_status[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Pass a long as parameter set to 1 to enable or 0 to disable.

        This option determines whether libcurl verifies the status of the DoH
        (DNS-over-HTTPS) server cert using the "Certificate Status Request" TLS
        extension (aka. OCSP stapling).

        This option is the DoH equivalent of CURLOPT_SSL_VERIFYSTATUS and only
        affects requests to the DoH server.

        Note that if this option is enabled but the server does not support the
        TLS extension, the verification will fail.

        By default this option is set to `false` and corresponds to
        `CURLOPT_DOH_SSL_VERIFYSTATUS`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DOH_SSL_VERIFY_STATUS, _c_long_bool(verify))

    def buffer_size[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Specify the preferred receive buffer size, in bytes.

        This is treated as a request, not an order, and the main point of this
        is that the write callback may get called more often with smaller
        chunks.

        By default this option is the maximum write size and corresponds to
        `CURLOPT_BUFFERSIZE`.

        Args:
            size: The size in bytes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.BUFFER_SIZE, c_long(size))

    def upload_buffer_size[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Specify the preferred send buffer size, in bytes.

        This is treated as a request, not an order, and the main point of this
        is that the read callback may get called more often with smaller
        chunks.

        The upload buffer size is by default 64 kilobytes.

        Args:
            size: The size in bytes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.UPLOAD_BUFFER_SIZE, c_long(size))

    def tcp_nodelay[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Configures whether the TCP_NODELAY option is set, or Nagle's algorithm
        is disabled.

        The purpose of Nagle's algorithm is to minimize the number of small
        packet's on the network, and disabling this may be less efficient in
        some situations.

        By default this option is `false` and corresponds to
        `CURLOPT_TCP_NODELAY`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TCP_NODELAY, _c_long_bool(enable))

    def tcp_keep_alive[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Configures whether TCP keepalive probes will be sent.

        The delay and frequency of these probes is controlled by `tcp_keep_idle`
        and `tcp_keep_intvl`.

        By default this option is `false` and corresponds to
        `CURLOPT_TCP_KEEPALIVE`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TCP_KEEPALIVE, _c_long_bool(enable))

    def tcp_keep_idle[origin: MutOrigin, //](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Configures the TCP keepalive idle time wait.

        This is the delay, after which the connection is idle, keepalive probes
        will be sent. Not all operating systems support this.

        By default this corresponds to `CURLOPT_TCP_KEEPIDLE`.

        Args:
            seconds: The time in seconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TCP_KEEPIDLE, c_long(seconds))

    def tcp_keep_intvl[origin: MutOrigin, //](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Configures the delay between keepalive probes.

        By default this corresponds to `CURLOPT_TCP_KEEPINTVL`.

        Args:
            seconds: The time in seconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TCP_KEEPINTVL, c_long(seconds))

    def tcp_keep_cnt[origin: MutOrigin, //](ref[origin] self, count: Int) raises CurlError -> ref[origin] Self:
        """Set the number of TCP keepalive probes to send without a response before the connection is dropped.

        Only used when `tcp_keep_alive` is on. Not all operating systems support this.

        By default this is 9 and corresponds to `CURLOPT_TCP_KEEPCNT`.

        Args:
            count: The number of probes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TCP_KEEPCNT, c_long(count))

    def tcp_fastopen[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Use TCP Fast Open, which sends data in the opening packet of a connection.

        Not all operating systems support this.

        By default this option is `false` and corresponds to `CURLOPT_TCP_FASTOPEN`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TCP_FASTOPEN, _c_long_bool(enable))

    def happy_eyeballs_timeout[
        origin: MutOrigin, //
    ](ref[origin] self, timeout_ms: Int) raises CurlError -> ref[origin] Self:
        """Set the head start IPv6 connection attempts get over IPv4 when a host has both ("happy eyeballs").

        After this time libcurl also tries IPv4, and uses whichever connects first.

        By default this is 200 milliseconds and corresponds to `CURLOPT_HAPPY_EYEBALLS_TIMEOUT_MS`.

        Args:
            timeout_ms: The head start in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HAPPY_EYEBALLS_TIMEOUT_MS, c_long(timeout_ms))

    def max_lifetime_conn[origin: MutOrigin, //](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Set the maximum age of a connection that may be reused.

        A connection older than this, counted from when it was made, is closed instead of reused for a new transfer.

        By default this is 24 hours and corresponds to `CURLOPT_MAXLIFETIME_CONN`.

        Args:
            seconds: The maximum age in seconds, or 0 for no limit.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAX_LIFETIME_CONN, c_long(seconds))

    def upkeep_interval[origin: MutOrigin, //](ref[origin] self, interval_ms: Int) raises CurlError -> ref[origin] Self:
        """Set how often `upkeep` sends keep-alive messages on idle connections.

        Keep-alive messages are only sent when `upkeep` is called; libcurl does not send them on its own. Today only HTTP/2 connections use them, as `PING` frames.

        By default this is 60 seconds and corresponds to `CURLOPT_UPKEEP_INTERVAL_MS`.

        Args:
            interval_ms: The interval in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.UPKEEP_INTERVAL_MS, c_long(interval_ms))

    def quick_exit[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Let libcurl skip cleanup work, such as waiting for name resolver threads, when the handle is closed.

        Use this when the program is about to exit anyway. It can leak memory and threads.

        By default this option is `false` and corresponds to `CURLOPT_QUICK_EXIT`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.QUICK_EXIT, _c_long_bool(enable))

    def address_scope[origin: MutOrigin, //](ref[origin] self, scope: Int) raises CurlError -> ref[origin] Self:
        """Configures the scope for local IPv6 addresses.

        Sets the scope_id value to use when connecting to IPv6 or link-local
        addresses.

        By default this value is 0 and corresponds to `CURLOPT_ADDRESS_SCOPE`

        Args:
            scope: The scope_id value for IPv6 addresses.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ADDRESS_SCOPE, c_long(scope))

    # =========================================================================
    # Names and passwords

    def username[origin: MutOrigin, //](ref[origin] self, var user: String) raises CurlError -> ref[origin] Self:
        """Configures the username to pass as authentication for this connection.

        By default this value is not set and corresponds to `CURLOPT_USERNAME`.

        Args:
            user: The username string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.USERNAME, user.as_c_string_span())

    def password[origin: MutOrigin, //](ref[origin] self, var password: String) raises CurlError -> ref[origin] Self:
        """Configures the password to pass as authentication for this connection.

        By default this value is not set and corresponds to `CURLOPT_PASSWORD`.

        Args:
            password: The password string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PASSWORD, password.as_c_string_span())

    def http_auth[origin: MutOrigin, //](ref[origin] self, auth: Auth) raises CurlError -> ref[origin] Self:
        """Set HTTP server authentication methods to try.

        If more than one method is set, libcurl will first query the site to see
        which authentication methods it supports and then pick the best one you
        allow it to use. For some methods, this will induce an extra network
        round-trip. Set the actual name and password with the `password` and
        `username` methods.

        For authentication with a proxy, see `proxy_auth`.

        By default this value is `Auth.BASIC` and corresponds to `CURLOPT_HTTPAUTH`.

        Args:
            auth: The methods to allow, such as `Auth.BASIC | Auth.DIGEST`, or `Auth.ANY_SAFE`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTP_AUTH, c_long(auth.bits))

    def gssapi_delegation[
        origin: MutOrigin, //
    ](ref[origin] self, delegation: GSSAPIDelegation) raises CurlError -> ref[origin] Self:
        """Choose whether GSS-API authentication may delegate the user's credentials to the server.

        By default this is `GSSAPIDelegation.none` and corresponds to `CURLOPT_GSSAPI_DELEGATION`.

        Args:
            delegation: Whether credentials may be delegated.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.GSSAPI_DELEGATION, delegation.code())

    def aws_sigv4[origin: MutOrigin, //](ref[origin] self, var param: String) raises CurlError -> ref[origin] Self:
        """Provides AWS V4 signature authentication on HTTP(S) header.

        `param` is used to create outgoing authentication headers.
        Its format is `provider1[:provider2[:region[:service]]]`.
        `provider1, provider2` are used for generating auth parameters
        such as "Algorithm", "date", "request type" and "signed headers".
        `region` is the geographic area of a resources collection. It is
        extracted from the host name specified in the URL if omitted.
        `service` is a function provided by a cloud. It is extracted
        from the host name specified in the URL if omitted.

        Example with "Test:Try", when curl will do the algorithm, it will
        generate "TEST-HMAC-SHA256" for "Algorithm", "x-try-date" and
        "X-Try-Date" for "date", "test4_request" for "request type", and
        "SignedHeaders=content-type;host;x-try-date" for "signed headers".
        If you use just "test", instead of "test:try", test will be use
        for every strings generated.

        This is a special auth type that can't be combined with the others.
        It will override the other auth types you might have set.

        By default this is not set and corresponds to `CURLOPT_AWS_SIGV4`.

        Args:
            param: The AWS V4 signature parameter string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.AWS_SIGV4, param.as_c_string_span())

    def proxy_username[origin: MutOrigin, //](ref[origin] self, var user: String) raises CurlError -> ref[origin] Self:
        """Configures the proxy username to pass as authentication for this
        connection.

        By default this value is not set and corresponds to
        `CURLOPT_PROXYUSERNAME`.

        Args:
            user: The username string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_USERNAME, user.as_c_string_span())

    def proxy_password[
        origin: MutOrigin, //
    ](ref[origin] self, var password: String) raises CurlError -> ref[origin] Self:
        """Configures the proxy password to pass as authentication for this
        connection.

        By default this value is not set and corresponds to
        `CURLOPT_PROXYPASSWORD`.

        Args:
            password: The password string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_PASSWORD, password.as_c_string_span())

    def proxy_auth[origin: MutOrigin, //](ref[origin] self, auth: Auth) raises CurlError -> ref[origin] Self:
        """Set HTTP proxy authentication methods to try.

        If more than one method is set, libcurl will first query the site to see
        which authentication methods it supports and then pick the best one you
        allow it to use. For some methods, this will induce an extra network
        round-trip. Set the actual name and password with the `proxy_password`
        and `proxy_username` methods.

        By default this value is `Auth.BASIC` and corresponds to `CURLOPT_PROXYAUTH`.

        Args:
            auth: The methods to allow, such as `Auth.BASIC | Auth.DIGEST`, or `Auth.ANY_SAFE`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_AUTH, c_long(auth.bits))

    def netrc[origin: MutOrigin, //](ref[origin] self, netrc: NetRC) raises CurlError -> ref[origin] Self:
        """Enable .netrc parsing.

        By default the .netrc file is ignored (`NetRC.ignored`). Corresponds to `CURLOPT_NETRC`.

        Args:
            netrc: The netrc option value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NETRC, netrc.code())

    # =========================================================================
    # HTTP Options

    def netrc_file[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Read user names and passwords from this file instead of `~/.netrc`.

        The file is only read when `netrc` is set to `NetRC.optional` or `NetRC.required`.

        By default this option is not set and corresponds to `CURLOPT_NETRC_FILE`.

        Args:
            path: The path of the file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NETRC_FILE, path)

    def autoreferer[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicates whether the referer header is automatically updated.

        By default this option is `false` and corresponds to
        `CURLOPT_AUTOREFERER`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.AUTO_REFERER, _c_long_bool(enable))

    def accept_encoding[
        origin: MutOrigin, //
    ](ref[origin] self, var encoding: String) raises CurlError -> ref[origin] Self:
        """Enables automatic decompression of HTTP downloads.

        Sets the contents of the Accept-Encoding header sent in an HTTP request.
        This enables decoding of a response with Content-Encoding.

        Currently supported encoding are `identity`, `zlib`, and `gzip`. A
        zero-length string passed in will send all accepted encodings.

        By default this option is not set and corresponds to
        `CURLOPT_ACCEPT_ENCODING`.

        Args:
            encoding: The Accept-Encoding header value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ACCEPT_ENCODING, encoding.as_c_string_span())

    def transfer_encoding[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Request the HTTP Transfer Encoding.

        By default this option is `false` and corresponds to
        `CURLOPT_TRANSFER_ENCODING`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TRANSFER_ENCODING, _c_long_bool(enable))

    def follow_location[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Follow HTTP 3xx redirects.

        Indicates whether any `Location` headers in the response should get
        followed.

        By default this option is `false` and corresponds to
        `CURLOPT_FOLLOWLOCATION`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FOLLOW_LOCATION, _c_long_bool(enable))

    def unrestricted_auth[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Send credentials to hosts other than the first as well.

        Sends username/password credentials even when the host changes as part
        of a redirect.

        By default this option is `false` and corresponds to
        `CURLOPT_UNRESTRICTED_AUTH`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.UNRESTRICTED_AUTH, _c_long_bool(enable))

    def max_redirections[origin: MutOrigin, //](ref[origin] self, max: Int) raises CurlError -> ref[origin] Self:
        """Set the maximum number of redirects allowed.

        A value of 0 will refuse any redirect.

        By default this option is `-1` (unlimited) and corresponds to
        `CURLOPT_MAXREDIRS`.

        Args:
            max: The maximum number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAXREDIRS, c_long(max))

    def post_redirections[origin: MutOrigin, //](ref[origin] self, redirects: Int) raises CurlError -> ref[origin] Self:
        """Set the policy for handling redirects to POST requests.

        By default a POST is changed to a GET when following a redirect. Setting any
        of the `PostRedirections` flags will preserve the POST method for the
        selected response codes.

        Args:
            redirects: The redirect policy bitmask.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.POST_REDIR, c_long(redirects))

    def post[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Make an HTTP POST request.

        This will also make the library use the
        `Content-Type: application/x-www-form-urlencoded` header.

        POST data can be specified through `post_fields_copy`, `unsafe_post_fields`,
        or by specifying a read function.

        By default this option is `false` and corresponds to `CURLOPT_POST`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.POST, _c_long_bool(enable))

    def unsafe_post_fields[
        origin: MutOrigin, //
    ](ref[origin] self, data: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Configures the data that will be uploaded as part of a POST, without copying it.

        Safety:
            libcurl keeps a pointer to `data` and reads it during `perform()`. The caller must
            keep the buffer alive and unchanged until every transfer that uses it has finished.
            Mojo destroys a value right after its last use, so a buffer used only here can be
            freed before `perform()` runs; keep it alive past `perform()` (for example with
            `_ = data^`). A string literal is static and always safe. Prefer `post_fields_copy`
            unless avoiding the copy matters.

        Pass a char pointer as parameter, pointing to the data buffer to use in an HTTP POST
        operation or an MQTT subscribe. The data must be formatted and encoded the way you
        want the server to receive it. libcurl does not convert or encode it in any way.
        For example, a web server may assume that this data is URL encoded.

        The data pointed to is NOT copied by the library: as a consequence, it must be preserved
        by the calling application until the associated transfer finishes. This behavior can be
        changed (so libcurl does copy the data) by instead using the CURLOPT_COPYPOSTFIELDS (`post_fields_copy()`) option.

        This also sets `CURLOPT_POSTFIELDSIZE_LARGE` to the length of `data`.

        By default this option is not set and corresponds to
        `CURLOPT_POSTFIELDS`.

        Args:
            data: The data buffer to send.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        # Without a size libcurl would `strlen` the data, reading past a buffer with no NUL byte.
        return self.post_field_size_large(len(data)).set_option(Option.POST_FIELDS, data)

    def post_fields_copy[
        origin: MutOrigin, //
    ](ref[origin] self, data: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Configures the data that will be uploaded as part of a POST.

        Note that the data is copied into this handle and if that's not desired
        then the read callbacks can be used instead.

        By default this option is not set and corresponds to
        `CURLOPT_COPYPOSTFIELDS`.

        Args:
            data: The data buffer to send.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        # libcurl copies `CURLOPT_POSTFIELDSIZE` bytes, and only `strlen` bytes if it is unset.
        return self.post_field_size_large(len(data)).set_option(Option.COPY_POST_FIELDS, data)

    def post_field_size[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Configures the size of data that's going to be uploaded as part of a
        POST operation.

        This is called automatically as part of `post_fields_copy` and `unsafe_post_fields` and should only
        be called if data is being provided in a read callback (and even then
        it's optional).

        By default this option is not set and corresponds to
        `CURLOPT_POSTFIELDSIZE`.

        Args:
            size: The size in bytes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.POST_FIELD_SIZE, c_long(size))

    def post_field_size_large[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Configures the size of data that's going to be uploaded as part of a
        POST operation.

        This is called automatically as part of `post_fields_copy` and `unsafe_post_fields` and should only
        be called if data is being provided in a read callback (and even then
        it's optional).

        By default this option is not set and corresponds to
        `CURLOPT_POSTFIELDSIZE_LARGE`.

        Args:
            size: The size in bytes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.POST_FIELD_SIZE_LARGE, c_long(size))

    def new_mime(mut self) raises OutOfMemoryError -> Mime:
        """Create an empty multipart (MIME) body to fill and pass to `mime_post`.

        Returns:
            A new `Mime` with no parts, to pass to `mime_post`.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate it.
        """
        guard case .some(ptr) = self.inner.new_mime() else:
            raise OutOfMemoryError("curl_mime_init")
        return Mime(unsafe_from_ptr=ptr)

    def mime_post[origin: MutOrigin, //](ref[origin] self, var mime: Mime) raises CurlError -> ref[origin] Self:
        """Send a multipart (MIME) body, as an HTML form with `enctype="multipart/form-data"` does.

        This makes the request a POST with a `Content-Type: multipart/form-data`
        header. It replaces `post_fields_copy` and the other ways of setting the body.

        By default this option is not set and corresponds to `CURLOPT_MIMEPOST`.

        ```mojo
        from mojo_curl import Easy

        def main() raises:
            var easy = Easy()
            var mime = easy.new_mime()
            _ = mime.add_part().name("name").data("Ada")
            _ = mime.add_part().name("photo").file_data("photo.png").content_type("image/png")
            _ = easy.url("https://httpbin.org/post").mime_post(mime^)
            easy.perform()
        ```

        Args:
            mime: The body, from `new_mime`. The handle takes ownership and frees
                it when the handle is closed, reset, or given another body.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var param: Optional[MutExternalPointer[NoneType]] = None
        if case .some(ptr) = mime.data:
            param = ptr.unsafe_bitcast[NoneType]()
        var result = self.inner.set_option(Option.MIME_POST, param)
        if result != Result.OK:
            raise CurlError(result)
        # libcurl now points at `mime`, so the previous body can be freed.
        self._mime^.free()
        self._mime = mime^
        return self

    def referer[origin: MutOrigin, //](ref[origin] self, var referer: String) raises CurlError -> ref[origin] Self:
        """Sets the HTTP referer header.

        By default this option is not set and corresponds to `CURLOPT_REFERER`.

        Args:
            referer: The HTTP referer string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.REFERER, referer.as_c_string_span())

    def user_agent[
        origin: MutOrigin, //
    ](ref[origin] self, var user_agent: String) raises CurlError -> ref[origin] Self:
        """Sets the HTTP user-agent header.

        By default this option is not set and corresponds to
        `CURLOPT_USERAGENT`.

        Args:
            user_agent: The HTTP user-agent string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.USERAGENT, user_agent.as_c_string_span())

    def http_headers[
        origin: MutOrigin, //
    ](ref[origin] self, var headers: CurlList) raises CurlError -> ref[origin] Self:
        """Add some headers to this HTTP request.

        If you add a header that is otherwise used internally, the value here
        takes precedence. If a header is added with no content (like `Accept:`)
        the internally the header will get disabled. To add a header with no
        content, use the form `MyHeader;` (note the trailing semicolon).

        Headers must not be CRLF terminated. Many replaced headers have common
        shortcuts which should be preferred.

        By default this option is not set and corresponds to
        `CURLOPT_HTTPHEADER`

        An empty list removes the headers set by an earlier call.

        Args:
            headers: The list of HTTP headers to set. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.HTTP_HEADER](headers^)

    def header_opt[origin: MutOrigin, //](ref[origin] self, option: HeaderOption) raises CurlError -> ref[origin] Self:
        """Choose whether `http_headers` are also sent to a proxy.

        With `HeaderOption.separate`, the server gets `http_headers` and the proxy gets only its own headers.

        By default this is `HeaderOption.separate` and corresponds to `CURLOPT_HEADEROPT`.

        Args:
            option: Where to send `http_headers`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HEADER_OPT, option.code())

    def proxy_headers[
        origin: MutOrigin, //
    ](ref[origin] self, var headers: CurlList) raises CurlError -> ref[origin] Self:
        """Set headers to send to a proxy only.

        libcurl sends these in the `CONNECT` request to an HTTPS proxy, and with each request to an HTTP proxy. They reach only the proxy when `header_opt` is `HeaderOption.separate`, the default; with `HeaderOption.unified` the proxy gets `http_headers` too.

        The same rules as for `http_headers` apply: an entry like `Name:` removes a header libcurl would add, and `Name;` sends one with no value.

        By default this option is not set and corresponds to `CURLOPT_PROXYHEADER`.

        Args:
            headers: The headers, one `Name: value` per entry. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.PROXY_HEADER](headers^)

    def cookie[origin: MutOrigin, //](ref[origin] self, var cookie: String) raises CurlError -> ref[origin] Self:
        """Set the contents of the HTTP Cookie header.

        Pass a string of the form `name=contents` for one cookie value or
        `name1=val1; name2=val2` for multiple values.

        Using this option multiple times will only make the latest string
        override the previous ones. This option will not enable the cookie
        engine, use `cookie_file` or `cookie_jar` to do that.

        By default this option is not set and corresponds to `CURLOPT_COOKIE`.

        Args:
            cookie: The cookie string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.COOKIE, cookie.as_c_string_span())

    def cookie_file[origin: MutOrigin, //](ref[origin] self, path: Optional[Path]) raises CurlError -> ref[origin] Self:
        """Set the file name to read cookies from.

        The cookie data can be in either the old Netscape / Mozilla cookie data
        format or just regular HTTP headers (Set-Cookie style) dumped to a file.

        This also enables the cookie engine, making libcurl parse and send
        cookies on subsequent requests with this handle.

        Given an empty or non-existing file or by passing None to this option,
        you can enable the cookie engine without reading any initial cookies.

        If you use this option multiple times, you just add more files to read.
        Subsequent files will add more cookies.

        By default this option is not set and corresponds to
        `CURLOPT_COOKIEFILE`.

        Args:
            path: The file path, or `None`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var file = String(path.value()) if path else ""
        return self.set_option(Option.COOKIE_FILE, file.as_c_string_span())

    def cookie_jar[origin: MutOrigin, //](ref[origin] self, path: Optional[Path]) raises CurlError -> ref[origin] Self:
        """Set the file name to store cookies to.

        This will make libcurl write all internally known cookies to the file
        when this handle is dropped. If no cookies are known, no file will be
        created. Pass None as the file_name to instead have the cookies written to
        stdout. Using this option also enables cookies for this session, so if
        you for example follow a location it will make matching cookies get sent
        accordingly.

        Note that libcurl does not read any cookies from the cookie jar. If you
        want to read cookies from a file, use `cookie_file`.

        By default this option is not set and corresponds to
        `CURLOPT_COOKIEJAR`.

        Args:
            path: The file path, or `None`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var file = String(path.value()) if path else "-"
        return self.set_option(Option.COOKIEJAR, file.as_c_string_span())

    def cookie_session[
        origin: MutOrigin, //
    ](ref[origin] self, *, session: Bool = True) raises CurlError -> ref[origin] Self:
        """Start a new cookie session.

        Marks this as a new cookie "session". It will force libcurl to ignore
        all cookies it is about to load that are "session cookies" from the
        previous session. By default, libcurl always stores and loads all
        cookies, independent if they are session cookies or not. Session cookies
        are cookies without expiry date and they are meant to be alive and
        existing for this "session" only.

        By default this option is `false` and corresponds to
        `CURLOPT_COOKIESESSION`.

        Args:
            session: Whether to start a new cookie session.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.COOKIE_SESSION, _c_long_bool(session))

    def cookie_list[origin: MutOrigin, //](ref[origin] self, var cookie: String) raises CurlError -> ref[origin] Self:
        """Add to or manipulate cookies held in memory.

        Such a cookie can be either a single line in Netscape / Mozilla format
        or just regular HTTP-style header (Set-Cookie: ...) format. This will
        also enable the cookie engine. This adds that single cookie to the
        internal cookie store.

        Exercise caution if you are using this option and multiple transfers may
        occur. If you use the Set-Cookie format and do not specify a domain then
        the cookie is sent for any domain (even after redirects are followed)
        and cannot be modified by a server-set cookie. If a server sets a cookie
        of the same name (or maybe you have imported one) then both will be sent
        on a future transfer to that server, likely not what you intended.
        address these issues set a domain in Set-Cookie or use the Netscape
        format.

        Additionally, there are commands available that perform actions if you
        pass in these exact strings:

        * "ALL" - erases all cookies held in memory
        * "SESS" - erases all session cookies held in memory
        * "FLUSH" - write all known cookies to the specified cookie jar
        * "RELOAD" - reread all cookies from the cookie file

        By default this options corresponds to `CURLOPT_COOKIELIST`

        Args:
            cookie: The cookie string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.COOKIE_LIST, cookie.as_c_string_span())

    def cookies(mut self) raises CurlError -> CurlList:
        """Get all known cookies.

        Returns a linked-list of all cookies cURL knows (expired ones, too).
        Corresponds to the `CURLINFO_COOKIELIST` option and may return an error
        if the option isn't supported.

        Returns:
            A `CurlList` containing all known cookies.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_curl_slist(Info.COOKIE_LIST)

    def get[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Ask for a HTTP GET request.

        By default this option is `false` and corresponds to `CURLOPT_HTTPGET`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTPGET, _c_long_bool(enable))

    # # Ask for a HTTP GET request.
    # #
    # # By default this option is `false` and corresponds to `CURLOPT_HTTPGET`.
    # def http_version(mut self, vers: String) -> Result:
    #     pass

    def ignore_content_length[
        origin: MutOrigin, //
    ](ref[origin] self, *, ignore: Bool = True) raises CurlError -> ref[origin] Self:
        """Ignore the content-length header.

        By default this option is `false` and corresponds to
        `CURLOPT_IGNORE_CONTENT_LENGTH`.

        Args:
            ignore: Whether to ignore the content length.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.IGNORE_CONTENT_LENGTH, _c_long_bool(ignore))

    def http_content_decoding[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Enable or disable HTTP content decoding.

        By default this option is `true` and corresponds to
        `CURLOPT_HTTP_CONTENT_DECODING`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTP_CONTENT_DECODING, _c_long_bool(enable))

    def http_transfer_decoding[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Enable or disable HTTP transfer decoding.

        By default this option is `true` and corresponds to
        `CURLOPT_HTTP_TRANSFER_DECODING`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTP_TRANSFER_DECODING, _c_long_bool(enable))

    # =========================================================================
    # Protocol Options

    def range[origin: MutOrigin, //](ref[origin] self, var range: String) raises CurlError -> ref[origin] Self:
        """Indicates the range that this request should retrieve.

        The string provided should be of the form `N-M` where either `N` or `M`
        can be left out. For HTTP transfers multiple ranges separated by commas
        are also accepted.

        By default this option is not set and corresponds to `CURLOPT_RANGE`.

        Args:
            range: The byte range string in the format `N-M`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RANGE, range.as_c_string_span())

    def resume_from[origin: MutOrigin, //](ref[origin] self, from_byte: Int) raises CurlError -> ref[origin] Self:
        """Set a point to resume transfer from.

        Specify the offset in bytes you want the transfer to start from.

        By default this option is 0 and corresponds to
        `CURLOPT_RESUME_FROM_LARGE`.

        Args:
            from_byte: The byte offset to resume from.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RESUME_FROM_LARGE, c_long(from_byte))

    def custom_request[
        origin: MutOrigin, //
    ](ref[origin] self, var request: String) raises CurlError -> ref[origin] Self:
        """Set a custom request string.

        Specifies that a custom request will be made (e.g. a custom HTTP
        method). This does not change how libcurl performs internally, just
        changes the string sent to the server.

        By default this option is not set and corresponds to
        `CURLOPT_CUSTOMREQUEST`.

        Args:
            request: The custom request method string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CUSTOM_REQUEST, request.as_c_string_span())

    def fetch_file_time[
        origin: MutOrigin, //
    ](ref[origin] self, *, fetch: Bool = True) raises CurlError -> ref[origin] Self:
        """Get the modification time of the remote resource.

        If true, libcurl will attempt to get the modification time of the
        remote document in this operation. This requires that the remote server
        sends the time or replies to a time querying command. The `filetime`
        function can be used after a transfer to extract the received time (if
        any).

        By default this option is `false` and corresponds to `CURLOPT_FILETIME`

        Args:
            fetch: Whether to fetch the remote file time.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FILE_TIME, _c_long_bool(fetch))

    def nobody[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Indicate whether to download the request without getting the body.

        This is useful, for example, for doing a HEAD request.

        By default this option is `false` and corresponds to `CURLOPT_NOBODY`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NO_BODY, _c_long_bool(enable))

    def read_file_size[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Set the size of the input file to send off.

        By default this option is not set and corresponds to
        `CURLOPT_INFILESIZE_LARGE`.

        Args:
            size: The size in bytes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.IN_FILE_SIZE_LARGE, c_long(size))

    def upload[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Enable or disable data upload.

        This means that a PUT request will be made for HTTP and probably wants
        to be combined with the read callback as well as the `read_file_size`
        method.

        By default this option is `false` and corresponds to `CURLOPT_UPLOAD`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.UPLOAD, _c_long_bool(enable))

    def max_file_size[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Configure the maximum file size to download.

        By default this option is not set and corresponds to
        `CURLOPT_MAXFILESIZE_LARGE`.

        Args:
            size: The size in bytes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAX_FILE_SIZE_LARGE, c_long(size))

    def time_condition[
        origin: MutOrigin, //
    ](ref[origin] self, cond: TimeCondition) raises CurlError -> ref[origin] Self:
        """Selects a condition for a time request.

        This value indicates how the `time_value` option is interpreted.

        By default this option is not set and corresponds to
        `CURLOPT_TIMECONDITION`.

        Args:
            cond: The time condition value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TIME_CONDITION, cond.code())

    def time_value[origin: MutOrigin, //](ref[origin] self, val: Int) raises CurlError -> ref[origin] Self:
        """Sets the time value for a conditional request.

        The value here should be the number of seconds elapsed since January 1,
        1970. To pass how to interpret this value, use `time_condition`.

        By default this option is not set and corresponds to
        `CURLOPT_TIMEVALUE_LARGE`, the 64-bit form of `CURLOPT_TIMEVALUE`, so
        times after 2038 work on every platform.

        Args:
            val: The time value as seconds since January 1, 1970.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TIME_VALUE_LARGE, c_long(val))

    # =========================================================================
    # Connection Options

    def timeout[origin: MutOrigin, //](ref[origin] self, timeout_ms: Int) raises CurlError -> ref[origin] Self:
        """Set maximum time the request is allowed to take.

        Normally, name lookups can take a considerable time and limiting
        operations to less than a few minutes risk aborting perfectly normal
        operations.

        If libcurl is built to use the standard system name resolver, that
        portion of the transfer will still use full-second resolution for
        timeouts with a minimum timeout allowed of one second.

        In unix-like systems, this might cause signals to be used unless
        `nosignal` is set.

        Since this puts a hard limit for how long a request is allowed to
        take, it has limited use in dynamic use cases with varying transfer
        times. You are then advised to explore `low_speed_limit`,
        `low_speed_time` or using `progress_function` to implement your own
        timeout logic.

        By default this option is not set and corresponds to
        `CURLOPT_TIMEOUT_MS`.

        Args:
            timeout_ms: The timeout in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TIMEOUT_MS, c_long(timeout_ms))

    def server_response_timeout[
        origin: MutOrigin, //
    ](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Set how long to wait for each server response on protocols such as FTP, IMAP, POP3 and SMTP.

        This limits the wait for one response, not the whole transfer; see `timeout` for that.

        By default this option is not set and corresponds to `CURLOPT_SERVER_RESPONSE_TIMEOUT`.

        Args:
            seconds: The timeout in seconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SERVER_RESPONSE_TIMEOUT, c_long(seconds))

    def server_response_timeout_ms[
        origin: MutOrigin, //
    ](ref[origin] self, timeout_ms: Int) raises CurlError -> ref[origin] Self:
        """Set how long to wait for each server response on protocols such as FTP, IMAP, POP3 and SMTP, in milliseconds.

        This is `server_response_timeout` with a finer unit.

        By default this option is not set and corresponds to `CURLOPT_SERVER_RESPONSE_TIMEOUT_MS`.

        Args:
            timeout_ms: The timeout in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SERVER_RESPONSE_TIMEOUT_MS, c_long(timeout_ms))

    def low_speed_limit[origin: MutOrigin, //](ref[origin] self, limit: Int) raises CurlError -> ref[origin] Self:
        """Set the low speed limit in bytes per second.

        This specifies the average transfer speed in bytes per second that the
        transfer should be below during `low_speed_time` for libcurl to consider
        it to be too slow and abort.

        By default this option is not set and corresponds to
        `CURLOPT_LOW_SPEED_LIMIT`.

        Args:
            limit: The speed limit in bytes per second.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.LOW_SPEED_LIMIT, c_long(limit))

    def low_speed_time[origin: MutOrigin, //](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Set the low speed time period.

        Specifies the window of time for which if the transfer rate is below
        `low_speed_limit` the request will be aborted.

        By default this option is not set and corresponds to
        `CURLOPT_LOW_SPEED_TIME`.

        Args:
            seconds: The time in seconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.LOW_SPEED_TIME, c_long(seconds))

    def max_send_speed[origin: MutOrigin, //](ref[origin] self, speed: Int) raises CurlError -> ref[origin] Self:
        """Rate limit data upload speed.

        If an upload exceeds this speed (counted in bytes per second) on
        cumulative average during the transfer, the transfer will pause to keep
        the average rate less than or equal to the parameter value.

        By default this option is not set (unlimited speed) and corresponds to
        `CURLOPT_MAX_SEND_SPEED_LARGE`.

        Args:
            speed: The speed limit in bytes per second.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAX_SEND_SPEED_LARGE, c_long(speed))

    def max_recv_speed[origin: MutOrigin, //](ref[origin] self, speed: Int) raises CurlError -> ref[origin] Self:
        """Rate limit data download speed.

        If a download exceeds this speed (counted in bytes per second) on
        cumulative average during the transfer, the transfer will pause to keep
        the average rate less than or equal to the parameter value.

        By default this option is not set (unlimited speed) and corresponds to
        `CURLOPT_MAX_RECV_SPEED_LARGE`.

        Args:
            speed: The speed limit in bytes per second.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAX_RECV_SPEED_LARGE, c_long(speed))

    def max_connects[origin: MutOrigin, //](ref[origin] self, max: Int) raises CurlError -> ref[origin] Self:
        """Set the maximum connection cache size.

        The set amount will be the maximum number of simultaneously open
        persistent connections that libcurl may cache in the pool associated
        with this handle. The default is 5, and there is not much point in
        changing this value unless you are perfectly aware of how this works and
        changes libcurl's behaviour. This concerns connections using any of the
        protocols that support persistent connections.

        When reaching the maximum limit, curl closes the oldest one in the cache
        to prevent increasing the number of open connections.

        By default this option is set to 5 and corresponds to
        `CURLOPT_MAXCONNECTS`

        Args:
            max: The maximum number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAX_CONNECTS, c_long(max))

    def max_age_conn[
        origin: MutOrigin, //
    ](ref[origin] self, max_age_seconds: Int) raises CurlError -> ref[origin] Self:
        """Set the maximum idle time allowed for a connection.

        This configuration sets the maximum time that a connection inside of the connection cache
        can be reused. Any connection older than this value will be considered stale and will
        be closed.

        By default, a value of 118 seconds is used.

        Args:
            max_age_seconds: The maximum age in seconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAX_AGE_CONN, c_long(max_age_seconds))

    def fresh_connect[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Force a new connection to be used.

        Makes the next transfer use a new (fresh) connection by force instead of
        trying to re-use an existing one. This option should be used with
        caution and only if you understand what it does as it may seriously
        impact performance.

        By default this option is `false` and corresponds to
        `CURLOPT_FRESH_CONNECT`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FRESH_CONNECT, _c_long_bool(enable))

    def forbid_reuse[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Make connection get closed at once after use.

        Makes libcurl explicitly close the connection when done with the
        transfer. Normally, libcurl keeps all connections alive when done with
        one transfer in case a succeeding one follows that can re-use them.
        This option should be used with caution and only if you understand what
        it does as it can seriously impact performance.

        By default this option is `false` and corresponds to
        `CURLOPT_FORBID_REUSE`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FORBID_REUSE, _c_long_bool(enable))

    def connect_timeout[origin: MutOrigin, //](ref[origin] self, timeout_ms: Int) raises CurlError -> ref[origin] Self:
        """Timeout for the connect phase.

        This is the maximum time that you allow the connection phase to the
        server to take. This only limits the connection phase, it has no impact
        once it has connected.

        By default this value is 300 seconds and corresponds to
        `CURLOPT_CONNECTTIMEOUT_MS`.

        Args:
            timeout_ms: The timeout in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CONNECT_TIMEOUT_MS, c_long(timeout_ms))

    def ip_resolve[origin: MutOrigin, //](ref[origin] self, resolve: IPResolve) raises CurlError -> ref[origin] Self:
        """Specify which IP protocol version to use.

        Allows an application to select what kind of IP addresses to use when
        resolving host names. This is only interesting when using host names
        that resolve addresses using more than one version of IP.

        By default this value is `IPResolve.any` and corresponds to `CURLOPT_IPRESOLVE`.

        Args:
            resolve: The IP resolve preference value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.IP_RESOLVE, resolve.code())

    def resolve[origin: MutOrigin, //](ref[origin] self, var list: CurlList) raises CurlError -> ref[origin] Self:
        """Specify custom host name to IP address resolves.

        Allows specifying hostname to IP mappings to use before trying the
        system resolver. Each entry has the form `HOST:PORT:ADDRESS[,ADDRESS]...`.

        By default this option is empty and corresponds to `CURLOPT_RESOLVE`.

        Args:
            list: The host name to address mappings. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the mappings set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.RESOLVE](list^)

    def quote[origin: MutOrigin, //](ref[origin] self, var commands: CurlList) raises CurlError -> ref[origin] Self:
        """Send these FTP or SFTP commands before the transfer, after the connection is set up.

        A command that fails stops the transfer with an error, unless it starts with `*`. For SFTP, use SFTP commands such as `rename` and `rm`.

        By default this option is not set and corresponds to `CURLOPT_QUOTE`.

        Args:
            commands: The commands, one per entry, such as `DELE file.txt`. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.QUOTE](commands^)

    def pre_quote[origin: MutOrigin, //](ref[origin] self, var commands: CurlList) raises CurlError -> ref[origin] Self:
        """Send these FTP commands just before the transfer starts, after the transfer type is set.

        This is later than `quote`. A command that fails stops the transfer, unless it starts with `*`.

        By default this option is not set and corresponds to `CURLOPT_PREQUOTE`.

        Args:
            commands: The commands, one per entry. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.PREQUOTE](commands^)

    def post_quote[
        origin: MutOrigin, //
    ](ref[origin] self, var commands: CurlList) raises CurlError -> ref[origin] Self:
        """Send these FTP or SFTP commands after the transfer has finished.

        A command that fails makes the transfer fail, unless it starts with `*`.

        By default this option is not set and corresponds to `CURLOPT_POSTQUOTE`.

        Args:
            commands: The commands, one per entry. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.POST_QUOTE](commands^)

    def mail_rcpt[
        origin: MutOrigin, //
    ](ref[origin] self, var recipients: CurlList) raises CurlError -> ref[origin] Self:
        """Set the recipients of an SMTP message.

        libcurl sends one `RCPT TO` for each entry. Without `upload`, the recipients are verified (`VRFY`) or expanded (`EXPN`) instead.

        By default this option is not set and corresponds to `CURLOPT_MAIL_RCPT`.

        Args:
            recipients: The addresses, one per entry, such as `<alice@example.com>`. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.MAIL_RCPT](recipients^)

    def telnet_options[
        origin: MutOrigin, //
    ](ref[origin] self, var options: CurlList) raises CurlError -> ref[origin] Self:
        """Set telnet options to negotiate, such as `TTYPE`, `XDISPLOC` and `NEW_ENV`.

        By default this option is not set and corresponds to `CURLOPT_TELNETOPTIONS`.

        Args:
            options: The options, one `NAME=value` per entry, such as `TTYPE=vt100`. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.TELNET_OPTIONS](options^)

    def connect_only[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Configure whether to stop when connected to target server.

        When enabled it tells the library to perform all the required proxy
        authentication and connection setup, but no data transfer, and then
        return.

        The option can be used to simply test a connection to a server.

        By default this value is `false` and corresponds to
        `CURLOPT_CONNECT_ONLY`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CONNECT_ONLY, _c_long_bool(enable))

    # =========================================================================
    # SSL/Security Options

    def ssl_cert[origin: MutOrigin, //](ref[origin] self, cert: Path) raises CurlError -> ref[origin] Self:
        """Sets the SSL client certificate.

        The string should be the file name of your client certificate. The
        default format is "P12" on Secure Transport and "PEM" on other engines,
        and can be changed with `ssl_cert_type`.

        With NSS or Secure Transport, this can also be the nickname of the
        certificate you wish to authenticate with as it is named in the security
        database. If you want to use a file from the current directory, please
        precede it with "./" prefix, in order to avoid confusion with a
        nickname.

        When using a client certificate, you most likely also need to provide a
        private key with `ssl_key`.

        By default this option is not set and corresponds to `CURLOPT_SSLCERT`.

        Args:
            cert: The path to the client certificate file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_CERT, cert)

    def ssl_cert_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Set the SSL client certificate using an in-memory blob.

        The specified byte buffer should contain the binary content of your
        client certificate, which will be copied into the handle. The format of
        the certificate can be specified with `ssl_cert_type`.

        By default this option is not set and corresponds to
        `CURLOPT_SSLCERT_BLOB`.

        Args:
            blob: The byte buffer containing the client certificate.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.SSL_CERT_BLOB, blob).raise_if_error()
        return self

    def ssl_cert_type[origin: MutOrigin, //](ref[origin] self, var kind: String) raises CurlError -> ref[origin] Self:
        """Specify type of the client SSL certificate.

        The string should be the format of your certificate. Supported formats
        are "PEM" and "DER", except with Secure Transport. OpenSSL (versions
        0.9.3 and later) and Secure Transport (on iOS 5 or later, or OS X 10.7
        or later) also support "P12" for PKCS#12-encoded files.

        By default this option is "PEM" and corresponds to
        `CURLOPT_SSLCERTTYPE`.

        Args:
            kind: The certificate or key format type string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_CERT_TYPE, kind.as_c_string_span())

    def ssl_key[origin: MutOrigin, //](ref[origin] self, key: Path) raises CurlError -> ref[origin] Self:
        """Specify private keyfile for TLS and SSL client cert.

        The string should be the file name of your private key. The default
        format is "PEM" and can be changed with `ssl_key_type`.

        (iOS and Mac OS X only) This option is ignored if curl was built against
        Secure Transport. Secure Transport expects the private key to be already
        present in the keychain or PKCS#12 file containing the certificate.

        By default this option is not set and corresponds to `CURLOPT_SSLKEY`.

        Args:
            key: The path to the private key file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_KEY, key)

    def ssl_key_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Specify an SSL private key using an in-memory blob.

        The specified byte buffer should contain the binary content of your
        private key, which will be copied into the handle. The format of
        the private key can be specified with `ssl_key_type`.

        By default this option is not set and corresponds to
        `CURLOPT_SSLKEY_BLOB`.

        Args:
            blob: The byte buffer containing the private key.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.SSL_KEY_BLOB, blob).raise_if_error()
        return self

    def ssl_key_type[origin: MutOrigin, //](ref[origin] self, var kind: String) raises CurlError -> ref[origin] Self:
        """Set type of the private key file.

        The string should be the format of your private key. Supported formats
        are "PEM", "DER" and "ENG".

        The format "ENG" enables you to load the private key from a crypto
        engine. In this case `ssl_key` is used as an identifier passed to
        the engine. You have to set the crypto engine with `ssl_engine`.
        "DER" format key file currently does not work because of a bug in
        OpenSSL.

        By default this option is "PEM" and corresponds to
        `CURLOPT_SSLKEYTYPE`.

        Args:
            kind: The certificate or key format type string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_KEY_TYPE, kind.as_c_string_span())

    def key_password[
        origin: MutOrigin, //
    ](ref[origin] self, var password: String) raises CurlError -> ref[origin] Self:
        """Set passphrase to private key.

        This will be used as the password required to use the `ssl_key`.
        You never needed a pass phrase to load a certificate but you need one to
        load your private key.

        By default this option is not set and corresponds to
        `CURLOPT_KEYPASSWD`.

        Args:
            password: The passphrase string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.KEY_PASSWD, password.as_c_string_span())

    def ssl_ca_info_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Set the SSL Certificate Authorities using an in-memory blob.

        The specified byte buffer should contain the binary content of one
        or more PEM-encoded CA certificates, which will be copied into
        the handle.

        By default this option is not set and corresponds to
        `CURLOPT_CAINFO_BLOB`.

        Args:
            blob: A byte span containing the PEM-encoded CA certificates.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.CAINFO_BLOB, blob).raise_if_error()
        return self

    def proxy_ssl_ca_info_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Set the SSL Certificate Authorities for HTTPS proxies using an in-memory
        blob.

        The specified byte buffer should contain the binary content of one
        or more PEM-encoded CA certificates, which will be copied into
        the handle.

        By default this option is not set and corresponds to
        `CURLOPT_PROXY_CAINFO_BLOB`.

        Args:
            blob: A byte span containing the PEM-encoded CA certificates.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.PROXY_CAINFO_BLOB, blob).raise_if_error()
        return self

    def proxy_ssl_cert_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Set the client certificate for an HTTPS proxy from memory.

        libcurl copies the bytes. The format is set with `proxy_ssl_cert_type`.

        By default this option is not set and corresponds to `CURLOPT_PROXY_SSLCERT_BLOB`.

        Args:
            blob: The bytes of the client certificate.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.PROXY_SSL_CERT_BLOB, blob).raise_if_error()
        return self

    def proxy_ssl_key_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """Set the private key for an HTTPS proxy's client certificate from memory.

        libcurl copies the bytes. The format is set with `proxy_ssl_key_type`.

        By default this option is not set and corresponds to `CURLOPT_PROXY_SSLKEY_BLOB`.

        Args:
            blob: The bytes of the private key.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.PROXY_SSL_KEY_BLOB, blob).raise_if_error()
        return self

    def ssl_engine[origin: MutOrigin, //](ref[origin] self, var engine: String) raises CurlError -> ref[origin] Self:
        """Set the SSL engine identifier.

        This will be used as the identifier for the crypto engine you want to
        use for your private key.

        By default this option is not set and corresponds to
        `CURLOPT_SSLENGINE`.

        Args:
            engine: The SSL engine identifier string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_ENGINE, engine.as_c_string_span())

    def ssl_engine_default[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Make this handle's SSL engine the default.

        By default this option is not set and corresponds to
        `CURLOPT_SSLENGINE_DEFAULT`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_ENGINE_DEFAULT, _c_long_bool(enable))

    def http_version[
        origin: MutOrigin, //
    ](ref[origin] self, version: HTTPVersion) raises CurlError -> ref[origin] Self:
        """Set preferred HTTP version.

        By default this option is not set and corresponds to
        `CURLOPT_HTTP_VERSION`.

        Args:
            version: The version value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTP_VERSION, version.code())

    def http_200_aliases[
        origin: MutOrigin, //
    ](ref[origin] self, var aliases: CurlList) raises CurlError -> ref[origin] Self:
        """Accept these status lines as if they were `HTTP/1.0 200 OK`.

        Some servers, such as SHOUTcast streams, answer with a status line that is not HTTP, which libcurl would otherwise reject.

        By default this option is not set and corresponds to `CURLOPT_HTTP200ALIASES`.

        Args:
            aliases: The status-line prefixes, such as `ICY 200 OK`. The handle takes ownership and frees it
                when the handle is closed, reset, or given another list. An empty list
                removes the entries set by an earlier call.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self._set_list[Option.HTTP200_ALIASES](aliases^)

    def keep_sending_on_error[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Keep sending the request body after the server responds with an error (status 300 or higher).

        By default libcurl stops sending the body when such a response arrives.

        By default this option is `false` and corresponds to `CURLOPT_KEEP_SENDING_ON_ERROR`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.KEEP_SENDING_ON_ERROR, _c_long_bool(enable))

    def request_target[
        origin: MutOrigin, //
    ](ref[origin] self, var target: String) raises CurlError -> ref[origin] Self:
        """Send this request target instead of the path from the URL.

        For example, `*` for an `OPTIONS *` request. libcurl still connects to the host in the URL.

        By default this option is not set and corresponds to `CURLOPT_REQUEST_TARGET`.

        Args:
            target: The request target, such as `*`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.REQUEST_TARGET, target.as_c_string_span())

    def default_protocol[
        origin: MutOrigin, //
    ](ref[origin] self, var protocol: String) raises CurlError -> ref[origin] Self:
        """Set the protocol to use when the URL has no scheme.

        Without this, libcurl guesses the protocol from the host name, and uses HTTP when it cannot.

        By default this option is not set and corresponds to `CURLOPT_DEFAULT_PROTOCOL`.

        Args:
            protocol: The scheme, such as `https`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DEFAULT_PROTOCOL, protocol.as_c_string_span())

    def disallow_username_in_url[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Refuse URLs that contain a user name.

        A transfer with such a URL then fails with `Result.LOGIN_DENIED`.

        By default this option is `false` and corresponds to `CURLOPT_DISALLOW_USERNAME_IN_URL`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DISALLOW_USERNAME_IN_URL, _c_long_bool(enable))

    def stream_weight[origin: MutOrigin, //](ref[origin] self, weight: Int) raises CurlError -> ref[origin] Self:
        """Set the HTTP/2 stream weight, which tells the server how to share bandwidth between streams on one connection.

        By default this is 16 and corresponds to `CURLOPT_STREAM_WEIGHT`.

        Args:
            weight: The weight, from 1 to 256.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.STREAM_WEIGHT, c_long(weight))

    def protocols_str[
        origin: MutOrigin, //
    ](ref[origin] self, var protocols: String) raises CurlError -> ref[origin] Self:
        """Limit which protocols this handle may use.

        A transfer with a URL in any other protocol fails with `Result.UNSUPPORTED_PROTOCOL`. Use `redir_protocols_str` to limit redirects.

        By default every protocol libcurl supports is allowed and corresponds to `CURLOPT_PROTOCOLS_STR`.

        Args:
            protocols: A comma-separated list of schemes, such as `http,https`, or `all`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROTOCOLS_STR, protocols.as_c_string_span())

    def redir_protocols_str[
        origin: MutOrigin, //
    ](ref[origin] self, var protocols: String) raises CurlError -> ref[origin] Self:
        """Limit which protocols `follow_location` may redirect to.

        By default HTTP, HTTPS, FTP and FTPS are allowed and corresponds to `CURLOPT_REDIR_PROTOCOLS_STR`.

        Args:
            protocols: A comma-separated list of schemes, such as `https`, or `all`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.REDIR_PROTOCOLS_STR, protocols.as_c_string_span())

    def transfer_text[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Transfer in text (ASCII) mode instead of binary.

        Only FTP and LDAP use this; for FTP it sends `TYPE A`.

        By default this option is `false` and corresponds to `CURLOPT_TRANSFERTEXT`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TRANSFER_TEXT, _c_long_bool(enable))

    def crlf[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Convert Unix newlines (`\\n`) to CRLF (`\\r\\n`) in uploads.

        Use this for protocols such as SMTP that need CRLF line endings.

        By default this option is `false` and corresponds to `CURLOPT_CRLF`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CRLF, _c_long_bool(enable))

    def ssl_version[origin: MutOrigin, //](ref[origin] self, version: SSLVersion) raises CurlError -> ref[origin] Self:
        """Set preferred TLS/SSL version.

        By default this option is not set and corresponds to
        `CURLOPT_SSLVERSION`.

        Args:
            version: The version value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_VERSION, version.code())

    def proxy_ssl_version[
        origin: MutOrigin, //
    ](ref[origin] self, version: SSLVersion) raises CurlError -> ref[origin] Self:
        """Set preferred TLS/SSL version when connecting to an HTTPS proxy.

        By default this option is not set and corresponds to
        `CURLOPT_PROXY_SSLVERSION`.

        Args:
            version: The version value.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_VERSION, version.code())

    def ssl_min_max_version[
        origin: MutOrigin, //
    ](ref[origin] self, min_version: SSLVersion, max_version: SSLVersion) raises CurlError -> ref[origin] Self:
        """Set preferred TLS/SSL version with minimum version and maximum version.

        By default this option is not set and corresponds to
        `CURLOPT_SSLVERSION`.

        Args:
            min_version: The minimum TLS/SSL version.
            max_version: The maximum TLS/SSL version; `SSLVersion.default` means no maximum.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var version = min_version.code() | (max_version.code() << 16)
        return self.set_option(Option.SSL_VERSION, version)

    def proxy_ssl_min_max_version[
        origin: MutOrigin, //
    ](ref[origin] self, min_version: SSLVersion, max_version: SSLVersion) raises CurlError -> ref[origin] Self:
        """Set preferred TLS/SSL version with minimum version and maximum version
        when connecting to an HTTPS proxy.

        By default this option is not set and corresponds to
        `CURLOPT_PROXY_SSLVERSION`.

        Args:
            min_version: The minimum TLS/SSL version.
            max_version: The maximum TLS/SSL version; `SSLVersion.default` means no maximum.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var version = min_version.code() | (max_version.code() << 16)
        return self.set_option(Option.PROXY_SSL_VERSION, version)

    def ssl_verify_host[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Verify the certificate's name against host.

        This should be disabled with great caution! It basically disables the
        security features of SSL if it is disabled.

        By default this option is set to `true` and corresponds to
        `CURLOPT_SSL_VERIFYHOST`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var val: c_long = 2 if verify else 0
        return self.set_option(Option.SSL_VERIFY_HOST, val)

    def proxy_ssl_verify_host[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Verify the certificate's name against host for HTTPS proxy.

        This should be disabled with great caution! It basically disables the
        security features of SSL if it is disabled.

        By default this option is set to `true` and corresponds to
        `CURLOPT_PROXY_SSL_VERIFYHOST`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        var val: c_long = 2 if verify else 0
        return self.set_option(Option.PROXY_SSL_VERIFYHOST, val)

    def ssl_verify_peer[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Verify the peer's SSL certificate.

        This should be disabled with great caution! It basically disables the
        security features of SSL if it is disabled.

        By default this option is set to `true` and corresponds to
        `CURLOPT_SSL_VERIFYPEER`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_VERIFYPEER, _c_long_bool(verify))

    def ssl_verify_status[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Verify the server certificate's revocation status using OCSP stapling.

        The server must send a stapled OCSP response during the TLS handshake. If
        it sends none, or the response says the certificate is revoked, the
        transfer fails with `Result.SSL_INVALIDCERTSTATUS`. Only some TLS backends
        support this; others fail with `Result.NOT_BUILT_IN`.

        By default this option is `false` and corresponds to
        `CURLOPT_SSL_VERIFYSTATUS`.

        Args:
            verify: Whether to verify the certificate status.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_VERIFY_STATUS, _c_long_bool(verify))

    def proxy_ssl_verify_peer[
        origin: MutOrigin, //
    ](ref[origin] self, *, verify: Bool = True) raises CurlError -> ref[origin] Self:
        """Verify the peer's SSL certificate for HTTPS proxy.

        This should be disabled with great caution! It basically disables the
        security features of SSL if it is disabled.

        By default this option is set to `true` and corresponds to
        `CURLOPT_PROXY_SSL_VERIFYPEER`.

        Args:
            verify: Whether to enable verification.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_VERIFYPEER, _c_long_bool(verify))

    def ca_info[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """The file referenced should hold one or more certificates to verify the
        peer with.

        This option is by default set to the system path where libcurl's cacert
        bundle is assumed to be stored, as established at build time.

        If curl is built against the NSS SSL library, the NSS PEM PKCS#11 module
        (libnsspem.so) needs to be available for this option to work properly.

        By default this option is the system defaults, and corresponds to
        CURLOPT_CAINFO.

        Args:
            path: The path to the CA certificate file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CAINFO, path)

    def issuer_cert[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Specifies a file holding a CA certificate in PEM format. If the option
        is set, an additional check against the peer certificate is performed to
        verify the issuer is indeed the one associated with the certificate
        provided by the option. This additional check is useful in multi-level
        PKI where one needs to enforce that the peer certificate is from a
        specific branch of the tree.

        This option makes sense only when used in combination with the
        ssl_verify_peer option. Otherwise, the result of the check is
        not considered as failure.

        By default this option is not set and corresponds to
        CURLOPT_ISSUERCERT.

        Args:
            path: The path to the issuer certificate file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ISSUER_CERT, path)

    def proxy_issuer_cert[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Specifies a file holding a CA certificate in PEM format. If the option
        is set, an additional check against the peer certificate is performed to
        verify the issuer is indeed the one associated with the certificate
        provided by the option. This additional check is useful in multi-level
        PKI where one needs to enforce that the peer certificate is from a
        specific branch of the tree.

        This option makes sense only when used in combination with the
        proxy_ssl_verify_peer option. Otherwise, the result of the check is
        not considered as failure.

        By default this option is not set and corresponds to
        CURLOPT_PROXY_ISSUERCERT.

        Args:
            path: The path to the issuer certificate file for HTTPS proxy.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_ISSUER_CERT, path)

    def issuer_cert_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """The specified byte buffer should contain the binary content of a CA
        certificate in the PEM format. The certificate will be copied into the
        handle.

        By default this option is not set and corresponds to
        CURLOPT_ISSUERCERT_BLOB.

        Args:
            blob: The byte buffer containing the issuer certificate.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.ISSUER_CERT_BLOB, blob).raise_if_error()
        return self

    def proxy_issuer_cert_blob[
        origin: MutOrigin, //
    ](ref[origin] self, blob: ImmSpan[UInt8, _]) raises CurlError -> ref[origin] Self:
        """The specified byte buffer should contain the binary content of a CA
        certificate in the PEM format. The certificate will be copied into the
        handle.

        By default this option is not set and corresponds to
        CURLOPT_PROXY_ISSUERCERT_BLOB.

        Args:
            blob: The byte buffer containing the issuer certificate for HTTPS proxy.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        self.inner.set_option_blob(Option.PROXY_ISSUER_CERT_BLOB, blob).raise_if_error()
        return self

    def ca_path[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Names a directory holding multiple CA certificates to verify the peer
        with. If libcurl is built against OpenSSL, the certificate directory
        must be prepared using the openssl c_rehash utility. This makes sense
        only when used in combination with the ssl_verify_peer option.

        By default this option is not set and corresponds to CURLOPT_CAPATH.

        Args:
            path: The path to the directory containing CA certificates.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CAPATH, path)

    def crlfile[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Names a file with the concatenation of CRL (in PEM format) to use in the
        certificate validation that occurs during the SSL exchange.

        When curl is built to use NSS or GnuTLS, there is no way to influence
        the use of CRL passed to help in the verification process. When libcurl
        is built with OpenSSL support, X509_V_FLAG_CRL_CHECK and
        X509_V_FLAG_CRL_CHECK_ALL are both set, requiring CRL check against all
        the elements of the certificate chain if a CRL file is passed.

        This option makes sense only when used in combination with the
        ssl_verify_peer option.

        A specific error code (is_ssl_crl_badfile) is defined with the
        option. It is returned when the SSL exchange fails because the CRL file
        cannot be loaded. A failure in certificate verification due to a
        revocation information found in the CRL does not trigger this specific
        error.

        By default this option is not set and corresponds to CURLOPT_CRLFILE.

        Args:
            path: The path to the CRL file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CRL_FILE, path)

    def proxy_crl_file[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Names a file with the concatenation of CRL (in PEM format) to use in the
        certificate validation that occurs during the SSL exchange.

        When curl is built to use NSS or GnuTLS, there is no way to influence
        the use of CRL passed to help in the verification process. When libcurl
        is built with OpenSSL support, X509_V_FLAG_CRL_CHECK and
        X509_V_FLAG_CRL_CHECK_ALL are both set, requiring CRL check against all
        the elements of the certificate chain if a CRL file is passed.

        This option makes sense only when used in combination with the
        proxy_ssl_verify_peer option.

        By default this option is not set and corresponds to
        CURLOPT_PROXY_CRLFILE.

        Args:
            path: The path to the proxy CRL file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_CRL_FILE, path)

    def cert_info[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Request SSL certificate information.

        Enable libcurl's certificate chain info gatherer. With this enabled,
        libcurl will extract lots of information and data about the certificates
        in the certificate chain used in the SSL connection.

        By default this option is False and corresponds to
        CURLOPT_CERTINFO.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CERT_INFO, _c_long_bool(enable))

    def pinned_public_key[
        origin: MutOrigin, //
    ](ref[origin] self, var pubkey: String) raises CurlError -> ref[origin] Self:
        """Set pinned public key.

        Pass a pointer to a zero terminated string as parameter. The string can
        be the file name of your pinned public key. The file format expected is
        "PEM" or "DER". The string can also be any number of base64 encoded
        sha256 hashes preceded by "sha256//" and separated by ";"

        When negotiating a TLS or SSL connection, the server sends a certificate
        indicating its identity. A public key is extracted from this certificate
        and if it does not exactly match the public key provided to this option,
        curl will abort the connection before sending or receiving any data.

        By default this option is not set and corresponds to
        CURLOPT_PINNEDPUBLICKEY.

        Args:
            pubkey: The pinned public key string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PINNED_PUBLIC_KEY, pubkey.as_c_string_span())

    def proxy_pinned_public_key[
        origin: MutOrigin, //
    ](ref[origin] self, var pubkey: String) raises CurlError -> ref[origin] Self:
        """Pin the HTTPS proxy's public key.

        This is `pinned_public_key` for the connection to the proxy. Pass the
        path of a PEM or DER public key file, or one or more base64-encoded
        SHA-256 hashes, each prefixed with `sha256//` and separated by `;`. If the
        proxy's key does not match, the transfer fails with
        `Result.SSL_PINNEDPUBKEYNOTMATCH`.

        By default this option is not set and corresponds to
        `CURLOPT_PROXY_PINNEDPUBLICKEY`.

        Args:
            pubkey: The key file path or hashes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_PINNED_PUBLIC_KEY, pubkey.as_c_string_span())

    def ssl_cipher_list[
        origin: MutOrigin, //
    ](ref[origin] self, var ciphers: String) raises CurlError -> ref[origin] Self:
        """Specify ciphers to use for TLS.

        Holds the list of ciphers to use for the SSL connection. The list must
        be syntactically correct, it consists of one or more cipher strings
        separated by colons. Commas or spaces are also acceptable separators
        but colons are normally used, !, - and + can be used as operators.

        For OpenSSL and GnuTLS valid examples of cipher lists include 'RC4-SHA',
        'SHA1+DES', 'TLSv1' and 'DEFAULT'. The default list is normally set when
        you compile OpenSSL.

        You'll find more details about cipher lists on this URL:
        https://www.openssl.org/docs/apps/ciphers.html

        For NSS, valid examples of cipher lists include 'rsa_rc4_128_md5',
        'rsa_aes_128_sha', etc. With NSS you don't add/remove ciphers. If one
        uses this option then all known ciphers are disabled and only those
        passed in are enabled.

        By default this option is not set and corresponds to
        CURLOPT_SSL_CIPHER_LIST.

        Args:
            ciphers: The cipher list string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_CIPHER_LIST, ciphers.as_c_string_span())

    def tls13_ciphers[
        origin: MutOrigin, //
    ](ref[origin] self, var ciphers: String) raises CurlError -> ref[origin] Self:
        """Set the TLS 1.3 cipher suites to offer.

        `ssl_cipher_list` only affects TLS 1.2 and earlier. Pass a colon-separated
        list of suite names, such as
        `"TLS_AES_256_GCM_SHA384:TLS_CHACHA20_POLY1305_SHA256"`. Only some TLS
        backends support this; others fail with `Result.NOT_BUILT_IN`.

        By default this option is not set and corresponds to
        `CURLOPT_TLS13_CIPHERS`.

        Args:
            ciphers: The cipher suite list.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TLS13_CIPHERS, ciphers.as_c_string_span())

    def proxy_ssl_cipher_list[
        origin: MutOrigin, //
    ](ref[origin] self, var ciphers: String) raises CurlError -> ref[origin] Self:
        """Specify ciphers to use for TLS for an HTTPS proxy.

        Holds the list of ciphers to use for the SSL connection. The list must
        be syntactically correct, it consists of one or more cipher strings
        separated by colons. Commas or spaces are also acceptable separators
        but colons are normally used, !, - and + can be used as operators.

        For OpenSSL and GnuTLS valid examples of cipher lists include 'RC4-SHA',
        'SHA1+DES', 'TLSv1' and 'DEFAULT'. The default list is normally set when
        you compile OpenSSL.

        You'll find more details about cipher lists on this URL:
        https://www.openssl.org/docs/apps/ciphers.html

        For NSS, valid examples of cipher lists include 'rsa_rc4_128_md5',
        'rsa_aes_128_sha', etc. With NSS you don't add/remove ciphers. If one
        uses this option then all known ciphers are disabled and only those
        passed in are enabled.

        By default this option is not set and corresponds to
        CURLOPT_PROXY_SSL_CIPHER_LIST.

        Args:
            ciphers: The cipher list string.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_CIPHER_LIST, ciphers.as_c_string_span())

    def proxy_tls13_ciphers[
        origin: MutOrigin, //
    ](ref[origin] self, var ciphers: String) raises CurlError -> ref[origin] Self:
        """Set the TLS 1.3 cipher suites to offer to an HTTPS proxy.

        This is `tls13_ciphers` for the connection to the proxy.

        By default this option is not set and corresponds to
        `CURLOPT_PROXY_TLS13_CIPHERS`.

        Args:
            ciphers: The cipher suite list.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_TLS13_CIPHERS, ciphers.as_c_string_span())

    def ssl_session_id_cache[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Enable or disable use of the SSL session-ID cache.

        By default all transfers are done using the cache enabled. While nothing
        ever should get hurt by attempting to reuse SSL session-IDs, there seem
        to be or have been broken SSL implementations in the wild that may
        require you to disable this in order for you to succeed.

        This corresponds to the CURLOPT_SSL_SESSIONID_CACHE option.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_SESSIONID_CACHE, _c_long_bool(enable))

    def ssl_options[origin: MutOrigin, //](ref[origin] self, option: SSLOption) raises CurlError -> ref[origin] Self:
        """Inform libcurl about SSL specific behaviors.

        This corresponds to the `CURLOPT_SSL_OPTIONS` option.

        Args:
            option: The SSL option to set.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_OPTIONS, option.bits)

    def ssl_enable_alpn[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Use ALPN in the TLS handshake to agree on HTTP/2 or HTTP/1.1 with the server.

        Turn this off only for servers that mishandle ALPN; without it HTTP/2 over TLS is not possible.

        By default this option is `true` and corresponds to `CURLOPT_SSL_ENABLE_ALPN`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_ENABLE_ALPN, _c_long_bool(enable))

    def ssl_ec_curves[origin: MutOrigin, //](ref[origin] self, var curves: String) raises CurlError -> ref[origin] Self:
        """Set which elliptic curves to offer for the TLS key exchange.

        The names depend on the TLS backend.

        By default the TLS backend's own list is used and corresponds to `CURLOPT_SSL_EC_CURVES`.

        Args:
            curves: A colon-separated list of curve names, such as `X25519:P-256`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_EC_CURVES, curves.as_c_string_span())

    def ssl_signature_algorithms[
        origin: MutOrigin, //
    ](ref[origin] self, var algorithms: String) raises CurlError -> ref[origin] Self:
        """Set which signature algorithms to offer in the TLS handshake.

        The names depend on the TLS backend, and not every backend supports this.

        By default the TLS backend's own list is used and corresponds to `CURLOPT_SSL_SIGNATURE_ALGORITHMS`.

        Args:
            algorithms: A colon-separated list of algorithm names, such as `ECDSA+SHA256:RSA-PSS+SHA256`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_SIGNATURE_ALGORITHMS, algorithms.as_c_string_span())

    def ca_cache_timeout[origin: MutOrigin, //](ref[origin] self, seconds: Int) raises CurlError -> ref[origin] Self:
        """Set how long the parsed CA certificate store may be reused by later transfers.

        By default this is 24 hours and corresponds to `CURLOPT_CA_CACHE_TIMEOUT`.

        Args:
            seconds: The time in seconds, 0 to never reuse it, or -1 to keep it for the life of the handle.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CA_CACHE_TIMEOUT, c_long(seconds))

    def ech[origin: MutOrigin, //](ref[origin] self, var config: String) raises CurlError -> ref[origin] Self:
        """Configure TLS Encrypted Client Hello, which hides the server name in the handshake.

        Only available when libcurl is built with ECH support.

        By default ECH is not used and corresponds to `CURLOPT_ECH`.

        Args:
            config: `false`, `grease`, `true`, `hard`, or `ecl:` followed by a base64 ECHConfigList.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ECH, config.as_c_string_span())

    def proxy_ssl_options[
        origin: MutOrigin, //
    ](ref[origin] self, option: SSLOption) raises CurlError -> ref[origin] Self:
        """Inform libcurl about SSL specific behaviors.

        This corresponds to the `CURLOPT_PROXY_SSL_OPTIONS` option.

        Args:
            option: The SSL option to set for HTTPS proxy.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PROXY_SSL_OPTIONS, option.bits)

    def expect_100_timeout[
        origin: MutOrigin, //
    ](ref[origin] self, timeout_ms: Int) raises CurlError -> ref[origin] Self:
        """Curl has internal heuristics that trigger the use of a Expect
        header for large enough request bodies where the client first sends the
        request header along with an Expect: 100-continue header. The server
        is supposed to validate the headers and respond with a 100 response
        status code after which curl will send the actual request body.

        However, if the server does not respond to the initial request
        within CURLOPT_EXPECT_100_TIMEOUT_MS then curl will send the
        request body anyways.

        The best-case scenario is where the request is invalid and the server
        replies with a 417 Expectation Failed without having to wait for or process
        the request body at all. However, this behaviour can also lead to higher
        total latency since in the best case, an additional server roundtrip is required
        and in the worst case, the request is delayed by CURLOPT_EXPECT_100_TIMEOUT_MS.

        More info: https://curl.se/libcurl/c/CURLOPT_EXPECT_100_TIMEOUT_MS.html

        By default this option is not set and corresponds to
        CURLOPT_EXPECT_100_TIMEOUT_MS.

        Args:
            timeout_ms: The timeout in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.EXPECT_100_TIMEOUT_MS, c_long(timeout_ms))

    def effective_url(mut self) raises InfoError -> String:
        """Get the last used effective URL.

        By default this option is not set and corresponds to
        `CURLINFO_EFFECTIVE_URL`.

        Returns:
            The last used effective URL as a string.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.get_info(Info.EFFECTIVE_URL)

    def response_code(mut self) raises CurlError -> c_long:
        """Get the last response code.

        By default this option is not set and corresponds to
        `CURLINFO_RESPONSE_CODE`.

        Returns:
            The last response code.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.RESPONSE_CODE)

    def http_connect_code(mut self) raises CurlError -> c_long:
        """Get the CONNECT response code.

        By default this option is not set and corresponds to
        `CURLINFO_HTTP_CONNECTCODE`.

        Returns:
            The CONNECT response code.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.HTTP_CONNECT_CODE)

    def file_time(mut self) raises CurlError -> Int64:
        """Get the remote time of the retrieved document.

        libcurl only fetches it when `fetch_file_time` is enabled before the
        transfer.

        This corresponds to `CURLINFO_FILETIME_T`, the 64-bit form of
        `CURLINFO_FILETIME`, so times after 2038 work on every platform.

        Returns:
            The remote time in seconds since January 1, 1970, or -1 if unknown.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.FILE_TIME_T)

    def redirect_count(mut self) raises CurlError -> c_long:
        """Get the number of redirects.

        By default this option is not set and corresponds to
        `CURLINFO_REDIRECT_COUNT`.

        Returns:
            The number of redirects.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.REDIRECT_COUNT)

    def redirect_url(mut self) raises InfoError -> String:
        """Get the URL a redirect would go to.

        By default this option is not set and corresponds to
        `CURLINFO_REDIRECT_URL`.

        Returns:
            The URL a redirect would go to.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.get_info(Info.REDIRECT_URL)

    def header_size(mut self) raises CurlError -> c_long:
        """Get the number of bytes of all headers received.

        By default this option is not set and corresponds to
        `CURLINFO_HEADER_SIZE`.

        Returns:
            The total number of bytes of all headers received.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.HEADER_SIZE)

    def request_size(mut self) raises CurlError -> c_long:
        """Get the number of bytes sent in the request.

        By default this option is not set and corresponds to
        `CURLINFO_REQUEST_SIZE`.

        Returns:
            The total number of bytes sent in the request.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.REQUEST_SIZE)

    def content_type(mut self) raises InfoError -> String:
        """Get the content-type of the downloaded object.

        By default this option is not set and corresponds to
        `CURLINFO_CONTENT_TYPE`.

        Returns:
            The content-type of the downloaded object.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.get_info(Info.CONTENT_TYPE)

    def os_errno(mut self) raises CurlError -> ErrNo:
        """Get errno number from last connect failure.

        The value can be nonzero even when the transfer succeeded: libcurl keeps the errno
        of any failed connection attempt, for example an IPv6 attempt that failed with
        `ENETUNREACH` before an IPv4 attempt succeeded. Read it after a failed transfer.

        By default this option is not set and corresponds to
        `CURLINFO_OS_ERRNO`.

        Returns:
            The errno number from the last connect failure.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return ErrNo(Int(self.get_info_long(Info.OS_ERRNO)))

    def primary_ip(mut self) raises InfoError -> String:
        """Get the IP address of the most recent connection.

        By default this option is not set and corresponds to
        `CURLINFO_PRIMARY_IP`.

        Returns:
            The IP address of the most recent connection.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.get_info(Info.PRIMARY_IP)

    def primary_port(mut self) raises CurlError -> c_long:
        """Get the destination port of the most recent connection.

        By default this option is not set and corresponds to
        `CURLINFO_PRIMARY_PORT`.

        Returns:
            The destination port of the most recent connection.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.PRIMARY_PORT)

    def local_ip(mut self) raises InfoError -> String:
        """Get the local IP address of the most recent connection.

        By default this option is not set and corresponds to
        `CURLINFO_LOCAL_IP`.

        Returns:
            The local IP address of the most recent connection.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.get_info(Info.LOCAL_IP)

    def local_port(mut self) raises CurlError -> c_long:
        """Get the local port of the most recent connection.

        By default this option is not set and corresponds to
        `CURLINFO_LOCAL_PORT`.

        Returns:
            The local port of the most recent connection.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.LOCAL_PORT)

    def time_condition_unmet(mut self) raises CurlError -> c_long:
        """Check if a time conditional was met.

        By default this option is not set and corresponds to
        `CURLINFO_CONDITION_UNMET`.

        Returns:
            Non-zero if the time condition was not met.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.CONDITION_UNMET)

    def download_size(mut self) raises CurlError -> Int64:
        """Get the content-length of the download.

        This is the value read from the Content-Length field, or -1 if the size is unknown.

        By default this option is not set and corresponds to
        `CURLINFO_CONTENT_LENGTH_DOWNLOAD_T`.

        Returns:
            The content-length of the download in bytes, or -1 if unknown.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.CONTENT_LENGTH_DOWNLOAD_T)

    def upload_size(mut self) raises CurlError -> Int64:
        """Get the specified size of the upload.

        By default this option is not set and corresponds to
        `CURLINFO_CONTENT_LENGTH_UPLOAD_T`.

        Returns:
            The specified size of the upload in bytes, or -1 if unknown.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.CONTENT_LENGTH_UPLOAD_T)

    def bytes_downloaded(mut self) raises CurlError -> Int64:
        """Get the number of bytes of body data downloaded by the last transfer.

        Unlike `download_size`, which reports the `Content-Length` the server
        announced, this counts the bytes actually received. Headers are not
        counted.

        This corresponds to `CURLINFO_SIZE_DOWNLOAD_T`.

        Returns:
            The number of bytes downloaded.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.SIZE_DOWNLOAD_T)

    def bytes_uploaded(mut self) raises CurlError -> Int64:
        """Get the number of bytes of body data uploaded by the last transfer.

        Unlike `upload_size`, which reports the size set for the upload, this
        counts the bytes actually sent. Headers are not counted.

        This corresponds to `CURLINFO_SIZE_UPLOAD_T`.

        Returns:
            The number of bytes uploaded.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.SIZE_UPLOAD_T)

    def total_time(mut self) raises CurlError -> Float64:
        """Get the total time of the previous transfer in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_TOTAL_TIME_T`.

        Returns:
            The total time of the previous transfer in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.TOTAL_TIME)

    def name_lookup_time(mut self) raises CurlError -> Float64:
        """Get the name lookup time in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_NAMELOOKUP_TIME_T`.

        Returns:
            The name lookup time in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.NAME_LOOKUP_TIME)

    def connect_time(mut self) raises CurlError -> Float64:
        """Get the time until connect in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_CONNECT_TIME_T`.

        Returns:
            The time until connect in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.CONNECT_TIME)

    def app_connect_time(mut self) raises CurlError -> Float64:
        """Get the time until the SSL/SSH handshake is completed in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_APPCONNECT_TIME_T`.

        Returns:
            The time until the SSL/SSH handshake is completed in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.APP_CONNECT_TIME)

    def pre_transfer_time(mut self) raises CurlError -> Float64:
        """Get the time until the file transfer start in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_PRETRANSFER_TIME_T`.

        Returns:
            The time until the file transfer start in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.PRE_TRANSFER_TIME)

    def start_transfer_time(mut self) raises CurlError -> Float64:
        """Get the time until the first byte is received in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_STARTTRANSFER_TIME_T`.

        Returns:
            The time until the first byte is received in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.START_TRANSFER_TIME)

    def redirect_time(mut self) raises CurlError -> Float64:
        """Get the time for all redirection steps in seconds.

        By default this option is not set and corresponds to
        `CURLINFO_REDIRECT_TIME_T`.

        Returns:
            The time for all redirection steps in seconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_float(Info.REDIRECT_TIME)

    def speed_download(mut self) raises CurlError -> Int64:
        """Get the average download speed in bytes per second.

        By default this option is not set and corresponds to
        `CURLINFO_SPEED_DOWNLOAD_T`.

        Returns:
            The average download speed in bytes per second.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.SPEED_DOWNLOAD_T)

    def speed_upload(mut self) raises CurlError -> Int64:
        """Get the average upload speed in bytes per second.

        By default this option is not set and corresponds to
        `CURLINFO_SPEED_UPLOAD_T`.

        Returns:
            The average upload speed in bytes per second.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.SPEED_UPLOAD_T)

    def effective_method(mut self) raises InfoError -> String:
        """Get the request method of the last request, such as `GET` or `POST`.

        After redirects it is the method of the final request, which may differ from the one set.

        This corresponds to `CURLINFO_EFFECTIVE_METHOD`.

        Returns:
            The method.

        Raises:
            InfoError: If libcurl fails to read it. If libcurl has no value for it, such as before a transfer.
        """
        return self.get_info(Info.EFFECTIVE_METHOD)

    def negotiated_http_version(mut self) raises CurlError -> HTTPVersion:
        """Get the HTTP version used for the last connection.

        Only `none`, `v1_0`, `v1_1`, `v2_0` and `v3` are returned: `v2_0` means HTTP/2, however it was negotiated.

        This corresponds to `CURLINFO_HTTP_VERSION`.

        Returns:
            The version, or `HTTPVersion.none` if the transfer did not use HTTP.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return HTTPVersion.from_code(self.get_info_long(Info.HTTP_VERSION)).or_else(HTTPVersion.none)

    def used_referer(mut self) raises InfoError -> String:
        """Get the `Referer` header sent in the last request, set with `referer` or by `auto_referer`.

        This corresponds to `CURLINFO_REFERER`.

        Returns:
            The referrer.

        Raises:
            InfoError: If libcurl fails to read it. If no `Referer` header was sent.
        """
        return self.get_info(Info.REFERER)

    def retry_after(mut self) raises CurlError -> Int64:
        """Get how long the server asked the client to wait before retrying, from its `Retry-After` header.

        A date in the header is converted to the number of seconds from now.

        This corresponds to `CURLINFO_RETRY_AFTER`.

        Returns:
            The number of seconds, or 0 if the response had no valid `Retry-After` header.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.RETRY_AFTER)

    def num_connects(mut self) raises CurlError -> c_long:
        """Get how many new connections the last transfer made, to follow redirects for example.

        Connections reused from the cache are not counted.

        This corresponds to `CURLINFO_NUM_CONNECTS`.

        Returns:
            The number of new connections.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.NUM_CONNECTS)

    def used_proxy(mut self) raises CurlError -> Bool:
        """Get whether the last transfer went through a proxy.

        This tells, for example, whether `no_proxy` made libcurl skip the configured proxy.

        This corresponds to `CURLINFO_USED_PROXY`.

        Returns:
            True if a proxy was used.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.USED_PROXY) != 0

    def proxy_error(mut self) raises CurlError -> Optional[ProxyError]:
        """Get the detailed reason a SOCKS proxy handshake failed.

        Use it after a transfer fails with `Result.PROXY`.

        This corresponds to `CURLINFO_PROXY_ERROR`.

        Returns:
            The reason, `ProxyError.ok` if there was no proxy error, or `None` for a code this version of mojo_curl does not know.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return ProxyError.from_code(self.get_info_long(Info.PROXY_ERROR))

    def conn_id(mut self) raises CurlError -> Int64:
        """Get the ID of the connection the last transfer used.

        Transfers that reuse a connection report the same ID.

        This corresponds to `CURLINFO_CONN_ID`.

        Returns:
            The connection ID, or -1 if there is none.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.CONN_ID)

    def xfer_id(mut self) raises CurlError -> Int64:
        """Get the ID libcurl gave this transfer, unique within the process.

        This corresponds to `CURLINFO_XFER_ID`.

        Returns:
            The transfer ID, or -1 if there is none.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.XFER_ID)

    def bytes_delivered(mut self) raises CurlError -> Int64:
        """Get the number of body bytes passed to the write callback.

        Unlike `bytes_downloaded`, this counts the bytes after decompression (see `accept_encoding`).

        This corresponds to `CURLINFO_SIZE_DELIVERED`.

        Returns:
            The number of bytes.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.SIZE_DELIVERED)

    def http_auth_available(mut self) raises CurlError -> Auth:
        """Get the authentication methods the server offered in its last response.

        This corresponds to `CURLINFO_HTTPAUTH_AVAIL`.

        Returns:
            The methods.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return Auth(c_ulong(self.get_info_long(Info.HTTP_AUTH_AVAIL)))

    def http_auth_used(mut self) raises CurlError -> Auth:
        """Get the authentication method used for the last request to the server.

        This corresponds to `CURLINFO_HTTPAUTH_USED`.

        Returns:
            The method, or `Auth.NONE`.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return Auth(c_ulong(self.get_info_long(Info.HTTP_AUTH_USED)))

    def proxy_auth_available(mut self) raises CurlError -> Auth:
        """Get the authentication methods the proxy offered in its last response.

        This corresponds to `CURLINFO_PROXYAUTH_AVAIL`.

        Returns:
            The methods.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return Auth(c_ulong(self.get_info_long(Info.PROXY_AUTH_AVAIL)))

    def proxy_auth_used(mut self) raises CurlError -> Auth:
        """Get the authentication method used for the last request to the proxy.

        This corresponds to `CURLINFO_PROXYAUTH_USED`.

        Returns:
            The method, or `Auth.NONE`.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return Auth(c_ulong(self.get_info_long(Info.PROXY_AUTH_USED)))

    def ssl_verify_result(mut self) raises CurlError -> c_long:
        """Get the result of verifying the server's certificate.

        The value comes from the TLS backend; for OpenSSL, 0 means success.

        This corresponds to `CURLINFO_SSL_VERIFYRESULT`.

        Returns:
            The backend's verification result.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.SSL_VERIFY_RESULT)

    def proxy_ssl_verify_result(mut self) raises CurlError -> c_long:
        """Get the result of verifying an HTTPS proxy's certificate.

        The value comes from the TLS backend; for OpenSSL, 0 means success.

        This corresponds to `CURLINFO_PROXY_SSL_VERIFYRESULT`.

        Returns:
            The backend's verification result.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.PROXY_SSL_VERIFY_RESULT)

    def ssl_engines(mut self) raises CurlError -> CurlList:
        """Get the OpenSSL crypto engines available, for `ssl_engine`.

        Other TLS backends return an empty list.

        This corresponds to `CURLINFO_SSL_ENGINES`.

        Returns:
            The engine names. The caller owns the list.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_curl_slist(Info.SSL_ENGINES)

    def ca_info_default(mut self) raises InfoError -> String:
        """Get the CA certificate bundle libcurl uses when `ca_info` is not set.

        This corresponds to `CURLINFO_CAINFO`.

        Returns:
            The path.

        Raises:
            InfoError: If libcurl fails to read it. If libcurl was built without a default bundle.
        """
        return self.get_info(Info.CA_INFO)

    def ca_path_default(mut self) raises InfoError -> String:
        """Get the CA certificate directory libcurl uses when `ca_path` is not set.

        This corresponds to `CURLINFO_CAPATH`.

        Returns:
            The path.

        Raises:
            InfoError: If libcurl fails to read it. If libcurl was built without a default directory.
        """
        return self.get_info(Info.CA_PATH)

    def certificate_info(mut self) raises InfoError -> List[List[String]]:
        """Get the server's certificate chain, collected when `cert_info` is enabled before the transfer.

        Each certificate is a list of `name:content` lines, such as `Subject:CN=example.com`. Only the OpenSSL, GnuTLS, Schannel, Secure Transport and wolfSSL backends collect it.

        This corresponds to `CURLINFO_CERTINFO`.

        Returns:
            One list of lines for each certificate, starting with the server's own.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        var ptr = self.get_info_ptr(Info.CERTINFO)
        var chain = List[List[String]]()
        var certinfo = ptr.unsafe_bitcast[curl_certinfo]()
        for i in range(Int(certinfo[].num_of_certs)):
            var lines = List[String]()
            var node = Optional(certinfo[].certinfo.unsafe_offset(i)[])
            while case .some(entry) = node:
                lines.append(String(unsafe_from_utf8_ptr=entry[].data))
                node = entry[].next
            chain.append(lines^)
        return chain^

    def unsafe_tls_session_info(mut self) raises InfoError -> curl_tlssessioninfo:
        """Get the TLS backend and its session object for the handle's connection, such as an OpenSSL `SSL *`.

        The pointer is the backend's own and is only valid while libcurl keeps the connection, so it is unsafe: use it only from a callback during a transfer, or right after one, and do not free it.

        This corresponds to `CURLINFO_TLS_SSL_PTR`.

        Returns:
            The backend (`CURLSSLBACKEND_*`) and its session pointer.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        var ptr = self.get_info_ptr(Info.TLS_SSL_PTR)
        var session = ptr.unsafe_bitcast[curl_tlssessioninfo]()
        return curl_tlssessioninfo(session[].backend, session[].internals)

    def total_time_us(mut self) raises CurlError -> Int64:
        """Get the total time of the last transfer, in microseconds.

        `total_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_TOTAL_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.TOTAL_TIME_T)

    def name_lookup_time_us(mut self) raises CurlError -> Int64:
        """Get the time from the start until the name lookup finished, in microseconds.

        `name_lookup_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_NAMELOOKUP_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.NAMELOOKUP_TIME_T)

    def connect_time_us(mut self) raises CurlError -> Int64:
        """Get the time from the start until the connection to the server or proxy was made, in microseconds.

        `connect_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_CONNECT_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.CONNECT_TIME_T)

    def app_connect_time_us(mut self) raises CurlError -> Int64:
        """Get the time from the start until the TLS or other protocol handshake finished, in microseconds.

        `app_connect_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_APPCONNECT_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.APP_CONNECT_TIME_T)

    def pre_transfer_time_us(mut self) raises CurlError -> Int64:
        """Get the time from the start until the transfer was about to begin, in microseconds.

        `pre_transfer_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_PRETRANSFER_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.PRETRANSFER_TIME_T)

    def post_transfer_time_us(mut self) raises CurlError -> Int64:
        """Get the time from the start until the last byte of the request was sent, in microseconds.

        This corresponds to `CURLINFO_POSTTRANSFER_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.POST_TRANSFER_TIME_T)

    def start_transfer_time_us(mut self) raises CurlError -> Int64:
        """Get the time from the start until the first byte of the response was received, in microseconds.

        `start_transfer_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_STARTTRANSFER_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.STARTTRANSFER_TIME_T)

    def redirect_time_us(mut self) raises CurlError -> Int64:
        """Get the time all redirect steps took before the final transfer began, in microseconds.

        `redirect_time` returns the same time in seconds, as a `Float64`.

        This corresponds to `CURLINFO_REDIRECT_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.REDIRECT_TIME_T)

    def queue_time_us(mut self) raises CurlError -> Int64:
        """Get the time the transfer waited in a queue before it started, which only happens with the multi interface, in microseconds.

        This corresponds to `CURLINFO_QUEUE_TIME_T`.

        Returns:
            The time in microseconds.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.QUEUE_TIME_T)

    def early_data_sent(mut self) raises CurlError -> Int64:
        """Get the number of bytes sent as TLS 1.3 early data, before the handshake finished.

        libcurl only sends early data when `ssl_options` includes `SSLOption.EARLY_DATA`.

        This corresponds to `CURLINFO_EARLYDATA_SENT_T`.

        Returns:
            The number of bytes; a negative number means the server rejected them.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_off_t(Info.EARLY_DATA_SENT_T)

    def active_socket(mut self) raises CurlError -> curl_socket_t:
        """Get the socket of the handle's connection, for example to use with `send` and `recv` after `connect_only`.

        This corresponds to `CURLINFO_ACTIVESOCKET`.

        Returns:
            The socket, or `CURL_SOCKET_BAD` (-1) if there is none.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.inner.get_info_socket(Info.ACTIVE_SOCKET)

    def ftp_entry_path(mut self) raises InfoError -> String:
        """Get the directory the FTP server put the client in after logging in.

        For SFTP it is the home directory.

        This corresponds to `CURLINFO_FTP_ENTRY_PATH`.

        Returns:
            The path.

        Raises:
            InfoError: If libcurl fails to read it. If libcurl has not logged in, or the server did not say.
        """
        return self.get_info(Info.FTP_ENTRY_PATH)

    def received_rtsp_session_id(mut self) raises InfoError -> String:
        """Get the RTSP session ID the server sent, which libcurl sends back in later requests.

        This corresponds to `CURLINFO_RTSP_SESSION_ID`.

        Returns:
            The session ID.

        Raises:
            InfoError: If libcurl fails to read it. If the server has not sent one.
        """
        return self.get_info(Info.RTSP_SESSION_ID)

    def next_rtsp_client_cseq(mut self) raises CurlError -> c_long:
        """Get the `CSeq` number libcurl will send in its next RTSP request.

        This corresponds to `CURLINFO_RTSP_CLIENT_CSEQ`.

        Returns:
            The sequence number.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.RTSP_CLIENT_CSEQ)

    def next_rtsp_server_cseq(mut self) raises CurlError -> c_long:
        """Get the `CSeq` number libcurl expects in the next request from the RTSP server.

        This corresponds to `CURLINFO_RTSP_SERVER_CSEQ`.

        Returns:
            The sequence number.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.RTSP_SERVER_CSEQ)

    def received_rtsp_cseq(mut self) raises CurlError -> c_long:
        """Get the `CSeq` number of the last RTSP response.

        libcurl checks it matches the request, and fails with `Result.RTSP_CSEQ_ERROR` if not.

        This corresponds to `CURLINFO_RTSP_CSEQ_RECV`.

        Returns:
            The sequence number.

        Raises:
            CurlError: If libcurl fails to read it.
        """
        return self.get_info_long(Info.RTSP_CSEQ_RECV)

    def pipe_wait[origin: MutOrigin, //](ref[origin] self, *, wait: Bool = True) raises CurlError -> ref[origin] Self:
        """Wait for pipelining/multiplexing.

        Set wait to True to tell libcurl to prefer to wait for a connection to
        confirm or deny that it can do pipelining or multiplexing before
        continuing.

        When about to perform a new transfer that allows pipelining or
        multiplexing, libcurl will check for existing connections to re-use and
        pipeline on. If no such connection exists it will immediately continue
        and create a fresh new connection to use.

        By setting this option to True - and having pipelining(True, True)
        enabled for the multi handle this transfer is associated with - libcurl
        will instead wait for the connection to reveal if it is possible to
        pipeline/multiplex on before it continues. This enables libcurl to much
        better keep the number of connections to a minimum when using pipelining
        or multiplexing protocols.

        The effect thus becomes that with this option set, libcurl prefers to
        wait and re-use an existing connection for pipelining rather than the
        opposite: prefer to open a new connection rather than waiting.

        The waiting time is as long as it takes for the connection to get up and
        for libcurl to get the necessary response back that informs it about its
        protocol and support level.

        This corresponds to the CURLOPT_PIPEWAIT option.

        Args:
            wait: Whether to wait for pipelining/multiplexing.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PIPE_WAIT, _c_long_bool(wait))

    def http_09_allowed[
        origin: MutOrigin, //
    ](ref[origin] self, *, allow: Bool = True) raises CurlError -> ref[origin] Self:
        """Allow HTTP/0.9 compliant responses.

        Set allow to True to tell libcurl to allow HTTP/0.9 responses. A HTTP/0.9
        response is a server response entirely without headers and only a body.

        By default this option is not set and corresponds to
        CURLOPT_HTTP09_ALLOWED.

        Args:
            allow: Whether to allow this behavior.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTP09_ALLOWED, _c_long_bool(allow))

    # =========================================================================
    # Callback options

    def write_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_write_callback) raises CurlError -> ref[origin] Self:
        """Set callback for writing received data.

        This callback function gets called by libcurl as soon as there is data
        received that needs to be saved.

        The callback function will be passed as much data as possible in all
        invokes, but you must not make any assumptions. It may be one byte, it
        may be thousands. If `show_header` is enabled, which makes header data
        get passed to the write callback, you can get up to
        `CURL_MAX_HTTP_HEADER` bytes of header data passed into it. This
        usually means 100K.

        This function may be called with zero bytes data if the transferred file
        is empty.

        The callback should return the number of bytes actually taken care of.
        If that amount differs from the amount passed to your callback function,
        it'll signal an error condition to the library. This will cause the
        transfer to get aborted and the libcurl function used will return
        an error with `is_write_error`.

        By default data is sent into the void, and this corresponds to the
        `CURLOPT_WRITEFUNCTION` option.

        Note: In Mojo, the callback function must match the curl_write_callback
        signature defined in the bindings.

        Args:
            callback: The callback function.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.WRITE_FUNCTION](callback)

    def write_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set custom pointer to pass to write callback.

        By default this option is not set and corresponds to
        `CURLOPT_WRITEDATA`.

        Args:
            data: The pointer to custom user data.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.WRITE_DATA, data)

    def read_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_read_callback) raises CurlError -> ref[origin] Self:
        """Set callback for reading data to upload.

        This callback function gets called by libcurl when it needs to read
        data to be uploaded to the remote server.

        The callback should return the number of bytes actually copied into the
        provided buffer. If that amount differs from the amount requested,
        it'll signal an error condition to the library. This will cause the
        transfer to get aborted and the libcurl function used will return
        an error with `is_read_error`.

        By default data is read from /dev/null, and this corresponds to the
        `CURLOPT_READFUNCTION` option.

        Note: In Mojo, the callback function must match the curl_read_callback
        signature defined in the bindings.

        Args:
            callback: The callback function.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.READ_FUNCTION](callback)

    def read_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: ImmPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set custom pointer to pass to read callback.

        By default this option is not set and corresponds to
        `CURLOPT_READDATA`.

        Args:
            data: The pointer to custom user data.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.READ_DATA, data)

    def seek_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_seek_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that moves the upload source to another position.

        libcurl calls it to rewind an upload made with `read_function`, such as when following a redirect or retrying after an authentication challenge. It gets the offset and the origin (`SEEK_SET`, `SEEK_CUR` or `SEEK_END`, though libcurl only uses `SEEK_SET`), and returns `CURL_SEEKFUNC_OK`, `CURL_SEEKFUNC_FAIL` to fail the transfer, or `CURL_SEEKFUNC_CANTSEEK` to let libcurl skip ahead by reading instead.

        Without it, a transfer that needs to rewind an upload fails with `Result.SEND_FAIL_REWIND`.

        By default this option is not set and corresponds to `CURLOPT_SEEKFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_seek_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.SEEK_FUNCTION](callback)

    def seek_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `seek_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_SEEKDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SEEK_DATA, data)

    def header_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_write_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that receives each response header line.

        libcurl calls it once per header line, including the status line and the
        empty line that ends the headers, with the line's bytes (including the
        trailing CRLF, and not NUL-terminated). The callback must return the
        number of bytes it was given; any other value aborts the transfer with
        `Result.WRITE_ERROR`. Its last argument is the pointer set with
        `header_data`.

        To read headers after the transfer instead, use `header` and `headers`.

        By default headers are discarded (or passed to the write callback if
        `show_header` is enabled), and this corresponds to
        `CURLOPT_HEADERFUNCTION`.

        Args:
            callback: The callback function. It has the same signature as a
                write callback.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.HEADER_FUNCTION](callback)

    def header_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed as the last argument to the header callback.

        By default this option is not set and corresponds to
        `CURLOPT_HEADERDATA`.

        Args:
            data: The pointer to custom user data. It must stay valid until the
                transfer finishes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HEADER_DATA, data)

    def debug_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_debug_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that receives libcurl's debug output.

        libcurl calls it only when `verbose` is enabled. Instead of printing to
        stderr, it then passes every piece of informational text, header and data
        sent and received to the callback. The second argument says which kind it
        is: one of the `CURLINFO_TEXT`, `CURLINFO_HEADER_IN`, `CURLINFO_HEADER_OUT`,
        `CURLINFO_DATA_IN`, `CURLINFO_DATA_OUT`, `CURLINFO_SSL_DATA_IN` or
        `CURLINFO_SSL_DATA_OUT` constants in `mojo_curl.curl.types`. The data is
        not NUL-terminated. The callback must return 0. Its last argument is the
        pointer set with `debug_data`.

        By default this option is not set and corresponds to
        `CURLOPT_DEBUGFUNCTION`.

        Args:
            callback: The callback function.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.DEBUG_FUNCTION](callback)

    def debug_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed as the last argument to the debug callback.

        By default this option is not set and corresponds to
        `CURLOPT_DEBUGDATA`.

        Args:
            data: The pointer to custom user data. It must stay valid until the
                transfer finishes.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DEBUG_DATA, data)

    def sockopt_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_sockopt_callback) raises CurlError -> ref[origin] Self:
        """Set the callback called after libcurl creates a socket and before it connects.

        Use it to set socket options. It gets the socket and its purpose (`CURLSOCKTYPE_IPCXN` for a connection), and returns `CURL_SOCKOPT_OK`, `CURL_SOCKOPT_ERROR` to abort the transfer, or `CURL_SOCKOPT_ALREADY_CONNECTED` if it connected the socket itself.

        By default this option is not set and corresponds to `CURLOPT_SOCKOPTFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_sockopt_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.SOCKOPT_FUNCTION](callback)

    def sockopt_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `sockopt_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_SOCKOPTDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SOCKOPT_DATA, data)

    def open_socket_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_opensocket_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that creates sockets instead of libcurl.

        It gets the purpose and a `curl_sockaddr` describing the address family, type, protocol and address, and returns the new socket, or `CURL_SOCKET_BAD` to fail the connection. Pair it with `close_socket_function`.

        By default this option is not set and corresponds to `CURLOPT_OPENSOCKETFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_opensocket_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.OPEN_SOCKET_FUNCTION](callback)

    def open_socket_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `open_socket_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_OPENSOCKETDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.OPEN_SOCKET_DATA, data)

    def close_socket_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_closesocket_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that closes sockets instead of libcurl.

        It gets the socket to close, and returns 0, or 1 on failure.

        By default this option is not set and corresponds to `CURLOPT_CLOSESOCKETFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_closesocket_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.CLOSE_SOCKET_FUNCTION](callback)

    def close_socket_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `close_socket_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        A `Multi` can keep a connection open after its transfer, and closes it with this callback even if
        the handle is gone by then. For a handle given to a `Multi`, the pointer must outlive the `Multi`.

        By default this is a null pointer and corresponds to `CURLOPT_CLOSESOCKETDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.CLOSE_SOCKET_DATA, data)

    def ssl_ctx_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_ssl_ctx_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that can change the TLS library's context before a TLS connection is made.

        It gets the easy handle and a pointer to the backend's own context, such as an OpenSSL `SSL_CTX`, so what it can do depends on the TLS backend; only OpenSSL, wolfSSL and mbedTLS call it. Return `Result.OK` to go on, or an error code to fail the connection.

        By default this option is not set and corresponds to `CURLOPT_SSL_CTX_FUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_ssl_ctx_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.SSL_CTX_FUNCTION](callback)

    def ssl_ctx_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `ssl_ctx_function` callback as its third argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_SSL_CTX_DATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSL_CTX_DATA, data)

    def prereq_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_prereq_callback) raises CurlError -> ref[origin] Self:
        """Set the callback called after a connection is made and before the request is sent.

        It gets the server's and the local IP address and port. Return `CURL_PREREQFUNC_OK` to send the request, or `CURL_PREREQFUNC_ABORT` to abort the transfer with `Result.ABORTED_BY_CALLBACK`.

        By default this option is not set and corresponds to `CURLOPT_PREREQFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_prereq_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.PREREQ_FUNCTION](callback)

    def prereq_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `prereq_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_PREREQDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.PREREQ_DATA, data)

    def resolver_start_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_resolver_start_callback) raises CurlError -> ref[origin] Self:
        """Set the callback called before each name resolution starts.

        It gets a pointer to the resolver's own state, which depends on the resolver backend. Return 0 to go on, or any other value to abort the transfer.

        By default this option is not set and corresponds to `CURLOPT_RESOLVER_START_FUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_resolver_start_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.RESOLVER_START_FUNCTION](callback)

    def resolver_start_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `resolver_start_function` callback as its third argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_RESOLVER_START_DATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RESOLVER_START_DATA, data)

    def trailer_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_trailer_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that supplies trailing headers for a chunked upload.

        libcurl calls it once, after the last chunk of an upload sent with `Transfer-Encoding: chunked`. It gets a pointer to an empty `curl_slist` pointer: append headers with `curl_slist_append`, and libcurl frees the list. Return `CURL_TRAILERFUNC_OK`, or `CURL_TRAILERFUNC_ABORT` to abort the transfer.

        By default this option is not set and corresponds to `CURLOPT_TRAILERFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_trailer_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.TRAILER_FUNCTION](callback)

    def trailer_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `trailer_function` callback as its second argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_TRAILERDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TRAILER_DATA, data)

    def hsts_read_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_hstsread_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that loads HSTS entries into libcurl's cache.

        libcurl calls it repeatedly when the transfer starts. Each call fills in one `curl_hstsentry` and returns `CURLSTS_OK`, or returns `CURLSTS_DONE` when there are no more, or `CURLSTS_FAIL`. HSTS must be on, see `hsts_ctrl`.

        By default this option is not set and corresponds to `CURLOPT_HSTSREADFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_hstsread_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.HSTS_READ_FUNCTION](callback)

    def hsts_read_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `hsts_read_function` callback as its third argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_HSTSREADDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HSTS_READ_DATA, data)

    def hsts_write_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_hstswrite_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that saves libcurl's HSTS cache.

        libcurl calls it once for each cached entry when the handle is closed, with a `curl_index` giving the entry's position and the total. Return `CURLSTS_OK` to go on, or `CURLSTS_DONE` or `CURLSTS_FAIL` to stop.

        By default this option is not set and corresponds to `CURLOPT_HSTSWRITEFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_hstswrite_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.HSTS_WRITE_FUNCTION](callback)

    def hsts_write_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `hsts_write_function` callback as its fourth argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_HSTSWRITEDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HSTS_WRITE_DATA, data)

    def header(
        mut self, var name: String, index: Int = 0, origin: HeaderOrigin = HeaderOrigin.HEADER
    ) raises HeaderError -> String:
        """Get one header from the last response of the most recent transfer.

        The name is matched case-insensitively. If a response sent the header several
        times, `index` picks which one. After redirects, the final response is used.

        Corresponds to `curl_easy_header`.

        Args:
            name: The header name, without the colon.
            index: Which occurrence to return, starting at 0.
            origin: Which kind of headers to search.

        Returns:
            The header value.

        Raises:
            HeaderError: If the header is not there, `index` is out of range, or libcurl
                fails; `HeaderError.result()` gives the `CurlHeaderResult`.
        """
        return self.inner.header(name^, index, origin)

    def headers(mut self, origin: HeaderOrigin = HeaderOrigin.HEADER) -> Dict[String, String]:
        """Get every header of the last response of the most recent transfer.

        After redirects, the final response's headers are returned. If a response sent
        a header several times, the dictionary keeps the last value.

        Corresponds to `curl_easy_nextheader`.

        Args:
            origin: Which kind of headers to return.

        Returns:
            A dictionary of header name-value pairs.
        """
        return self.inner.headers(origin)

    def get_scheme(mut self) raises InfoError -> String:
        """Get URL scheme used in transfer.

        Corresponds to `CURLINFO_SCHEME`.

        Returns:
            The URL scheme used in the transfer.

        Raises:
            InfoError: If libcurl fails to read it, or has no value for it.
        """
        return self.get_info(Info.SCHEME)

    def escape(mut self, var string: String) raises OutOfMemoryError -> String:
        """URL-encode the given string.

        This function returns a new string that is the URL-encoded version of
        the input string.

        By default this option is not set and corresponds to
        `curl_easy_escape`.

        Args:
            string: The string to URL-encode.

        Returns:
            The URL-encoded version of the input string.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate the encoded string.
        """
        return self.inner.escape(string)

    def ftp_port[origin: MutOrigin, //](ref[origin] self, var address: String) raises CurlError -> ref[origin] Self:
        """Use active FTP: send `PORT` (or `EPRT`) and let the server connect back to this address.

        Without this, libcurl uses passive FTP.

        By default this option is not set and corresponds to `CURLOPT_FTPPORT`.

        Args:
            address: Where to listen: an interface name, IP address or host name, optionally with `:port` or `:low-high`, or `-` for the default address.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_PORT, address.as_c_string_span())

    def append[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Append to the remote file when uploading instead of replacing it. Works for FTP and SFTP.

        By default this option is `false` and corresponds to `CURLOPT_APPEND`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.APPEND, _c_long_bool(enable))

    def dir_list_only[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """List only the names in a directory, without sizes or dates.

        For FTP this sends `NLST` instead of `LIST`; for SFTP and POP3 it has similar effects.

        By default this option is `false` and corresponds to `CURLOPT_DIRLISTONLY`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.DIR_LIST_ONLY, _c_long_bool(enable))

    def ftp_account[origin: MutOrigin, //](ref[origin] self, var account: String) raises CurlError -> ref[origin] Self:
        """Send this account information with `ACCT` when the server asks for it after the password.

        By default this option is not set and corresponds to `CURLOPT_FTP_ACCOUNT`.

        Args:
            account: The account information.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_ACCOUNT, account.as_c_string_span())

    def ftp_alternative_to_user[
        origin: MutOrigin, //
    ](ref[origin] self, var command: String) raises CurlError -> ref[origin] Self:
        """Send this command if `USER` and `PASS` fail.

        By default this option is not set and corresponds to `CURLOPT_FTP_ALTERNATIVE_TO_USER`.

        Args:
            command: The command to send, such as `SITE AUTH`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_ALTERNATIVE_TO_USER, command.as_c_string_span())

    def ftp_create_missing_dirs[
        origin: MutOrigin, //
    ](ref[origin] self, create: FTPCreateDirs) raises CurlError -> ref[origin] Self:
        """Create directories in the upload path that do not exist on the server. Works for FTP and SFTP.

        By default this is `FTPCreateDirs.none` and corresponds to `CURLOPT_FTP_CREATE_MISSING_DIRS`.

        Args:
            create: Whether to create missing directories.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_CREATE_MISSING_DIRS, create.code())

    def ftp_file_method[
        origin: MutOrigin, //
    ](ref[origin] self, method: FTPFileMethod) raises CurlError -> ref[origin] Self:
        """Choose how libcurl changes to the directory of the file in the URL.

        By default this is `FTPFileMethod.multi_cwd` and corresponds to `CURLOPT_FTP_FILEMETHOD`.

        Args:
            method: How to reach the file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_FILE_METHOD, method.code())

    def ftp_skip_pasv_ip[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Ignore the IP address in the server's `PASV` response and connect to the control connection's address.

        This helps with servers behind NAT that report their private address.

        By default this option is `true` and corresponds to `CURLOPT_FTP_SKIP_PASV_IP`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_SKIP_PASV_IP, _c_long_bool(enable))

    def ftp_ssl_ccc[origin: MutOrigin, //](ref[origin] self, ccc: FTPSSLCCC) raises CurlError -> ref[origin] Self:
        """Drop TLS on the FTP control connection after authenticating (`CCC`).

        Firewalls that need to read the control connection, for example to open ports for active FTP, need this.

        By default this is `FTPSSLCCC.none` and corresponds to `CURLOPT_FTP_SSL_CCC`.

        Args:
            ccc: Whether and how to send `CCC`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_SSL_CCC, ccc.code())

    def ftp_use_eprt[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Try `EPRT` (and `LPRT`) before `PORT` in active FTP.

        By default this option is `true` and corresponds to `CURLOPT_FTP_USE_EPRT`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_USE_EPRT, _c_long_bool(enable))

    def ftp_use_epsv[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Try `EPSV` before `PASV` in passive FTP.

        By default this option is `true` and corresponds to `CURLOPT_FTP_USE_EPSV`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_USE_EPSV, _c_long_bool(enable))

    def ftp_use_pret[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Send `PRET` before `PASV` or `EPSV`, which some servers (such as drftpd) need for passive transfers.

        By default this option is `false` and corresponds to `CURLOPT_FTP_USE_PRET`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_USE_PRET, _c_long_bool(enable))

    def ftp_ssl_auth[origin: MutOrigin, //](ref[origin] self, auth: FTPSSLAuth) raises CurlError -> ref[origin] Self:
        """Choose whether to ask the server for TLS with `AUTH SSL` or `AUTH TLS` first, when `use_ssl` asks for TLS.

        By default this is `FTPSSLAuth.default` and corresponds to `CURLOPT_FTPSSLAUTH`.

        Args:
            auth: Which `AUTH` command to try first.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.FTP_SSL_AUTH, auth.code())

    def use_ssl[origin: MutOrigin, //](ref[origin] self, level: UseSSL) raises CurlError -> ref[origin] Self:
        """Use TLS on protocols that start in clear text and upgrade, such as FTP, IMAP, POP3 and SMTP.

        URLs with an `ftps://`, `imaps://`, `pop3s://` or `smtps://` scheme use TLS from the start and do not need this.

        By default this is `UseSSL.none` and corresponds to `CURLOPT_USE_SSL`.

        Args:
            level: Whether TLS is required.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.USE_SSL, level.code())

    def accept_timeout[origin: MutOrigin, //](ref[origin] self, timeout_ms: Int) raises CurlError -> ref[origin] Self:
        """Set how long to wait for the server to connect back in active FTP (see `ftp_port`).

        By default this is 60 seconds and corresponds to `CURLOPT_ACCEPTTIMEOUT_MS`.

        Args:
            timeout_ms: The timeout in milliseconds.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.ACCEPT_TIMEOUT_MS, c_long(timeout_ms))

    def new_file_perms[origin: MutOrigin, //](ref[origin] self, mode: Int) raises CurlError -> ref[origin] Self:
        """Set the permissions of files created on the server. Works for SFTP, SCP and `file://`.

        By default this is `0o644` and corresponds to `CURLOPT_NEW_FILE_PERMS`.

        Args:
            mode: The permissions, such as `0o644`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NEW_FILE_PERMS, c_long(mode))

    def new_directory_perms[origin: MutOrigin, //](ref[origin] self, mode: Int) raises CurlError -> ref[origin] Self:
        """Set the permissions of directories created on the server by `ftp_create_missing_dirs`. Works for SFTP and `file://`.

        By default this is `0o755` and corresponds to `CURLOPT_NEW_DIRECTORY_PERMS`.

        Args:
            mode: The permissions, such as `0o755`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.NEW_DIRECTORY_PERMS, c_long(mode))

    def upload_flags[origin: MutOrigin, //](ref[origin] self, flags: UploadFlag) raises CurlError -> ref[origin] Self:
        """Set the IMAP flags of a message being uploaded, such as `UploadFlag.SEEN`.

        By default this is `UploadFlag.SEEN` and corresponds to `CURLOPT_UPLOAD_FLAGS`.

        Args:
            flags: The flags to set.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.UPLOAD_FLAGS, c_long(flags.bits))

    def mail_from[origin: MutOrigin, //](ref[origin] self, var address: String) raises CurlError -> ref[origin] Self:
        """Set the sender of an SMTP message, sent with `MAIL FROM`.

        By default a blank address is sent and corresponds to `CURLOPT_MAIL_FROM`.

        Args:
            address: The address, such as `<alice@example.com>`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAIL_FROM, address.as_c_string_span())

    def mail_auth[origin: MutOrigin, //](ref[origin] self, var address: String) raises CurlError -> ref[origin] Self:
        """Set the `AUTH` address sent with `MAIL FROM`, which tells an SMTP relay the original submitter.

        By default this option is not set and corresponds to `CURLOPT_MAIL_AUTH`.

        Args:
            address: The address, such as `<alice@example.com>`, or `<>`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAIL_AUTH, address.as_c_string_span())

    def mail_rcpt_allow_fails[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Send an SMTP message as long as at least one recipient is accepted.

        Without this, the transfer fails if any `RCPT TO` is rejected.

        By default this option is `false` and corresponds to `CURLOPT_MAIL_RCPT_ALLOWFAILS`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MAIL_RCPT_ALLOW_FAILS, _c_long_bool(enable))

    def login_options[
        origin: MutOrigin, //
    ](ref[origin] self, var options: String) raises CurlError -> ref[origin] Self:
        """Set protocol-specific login options, such as the SASL mechanism for IMAP, POP3 and SMTP.

        By default this option is not set and corresponds to `CURLOPT_LOGIN_OPTIONS`.

        Args:
            options: The options, such as `AUTH=PLAIN`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.LOGIN_OPTIONS, options.as_c_string_span())

    def sasl_authzid[
        origin: MutOrigin, //
    ](ref[origin] self, var identity: String) raises CurlError -> ref[origin] Self:
        """Set the SASL authorization identity: the user to act as, when it differs from the user who logs in.

        Only the `PLAIN` mechanism uses it.

        By default this option is not set and corresponds to `CURLOPT_SASL_AUTHZID`.

        Args:
            identity: The identity to act as.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SASL_AUTHZID, identity.as_c_string_span())

    def sasl_ir[origin: MutOrigin, //](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Send the SASL initial response in the first authentication message, which saves a round trip.

        By default this option is `false` and corresponds to `CURLOPT_SASL_IR`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SASL_IR, _c_long_bool(enable))

    def xoauth2_bearer[origin: MutOrigin, //](ref[origin] self, var token: String) raises CurlError -> ref[origin] Self:
        """Set the OAuth 2.0 bearer token.

        IMAP, POP3 and SMTP send it with the `XOAUTH2` or `OAUTHBEARER` SASL mechanism. HTTP sends it in an `Authorization: Bearer` header when `http_auth` includes `Auth.BEARER`.

        By default this option is not set and corresponds to `CURLOPT_XOAUTH2_BEARER`.

        Args:
            token: The token.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.XOAUTH2_BEARER, token.as_c_string_span())

    def ssh_auth_types[origin: MutOrigin, //](ref[origin] self, types: SSHAuth) raises CurlError -> ref[origin] Self:
        """Set which SSH authentication methods to allow.

        By default this is `SSHAuth.ANY` and corresponds to `CURLOPT_SSH_AUTH_TYPES`.

        Args:
            types: The methods to allow.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_AUTH_TYPES, c_long(types.bits))

    def ssh_public_key_file[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Set the public key file for SSH public key authentication.

        By default libcurl derives the public key from the private key and corresponds to `CURLOPT_SSH_PUBLIC_KEYFILE`.

        Args:
            path: The path of the key file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_PUBLIC_KEYFILE, path)

    def ssh_private_key_file[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Set the private key file for SSH public key authentication. Set its passphrase with `key_password`.

        By default libcurl uses `~/.ssh/id_rsa` or `~/.ssh/id_dsa` and corresponds to `CURLOPT_SSH_PRIVATE_KEYFILE`.

        Args:
            path: The path of the key file.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_PRIVATE_KEYFILE, path)

    def ssh_known_hosts[origin: MutOrigin, //](ref[origin] self, path: Path) raises CurlError -> ref[origin] Self:
        """Check the server's host key against this known hosts file.

        Use `ssh_key_function` to decide what happens when the key is missing or does not match.

        By default this option is not set and corresponds to `CURLOPT_SSH_KNOWNHOSTS`.

        Args:
            path: The path of the file, in OpenSSH format.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_KNOWNHOSTS, path)

    def ssh_host_public_key_md5[
        origin: MutOrigin, //
    ](ref[origin] self, var md5: String) raises CurlError -> ref[origin] Self:
        """Accept the server only if its host key has this MD5 checksum.

        By default this option is not set and corresponds to `CURLOPT_SSH_HOST_PUBLIC_KEY_MD5`.

        Args:
            md5: The 32 hexadecimal digits of the key's MD5 checksum.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_HOST_PUBLIC_KEY_MD5, md5.as_c_string_span())

    def ssh_host_public_key_sha256[
        origin: MutOrigin, //
    ](ref[origin] self, var sha256: String) raises CurlError -> ref[origin] Self:
        """Accept the server only if its host key has this SHA-256 fingerprint.

        By default this option is not set and corresponds to `CURLOPT_SSH_HOST_PUBLIC_KEY_SHA256`.

        Args:
            sha256: The base64 SHA-256 fingerprint of the key.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_HOST_PUBLIC_KEY_SHA256, sha256.as_c_string_span())

    def ssh_compression[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Ask the server to compress the SSH connection.

        By default this option is `false` and corresponds to `CURLOPT_SSH_COMPRESSION`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_COMPRESSION, _c_long_bool(enable))

    def ssh_key_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_sshkeycallback) raises CurlError -> ref[origin] Self:
        """Set the callback that decides whether to accept the server's host key, used with `ssh_known_hosts`.

        It gets the key from the known hosts file (if any), the key the server sent, and how they compare (`CURLKHMATCH_*`), and returns a `CURLKHSTAT_*` value.

        By default this option is not set and corresponds to `CURLOPT_SSH_KEYFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_sshkeycallback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.SSH_KEY_FUNCTION](callback)

    def ssh_key_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `ssh_key_function` callback as its last argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_SSH_KEYDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_KEY_DATA, data)

    def ssh_host_key_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_sshhostkeycallback) raises CurlError -> ref[origin] Self:
        """Set the callback that checks the server's host key, instead of the known hosts file.

        It gets the key type (`CURLKHTYPE_*`) and the raw key, and returns `CURLKHMATCH_OK` to accept it.

        By default this option is not set and corresponds to `CURLOPT_SSH_HOSTKEYFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_sshhostkeycallback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.SSH_HOST_KEY_FUNCTION](callback)

    def ssh_host_key_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `ssh_host_key_function` callback as its first argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_SSH_HOSTKEYDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.SSH_HOST_KEY_DATA, data)

    def rtsp_request[
        origin: MutOrigin, //
    ](ref[origin] self, request: RTSPRequest) raises CurlError -> ref[origin] Self:
        """Set the RTSP request to send.

        By default this is `RTSPRequest.options` and corresponds to `CURLOPT_RTSP_REQUEST`.

        Args:
            request: The request to send.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RTSP_REQUEST, request.code())

    def rtsp_session_id[
        origin: MutOrigin, //
    ](ref[origin] self, var session_id: String) raises CurlError -> ref[origin] Self:
        """Set the RTSP session ID to send.

        libcurl takes the ID from the server's `SETUP` response on its own, so this is only needed to resume a session.

        By default this option is not set and corresponds to `CURLOPT_RTSP_SESSION_ID`.

        Args:
            session_id: The session ID.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RTSP_SESSION_ID, session_id.as_c_string_span())

    def rtsp_stream_uri[origin: MutOrigin, //](ref[origin] self, var uri: String) raises CurlError -> ref[origin] Self:
        """Set the stream URI to send in RTSP requests, when it differs from the URL.

        By default this is `*` and corresponds to `CURLOPT_RTSP_STREAM_URI`.

        Args:
            uri: The URI, or `*`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RTSP_STREAM_URI, uri.as_c_string_span())

    def rtsp_transport[
        origin: MutOrigin, //
    ](ref[origin] self, var transport: String) raises CurlError -> ref[origin] Self:
        """Set the `Transport:` header for an RTSP `SETUP` request.

        By default this option is not set and corresponds to `CURLOPT_RTSP_TRANSPORT`.

        Args:
            transport: The transport, such as `RTP/AVP;unicast;client_port=4588-4589`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RTSP_TRANSPORT, transport.as_c_string_span())

    def rtsp_client_cseq[origin: MutOrigin, //](ref[origin] self, cseq: Int) raises CurlError -> ref[origin] Self:
        """Set the `CSeq` number for the next RTSP request libcurl sends.

        By default this is 0 and corresponds to `CURLOPT_RTSP_CLIENT_CSEQ`.

        Args:
            cseq: The sequence number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RTSP_CLIENT_CSEQ, c_long(cseq))

    def rtsp_server_cseq[origin: MutOrigin, //](ref[origin] self, cseq: Int) raises CurlError -> ref[origin] Self:
        """Set the `CSeq` number to expect in the next request from the server, for `RTSPRequest.receive`.

        By default this is 0 and corresponds to `CURLOPT_RTSP_SERVER_CSEQ`.

        Args:
            cseq: The sequence number.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.RTSP_SERVER_CSEQ, c_long(cseq))

    def interleave_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_write_callback) raises CurlError -> ref[origin] Self:
        """Set the callback that receives RTP data interleaved on the RTSP connection.

        It works like `write_function`: it gets each RTP packet, including its `$` channel header, and returns the number of bytes it handled.

        By default the data goes to the write callback and corresponds to `CURLOPT_INTERLEAVEFUNCTION`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_write_callback`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_callback[Option.INTERLEAVE_FUNCTION](callback)

    def interleave_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises CurlError -> ref[origin] Self:
        """Set the pointer passed to the `interleave_function` callback as its last argument.

        libcurl only passes it on, so it must stay valid while the handle can call the callback.

        By default this is a null pointer and corresponds to `CURLOPT_INTERLEAVEDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.INTERLEAVE_DATA, data)

    def tftp_block_size[origin: MutOrigin, //](ref[origin] self, size: Int) raises CurlError -> ref[origin] Self:
        """Ask the TFTP server for this block size. libcurl falls back to 512 bytes if the server does not agree.

        By default this is 512 and corresponds to `CURLOPT_TFTP_BLKSIZE`.

        Args:
            size: The block size in bytes, from 8 to 65464.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TFTP_BLK_SIZE, c_long(size))

    def tftp_no_options[
        origin: MutOrigin, //
    ](ref[origin] self, *, enable: Bool = True) raises CurlError -> ref[origin] Self:
        """Leave TFTP options, such as the block size and transfer size, out of read and write requests.

        Some TFTP servers do not support them.

        By default this option is `false` and corresponds to `CURLOPT_TFTP_NO_OPTIONS`.

        Args:
            enable: Whether to enable this option.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.TFTP_NO_OPTIONS, _c_long_bool(enable))

    def ws_options[origin: MutOrigin, //](ref[origin] self, options: WSOption) raises CurlError -> ref[origin] Self:
        """Set WebSocket options, for `ws://` and `wss://` URLs.

        By default no options are set and corresponds to `CURLOPT_WS_OPTIONS`.

        Args:
            options: The options to set.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.WS_OPTIONS, c_long(options.bits))

    def mime_options[origin: MutOrigin, //](ref[origin] self, options: MimeOption) raises CurlError -> ref[origin] Self:
        """Set options for building `multipart/form-data` bodies with `mime_post`.

        By default no options are set and corresponds to `CURLOPT_MIME_OPTIONS`.

        Args:
            options: The options to set.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.MIME_OPTIONS, c_long(options.bits))

    def httpsig_algorithm[
        origin: MutOrigin, //
    ](ref[origin] self, algorithm: HTTPSigAlgorithm) raises CurlError -> ref[origin] Self:
        """Sign HTTP requests (RFC 9421 message signatures) with this algorithm.

        Set the key with `httpsig_key` and its ID with `httpsig_key_id`, and include `Auth.HTTPSIG` in `http_auth`.

        Only libcurl releases with HTTP message signature support know this option; older ones raise `Result.UNKNOWN_OPTION`.

        By default this is `HTTPSigAlgorithm.none` and corresponds to `CURLOPT_HTTPSIG_ALGORITHM`.

        Args:
            algorithm: The algorithm.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTPSIG_ALGORITHM, algorithm.code())

    def httpsig_key[origin: MutOrigin, //](ref[origin] self, var key: String) raises CurlError -> ref[origin] Self:
        """Set the key used to sign HTTP messages.

        Only libcurl releases with HTTP message signature support know this option; older ones raise `Result.UNKNOWN_OPTION`.

        By default this option is not set and corresponds to `CURLOPT_HTTPSIG_KEY`.

        Args:
            key: The key.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTPSIG_KEY, key.as_c_string_span())

    def httpsig_key_id[
        origin: MutOrigin, //
    ](ref[origin] self, var key_id: String) raises CurlError -> ref[origin] Self:
        """Set the identifier of the signing key, sent in the `Signature-Input` header.

        Only libcurl releases with HTTP message signature support know this option; older ones raise `Result.UNKNOWN_OPTION`.

        By default this option is not set and corresponds to `CURLOPT_HTTPSIG_KEYID`.

        Args:
            key_id: The key's identifier.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTPSIG_KEY_ID, key_id.as_c_string_span())

    def httpsig_headers[
        origin: MutOrigin, //
    ](ref[origin] self, var components: String) raises CurlError -> ref[origin] Self:
        """Set which headers and other message components the signature covers.

        Only libcurl releases with HTTP message signature support know this option; older ones raise `Result.UNKNOWN_OPTION`.

        By default this option is not set and corresponds to `CURLOPT_HTTPSIG_HEADERS`.

        Args:
            components: The components, separated by spaces, such as `@method @authority @path content-digest`.

        Returns:
            A reference to this handle, for chaining.

        Raises:
            CurlError: If libcurl rejects the option.
        """
        return self.set_option(Option.HTTPSIG_HEADERS, components.as_c_string_span())
