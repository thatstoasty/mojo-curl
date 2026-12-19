from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t

from mojo_curl import Easy, TransferError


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

    # Handle a streamed response line by line. A chunk can end in the middle of a line, so keep the
    # unfinished part for the next call.
    var pending = List[UInt8]()
    var lines = 0

    def on_stream(chunk: Span[UInt8, _]) raises {mut pending, mut lines}:
        for byte in chunk:
            if byte == UInt8(ord("\n")):
                lines += 1
                print("line", lines, "has", len(pending), "bytes")
                pending.clear()
            else:
                pending.append(byte)

    _ = easy.url("https://httpbin.org/stream/3")
    easy.perform_with(on_stream)

    # Stop a response that is too large. Raising aborts the transfer, and `perform_with` raises the
    # same error.
    var limit = 1000
    var received = 0

    def on_limited(chunk: Span[UInt8, _]) raises {mut received, imm limit}:
        received += len(chunk)
        if received > limit:
            raise Error("the response is larger than ", limit, " bytes")

    _ = easy.url("https://httpbin.org/bytes/5000")
    try:
        easy.perform_with(on_limited)
    except e:
        match e:
            case TransferError.callback(error):
                print("stopped:", error)
            case TransferError.curl(error):
                print("the transfer failed:", error)
