"""Authentication methods for HTTP, proxies, SSH and GSS-API."""

from mojo_curl._bitflags import _FlagWriter
from mojo_curl.curl.types import (
    CURLAUTH_ANY,
    CURLAUTH_ANYSAFE,
    CURLAUTH_AWS_SIGV4,
    CURLAUTH_BASIC,
    CURLAUTH_BEARER,
    CURLAUTH_DIGEST,
    CURLAUTH_DIGEST_IE,
    CURLAUTH_HTTPSIG,
    CURLAUTH_NEGOTIATE,
    CURLAUTH_NONE,
    CURLAUTH_NTLM,
    CURLAUTH_ONLY,
    CURLGSSAPI_DELEGATION_FLAG,
    CURLGSSAPI_DELEGATION_NONE,
    CURLGSSAPI_DELEGATION_POLICY_FLAG,
    CURLHTTPSIG_ED25519,
    CURLHTTPSIG_HMAC_SHA256,
    CURLHTTPSIG_NONE,
    CURLSSH_AUTH_AGENT,
    CURLSSH_AUTH_ANY,
    CURLSSH_AUTH_DEFAULT,
    CURLSSH_AUTH_GSSAPI,
    CURLSSH_AUTH_HOST,
    CURLSSH_AUTH_KEYBOARD,
    CURLSSH_AUTH_NONE,
    CURLSSH_AUTH_PASSWORD,
    CURLSSH_AUTH_PUBLICKEY,
)
from std.ffi import c_long, c_ulong


@fieldwise_init
struct Auth(Equatable, TrivialRegisterPassable, Writable):
    """HTTP authentication methods, for `Easy.http_auth()`, `Easy.proxy_auth()` and `CURLOPT_SOCKS5_AUTH`.

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_ulong
    """The raw bits passed to libcurl."""

    comptime NONE = Self(CURLAUTH_NONE)
    """No flags."""
    comptime BASIC = Self(CURLAUTH_BASIC)
    """HTTP Basic authentication, which sends the password in clear text."""
    comptime DIGEST = Self(CURLAUTH_DIGEST)
    """HTTP Digest authentication."""
    comptime NEGOTIATE = Self(CURLAUTH_NEGOTIATE)
    """HTTP Negotiate (SPNEGO) authentication, also used for GSS-API with SOCKS5."""
    comptime NTLM = Self(CURLAUTH_NTLM)
    """NTLM authentication."""
    comptime DIGEST_IE = Self(CURLAUTH_DIGEST_IE)
    """HTTP Digest authentication with the variant Internet Explorer used."""
    comptime BEARER = Self(CURLAUTH_BEARER)
    """HTTP Bearer token authentication, with the token from `CURLOPT_XOAUTH2_BEARER`."""
    comptime AWS_SIGV4 = Self(CURLAUTH_AWS_SIGV4)
    """AWS Signature Version 4 signing, set up with `CURLOPT_AWS_SIGV4`."""
    comptime HTTPSIG = Self(CURLAUTH_HTTPSIG)
    """HTTP message signatures, set up with the `CURLOPT_HTTPSIG_*` options."""
    comptime ONLY = Self(CURLAUTH_ONLY)
    """Combine with one other method to use it even when the server does not ask for it."""
    comptime ANY = Self(CURLAUTH_ANY)
    """Every method libcurl supports except `DIGEST_IE` and `HTTPSIG`; libcurl picks the most secure one the server offers."""
    comptime ANY_SAFE = Self(CURLAUTH_ANYSAFE)
    """`ANY` without `BASIC`."""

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
        flags.write(writer, UInt64(CURLAUTH_BASIC), "CURLAUTH_BASIC")
        flags.write(writer, UInt64(CURLAUTH_DIGEST), "CURLAUTH_DIGEST")
        flags.write(writer, UInt64(CURLAUTH_NEGOTIATE), "CURLAUTH_NEGOTIATE")
        flags.write(writer, UInt64(CURLAUTH_NTLM), "CURLAUTH_NTLM")
        flags.write(writer, UInt64(CURLAUTH_DIGEST_IE), "CURLAUTH_DIGEST_IE")
        flags.write(writer, UInt64(CURLAUTH_BEARER), "CURLAUTH_BEARER")
        flags.write(writer, UInt64(CURLAUTH_AWS_SIGV4), "CURLAUTH_AWS_SIGV4")
        flags.write(writer, UInt64(CURLAUTH_HTTPSIG), "CURLAUTH_HTTPSIG")
        flags.write(writer, UInt64(CURLAUTH_ONLY), "CURLAUTH_ONLY")
        flags.finish(writer, "CURLAUTH_NONE")


@fieldwise_init
struct SshAuth(Equatable, TrivialRegisterPassable, Writable):
    """SSH authentication methods, for `Easy.ssh_auth_types()` (`CURLOPT_SSH_AUTH_TYPES`).

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_ulong
    """The raw bits passed to libcurl."""

    comptime NONE = Self(CURLSSH_AUTH_NONE)
    """No flags."""
    comptime PUBLICKEY = Self(CURLSSH_AUTH_PUBLICKEY)
    """Public key authentication."""
    comptime PASSWORD = Self(CURLSSH_AUTH_PASSWORD)
    """Password authentication."""
    comptime HOST = Self(CURLSSH_AUTH_HOST)
    """Host-based authentication."""
    comptime KEYBOARD = Self(CURLSSH_AUTH_KEYBOARD)
    """Keyboard-interactive authentication."""
    comptime AGENT = Self(CURLSSH_AUTH_AGENT)
    """Authentication through an SSH agent."""
    comptime GSSAPI = Self(CURLSSH_AUTH_GSSAPI)
    """GSS-API (Kerberos) authentication."""
    comptime ANY = Self(CURLSSH_AUTH_ANY)
    """Every method; libcurl picks one the server supports."""
    comptime DEFAULT = Self(CURLSSH_AUTH_DEFAULT)
    """The default, the same as `ANY`."""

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
        flags.write(writer, UInt64(CURLSSH_AUTH_PUBLICKEY), "CURLSSH_AUTH_PUBLICKEY")
        flags.write(writer, UInt64(CURLSSH_AUTH_PASSWORD), "CURLSSH_AUTH_PASSWORD")
        flags.write(writer, UInt64(CURLSSH_AUTH_HOST), "CURLSSH_AUTH_HOST")
        flags.write(writer, UInt64(CURLSSH_AUTH_KEYBOARD), "CURLSSH_AUTH_KEYBOARD")
        flags.write(writer, UInt64(CURLSSH_AUTH_AGENT), "CURLSSH_AUTH_AGENT")
        flags.write(writer, UInt64(CURLSSH_AUTH_GSSAPI), "CURLSSH_AUTH_GSSAPI")
        flags.finish(writer, "CURLSSH_AUTH_NONE")


