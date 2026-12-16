
from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    easy.url("https://httpbin.org/post")
    easy.unsafe_post_fields("field1=value1&field2=value2".as_bytes())

    easy.perform()
