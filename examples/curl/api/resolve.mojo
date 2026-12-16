# Converted from allexamples/resolve.c
# Use CURLOPT_RESOLVE to provide custom IP addresses for hostname:port pairs


from mojo_curl import CurlList, Easy


def main() raises:
    var easy = Easy()

    # Each entry uses the format HOST:PORT:ADDRESS
    # This routes example.com:443 to 127.0.0.1 instead of the real DNS result.
    var hosts = CurlList()
    var entry: String = "example.com:443:127.0.0.1"
    try:
        hosts.append(entry.as_c_string_span())
    except e:
        hosts^.free()
        raise e^
    # The handle now owns the list and frees it when it closes.
    easy.resolve(hosts^)
    easy.url("https://example.com")

    easy.perform()
