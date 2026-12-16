from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t
from std.ffi.cstring import CStringSpan

from mojo_curl import Easy


def write_callback(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: MutExternalPointer[NoneType],
) abi("C") -> c_size_t:
    print(CStringSpan(unsafe_from_ptr=ptr))
    return size * nmemb

def main() raises:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.write_function(write_callback)
    easy.perform()
