# Converted from allexamples/getinmemory.c
# Shows how the write callback function can be used to download data into a
# chunk of memory instead of storing it in a file.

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
    # Cast the userdata pointer back to our List[UInt8] buffer and append bytes
    var buf = data.unsafe_bitcast[List[UInt8]]()
    buf[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(realsize)))
    return realsize


def main() raises:
    var easy = Easy()
    var chunk = List[UInt8]()

    _ = easy.url("https://www.example.com/").write_function(write_callback)
    # Pass a pointer to our buffer so the callback can append data into it
    _ = easy.write_data(Pointer(to=chunk).unsafe_bitcast[NoneType]()).user_agent("libcurl-agent/1.0")

    easy.perform()

    print(t"Downloaded {len(chunk)} bytes")
    # Print the downloaded content as a string
    print(StringSpan(unsafe_from_utf8=Span(chunk)))
