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
    CURLPX_BAD_ADDRESS_TYPE,
    CURLPX_BAD_VERSION,
    CURLPX_CLOSED,
    CURLPX_GSSAPI,
    CURLPX_GSSAPI_PERMSG,
    CURLPX_GSSAPI_PROTECTION,
    CURLPX_IDENTD,
    CURLPX_IDENTD_DIFFER,
    CURLPX_LONG_HOSTNAME,
    CURLPX_LONG_PASSWD,
    CURLPX_LONG_USER,
    CURLPX_NO_AUTH,
    CURLPX_OK,
    CURLPX_RECV_ADDRESS,
    CURLPX_RECV_AUTH,
    CURLPX_RECV_CONNECT,
    CURLPX_RECV_REQACK,
    CURLPX_REPLY_ADDRESS_TYPE_NOT_SUPPORTED,
    CURLPX_REPLY_COMMAND_NOT_SUPPORTED,
    CURLPX_REPLY_CONNECTION_REFUSED,
    CURLPX_REPLY_GENERAL_SERVER_FAILURE,
    CURLPX_REPLY_HOST_UNREACHABLE,
    CURLPX_REPLY_NETWORK_UNREACHABLE,
    CURLPX_REPLY_NOT_ALLOWED,
    CURLPX_REPLY_TTL_EXPIRED,
    CURLPX_REPLY_UNASSIGNED,
    CURLPX_REQUEST_FAILED,
    CURLPX_RESOLVE_HOST,
    CURLPX_SEND_AUTH,
    CURLPX_SEND_CONNECT,
    CURLPX_SEND_REQUEST,
    CURLPX_UNKNOWN_FAIL,
    CURLPX_UNKNOWN_MODE,
    CURLPX_USER_REJECTED,
)
from std.ffi import c_long


enum IpResolve(Equatable, ImplicitlyCopyable, Writable):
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


enum ProxyType(Equatable, ImplicitlyCopyable, Writable):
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


enum Netrc(Equatable, ImplicitlyCopyable, Writable):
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


