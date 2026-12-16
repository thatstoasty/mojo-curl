
from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    easy.url("https://httpbin.org/get")
    easy.verbose(verbose=True)
    easy.perform()
