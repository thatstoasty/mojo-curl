# Converted from allexamples/simplepost.c
# Simple HTTP POST


from mojo_curl import Easy


def main() raises:
    var easy = Easy()
    var postdata: String = "moo mooo moo moo"

    _ = easy.url("https://example.com")
    # Set the POST data; libcurl does not copy, so postdata must remain alive
    _ = easy.unsafe_post_fields(postdata.as_bytes())
    # Tell libcurl the size explicitly (optional when using unsafe_post_fields)
    _ = easy.post_field_size(postdata.byte_length())

    easy.perform()
    # libcurl read `postdata` during the transfer; keep it alive until now.
    _ = postdata^
