# Converted from allexamples/postinmemory.c
# Make an HTTP POST with data from memory and collect the response in memory

from mojo_curl.curl.types import CURL_WRITEFUNC_ERROR, MutExternalPointer
from std.ffi import c_char, c_size_t

from mojo_curl import Easy


def write_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    guard case .some(data) = userdata else:
        return CURL_WRITEFUNC_ERROR
    var realsize = size * nmemb
    var buf = data.unsafe_bitcast[List[UInt8]]()
    for i in range(Int(realsize)):
        buf[].append(UInt8(contents[unsafe_offset=i]))
    return realsize


def main() raises:
    var easy = Easy()
    var chunk = List[UInt8]()
    var postdata: String = "Field=1&Field=2&Field=3"

    _ = (
        easy.url("https://www.example.org/")
        .write_function(write_callback)
        .write_data(Pointer(to=chunk).unsafe_bitcast[NoneType]())
    )
    # Set POST data; postdata must remain alive through perform()
    _ = easy.unsafe_post_fields(postdata.as_bytes())

    easy.perform()
    # libcurl read `postdata` during the transfer; keep it alive until now.
    _ = postdata^

    print("Received", len(chunk), "bytes")
    print(String(unsafe_from_utf8=Span[UInt8](chunk)))
