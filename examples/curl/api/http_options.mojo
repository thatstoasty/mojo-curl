# Converted from allexamples/http-options.c
# Issue an HTTP OPTIONS request


from mojo_curl import Easy


def main() raises:
    var easy = Easy()

    _ = easy.url("https://jsonplaceholder.typicode.com/posts")
    # Issue an OPTIONS request instead of the default GET
    _ = easy.custom_request("OPTIONS")

    easy.perform()