enum GssapiDelegation(Equatable, ImplicitlyCopyable, Writable):
    """Whether GSS-API may delegate credentials to the server, for `Easy.gssapi_delegation()` (`CURLOPT_GSSAPI_DELEGATION`).
    """

    case none
    """Do not delegate credentials."""

    case policy
    """Delegate only if the Kerberos `OK-AS-DELEGATE` flag in the service ticket allows it."""

    case always
    """Always delegate credentials."""

    def code(self) -> c_long:
        """Returns the raw `CURLGSSAPI_DELEGATION_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURLGSSAPI_DELEGATION_NONE)
            case .policy:
                return c_long(CURLGSSAPI_DELEGATION_POLICY_FLAG)
            case .always:
                return c_long(CURLGSSAPI_DELEGATION_FLAG)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURLGSSAPI_DELEGATION_NONE")
            case .policy:
                writer.write("CURLGSSAPI_DELEGATION_POLICY_FLAG")
            case .always:
                writer.write("CURLGSSAPI_DELEGATION_FLAG")


enum HttpSigAlgorithm(Equatable, ImplicitlyCopyable, Writable):
    """The algorithm for HTTP message signatures, for `Easy.httpsig_algorithm()` (`CURLOPT_HTTPSIG_ALGORITHM`)."""

    case none
    """Do not sign messages."""

    case ed25519
    """Ed25519 signatures."""

    case hmac_sha256
    """HMAC-SHA256 signatures."""

    def code(self) -> c_long:
        """Returns the raw `CURLHTTPSIG_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .none:
                return c_long(CURLHTTPSIG_NONE)
            case .ed25519:
                return c_long(CURLHTTPSIG_ED25519)
            case .hmac_sha256:
                return c_long(CURLHTTPSIG_HMAC_SHA256)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("CURLHTTPSIG_NONE")
            case .ed25519:
                writer.write("CURLHTTPSIG_ED25519")
            case .hmac_sha256:
                writer.write("CURLHTTPSIG_HMAC_SHA256")
