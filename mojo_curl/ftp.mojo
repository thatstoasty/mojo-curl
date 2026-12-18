"""FTP settings: TLS negotiation and how libcurl reaches files."""

from mojo_curl.curl.types import (
    CURLFTP_CREATE_DIR,
    CURLFTP_CREATE_DIR_NONE,
    CURLFTP_CREATE_DIR_RETRY,
    CURLFTPAUTH_DEFAULT,
    CURLFTPAUTH_SSL,
    CURLFTPAUTH_TLS,
    CURLFTPMETHOD_DEFAULT,
    CURLFTPMETHOD_MULTICWD,
    CURLFTPMETHOD_NOCWD,
    CURLFTPMETHOD_SINGLECWD,
    CURLFTPSSL_CCC_ACTIVE,
    CURLFTPSSL_CCC_NONE,
    CURLFTPSSL_CCC_PASSIVE,
)
from std.ffi import c_long


enum FTPSSLAuth(Equatable, ImplicitlyCopyable, Writable):
    """Which FTP `AUTH` command to try first, for `Easy.ftp_ssl_auth()` (`CURLOPT_FTPSSLAUTH`)."""

    case default
    """Let libcurl decide."""

    case ssl
    """Try `AUTH SSL` first, then `AUTH TLS`."""

    case tls
    """Try `AUTH TLS` first, then `AUTH SSL`."""

    def code(self) -> c_long:
        """Returns the raw `CURLFTPAUTH_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .default:
                return c_long(CURLFTPAUTH_DEFAULT)
            case .ssl:
                return c_long(CURLFTPAUTH_SSL)
            case .tls:
                return c_long(CURLFTPAUTH_TLS)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .default:
                writer.write("CURLFTPAUTH_DEFAULT")
            case .ssl:
                writer.write("CURLFTPAUTH_SSL")
            case .tls:
                writer.write("CURLFTPAUTH_TLS")


enum FTPFileMethod(Equatable, ImplicitlyCopyable, Writable):
    """How libcurl reaches a file on an FTP server, for `Easy.ftp_file_method()` (`CURLOPT_FTP_FILEMETHOD`)."""

    case default
    """Let libcurl decide; currently the same as `multi_cwd`."""

    case multi_cwd
    """Send one `CWD` for each directory in the path."""

    case no_cwd
    """Send no `CWD`; use the full path in each command."""

    case single_cwd
    """Send one `CWD` with the whole directory path."""

    def code(self) -> c_long:
        """Returns the raw `CURLFTPMETHOD_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .default:
                return c_long(CURLFTPMETHOD_DEFAULT)
            case .multi_cwd:
                return c_long(CURLFTPMETHOD_MULTICWD)
            case .no_cwd:
                return c_long(CURLFTPMETHOD_NOCWD)
            case .single_cwd:
                return c_long(CURLFTPMETHOD_SINGLECWD)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .default:
                writer.write("CURLFTPMETHOD_DEFAULT")
            case .multi_cwd:
                writer.write("CURLFTPMETHOD_MULTICWD")
            case .no_cwd:
                writer.write("CURLFTPMETHOD_NOCWD")
            case .single_cwd:
                writer.write("CURLFTPMETHOD_SINGLECWD")


enum FTPSSLCCC(Equatable, ImplicitlyCopyable, Writable):
    """Whether to drop TLS on the FTP control connection after authenticating, for `Easy.ftp_ssl_ccc()` (`CURLOPT_FTP_SSL_CCC`).
    """

    case none
    """Do not send `CCC`."""

    case passive
    """Send `CCC` and let the server start the TLS shutdown."""

    case active
    """Send `CCC` and start the TLS shutdown."""

    def code(self) -> c_long:
        """Returns the raw `CURLFTPSSL_CCC_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURLFTPSSL_CCC_NONE)
            case .passive:
                return c_long(CURLFTPSSL_CCC_PASSIVE)
            case .active:
                return c_long(CURLFTPSSL_CCC_ACTIVE)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURLFTPSSL_CCC_NONE")
            case .passive:
                writer.write("CURLFTPSSL_CCC_PASSIVE")
            case .active:
                writer.write("CURLFTPSSL_CCC_ACTIVE")


enum FTPCreateDirs(Equatable, ImplicitlyCopyable, Writable):
    """Whether to create missing directories on an FTP or SFTP upload, for `Easy.ftp_create_missing_dirs()` (`CURLOPT_FTP_CREATE_MISSING_DIRS`).
    """

    case none
    """Do not create missing directories; the upload fails."""

    case create
    """Create a missing directory, then change into it. Works for FTP and SFTP."""

    case create_retry
    """As `create`, and retry changing into it if creating it fails, in case another client created it at the same time. FTP only."""

    def code(self) -> c_long:
        """Returns the raw `CURLFTP_CREATE_DIR*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURLFTP_CREATE_DIR_NONE)
            case .create:
                return c_long(CURLFTP_CREATE_DIR)
            case .create_retry:
                return c_long(CURLFTP_CREATE_DIR_RETRY)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURLFTP_CREATE_DIR_NONE")
            case .create:
                writer.write("CURLFTP_CREATE_DIR")
            case .create_retry:
                writer.write("CURLFTP_CREATE_DIR_RETRY")
