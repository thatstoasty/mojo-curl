from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t

from mojo_curl import Easy


def write_callback(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    # The data is not NUL-terminated, so read exactly `size * nmemb` bytes.
    var data = Span(unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size * nmemb))
    print(StringSpan(unsafe_from_utf8=data), end="")
    return size * nmemb


def main() raises:
    # A C callback, with the same signature as in libcurl.
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get").write_function(write_callback)
    easy.perform()

    # A Mojo closure, which captures the data it needs.
    var body = List[UInt8]()

    def on_body(chunk: Span[UInt8, _]) raises {mut body}:
        body.extend(chunk)

    easy.perform_with(on_body)
    print("received", len(body), "bytes")
