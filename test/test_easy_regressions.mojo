from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import MutExternalPointer
from std import os
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from std.time import sleep

from mojo_curl import CurlHeaderResult, CurlList, Easy, HTTPVersion, ProxyType, Result, SSLVersion, TimeCondition


def _perform(mut easy: Easy) raises:
    """Perform the request, retrying while httpbin rate-limits body-echo requests (HTTP 429)."""
    easy.perform()
    var retries = 0
    while easy.response_code() == 429 and retries < 3:
        sleep(1.1)
        easy.perform()
        retries += 1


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


def test_ca_info_blob_verifies_https() raises -> None:
    """A `*_blob` option must receive a `struct curl_blob`, not the raw bytes."""
    var pem: List[UInt8]
    with open(os.getenv("CONDA_PREFIX") + "/ssl/cacert.pem", "r") as f:
        pem = f.read_bytes()
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get").ssl_ca_info_blob(pem)
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_post_fields_without_nul_terminator() raises -> None:
    """`unsafe_post_fields` must send exactly the span, even when no NUL byte follows it."""
    var data: List[UInt8] = [UInt8(ord("a")), UInt8(ord("=")), UInt8(ord("1"))]
    # Fill the rest of the allocation so a `strlen` read would run past the data.
    data.reserve(64)
    var body = List[UInt8]()
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/post")
        .unsafe_post_fields(data)
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    _perform(easy)
    # libcurl reads `data` during `perform`; keep it alive until then.
    _ = data^
    var text = String(unsafe_from_utf8=body)
    assert_true('"a=1"' in text, text)


def test_post_fields_copy_without_nul_terminator() raises -> None:
    """`post_fields_copy` must copy exactly the span, so the data may be freed before `perform`."""
    var body = List[UInt8]()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/post")
    var data: List[UInt8] = [UInt8(ord("b")), UInt8(ord("=")), UInt8(ord("2"))]
    data.reserve(64)
    _ = easy.post_fields_copy(data)
    _ = data^
    _ = easy.write_function(_buffer_callback).write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    _perform(easy)
    var text = String(unsafe_from_utf8=body)
    assert_true('"b=2"' in text, text)


def test_escape_encodes_and_frees() raises -> None:
    var easy = Easy()
    assert_equal(easy.escape("a b&c/d"), "a%20b%26c%2Fd")
    # Repeated calls exercise freeing libcurl's buffer each time.
    for _ in range(1000):
        _ = easy.escape("hello world")


def test_redirect_url_unavailable_is_info_error() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    try:
        _ = easy.redirect_url()
    except e:
        match e:
            case .unavailable(_):
                return
            case .curl(err):
                raise Error(t"expected InfoError.unavailable, got {err}")
    raise Error("expected redirect_url() to raise without a redirect")


def test_resolve_empty_list_clears_mappings() raises -> None:
    var easy = Easy()
    var list = CurlList()
    try:
        list.append("httpbin.org:443:127.0.0.1")
    except e:
        list^.free()
        raise e
    _ = easy.resolve(list^)
    # An empty list removes the mapping, so the real address is used again.
    _ = easy.resolve(CurlList()).url("https://httpbin.org/get")
    _perform(easy)
    assert_equal(easy.response_code(), 200)


def test_perform_raises_curl_error() raises -> None:
    var easy = Easy()
    _ = easy.url("http://127.0.0.1:1/")
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.COULDNT_CONNECT)
        assert_true("Could not connect" in String(e), String(e))
        return
    raise Error("expected perform() to raise when the connection is refused")


def test_header_returns_value_and_reports_missing() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/response-headers?X-Twice=a&X-Twice=b")
    _perform(easy)
    assert_true("application/json" in easy.header("content-type"))
    assert_equal(easy.header("X-Twice", index=1), "b")
    var missing = False
    try:
        _ = easy.header("X-Not-Sent")
    except e:
        missing = e.result().value() == CurlHeaderResult.missing
    assert_true(missing, "a missing header should raise CurlHeaderResult.missing")
    var bad_index = False
    try:
        _ = easy.header("X-Twice", index=5)
    except e:
        bad_index = e.result().value() == CurlHeaderResult.bad_index
    assert_true(bad_index, "an out-of-range index should raise CurlHeaderResult.bad_index")


def test_easy_owns_list_options() raises -> None:
    """The lists libcurl keeps using are owned by the handle, so callers cannot free them early."""
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/headers")
    var body = List[UInt8]()
    _ = (
        easy.write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
        .http_headers(CurlList({"X-First": "one"}))
    )
    # Replacing the list frees the first one; libcurl must only see the second.
    _ = easy.http_headers(CurlList({"X-Second": "two"}))
    # Allocate and free memory so a dangling list pointer would read garbage.
    for _ in range(100):
        var scratch = CurlList({"X-Scratch": "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz"})
        scratch^.free()
    _perform(easy)
    var text = String(unsafe_from_utf8=body)
    assert_true("X-Second" in text, text)
    assert_false("X-First" in text, text)
    assert_false("X-Scratch" in text, text)

    # `reset` clears the options and frees the owned lists.
    easy.reset()
    body.clear()
    _ = (
        easy.url(TEST_ENDPOINT + "/headers")
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    _perform(easy)
    text = String(unsafe_from_utf8=body)
    assert_false("X-Second" in text, text)

    # An empty list removes the headers.
    _ = easy.http_headers(CurlList({"X-Third": "three"})).http_headers(CurlList())
    body.clear()
    _perform(easy)
    text = String(unsafe_from_utf8=body)
    assert_false("X-Third" in text, text)


def test_enum_codes_match_libcurl() raises -> None:
    assert_equal(HTTPVersion.v3_only.code(), 31)
    assert_equal(SSLVersion.tlsv1_2.code(), 6)
    assert_equal(ProxyType.https3.code(), 8)
    assert_equal(TimeCondition.last_modified.code(), 3)
    assert_equal(String(ProxyType.socks5_hostname), "CURLPROXY_SOCKS5_HOSTNAME")
    assert_true(CurlHeaderResult.from_code(2).value() == CurlHeaderResult.missing)
    assert_false(Bool(CurlHeaderResult.from_code(99)))


def test_ssl_min_max_version_accepts_enums() raises -> None:
    var easy = Easy()
    _ = (
        easy.ssl_min_max_version(SSLVersion.tlsv1_2, SSLVersion.tlsv1_3)
        .ssl_version(SSLVersion.tlsv1_2)
        .proxy_type(ProxyType.socks5)
        .time_condition(TimeCondition.if_modified_since)
    )


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
