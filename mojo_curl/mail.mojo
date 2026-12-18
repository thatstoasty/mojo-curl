"""IMAP upload flags."""

from mojo_curl._bitflags import _FlagWriter
from mojo_curl.curl.types import (
    CURLULFLAG_ANSWERED,
    CURLULFLAG_DELETED,
    CURLULFLAG_DRAFT,
    CURLULFLAG_FLAGGED,
    CURLULFLAG_SEEN,
)
from std.ffi import c_long


@fieldwise_init
struct UploadFlag(Equatable, TrivialRegisterPassable, Writable):
    """IMAP flags for a message being uploaded, for `Easy.upload_flags()` (`CURLOPT_UPLOAD_FLAGS`).

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_long
    """The raw bits passed to libcurl."""

    comptime ANSWERED = Self(CURLULFLAG_ANSWERED)
    """The message has been answered."""
    comptime DELETED = Self(CURLULFLAG_DELETED)
    """The message is marked for deletion."""
    comptime DRAFT = Self(CURLULFLAG_DRAFT)
    """The message is a draft."""
    comptime FLAGGED = Self(CURLULFLAG_FLAGGED)
    """The message is flagged."""
    comptime SEEN = Self(CURLULFLAG_SEEN)
    """The message has been read."""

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
        flags.write(writer, UInt64(CURLULFLAG_ANSWERED), "CURLULFLAG_ANSWERED")
        flags.write(writer, UInt64(CURLULFLAG_DELETED), "CURLULFLAG_DELETED")
        flags.write(writer, UInt64(CURLULFLAG_DRAFT), "CURLULFLAG_DRAFT")
        flags.write(writer, UInt64(CURLULFLAG_FLAGGED), "CURLULFLAG_FLAGGED")
        flags.write(writer, UInt64(CURLULFLAG_SEEN), "CURLULFLAG_SEEN")
        flags.finish(writer, "0")
