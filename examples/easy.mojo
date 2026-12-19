from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t

from mojo_curl import CurlList, Easy


def write_callback(
    ptr: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    print("write callback called with size:", size * nmemb)
    # The data is not NUL-terminated, so read exactly `size * nmemb` bytes.
    var data = Span(unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size * nmemb))
    print(StringSpan(unsafe_from_utf8=data))
    return size * nmemb


def main() raises:
    var easy = Easy()

    # Each setter raises a `CurlError` if libcurl rejects the option.
    _ = easy.url("https://google.com")

    # Set the callback function to handle received data
    _ = easy.write_function(write_callback)

    # Set headers. The handle takes ownership of the list.
    _ = easy.http_headers(CurlList({"User-Agent": "mojo-codecurl/1.0", "Accept": "application/json"}))

    # Perform the transfer. It raises a `CurlError` if the transfer fails.
    try:
        easy.perform()
    except e:
        print("curl_easy_perform() failed with error code:", e.code)
        raise e

    print("Response Headers:")
    var response_headers = easy.headers()
    for pair in response_headers.items():
        print(t"{pair.key}: {pair.value}")
    print("Request completed successfully!")
