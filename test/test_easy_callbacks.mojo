from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import CURL, CURLINFO_HEADER_OUT, MutExternalPointer
from std.ffi import c_char, c_int, c_size_t
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Easy


def _collect_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    var realsize = size * nmemb
    var buf = userdata.value().unsafe_bitcast[List[UInt8]]()
    buf[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(realsize)))
    return realsize


def _discard_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    return size * nmemb


def _debug_callback(
    handle: CURL,
    kind: c_int,
    data: MutExternalPointer[c_char],
    size: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_int:
    # Keep only the request headers libcurl sends.
    if kind == CURLINFO_HEADER_OUT:
        var buf = userdata.value().unsafe_bitcast[List[UInt8]]()
        buf[].extend(Span(unsafe_ptr=data.unsafe_bitcast[UInt8](), length=Int(size)))
    return 0


def test_header_function_receives_response_headers() raises -> None:
    var headers = List[UInt8]()
    var body = List[UInt8]()
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/response-headers?X-Mojo-Curl=yes")
        .header_function(_collect_callback)
        .header_data(Pointer(to=headers).unsafe_bitcast[NoneType]())
        .write_function(_collect_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    var text = String(unsafe_from_utf8=headers).lower()
    assert_true(text.startswith("http/"), "the status line comes first")
    assert_true("x-mojo-curl: yes" in text)
    # Headers go only to the header callback, so the body holds none of them.
    assert_true("x-mojo-curl: yes" not in String(unsafe_from_utf8=body).lower())


def test_debug_function_receives_request_headers() raises -> None:
    var sent = List[UInt8]()
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .user_agent("mojo-curl-debug-test")
        .verbose()
        .debug_function(_debug_callback)
        .debug_data(Pointer(to=sent).unsafe_bitcast[NoneType]())
        .write_function(_discard_callback)
    )
    easy.perform()
    var text = String(unsafe_from_utf8=sent)
    assert_true(text.startswith("GET /get"), text)
    assert_true("User-Agent: mojo-curl-debug-test" in text)


def test_debug_function_not_called_without_verbose() raises -> None:
    var sent = List[UInt8]()
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .debug_function(_debug_callback)
        .debug_data(Pointer(to=sent).unsafe_bitcast[NoneType]())
        .write_function(_discard_callback)
    )
    easy.perform()
    assert_equal(len(sent), 0)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
