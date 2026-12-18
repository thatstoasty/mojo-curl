# Converted from allexamples/simple.c
# Simple HTTP GET


from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://example.com")
    # example.com is redirected, so we tell libcurl to follow redirection
    _ = easy.follow_location()

    # Perform the request; response is written to stdout by default
    easy.perform()
