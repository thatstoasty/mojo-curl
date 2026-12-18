# Converted from allexamples/persistent.c
# Reuse a single handle for two requests, demonstrating HTTP persistent connections


from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.verbose(verbose=True).show_header(show=True)

    # First request
    _ = easy.url("https://example.com/")
    easy.perform()

    # Second request to the same server — libcurl reuses the existing connection
    _ = easy.url("https://example.com/docs/")
    easy.perform()
