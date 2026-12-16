from mojo_curl.result import Result

from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/post")
    _ = easy.post_fields("field1=value1&field2=value2".as_bytes())

    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
