from mojo_curl.curl.functions import (
    curl_easy_cleanup,
    curl_easy_escape,
    curl_easy_getinfo,
    curl_easy_header,
    curl_easy_init,
    curl_easy_nextheader,
    curl_easy_perform,
    curl_easy_reset,
    curl_easy_setopt,
    curl_easy_setopt_callback,
    curl_easy_strerror,
    curl_easy_upkeep,
    curl_free,
    curl_mime_init,
)
from mojo_curl.curl.types import (
    CURL_BLOB_COPY,
    CURL_ERROR_SIZE,
    CURLHE_OK,
    MutExternalPointer,
    curl_blob,
    curl_header,
    curl_mime,
)
from mojo_curl.error import CurlError, EasyInitError, HeaderError, InfoError, InfoUnavailableError, OutOfMemoryError
from mojo_curl.header import HeaderOrigin
from mojo_curl.info import Info
from mojo_curl.list import CurlList
from mojo_curl.option import Option
from mojo_curl.result import Result
from std.collections.string.string import CStringSpan
from std.ffi import c_char, c_int, c_long, c_size_t

from mojo_curl.curl import CURL


struct InnerEasy(
    not Deinitable else "The easy handle must be explicitly destroyed by calling `close()` to free resources."
):
    """Represents a libcurl easy handle, which is used to perform individual transfers."""

    var easy: CURL
    """Internal external pointer to the libcurl easy handle."""
    var _error_buffer: List[c_char]
    """The buffer libcurl writes its detailed error messages into (`CURLOPT_ERRORBUFFER`).

    The list's storage stays at the same address when the handle moves, so libcurl can keep
    pointing at it.
    """

    def __init__(out self) raises EasyInitError:
        guard case .some(easy) = curl_easy_init() else:
            raise EasyInitError()
        self.easy = easy
        self._error_buffer = List[c_char](length=Int(CURL_ERROR_SIZE), fill=0)
        self._use_error_buffer()

    def close(deinit self):
        # Free the handle before the buffer it writes into.
        curl_easy_cleanup(self.easy)
        _ = self._error_buffer^

    def _use_error_buffer(mut self):
        # This option only stores the pointer, so it cannot fail.
        var buffer = self._error_buffer.unsafe_ptr().unsafe_bitcast[NoneType]().unsafe_origin_cast[MutUntrackedOrigin]()
        _ = curl_easy_setopt(self.unsafe_ptr(), Option.ERROR_BUFFER.value, Optional(buffer))

    def error_detail(self) -> String:
        """Returns libcurl's detailed message for the last failure, or an empty string if it wrote none."""
        return String(CStringSpan(unsafe_from_ptr=self._error_buffer.unsafe_ptr()))

    def _clear_error_detail(mut self):
        # Zero the bytes but keep the length: libcurl keeps writing into this storage.
        Span(self._error_buffer).fill(0)

    def unsafe_ptr[
        origin: Origin, address_space: AddressSpace, //
    ](ref[origin, address_space] self) -> Pointer[NoneType, origin, address_space=address_space]:
        """Retrieves a pointer to the underlying memory.

        Parameters:
            origin: The origin of the `InnerEasy`.
            address_space: The `AddressSpace` of the `InnerEasy`.

        Returns:
            The pointer to the underlying memory.
        """
        return (
            self.easy.unsafe_mut_cast[origin.mut]()
            .unsafe_origin_cast[origin]()
            .unsafe_address_space_cast[address_space]()
        )

    def set_option(mut self, option: Option, parameter: CStringSpan) -> Result:
        return curl_easy_setopt(self.unsafe_ptr(), option.value, parameter.ptr())

    def set_option(mut self, option: Option, parameter: Span[UInt8, _]) -> Result:
        return curl_easy_setopt(self.unsafe_ptr(), option.value, parameter.unsafe_ptr().unsafe_bitcast[NoneType]())

    def set_option_blob(mut self, option: Option, blob: Span[UInt8, _]) -> Result:
        # A `*_BLOB` option takes a `struct curl_blob *`, not the bytes. With `CURL_BLOB_COPY`
        # libcurl copies the bytes during the call, so the struct can live on the stack.
        var data = blob.unsafe_ptr().unsafe_bitcast[NoneType]().unsafe_mut_cast[True]()
        var c_blob = curl_blob(data, c_size_t(len(blob)), CURL_BLOB_COPY)
        return curl_easy_setopt(self.unsafe_ptr(), option.value, Pointer(to=c_blob).unsafe_bitcast[NoneType]())

    def set_option(mut self, option: Option, parameter: c_long) -> Result:
        return curl_easy_setopt(self.unsafe_ptr(), option.value, parameter)

    def set_option(mut self, option: Option, parameter: Optional[Pointer[NoneType, _]]) -> Result:
        return curl_easy_setopt(self.unsafe_ptr(), option.value, parameter)

    def set_callback[F: RegisterPassable](mut self, option: Option, callback: F) -> Result:
        return curl_easy_setopt_callback(self.unsafe_ptr(), option.value, callback)

    def new_mime(mut self) -> Optional[MutExternalPointer[curl_mime]]:
        return curl_mime_init(self.unsafe_ptr())

    def get_info(mut self, info: Info) raises InfoError -> CStringSpan[ImmUntrackedOrigin]:
        # Data is filled by data owned curl and must not be freed by the caller (this library) :)
        var data: Optional[MutExternalPointer[c_char]] = None
        var result = curl_easy_getinfo(self.unsafe_ptr(), info.value, Pointer(to=data))
        if result != 0:
            raise InfoError(CurlError(result))

        guard case .some(ptr) = data else:
            raise InfoError(InfoUnavailableError(info))

        return CStringSpan(unsafe_from_ptr=ptr)

    def get_info_long(mut self, info: Info) raises CurlError -> c_long:
        var data: c_long = 0
        var result = curl_easy_getinfo(self.unsafe_ptr(), info.value, Pointer(to=data))
        if result != 0:
            raise CurlError(result)

        return data

    def get_info_socket(mut self, info: Info) raises CurlError -> c_int:
        # libcurl writes a `curl_socket_t`, an `int`, not a `long`.
        var data: c_int = -1
        var result = curl_easy_getinfo(self.unsafe_ptr(), info.value, Pointer(to=data))
        if result != 0:
            raise CurlError(result)

        return data

    def get_info_float(mut self, info: Info) raises CurlError -> Float64:
        var data: Float64 = 0
        var result = curl_easy_getinfo(self.unsafe_ptr(), info.value, Pointer(to=data))
        if result != 0:
            raise CurlError(result)

        return data

    def get_info_ptr(mut self, info: Info) raises InfoError -> MutExternalPointer[NoneType]:
        var data: Optional[MutExternalPointer[NoneType]] = None
        var result = curl_easy_getinfo(self.unsafe_ptr(), info.value, Pointer(to=data))
        if result != 0:
            raise InfoError(CurlError(result))

        guard case .some(ptr) = data else:
            raise InfoError(InfoUnavailableError(info))

        return ptr

    def get_info_curl_slist(mut self, info: Info) raises CurlError -> CurlList:
        var list = CurlList()
        var result = curl_easy_getinfo(self.unsafe_ptr(), info.value, Pointer(to=list.data))
        if result != 0:
            list^.free()
            raise CurlError(result)

        return list^

    def perform(mut self) -> Result:
        self._clear_error_detail()
        return curl_easy_perform(self.unsafe_ptr())

    def reset(mut self):
        curl_easy_reset(self.unsafe_ptr())
        # `curl_easy_reset` forgets the error buffer too.
        self._clear_error_detail()
        self._use_error_buffer()

    def upkeep(mut self) -> Result:
        self._clear_error_detail()
        return curl_easy_upkeep(self.unsafe_ptr())

    def describe_error(self, code: Result) -> CStringSpan[ImmUntrackedOrigin]:
        return CStringSpan(unsafe_from_ptr=curl_easy_strerror(code.value))

    def header(mut self, var name: String, index: Int, origin: HeaderOrigin) raises HeaderError -> String:
        var found: Optional[MutExternalPointer[curl_header]] = None
        # Request -1 selects the last request, as in `headers`.
        var code = curl_easy_header(
            self.unsafe_ptr(), name.as_c_string_span().ptr(), c_size_t(index), origin.value, -1, Pointer(to=found)
        )
        if code != CURLHE_OK:
            raise HeaderError(name^, code)
        guard case .some(h) = found else:
            raise HeaderError(name^, code)
        # libcurl owns the header; copy the value before the next call reuses it.
        return String(unsafe_from_utf8_ptr=h[].value)

    def headers(mut self, origin: HeaderOrigin) -> Dict[String, String]:
        var headers = Dict[String, String]()
        var prev: Optional[MutExternalPointer[curl_header]] = None

        while True:
            # Request -1 selects the last request in the transfer, so redirected
            # transfers return the final response's headers rather than the first hop's.
            var h = curl_easy_nextheader(self.unsafe_ptr(), origin.value, -1, prev)
            if not h:
                break
            prev = h
            headers[String(unsafe_from_utf8_ptr=h.value()[].name)] = String(unsafe_from_utf8_ptr=h.value()[].value)

        return headers^

    def escape(mut self, mut string: String) raises OutOfMemoryError -> String:
        # Pass the length so embedded NUL bytes are encoded instead of ending the string.
        var length = c_int(string.byte_length())
        guard case .some(data) = curl_easy_escape(self.unsafe_ptr(), string.as_c_string_span().ptr(), length) else:
            raise OutOfMemoryError("curl_easy_escape")

        # libcurl allocated the result; copy it, then hand it back to libcurl to free.
        var escaped = String(unsafe_from_utf8_ptr=data)
        curl_free(data.unsafe_bitcast[NoneType]())
        return escaped^
