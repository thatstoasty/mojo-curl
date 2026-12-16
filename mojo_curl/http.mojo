"""HTTP protocol version and time-condition settings."""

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
)
from std.ffi import c_long


__enum HTTPVersion(Equatable, ImplicitlyCopyable, Writable):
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


__enum TimeCondition(Equatable, ImplicitlyCopyable, Writable):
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
