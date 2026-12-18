# Converted from allexamples/keepalive.c
# Use the TCP keep-alive options

from std.ffi import c_long

from mojo_curl import Easy, Option


def main() raises:
    var easy = Easy()

    # Enable TCP keep-alive for this transfer
    _ = easy.tcp_keep_alive(enable=True)

    # Keep-alive idle time: 120 seconds before the first probe is sent
    _ = easy.tcp_keep_idle(120)

    # Interval between keep-alive probes: 60 seconds
    _ = easy.tcp_keep_intvl(60)

    # Maximum number of keep-alive probes before dropping the connection
    # (uses set_option directly since tcp_keepcnt has no dedicated wrapper)
    _ = easy.set_option(Option.TCP_KEEPCNT, c_long(3))

    _ = easy.url("https://curl.se/")

    easy.perform()
