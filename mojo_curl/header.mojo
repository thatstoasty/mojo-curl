"""CURL header information and origin bits."""

from mojo_curl.curl.types import (
    CURLHE_BAD_ARGUMENT,
    CURLHE_BADINDEX,
    CURLHE_MISSING,
    CURLHE_NOHEADERS,
    CURLHE_NOREQUEST,
    CURLHE_NOT_BUILT_IN,
    CURLHE_OK,
    CURLHE_OUT_OF_MEMORY,
    CURLHcode,
)
from std.ffi import c_uint


struct HeaderOrigin(TrivialRegisterPassable):
    """CURLH origin bits."""

    var value: c_uint
    """[CURLH] Header origin bits for `curl_easy_nextheader`."""

    comptime HEADER: Self = (1 << 0)
    """[CURLH_HEADER] Plain server header."""
    comptime TRAILER: Self = (1 << 1)
    """[CURLH_TRAILER] Trailers."""
    comptime CONNECT: Self = (1 << 2)
    """[CURLH_CONNECT] Connect response headers."""
    comptime _1XX: Self = (1 << 3)
    """[CURLH_1XX] 1xx headers."""
    comptime PSEUDO: Self = (1 << 4)
    """[CURLH_PSEUDO] Pseudo headers."""

    @implicit
    def __init__(out self, value: Int):
        """Implicit conversion from Int.

        Args:
            value: The integer value to convert to HeaderOrigin.
        """
        self.value = c_uint(value)


enum CurlHeaderResult(Equatable, ImplicitlyCopyable, Writable):
    """Result codes of `curl_easy_header` (`CURLHcode`)."""

    case ok
    """The header was found."""

    case bad_index
    """The header exists, but not with this index."""

    case missing
    """No such header exists."""

    case no_headers
    """No headers at all exist (yet)."""

    case no_request
    """No request with this number was used."""

    case out_of_memory
    """Out of memory while processing."""

    case bad_argument
    """A function argument was not okay."""

    case not_built_in
    """The header API was disabled in the build."""

    def code(self) -> CURLHcode:
        """Returns the raw `CURLHE_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .ok:
                return CURLHcode(CURLHE_OK)
            case .bad_index:
                return CURLHcode(CURLHE_BADINDEX)
            case .missing:
                return CURLHcode(CURLHE_MISSING)
            case .no_headers:
                return CURLHcode(CURLHE_NOHEADERS)
            case .no_request:
                return CURLHcode(CURLHE_NOREQUEST)
            case .out_of_memory:
                return CURLHcode(CURLHE_OUT_OF_MEMORY)
            case .bad_argument:
                return CURLHcode(CURLHE_BAD_ARGUMENT)
            case .not_built_in:
                return CURLHcode(CURLHE_NOT_BUILT_IN)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .ok:
                writer.write("CURLHE_OK")
            case .bad_index:
                writer.write("CURLHE_BADINDEX")
            case .missing:
                writer.write("CURLHE_MISSING")
            case .no_headers:
                writer.write("CURLHE_NOHEADERS")
            case .no_request:
                writer.write("CURLHE_NOREQUEST")
            case .out_of_memory:
                writer.write("CURLHE_OUT_OF_MEMORY")
            case .bad_argument:
                writer.write("CURLHE_BAD_ARGUMENT")
            case .not_built_in:
                writer.write("CURLHE_NOT_BUILT_IN")

    @staticmethod
    def from_code(code: CURLHcode) -> Optional[Self]:
        """Converts a `CURLHcode` returned by libcurl.

        Args:
            code: The code `curl_easy_header` returned.

        Returns:
            The matching case, or `None` for a code this version of mojo_curl does not know.
        """
        if code == CURLHE_OK:
            return Self.ok
        elif code == CURLHE_BADINDEX:
            return Self.bad_index
        elif code == CURLHE_MISSING:
            return Self.missing
        elif code == CURLHE_NOHEADERS:
            return Self.no_headers
        elif code == CURLHE_NOREQUEST:
            return Self.no_request
        elif code == CURLHE_OUT_OF_MEMORY:
            return Self.out_of_memory
        elif code == CURLHE_BAD_ARGUMENT:
            return Self.bad_argument
        elif code == CURLHE_NOT_BUILT_IN:
            return Self.not_built_in
        else:
            return None
