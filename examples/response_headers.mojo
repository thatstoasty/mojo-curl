from mojo_curl.result import Result

from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))

    var response_headers = easy.headers()
    for pair in response_headers.items():
        print(t"{pair.key}: {pair.value}")
