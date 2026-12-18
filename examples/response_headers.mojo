
from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")
    easy.perform()

    var response_headers = easy.headers()
    for pair in response_headers.items():
        print(t"{pair.key}: {pair.value}")
