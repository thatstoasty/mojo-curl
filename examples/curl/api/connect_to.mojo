# Converted from allexamples/connect-to.c
# Use CURLOPT_CONNECT_TO to physically connect to a different host than the URL


from mojo_curl import CurlList, Easy


def main() raises:
    var easy = Easy()

    # Each entry uses the format HOST:PORT:CONNECT-TO-HOST:CONNECT-TO-PORT
    # This connects to example.com:443 while the URL says curl.se:443.
    var host = CurlList()
    try:
        host.append("curl.se:443:example.com:443")
    except e:
        host^.free()
        raise e^
    # The handle now owns the list and frees it when it closes.
    easy.connect_to(host^)
    easy.verbose()
    easy.url("https://curl.se/")

    # The TLS certificate belongs to example.com, not curl.se — disable host
    # name verification so the connection succeeds despite the mismatch.
    easy.ssl_verify_host(verify=False)

    easy.perform()
