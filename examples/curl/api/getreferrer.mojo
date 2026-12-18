# Converted from allexamples/getreferrer.c
# Show how to extract the referrer header sent in a request.

from mojo_curl import Easy, Info


def main() raises:
    var easy = Easy()

    _ = easy.url("https://example.com")
    # Set the Referer: header value to send in the request
    _ = easy.referer("https://example.org/referrer")

    easy.perform()

    # CURLINFO_REFERER returns the Referer: header actually sent in the request
    print(t"Referrer header: {easy.get_info(Info.REFERER)}")
