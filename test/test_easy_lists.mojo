from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_false, assert_true

from mojo_curl import CurlList, Easy, HeaderOption


# ── helpers ───────────────────────────────────────────────────────────────────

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


def _list(var first: String, var second: String = "") raises -> CurlList:
    """A list of one entry, or two when `second` is not empty."""
    var list = CurlList()
    try:
        list.append(first^)
        if second:
            list.append(second^)
    except e:
        list^.free()
        raise e
    return list^


# ── proxy headers ─────────────────────────────────────────────────────────────

def test_proxy_headers_not_sent_to_server() raises -> None:
    var easy = Easy()
    var body = List[UInt8]()
    _ = (
        easy.url(TEST_ENDPOINT + "/headers")
        .http_headers(_list("X-Server-Header: yes"))
        .proxy_headers(_list("X-Proxy-Only: yes"))
        .header_opt(HeaderOption.separate)
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)
    var text = String(unsafe_from_utf8=body)
    assert_true("X-Server-Header" in text)
    assert_false("X-Proxy-Only" in text)


# ── HTTP 200 aliases ──────────────────────────────────────────────────────────

def test_http_200_aliases_allow_normal_response() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").http_200_aliases(_list("ICY 200 OK", "AYY 200 OK"))
    easy.perform()
    assert_equal(easy.response_code(), 200)


# ── lists for other protocols ─────────────────────────────────────────────────

def test_protocol_lists_accepted() raises -> None:
    # FTP, SMTP and telnet servers are not available to the tests, so only check that
    # libcurl accepts the lists and that the handle frees them when it closes.
    var easy = Easy()
    _ = (
        easy.quote(_list("NOOP"))
        .pre_quote(_list("NOOP"))
        .post_quote(_list("*NOOP"))
        .mail_rcpt(_list("<alice@example.com>", "<bob@example.com>"))
        .telnet_options(_list("TTYPE=vt100"))
    )


def test_list_replaced_and_cleared() raises -> None:
    # Each call frees the list it replaces, and an empty list clears the option.
    var easy = Easy()
    _ = easy.quote(_list("NOOP")).quote(_list("PWD", "NOOP")).quote(CurlList())
    _ = easy.proxy_headers(_list("X-One: 1")).proxy_headers(_list("X-Two: 2"))
    easy.reset()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
