
from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get").verbose(verbose=True)
    easy.perform()
