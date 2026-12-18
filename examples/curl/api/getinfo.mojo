# Converted from allexamples/getinfo.c
# Use curl_easy_getinfo to retrieve content-type after a completed transfer.


from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://www.example.com/")
    easy.perform()

    # Ask for the content-type of the received response
    print(t"We received Content-Type: {easy.content_type()}")
