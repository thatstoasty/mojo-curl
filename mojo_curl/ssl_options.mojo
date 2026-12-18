"""SSL/TLS options configuration for CURL operations."""

from mojo_curl._bitflags import _FlagWriter
from mojo_curl.curl.types import (
    CURLSSLOPT_ALLOW_BEAST,
    CURLSSLOPT_AUTO_CLIENT_CERT,
    CURLSSLOPT_NATIVE_CA,
    CURLSSLOPT_NO_PARTIALCHAIN,
    CURLSSLOPT_REVOKE_BEST_EFFORT,
)
from std.ffi import c_long


@fieldwise_init
struct SSLOption(Equatable, TrivialRegisterPassable, Writable):
    """Struct representing SSL options for the CURLSSLOPT option in libcurl.

    Combine options with `|`, and test for one with `in`.
    """

    var bits: c_long
    """The bits representing the SSL options."""

    comptime REVOKE_BEST_EFFORT = Self(CURLSSLOPT_REVOKE_BEST_EFFORT)
    """
    Tells libcurl to ignore certificate revocation checks in case of missing or
    offline distribution points for those SSL backends where such behavior is present.

    This option is only supported for Schannel (the native Windows SSL library).

    If combined with CURLSSLOPT_NO_REVOKE, the latter takes precedence. (Added in 7.70.0)
    """
    comptime ALLOW_BEAST = Self(CURLSSLOPT_ALLOW_BEAST)
    """Tells libcurl to not attempt to use any workarounds for a security flaw
    in the SSL3 and TLS1.0 protocols.

    If this option isn't used or this bit is set to 0, the SSL layer libcurl
    uses may use a work-around for this flaw although it might cause
    interoperability problems with some (older) SSL implementations.

    > WARNING: avoiding this work-around lessens the security, and by
    > setting this option to 1 you ask for exactly that. This option is only
    > supported for DarwinSSL, NSS and OpenSSL.
    """
    comptime NO_PARTIALCHAIN = Self(CURLSSLOPT_NO_PARTIALCHAIN)
    """Tells libcurl to not accept "partial" certificate chains, which it otherwise does by default.

    This option is only supported for OpenSSL and will fail the certificate verification
    if the chain ends with an intermediate certificate and not with a root cert.
    (Added in 7.68.0)
    """
    comptime NATIVE_CA = Self(CURLSSLOPT_NATIVE_CA)
    """Tell libcurl to use the operating system's native CA store for certificate verification.

    Works only on Windows when built to use OpenSSL.

    This option is experimental and behavior is subject to change. (Added in 7.71.0).
    """
    comptime AUTO_CLIENT_CERT = Self(CURLSSLOPT_AUTO_CLIENT_CERT)
    """Tell libcurl to automatically locate and use a client certificate for authentication,
    when requested by the server.

    This option is only supported for Schannel (the native Windows SSL library).
    Prior to 7.77.0 this was the default behavior in libcurl with Schannel.

    Since the server can request any certificate that supports client authentication in
    the OS certificate store it could be a privacy violation and unexpected. (Added in 7.77.0)
    """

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
        flags.write(writer, UInt64(CURLSSLOPT_REVOKE_BEST_EFFORT), "CURLSSLOPT_REVOKE_BEST_EFFORT")
        flags.write(writer, UInt64(CURLSSLOPT_ALLOW_BEAST), "CURLSSLOPT_ALLOW_BEAST")
        flags.write(writer, UInt64(CURLSSLOPT_NO_PARTIALCHAIN), "CURLSSLOPT_NO_PARTIALCHAIN")
        flags.write(writer, UInt64(CURLSSLOPT_NATIVE_CA), "CURLSSLOPT_NATIVE_CA")
        flags.write(writer, UInt64(CURLSSLOPT_AUTO_CLIENT_CERT), "CURLSSLOPT_AUTO_CLIENT_CERT")
        flags.finish(writer, "0")
