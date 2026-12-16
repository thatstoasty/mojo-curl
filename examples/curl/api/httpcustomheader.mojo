# Converted from allexamples/httpcustomheader.c
# HTTP request with custom modified, removed and added headers


from mojo_curl import CurlList, Easy


def main() raises:
    var easy = Easy()

    # Remove a header curl would otherwise add by itself (empty value = remove)
    # Add custom headers, modify existing ones, and blank-content headers
    var headers = CurlList({
        "Accept": "",           # Remove Accept header (empty value)
        "Another": "yes",       # Add a custom header
        "Host": "example.com",  # Override the Host header
    })

    # Add a header with blank content using a semicolon (no value after colon)
    # The CurlList constructor uses ";" suffix for empty values automatically
    # For CURLOPT_HTTPHEADER, "Header;" means a header with no value at all
    easy.http_headers(headers^)
    easy.url("localhost")
    easy.verbose()

    easy.perform()
