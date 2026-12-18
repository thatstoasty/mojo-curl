"""HTTP protocol version and time-condition settings."""

from mojo_curl._bitflags import _FlagWriter
from mojo_curl.curl.types import (
    CURL_HTTP_VERSION_1_0,
    CURL_HTTP_VERSION_1_1,
    CURL_HTTP_VERSION_2_0,
    CURL_HTTP_VERSION_2_PRIOR_KNOWLEDGE,
    CURL_HTTP_VERSION_2TLS,
    CURL_HTTP_VERSION_3,
    CURL_HTTP_VERSION_3ONLY,
    CURL_HTTP_VERSION_NONE,
    CURL_TIMECOND_IFMODSINCE,
    CURL_TIMECOND_IFUNMODSINCE,
    CURL_TIMECOND_LASTMOD,
    CURL_TIMECOND_NONE,
    CURLALTSVC_H1,
    CURLALTSVC_H2,
    CURLALTSVC_H3,
    CURLALTSVC_READONLYFILE,
    CURLHEADER_SEPARATE,
    CURLHEADER_UNIFIED,
    CURLHSTS_ENABLE,
    CURLHSTS_READONLYFILE,
    CURLWS_NOAUTOPONG,
    CURLWS_RAW_MODE,
)
from std.ffi import c_long


enum HTTPVersion(Equatable, ImplicitlyCopyable, Writable):
    """HTTP versions for `Easy.http_version()` (`CURLOPT_HTTP_VERSION`)."""

    case none
    """Let libcurl choose the HTTP version."""

    case v1_0
    """Use HTTP/1.0."""

    case v1_1
    """Use HTTP/1.1."""

    case v2_0
    """Attempt HTTP/2, falling back to HTTP/1.1."""

    case v2_tls
    """Attempt HTTP/2 over TLS (HTTPS) only; use HTTP/1.1 for plain HTTP."""

    case v2_prior_knowledge
    """Use HTTP/2 without an HTTP/1.1 upgrade."""

    case v3
    """Attempt HTTP/3, falling back to HTTP/2 or HTTP/1.1."""

    case v3_only
    """Use HTTP/3 only, failing if the server does not support it."""

    @staticmethod
    def from_code(code: c_long) -> Optional[Self]:
        """Converts a `CURL_HTTP_VERSION_*` value, such as the one `CURLINFO_HTTP_VERSION` returns.

        Args:
            code: The value.

        Returns:
            The matching case, or `None` for a value this version of mojo_curl does not know.
        """
        for version in [
            Self.none,
            Self.v1_0,
            Self.v1_1,
            Self.v2_0,
            Self.v2_tls,
            Self.v2_prior_knowledge,
            Self.v3,
            Self.v3_only,
        ]:
            if version.code() == code:
                return version
        return None

    def code(self) -> c_long:
        """Returns the raw `CURL_HTTP_VERSION_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURL_HTTP_VERSION_NONE)
            case .v1_0:
                return c_long(CURL_HTTP_VERSION_1_0)
            case .v1_1:
                return c_long(CURL_HTTP_VERSION_1_1)
            case .v2_0:
                return c_long(CURL_HTTP_VERSION_2_0)
            case .v2_tls:
                return c_long(CURL_HTTP_VERSION_2TLS)
            case .v2_prior_knowledge:
                return c_long(CURL_HTTP_VERSION_2_PRIOR_KNOWLEDGE)
            case .v3:
                return c_long(CURL_HTTP_VERSION_3)
            case .v3_only:
                return c_long(CURL_HTTP_VERSION_3ONLY)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURL_HTTP_VERSION_NONE")
            case .v1_0:
                writer.write("CURL_HTTP_VERSION_1_0")
            case .v1_1:
                writer.write("CURL_HTTP_VERSION_1_1")
            case .v2_0:
                writer.write("CURL_HTTP_VERSION_2_0")
            case .v2_tls:
                writer.write("CURL_HTTP_VERSION_2TLS")
            case .v2_prior_knowledge:
                writer.write("CURL_HTTP_VERSION_2_PRIOR_KNOWLEDGE")
            case .v3:
                writer.write("CURL_HTTP_VERSION_3")
            case .v3_only:
                writer.write("CURL_HTTP_VERSION_3ONLY")


enum TimeCondition(Equatable, ImplicitlyCopyable, Writable):
    """Conditions for `Easy.time_condition()` (`CURLOPT_TIMECONDITION`)."""

    case none
    """No time condition."""

    case if_modified_since
    """Transfer only if the resource was modified after `time_value`."""

    case if_unmodified_since
    """Transfer only if the resource was not modified after `time_value`."""

    case last_modified
    """Transfer only if the resource was last modified at `time_value`."""

    def code(self) -> c_long:
        """Returns the raw `CURL_TIMECOND_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURL_TIMECOND_NONE)
            case .if_modified_since:
                return c_long(CURL_TIMECOND_IFMODSINCE)
            case .if_unmodified_since:
                return c_long(CURL_TIMECOND_IFUNMODSINCE)
            case .last_modified:
                return c_long(CURL_TIMECOND_LASTMOD)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURL_TIMECOND_NONE")
            case .if_modified_since:
                writer.write("CURL_TIMECOND_IFMODSINCE")
            case .if_unmodified_since:
                writer.write("CURL_TIMECOND_IFUNMODSINCE")
            case .last_modified:
                writer.write("CURL_TIMECOND_LASTMOD")


enum HeaderOption(Equatable, ImplicitlyCopyable, Writable):
    """Where `http_headers` are sent when using a proxy, for `Easy.header_opt()` (`CURLOPT_HEADEROPT`)."""

    case unified
    """Send `http_headers` to both the server and the proxy."""

    case separate
    """Send `http_headers` to the server only; the proxy gets `CURLOPT_PROXYHEADER`."""

    def code(self) -> c_long:
        """Returns the raw `CURLHEADER_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .unified:
                return c_long(CURLHEADER_UNIFIED)
            case .separate:
                return c_long(CURLHEADER_SEPARATE)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .unified:
                writer.write("CURLHEADER_UNIFIED")
            case .separate:
                writer.write("CURLHEADER_SEPARATE")


