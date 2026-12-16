# Converted from allexamples/maxconnects.c
# Set maximum number of persistent connections to 1 and loop over several URLs


from mojo_curl import Easy


def main() raises:
    var easy = Easy()
    var urls = List[String]()
    urls.append("https://example.com/")
    urls.append("https://curl.se/")
    urls.append("https://www.example.com/")

    # Limit the connection cache to a single persistent connection
    easy.max_connects(1)
    easy.verbose(verbose=True)

    for i in range(len(urls)):
        easy.url(urls[i])
        try:
            easy.perform()
        except e:
            print("curl_easy_perform() failed:", e)
