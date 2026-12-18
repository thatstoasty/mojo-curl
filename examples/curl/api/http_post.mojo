# Converted from allexamples/http-post.c
# Simple HTTP POST using the easy interface


from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    # First set the URL that is about to receive our POST
    _ = easy.url("https://httpbingo.org/post")
    # Now specify the POST data
    _ = easy.unsafe_post_fields("name=daniel&project=curl".as_bytes())

    easy.perform()