@fieldwise_init
struct AltSvcControl(Equatable, TrivialRegisterPassable, Writable):
    """How libcurl uses `Alt-Svc` headers, for `Easy.alt_svc_ctrl()` (`CURLOPT_ALTSVC_CTRL`).

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_long
    """The raw bits passed to libcurl."""

    comptime READ_ONLY_FILE = Self(CURLALTSVC_READONLYFILE)
    """Read the `Alt-Svc` cache file, but do not write it."""
    comptime H1 = Self(CURLALTSVC_H1)
    """Accept alternative services that use HTTP/1.1."""
    comptime H2 = Self(CURLALTSVC_H2)
    """Accept alternative services that use HTTP/2."""
    comptime H3 = Self(CURLALTSVC_H3)
    """Accept alternative services that use HTTP/3."""

    def __eq__(self, other: Self) -> Bool:
        """Whether both hold the same bits.

        Args:
            other: The flags to compare with.

        Returns:
            True if the bits are equal.
        """
        return self.bits == other.bits

    def __or__(self, other: Self) -> Self:
        """Combine two sets of flags.

        Args:
            other: The flags to add.

        Returns:
            The flags set in either.
        """
        return Self(self.bits | other.bits)

    def __and__(self, other: Self) -> Self:
        """Keep the flags set in both.

        Args:
            other: The flags to keep.

        Returns:
            The flags set in both.
        """
        return Self(self.bits & other.bits)

    def __contains__(self, other: Self) -> Bool:
        """Whether every flag in `other` is set here.

        Args:
            other: The flags to look for.

        Returns:
            True if all of `other`'s bits are set.
        """
        return (self.bits & other.bits) == other.bits

    def write_to(self, mut writer: Some[Writer]):
        """Writes the set flags as libcurl constant names joined by ` | `.

        Args:
            writer: The writer to write to.
        """
        var flags = _FlagWriter(UInt64(self.bits))
        flags.write(writer, UInt64(CURLALTSVC_READONLYFILE), "CURLALTSVC_READONLYFILE")
        flags.write(writer, UInt64(CURLALTSVC_H1), "CURLALTSVC_H1")
        flags.write(writer, UInt64(CURLALTSVC_H2), "CURLALTSVC_H2")
        flags.write(writer, UInt64(CURLALTSVC_H3), "CURLALTSVC_H3")
        flags.finish(writer, "0")


@fieldwise_init
struct HSTSControl(Equatable, TrivialRegisterPassable, Writable):
    """HSTS (HTTP Strict Transport Security) settings, for `Easy.hsts_ctrl()` (`CURLOPT_HSTS_CTRL`).

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_long
    """The raw bits passed to libcurl."""

    comptime ENABLE = Self(CURLHSTS_ENABLE)
    """Enable HSTS: switch `http://` URLs to `https://` for hosts that asked for it."""
    comptime READ_ONLY_FILE = Self(CURLHSTS_READONLYFILE)
    """Read the HSTS cache file, but do not write it."""

    def __eq__(self, other: Self) -> Bool:
        """Whether both hold the same bits.

        Args:
            other: The flags to compare with.

        Returns:
            True if the bits are equal.
        """
        return self.bits == other.bits

    def __or__(self, other: Self) -> Self:
        """Combine two sets of flags.

        Args:
            other: The flags to add.

        Returns:
            The flags set in either.
        """
        return Self(self.bits | other.bits)

    def __and__(self, other: Self) -> Self:
        """Keep the flags set in both.

        Args:
            other: The flags to keep.

        Returns:
            The flags set in both.
        """
        return Self(self.bits & other.bits)

    def __contains__(self, other: Self) -> Bool:
        """Whether every flag in `other` is set here.

        Args:
            other: The flags to look for.

        Returns:
            True if all of `other`'s bits are set.
        """
        return (self.bits & other.bits) == other.bits

    def write_to(self, mut writer: Some[Writer]):
        """Writes the set flags as libcurl constant names joined by ` | `.

        Args:
            writer: The writer to write to.
        """
        var flags = _FlagWriter(UInt64(self.bits))
        flags.write(writer, UInt64(CURLHSTS_ENABLE), "CURLHSTS_ENABLE")
        flags.write(writer, UInt64(CURLHSTS_READONLYFILE), "CURLHSTS_READONLYFILE")
        flags.finish(writer, "0")


