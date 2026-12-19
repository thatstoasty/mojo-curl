"""Errors raised by mojo_curl."""

from mojo_curl.curl.functions import curl_easy_strerror
from mojo_curl.curl.types import CURLHcode
from mojo_curl.header import CurlHeaderResult
from mojo_curl.info import Info
from mojo_curl.result import Result
from std.collections.string.string import CStringSpan


struct CurlError(Copyable, Writable):
    """A libcurl call failed with a `CURLcode`."""

    var code: Result
    """The `CURLcode` libcurl returned."""
    var detail: String
    """The detailed message libcurl wrote for this failure, such as which host could not be resolved.

    Empty when libcurl gave none: only failed transfers (`Easy.perform`) and `Easy.upkeep` have one.
    """

    def __init__(out self, code: Result, var detail: String = ""):
        """Creates an error for a failed libcurl call.

        Args:
            code: The `CURLcode` libcurl returned.
            detail: The detailed message libcurl wrote, if any.
        """
        self.code = code
        self.detail = detail^

    def write_to(self, mut writer: Some[Writer]):
        """Writes the code and libcurl's description of it, then the detailed message if there is one.

        Args:
            writer: The writer to write to.
        """
        writer.write(
            "CurlError(", self.code.value, "): ", CStringSpan(unsafe_from_ptr=curl_easy_strerror(self.code.value))
        )
        if self.detail:
            writer.write(": ", self.detail)


@fieldwise_init
struct InfoUnavailableError(Copyable, Writable):
    """No value is available from libcurl for a piece of transfer information.

    For example, `Easy.redirect_url()` when the response was not a redirect, or
    `Easy.content_type()` when the server sent no `Content-Type`.
    """

    var info: Info
    """The `CURLINFO` that has no value."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes which information is unavailable.

        Args:
            writer: The writer to write to.
        """
        writer.write("InfoUnavailableError: libcurl has no value for CURLINFO ", self.info.value)


union InfoError(Copyable, Writable):
    """Why transfer information could not be read."""

    case curl(CurlError)
    """`curl_easy_getinfo` failed."""

    case unavailable(InfoUnavailableError)
    """The call succeeded, but libcurl has no value for it."""

    @implicit
    def __init__(out self, var error: CurlError):
        """Wraps a `CurlError`.

        Args:
            error: The error to wrap.
        """
        self = Self.curl(error^)

    @implicit
    def __init__(out self, var error: InfoUnavailableError):
        """Wraps an `InfoUnavailableError`.

        Args:
            error: The error to wrap.
        """
        self = Self.unavailable(error^)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the underlying error.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .curl(e):
                writer.write(e)
            case .unavailable(e):
                writer.write(e)


union TransferError(Copyable, Writable):
    """Why a transfer run with `Easy.perform_with` failed."""

    case curl(CurlError)
    """libcurl reported a failure."""

    case callback(Error)
    """The callback raised this error, which aborted the transfer."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the underlying error.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .curl(e):
                writer.write(e)
            case .callback(e):
                writer.write(e)


@fieldwise_init
struct EasyInitError(Copyable, Writable):
    """`curl_easy_init` could not create an easy handle.

    libcurl only fails here when it runs out of memory or its global initialization failed.
    """

    def write_to(self, mut writer: Some[Writer]):
        """Writes the error.

        Args:
            writer: The writer to write to.
        """
        writer.write("EasyInitError: libcurl could not create an easy handle")


@fieldwise_init
struct OutOfMemoryError(Copyable, Writable):
    """A libcurl function could not allocate memory."""

    var operation: StaticString
    """The libcurl function that failed, e.g. `"curl_slist_append"`."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes which function ran out of memory.

        Args:
            writer: The writer to write to.
        """
        writer.write("OutOfMemoryError: ", self.operation, " could not allocate memory")


@fieldwise_init
struct HeaderError(Copyable, Writable):
    """`curl_easy_header` could not return the requested header."""

    var name: String
    """The header name that was requested."""
    var code: CURLHcode
    """The `CURLHcode` libcurl returned."""

    def result(self) -> Optional[CurlHeaderResult]:
        """Returns why the lookup failed.

        `CurlHeaderResult.missing` means the response has no header with that name, and
        `CurlHeaderResult.bad_index` means it has fewer headers with that name than `index + 1`.

        Returns:
            The matching `CurlHeaderResult`, or `None` for a code this version of mojo_curl does not know.
        """
        return CurlHeaderResult.from_code(self.code)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the header name and the libcurl result code.

        Args:
            writer: The writer to write to.
        """
        writer.write("HeaderError: could not get header `", self.name, "`: ")
        if case .some(result) = self.result():
            writer.write(result)
        else:
            writer.write("CURLHcode ", self.code)
