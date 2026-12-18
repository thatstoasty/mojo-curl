# Converted from allexamples/ipv6.c
# HTTPS GET using IPv6 only


from mojo_curl import Easy, IPResolve


def main() raises:
    var easy = Easy()

    # CURL_IPRESOLVE_V6 = 2: restrict name resolves to IPv6 addresses only
    _ = easy.ip_resolve(IPResolve.v6)

    _ = easy.url("https://curl.se/")

    easy.perform()