@fieldwise_init
struct WSOption(Equatable, TrivialRegisterPassable, Writable):
    """WebSocket settings, for `Easy.ws_options()` (`CURLOPT_WS_OPTIONS`).

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_long
    """The raw bits passed to libcurl."""

    comptime RAW_MODE = Self(CURLWS_RAW_MODE)
    """Pass WebSocket data through without framing it."""
    comptime NO_AUTO_PONG = Self(CURLWS_NOAUTOPONG)
    """Do not answer `PING` frames automatically."""

    def __eq__(self, other: Self) -> Bool:
        """Whether both hold the same bits.

        Args:
            other: The flags to compare with.

        Returns:
            True if the bits are equal.
        """
        return self.bits == other.bits

    def __or__(self, other: Self) -> Self:
        """Combine two sets of flags.

        Args:
            other: The flags to add.

        Returns:
            The flags set in either.
        """
        return Self(self.bits | other.bits)

    def __and__(self, other: Self) -> Self:
        """Keep the flags set in both.

        Args:
            other: The flags to keep.

        Returns:
            The flags set in both.
        """
        return Self(self.bits & other.bits)

    def __contains__(self, other: Self) -> Bool:
        """Whether every flag in `other` is set here.

        Args:
            other: The flags to look for.

        Returns:
            True if all of `other`'s bits are set.
        """
        return (self.bits & other.bits) == other.bits

    def write_to(self, mut writer: Some[Writer]):
        """Writes the set flags as libcurl constant names joined by ` | `.

        Args:
            writer: The writer to write to.
        """
        var flags = _FlagWriter(UInt64(self.bits))
        flags.write(writer, UInt64(CURLWS_RAW_MODE), "CURLWS_RAW_MODE")
        flags.write(writer, UInt64(CURLWS_NOAUTOPONG), "CURLWS_NOAUTOPONG")
        flags.finish(writer, "0")
