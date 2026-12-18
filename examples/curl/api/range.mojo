# Converted from allexamples/range.c
# GET only a byte range of an HTTP resource


from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://curl.se/")
    # Request only bytes 200 through 999 of the resource
    _ = easy.range("200-999")

    easy.perform()
