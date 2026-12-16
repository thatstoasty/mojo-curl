from mojo_curl.curl.types import MutExternalPointer
from std import os
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from std.time import sleep

from mojo_curl import CurlHeaderResult, CurlList, Easy, HTTPVersion, ProxyType, Result, SSLVersion, TimeCondition


def _perform(easy: Easy) raises -> Result:
    """Perform the request, retrying while httpbin rate-limits body-echo requests (HTTP 429)."""
    var result = easy.perform()
    var retries = 0
    while result == Result.OK and easy.response_code() == 429 and retries < 3:
        sleep(1.1)
        result = easy.perform()
        retries += 1
    return result


def _buffer_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: MutExternalPointer[NoneType],
) abi("C") -> c_size_t:
    var realsize = size * nmemb
    var buf = userdata.unsafe_bitcast[List[UInt8]]()
    buf[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(realsize)))
    return realsize


def test_cainfo_blob_verifies_https() raises -> None:
    """A `*_blob` option must receive a `struct curl_blob`, not the raw bytes."""
    var pem: List[UInt8]
    with open(os.getenv("CONDA_PREFIX") + "/ssl/cacert.pem", "r") as f:
        pem = f.read_bytes()
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    assert_equal(easy.ssl_cainfo_blob(pem), Result.OK)
    assert_equal(easy.perform(), Result.OK)
    assert_equal(easy.response_code(), 200)


def test_post_fields_without_nul_terminator() raises -> None:
    """`post_fields` must send exactly the span, even when no NUL byte follows it."""
    var data: List[UInt8] = [UInt8(ord("a")), UInt8(ord("=")), UInt8(ord("1"))]
    # Fill the rest of the allocation so a `strlen` read would run past the data.
    data.reserve(64)
    var body = List[UInt8]()
    var easy = Easy()
    _ = easy.url("https://httpbin.org/post")
    assert_equal(easy.post_fields(data), Result.OK)
    _ = easy.write_function(_buffer_callback)
    _ = easy.write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    var result = _perform(easy)
    # libcurl reads `data` during `perform`; keep it alive until then.
    _ = data^
    assert_equal(result, Result.OK)
    var text = String(unsafe_from_utf8=body)
    assert_true('"a": "1"' in text, text)


def test_post_fields_copy_without_nul_terminator() raises -> None:
    """`post_fields_copy` must copy exactly the span, so the data may be freed before `perform`."""
    var body = List[UInt8]()
    var easy = Easy()
    _ = easy.url("https://httpbin.org/post")
    var data: List[UInt8] = [UInt8(ord("b")), UInt8(ord("=")), UInt8(ord("2"))]
    data.reserve(64)
    assert_equal(easy.post_fields_copy(data), Result.OK)
    _ = data^
    _ = easy.write_function(_buffer_callback)
    _ = easy.write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    var result = _perform(easy)
    assert_equal(result, Result.OK)
    var text = String(unsafe_from_utf8=body)
    assert_true('"b": "2"' in text, text)


def test_escape_encodes_and_frees() raises -> None:
    var easy = Easy()
    assert_equal(easy.escape("a b&c/d"), "a%20b%26c%2Fd")
    # Repeated calls exercise freeing libcurl's buffer each time.
    for _ in range(1000):
        _ = easy.escape("hello world")


def test_redirect_url_unavailable_is_info_error() raises -> None:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    assert_equal(easy.perform(), Result.OK)
    try:
        _ = easy.redirect_url()
    except e:
        match e:
            case .unavailable(_):
                return
            case .curl(err):
                raise Error(t"expected InfoError.unavailable, got {err}")
    raise Error("expected redirect_url() to raise without a redirect")


def test_resolve_empty_list_raises_empty_list_error() raises -> None:
    var easy = Easy()
    var list = CurlList()
    try:
        _ = easy.resolve(list)
    except e:
        list^.free()
        assert_equal(e.option, "resolve")
        return
    list^.free()
    raise Error("expected resolve() to raise for an empty list")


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
    assert_equal(easy.ssl_min_max_version(SSLVersion.tlsv1_2, SSLVersion.tlsv1_3), Result.OK)
    assert_equal(easy.ssl_version(SSLVersion.tlsv1_2), Result.OK)
    assert_equal(easy.proxy_type(ProxyType.socks5), Result.OK)
    assert_equal(easy.time_condition(TimeCondition.if_modified_since), Result.OK)


def main() raises -> None:
    TestSuite.discover_tests[__functions_in_module()]().run()
