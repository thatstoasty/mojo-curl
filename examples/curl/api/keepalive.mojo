# Converted from allexamples/keepalive.c
# Use the TCP keep-alive options

from std.ffi import c_long

from mojo_curl import Easy, Option


def main() raises:
    var easy = Easy()

    # Enable TCP keep-alive for this transfer
    easy.tcp_keepalive(enable=True)

    # Keep-alive idle time: 120 seconds before the first probe is sent
    easy.tcp_keepidle(120)

    # Interval between keep-alive probes: 60 seconds
    easy.tcp_keepintvl(60)

    # Maximum number of keep-alive probes before dropping the connection
    # (uses set_option directly since tcp_keepcnt has no dedicated wrapper)
    easy.set_option(Option.TCP_KEEPCNT, c_long(3))

    easy.url("https://curl.se/")

    easy.perform()