enum ProxyError(Equatable, ImplicitlyCopyable, Writable):
    """Why a proxy handshake failed, from `Easy.proxy_error()` (`CURLINFO_PROXY_ERROR`)."""

    case ok
    """No proxy error."""

    case bad_address_type
    """The SOCKS proxy sent an address type libcurl does not know."""

    case bad_version
    """The SOCKS proxy replied with the wrong protocol version."""

    case closed
    """The proxy closed the connection."""

    case gssapi
    """GSS-API authentication with the SOCKS proxy failed."""

    case gssapi_permsg
    """GSS-API per-message protection with the SOCKS proxy failed."""

    case gssapi_protection
    """GSS-API protection level negotiation with the SOCKS proxy failed."""

    case identd
    """The SOCKS4 proxy could not reach the client's identd."""

    case identd_differ
    """The SOCKS4 proxy's identd check returned a different user."""

    case long_hostname
    """The host name is too long for the SOCKS protocol."""

    case long_passwd
    """The password is too long for the SOCKS protocol."""

    case long_user
    """The user name is too long for the SOCKS protocol."""

    case no_auth
    """The SOCKS proxy accepts none of the offered authentication methods."""

    case recv_address
    """Receiving the address from the SOCKS proxy failed."""

    case recv_auth
    """Receiving the authentication reply from the SOCKS proxy failed."""

    case recv_connect
    """Receiving the connect reply from the SOCKS proxy failed."""

    case recv_reqack
    """Receiving the request acknowledgement from the SOCKS proxy failed."""

    case reply_address_type_not_supported
    """The SOCKS5 proxy does not support the address type."""

    case reply_command_not_supported
    """The SOCKS5 proxy does not support the command."""

    case reply_connection_refused
    """The SOCKS5 proxy reports the target refused the connection."""

    case reply_general_server_failure
    """The SOCKS5 proxy reports a general server failure."""

    case reply_host_unreachable
    """The SOCKS5 proxy reports the host is unreachable."""

    case reply_network_unreachable
    """The SOCKS5 proxy reports the network is unreachable."""

    case reply_not_allowed
    """The SOCKS5 proxy's rules do not allow the connection."""

    case reply_ttl_expired
    """The SOCKS5 proxy reports the TTL expired."""

    case reply_unassigned
    """The SOCKS5 proxy replied with an unassigned error code."""

    case request_failed
    """The SOCKS4 proxy rejected or failed the request."""

    case resolve_host
    """The host name could not be resolved for the SOCKS proxy."""

    case send_auth
    """Sending authentication to the SOCKS proxy failed."""

    case send_connect
    """Sending the connect request to the SOCKS proxy failed."""

    case send_request
    """Sending the request to the SOCKS proxy failed."""

    case unknown_fail
    """The SOCKS proxy failed for an unknown reason."""

    case unknown_mode
    """The proxy mode is unknown."""

    case user_rejected
    """The SOCKS proxy rejected the user name or password."""

    @staticmethod
    def from_code(code: c_long) -> Optional[Self]:
        """Converts a `CURLproxycode` returned by libcurl.

        Args:
            code: The code from `CURLINFO_PROXY_ERROR`.

        Returns:
            The matching case, or `None` for a code this version of mojo_curl does not know.
        """
        if code == c_long(CURLPX_OK):
            return Self.ok
        if code == c_long(CURLPX_BAD_ADDRESS_TYPE):
            return Self.bad_address_type
        if code == c_long(CURLPX_BAD_VERSION):
            return Self.bad_version
        if code == c_long(CURLPX_CLOSED):
            return Self.closed
        if code == c_long(CURLPX_GSSAPI):
            return Self.gssapi
        if code == c_long(CURLPX_GSSAPI_PERMSG):
            return Self.gssapi_permsg
        if code == c_long(CURLPX_GSSAPI_PROTECTION):
            return Self.gssapi_protection
        if code == c_long(CURLPX_IDENTD):
            return Self.identd
        if code == c_long(CURLPX_IDENTD_DIFFER):
            return Self.identd_differ
        if code == c_long(CURLPX_LONG_HOSTNAME):
            return Self.long_hostname
        if code == c_long(CURLPX_LONG_PASSWD):
            return Self.long_passwd
        if code == c_long(CURLPX_LONG_USER):
            return Self.long_user
        if code == c_long(CURLPX_NO_AUTH):
            return Self.no_auth
        if code == c_long(CURLPX_RECV_ADDRESS):
            return Self.recv_address
        if code == c_long(CURLPX_RECV_AUTH):
            return Self.recv_auth
        if code == c_long(CURLPX_RECV_CONNECT):
            return Self.recv_connect
        if code == c_long(CURLPX_RECV_REQACK):
            return Self.recv_reqack
        if code == c_long(CURLPX_REPLY_ADDRESS_TYPE_NOT_SUPPORTED):
            return Self.reply_address_type_not_supported
        if code == c_long(CURLPX_REPLY_COMMAND_NOT_SUPPORTED):
            return Self.reply_command_not_supported
        if code == c_long(CURLPX_REPLY_CONNECTION_REFUSED):
            return Self.reply_connection_refused
        if code == c_long(CURLPX_REPLY_GENERAL_SERVER_FAILURE):
            return Self.reply_general_server_failure
        if code == c_long(CURLPX_REPLY_HOST_UNREACHABLE):
            return Self.reply_host_unreachable
        if code == c_long(CURLPX_REPLY_NETWORK_UNREACHABLE):
            return Self.reply_network_unreachable
        if code == c_long(CURLPX_REPLY_NOT_ALLOWED):
            return Self.reply_not_allowed
        if code == c_long(CURLPX_REPLY_TTL_EXPIRED):
            return Self.reply_ttl_expired
        if code == c_long(CURLPX_REPLY_UNASSIGNED):
            return Self.reply_unassigned
        if code == c_long(CURLPX_REQUEST_FAILED):
            return Self.request_failed
        if code == c_long(CURLPX_RESOLVE_HOST):
            return Self.resolve_host
        if code == c_long(CURLPX_SEND_AUTH):
            return Self.send_auth
        if code == c_long(CURLPX_SEND_CONNECT):
            return Self.send_connect
        if code == c_long(CURLPX_SEND_REQUEST):
            return Self.send_request
        if code == c_long(CURLPX_UNKNOWN_FAIL):
            return Self.unknown_fail
        if code == c_long(CURLPX_UNKNOWN_MODE):
            return Self.unknown_mode
        if code == c_long(CURLPX_USER_REJECTED):
            return Self.user_rejected
        return None

    def code(self) -> c_long:
        """Returns the raw `CURLPX_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .ok:
                return c_long(CURLPX_OK)
            case .bad_address_type:
                return c_long(CURLPX_BAD_ADDRESS_TYPE)
            case .bad_version:
                return c_long(CURLPX_BAD_VERSION)
            case .closed:
                return c_long(CURLPX_CLOSED)
            case .gssapi:
                return c_long(CURLPX_GSSAPI)
            case .gssapi_permsg:
                return c_long(CURLPX_GSSAPI_PERMSG)
            case .gssapi_protection:
                return c_long(CURLPX_GSSAPI_PROTECTION)
            case .identd:
                return c_long(CURLPX_IDENTD)
            case .identd_differ:
                return c_long(CURLPX_IDENTD_DIFFER)
            case .long_hostname:
                return c_long(CURLPX_LONG_HOSTNAME)
            case .long_passwd:
                return c_long(CURLPX_LONG_PASSWD)
            case .long_user:
                return c_long(CURLPX_LONG_USER)
            case .no_auth:
                return c_long(CURLPX_NO_AUTH)
            case .recv_address:
                return c_long(CURLPX_RECV_ADDRESS)
            case .recv_auth:
                return c_long(CURLPX_RECV_AUTH)
            case .recv_connect:
                return c_long(CURLPX_RECV_CONNECT)
            case .recv_reqack:
                return c_long(CURLPX_RECV_REQACK)
            case .reply_address_type_not_supported:
                return c_long(CURLPX_REPLY_ADDRESS_TYPE_NOT_SUPPORTED)
            case .reply_command_not_supported:
                return c_long(CURLPX_REPLY_COMMAND_NOT_SUPPORTED)
            case .reply_connection_refused:
                return c_long(CURLPX_REPLY_CONNECTION_REFUSED)
            case .reply_general_server_failure:
                return c_long(CURLPX_REPLY_GENERAL_SERVER_FAILURE)
            case .reply_host_unreachable:
                return c_long(CURLPX_REPLY_HOST_UNREACHABLE)
            case .reply_network_unreachable:
                return c_long(CURLPX_REPLY_NETWORK_UNREACHABLE)
            case .reply_not_allowed:
                return c_long(CURLPX_REPLY_NOT_ALLOWED)
            case .reply_ttl_expired:
                return c_long(CURLPX_REPLY_TTL_EXPIRED)
            case .reply_unassigned:
                return c_long(CURLPX_REPLY_UNASSIGNED)
            case .request_failed:
                return c_long(CURLPX_REQUEST_FAILED)
            case .resolve_host:
                return c_long(CURLPX_RESOLVE_HOST)
            case .send_auth:
                return c_long(CURLPX_SEND_AUTH)
            case .send_connect:
                return c_long(CURLPX_SEND_CONNECT)
            case .send_request:
                return c_long(CURLPX_SEND_REQUEST)
            case .unknown_fail:
                return c_long(CURLPX_UNKNOWN_FAIL)
            case .unknown_mode:
                return c_long(CURLPX_UNKNOWN_MODE)
            case .user_rejected:
                return c_long(CURLPX_USER_REJECTED)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .ok:
                writer.write("CURLPX_OK")
            case .bad_address_type:
                writer.write("CURLPX_BAD_ADDRESS_TYPE")
            case .bad_version:
                writer.write("CURLPX_BAD_VERSION")
            case .closed:
                writer.write("CURLPX_CLOSED")
            case .gssapi:
                writer.write("CURLPX_GSSAPI")
            case .gssapi_permsg:
                writer.write("CURLPX_GSSAPI_PERMSG")
            case .gssapi_protection:
                writer.write("CURLPX_GSSAPI_PROTECTION")
            case .identd:
                writer.write("CURLPX_IDENTD")
            case .identd_differ:
                writer.write("CURLPX_IDENTD_DIFFER")
            case .long_hostname:
                writer.write("CURLPX_LONG_HOSTNAME")
            case .long_passwd:
                writer.write("CURLPX_LONG_PASSWD")
            case .long_user:
                writer.write("CURLPX_LONG_USER")
            case .no_auth:
                writer.write("CURLPX_NO_AUTH")
            case .recv_address:
                writer.write("CURLPX_RECV_ADDRESS")
            case .recv_auth:
                writer.write("CURLPX_RECV_AUTH")
            case .recv_connect:
                writer.write("CURLPX_RECV_CONNECT")
            case .recv_reqack:
                writer.write("CURLPX_RECV_REQACK")
            case .reply_address_type_not_supported:
                writer.write("CURLPX_REPLY_ADDRESS_TYPE_NOT_SUPPORTED")
            case .reply_command_not_supported:
                writer.write("CURLPX_REPLY_COMMAND_NOT_SUPPORTED")
            case .reply_connection_refused:
                writer.write("CURLPX_REPLY_CONNECTION_REFUSED")
            case .reply_general_server_failure:
                writer.write("CURLPX_REPLY_GENERAL_SERVER_FAILURE")
            case .reply_host_unreachable:
                writer.write("CURLPX_REPLY_HOST_UNREACHABLE")
            case .reply_network_unreachable:
                writer.write("CURLPX_REPLY_NETWORK_UNREACHABLE")
            case .reply_not_allowed:
                writer.write("CURLPX_REPLY_NOT_ALLOWED")
            case .reply_ttl_expired:
                writer.write("CURLPX_REPLY_TTL_EXPIRED")
            case .reply_unassigned:
                writer.write("CURLPX_REPLY_UNASSIGNED")
            case .request_failed:
                writer.write("CURLPX_REQUEST_FAILED")
            case .resolve_host:
                writer.write("CURLPX_RESOLVE_HOST")
            case .send_auth:
                writer.write("CURLPX_SEND_AUTH")
            case .send_connect:
                writer.write("CURLPX_SEND_CONNECT")
            case .send_request:
                writer.write("CURLPX_SEND_REQUEST")
            case .unknown_fail:
                writer.write("CURLPX_UNKNOWN_FAIL")
            case .unknown_mode:
                writer.write("CURLPX_UNKNOWN_MODE")
            case .user_rejected:
                writer.write("CURLPX_USER_REJECTED")
