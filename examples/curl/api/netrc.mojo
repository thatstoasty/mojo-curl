# Converted from allexamples/netrc.c
# Use credentials stored in a .netrc file

from mojo_curl import Easy, Netrc, Option, Result


def main() raises:
    var easy = Easy()

    # CURL_NETRC_OPTIONAL = 1: use .netrc when available, fall back to URL creds
    _ = easy.netrc(Netrc.optional)

    # Override the default .netrc file path
    var netrc_path: String = "/home/daniel/s3cr3ts.txt"
    _ = easy.set_option(Option.NETRC_FILE, netrc_path.as_c_string_span())

    _ = easy.url("https://curl.se/")

    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
