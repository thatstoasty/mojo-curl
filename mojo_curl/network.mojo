"""Connection settings: IP version, proxy type, and `.netrc` use."""

from mojo_curl.curl.types import (
    CURL_IPRESOLVE_V4,
    CURL_IPRESOLVE_V6,
    CURL_IPRESOLVE_WHATEVER,
    CURL_NETRC_IGNORED,
    CURL_NETRC_OPTIONAL,
    CURL_NETRC_REQUIRED,
    CURLPROXY_HTTP,
    CURLPROXY_HTTP_1_0,
    CURLPROXY_HTTPS,
    CURLPROXY_HTTPS2,
    CURLPROXY_HTTPS3,
    CURLPROXY_SOCKS4,
    CURLPROXY_SOCKS4A,
    CURLPROXY_SOCKS5,
    CURLPROXY_SOCKS5_HOSTNAME,
)
from std.ffi import c_long


__enum IpResolve(Equatable, ImplicitlyCopyable, Writable):
    """IP versions for `Easy.ip_resolve()` (`CURLOPT_IPRESOLVE`)."""

    case any
    """Use IPv4 or IPv6 addresses, whichever the host resolves to."""

    case v4
    """Use IPv4 addresses only."""

    case v6
    """Use IPv6 addresses only."""

    def code(self) -> c_long:
        """Returns the raw `CURL_IPRESOLVE_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .any:
                return c_long(CURL_IPRESOLVE_WHATEVER)
            case .v4:
                return c_long(CURL_IPRESOLVE_V4)
            case .v6:
                return c_long(CURL_IPRESOLVE_V6)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .any:
                writer.write("CURL_IPRESOLVE_WHATEVER")
            case .v4:
                writer.write("CURL_IPRESOLVE_V4")
            case .v6:
                writer.write("CURL_IPRESOLVE_V6")


__enum ProxyType(Equatable, ImplicitlyCopyable, Writable):
    """Proxy protocols for `Easy.proxy_type()` (`CURLOPT_PROXYTYPE`)."""

    case http
    """HTTP proxy, using HTTP/1.1 `CONNECT`."""

    case http_1_0
    """HTTP proxy, using HTTP/1.0 `CONNECT`."""

    case https
    """HTTPS proxy, using HTTP/1."""

    case https2
    """HTTPS proxy, attempting HTTP/2."""

    case socks4
    """SOCKS4 proxy."""

    case socks5
    """SOCKS5 proxy; libcurl resolves the host name."""

    case socks4a
    """SOCKS4a proxy; the proxy resolves the host name."""

    case socks5_hostname
    """SOCKS5 proxy; the proxy resolves the host name."""

    case https3
    """HTTPS proxy, attempting HTTP/3."""

    def code(self) -> c_long:
        """Returns the raw `CURLPROXY_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .http:
                return c_long(CURLPROXY_HTTP)
            case .http_1_0:
                return c_long(CURLPROXY_HTTP_1_0)
            case .https:
                return c_long(CURLPROXY_HTTPS)
            case .https2:
                return c_long(CURLPROXY_HTTPS2)
            case .socks4:
                return c_long(CURLPROXY_SOCKS4)
            case .socks5:
                return c_long(CURLPROXY_SOCKS5)
            case .socks4a:
                return c_long(CURLPROXY_SOCKS4A)
            case .socks5_hostname:
                return c_long(CURLPROXY_SOCKS5_HOSTNAME)
            case .https3:
                return c_long(CURLPROXY_HTTPS3)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .http:
                writer.write("CURLPROXY_HTTP")
            case .http_1_0:
                writer.write("CURLPROXY_HTTP_1_0")
            case .https:
                writer.write("CURLPROXY_HTTPS")
            case .https2:
                writer.write("CURLPROXY_HTTPS2")
            case .socks4:
                writer.write("CURLPROXY_SOCKS4")
            case .socks5:
                writer.write("CURLPROXY_SOCKS5")
            case .socks4a:
                writer.write("CURLPROXY_SOCKS4A")
            case .socks5_hostname:
                writer.write("CURLPROXY_SOCKS5_HOSTNAME")
            case .https3:
                writer.write("CURLPROXY_HTTPS3")


__enum Netrc(Equatable, ImplicitlyCopyable, Writable):
    """`.netrc` handling for `Easy.netrc()` (`CURLOPT_NETRC`)."""

    case ignored
    """Never read `.netrc`."""

    case optional
    """Read `.netrc`, but prefer credentials in the URL."""

    case required
    """Use `.netrc` and ignore credentials in the URL."""

    def code(self) -> c_long:
        """Returns the raw `CURL_NETRC_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .ignored:
                return c_long(CURL_NETRC_IGNORED)
            case .optional:
                return c_long(CURL_NETRC_OPTIONAL)
            case .required:
                return c_long(CURL_NETRC_REQUIRED)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .ignored:
                writer.write("CURL_NETRC_IGNORED")
            case .optional:
                writer.write("CURL_NETRC_OPTIONAL")
            case .required:
                writer.write("CURL_NETRC_REQUIRED")
