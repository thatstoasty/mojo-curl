
from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    # Set the URL to request
    _ = easy.url("https://httpbin.org/get")

    # Perform the request (response goes to stdout by default)
    easy.perform()
