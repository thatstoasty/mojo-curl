"""Shared helpers for the bitflag types, such as `Auth` and `SSLOption`."""


struct _FlagWriter:
    """Writes the flags set in a value as constant names joined by ` | `."""

    var remaining: UInt64
    """The bits not written yet."""
    var first: Bool
    """Whether nothing has been written yet."""

    def __init__(out self, bits: UInt64):
        """Start writing the flags in `bits`.

        Args:
            bits: The flags to write.
        """
        self.remaining = bits
        self.first = True

    def write(mut self, mut writer: Some[Writer], flag: UInt64, name: StaticString):
        """Write `name` if every bit of `flag` is set.

        Args:
            writer: The writer to write to.
            flag: The flag's bits.
            name: The flag's constant name.
        """
        if flag == 0 or (self.remaining & flag) != flag:
            return
        if not self.first:
            writer.write(" | ")
        writer.write(name)
        self.remaining &= ~flag
        self.first = False

    def finish(mut self, mut writer: Some[Writer], none_name: StaticString):
        """Write any bits no name covered, in hex, or `none_name` if no bit was set.

        Args:
            writer: The writer to write to.
            none_name: What to write when no bit is set.
        """
        if self.remaining != 0:
            if not self.first:
                writer.write(" | ")
            writer.write(hex(self.remaining))
        elif self.first:
            writer.write(none_name)
