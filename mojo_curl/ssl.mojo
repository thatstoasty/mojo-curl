"""SSL/TLS version settings."""

from mojo_curl.curl.types import (
    CURL_SSLVERSION_DEFAULT,
    CURLUSESSL_ALL,
    CURLUSESSL_CONTROL,
    CURLUSESSL_NONE,
    CURLUSESSL_TRY,
    CURL_SSLVERSION_SSLv2,
    CURL_SSLVERSION_SSLv3,
    CURL_SSLVERSION_TLSv1,
    CURL_SSLVERSION_TLSv1_0,
    CURL_SSLVERSION_TLSv1_1,
    CURL_SSLVERSION_TLSv1_2,
    CURL_SSLVERSION_TLSv1_3,
)
from std.ffi import c_long


enum SSLVersion(Equatable, ImplicitlyCopyable, Writable):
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


enum UseSSL(Equatable, ImplicitlyCopyable, Writable):
    """Whether to use TLS for FTP, IMAP, POP3 and SMTP, for `Easy.use_ssl()` (`CURLOPT_USE_SSL`)."""

    case none
    """Do not use TLS."""

    case attempt
    """Try TLS, and go on without it if the server does not support it."""

    case control
    """Use TLS for the control connection, or fail."""

    case all
    """Use TLS for all communication, or fail."""

    def code(self) -> c_long:
        """Returns the raw `CURLUSESSL_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURLUSESSL_NONE)
            case .attempt:
                return c_long(CURLUSESSL_TRY)
            case .control:
                return c_long(CURLUSESSL_CONTROL)
            case .all:
                return c_long(CURLUSESSL_ALL)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURLUSESSL_NONE")
            case .attempt:
                writer.write("CURLUSESSL_TRY")
            case .control:
                writer.write("CURLUSESSL_CONTROL")
            case .all:
                writer.write("CURLUSESSL_ALL")
