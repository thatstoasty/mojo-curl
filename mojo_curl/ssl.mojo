"""SSL/TLS version settings."""

from mojo_curl.curl.types import (
    CURL_SSLVERSION_DEFAULT,
    CURL_SSLVERSION_SSLv2,
    CURL_SSLVERSION_SSLv3,
    CURL_SSLVERSION_TLSv1,
    CURL_SSLVERSION_TLSv1_0,
    CURL_SSLVERSION_TLSv1_1,
    CURL_SSLVERSION_TLSv1_2,
    CURL_SSLVERSION_TLSv1_3,
)
from std.ffi import c_long


__enum SSLVersion(Equatable, ImplicitlyCopyable, Writable):
    """TLS/SSL versions for `Easy.ssl_version()` and `Easy.ssl_min_max_version()` (`CURLOPT_SSLVERSION`)."""

    case default
    """Use libcurl's default minimum version."""

    case tlsv1
    """TLS 1.0 or later."""

    case sslv2
    """SSL 2. Insecure, and refused by modern TLS libraries."""

    case sslv3
    """SSL 3. Insecure, and refused by modern TLS libraries."""

    case tlsv1_0
    """TLS 1.0."""

    case tlsv1_1
    """TLS 1.1."""

    case tlsv1_2
    """TLS 1.2."""

    case tlsv1_3
    """TLS 1.3."""

    def code(self) -> c_long:
        """Returns the raw `CURL_SSLVERSION_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .default:
                return c_long(CURL_SSLVERSION_DEFAULT)
            case .tlsv1:
                return c_long(CURL_SSLVERSION_TLSv1)
            case .sslv2:
                return c_long(CURL_SSLVERSION_SSLv2)
            case .sslv3:
                return c_long(CURL_SSLVERSION_SSLv3)
            case .tlsv1_0:
                return c_long(CURL_SSLVERSION_TLSv1_0)
            case .tlsv1_1:
                return c_long(CURL_SSLVERSION_TLSv1_1)
            case .tlsv1_2:
                return c_long(CURL_SSLVERSION_TLSv1_2)
            case .tlsv1_3:
                return c_long(CURL_SSLVERSION_TLSv1_3)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .default:
                writer.write("CURL_SSLVERSION_DEFAULT")
            case .tlsv1:
                writer.write("CURL_SSLVERSION_TLSv1")
            case .sslv2:
                writer.write("CURL_SSLVERSION_SSLv2")
            case .sslv3:
                writer.write("CURL_SSLVERSION_SSLv3")
            case .tlsv1_0:
                writer.write("CURL_SSLVERSION_TLSv1_0")
            case .tlsv1_1:
                writer.write("CURL_SSLVERSION_TLSv1_1")
            case .tlsv1_2:
                writer.write("CURL_SSLVERSION_TLSv1_2")
            case .tlsv1_3:
                writer.write("CURL_SSLVERSION_TLSv1_3")
