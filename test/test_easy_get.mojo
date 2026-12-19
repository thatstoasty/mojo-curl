from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Easy


# ── module-level callbacks ────────────────────────────────────────────────────

def _count_callback(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    var total = size * nmemb
    var counter = userdata.value().unsafe_bitcast[Int]()
    counter[] += Int(total)
    return total


def _buffer_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    var realsize = size * nmemb
    var buf = userdata.value().unsafe_bitcast[List[UInt8]]()
    buf[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(realsize)))
    return realsize


# ── tests ─────────────────────────────────────────────────────────────────────

def test_write_function_receives_bytes() raises -> None:
    var easy = Easy()
    var byte_count: Int = 0
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_count_callback)
        .write_data(Pointer(to=byte_count).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_true(byte_count > 0)


def test_write_function_and_write_data_fill_buffer() raises -> None:
    var easy = Easy()
    var chunk = List[UInt8]()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_buffer_callback)
        .write_data(Pointer(to=chunk).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_true(len(chunk) > 0)


def test_user_agent_is_accepted() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").user_agent("mojo-curl-test/1.0")
    easy.perform()


def test_response_code_200() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/status/200")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_response_code_404() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/status/404")
    easy.perform()
    assert_equal(easy.response_code(), 404)


def test_content_type_json() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/json")
    easy.perform()

    var ct = easy.content_type()
    assert_true("json" in ct)


def test_effective_url_matches_request() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    var url = easy.effective_url()
    assert_true(url.startswith(TEST_ENDPOINT))


def test_get_scheme_is_https() raises -> None:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.get_scheme(), "https")


def test_header_size_is_positive() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.header_size() > 0)


def test_primary_ip_is_set() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    var ip = easy.primary_ip()
    assert_true(ip.byte_length() > 0)


def test_primary_port() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()

    comptime port = 443 if TEST_ENDPOINT == "https://httpbin.org" else 8080
    assert_equal(Int(easy.primary_port()), port)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
