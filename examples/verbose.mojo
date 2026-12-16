from mojo_curl.result import Result

from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")
    _ = easy.verbose(verbose=True)
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
