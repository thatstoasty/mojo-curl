
from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/post").unsafe_post_fields("field1=value1&field2=value2".as_bytes())

    easy.perform()
