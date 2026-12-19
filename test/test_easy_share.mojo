from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import CURLSHE_IN_USE, MutExternalPointer
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_false, assert_true

from mojo_curl import URL, CurlError, Easy, Result, Share, ShareData, URLPart


def _collect(
    contents: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    var buffer = userdata.value().unsafe_bitcast[List[UInt8]]()
    buffer[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(size * nmemb)))
    return size * nmemb


def _discard(
    contents: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    return size * nmemb


# ── error detail ──────────────────────────────────────────────────────────────

def test_perform_error_has_detail() raises -> None:
    var easy = Easy()
    _ = easy.url("http://127.0.0.1:1/")
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.COULDNT_CONNECT)
        assert_true("127.0.0.1" in e.detail)
        assert_true(e.detail in String(e))
        return
    raise Error("perform should fail")


def test_error_detail_survives_reset_and_move() raises -> None:
    var easy = Easy()
    easy.reset()
    var moved = easy^
    _ = moved.url("http://127.0.0.1:1/")
    try:
        moved.perform()
    except e:
        assert_true("127.0.0.1" in e.detail)
        return
    raise Error("perform should fail")


def test_detail_cleared_after_success() raises -> None:
    var easy = Easy()
    _ = easy.url("http://127.0.0.1:1/")
    try:
        easy.perform()
    except:
        pass
    # A later failure that writes no detail must not show the earlier one.
    _ = easy.url(TEST_ENDPOINT + "/status/404").fail_on_error().write_function(_discard)
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.HTTP_RETURNED_ERROR)
        assert_false("127.0.0.1" in e.detail)
        return
    raise Error("perform should fail")


def test_setter_error_has_no_detail() raises -> None:
    var error = CurlError(Result.UNKNOWN_OPTION)
    assert_equal(error.detail, "")
    assert_false(String(error).endswith(": "))


# ── curlu ─────────────────────────────────────────────────────────────────────

def test_curlu_transfer() raises -> None:
    var url = URL(TEST_ENDPOINT)
    _ = url.set(URLPart.path, "/get").set(URLPart.query, "source=curlu")
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/status/500").curlu(url^).write_function(_discard)
    easy.perform()
    # `curlu` wins over `url`.
    assert_equal(easy.response_code(), 200)
    assert_true(easy.effective_url().endswith("/get?source=curlu"))


def test_reset_forgets_curlu() raises -> None:
    var easy = Easy()
    _ = easy.curlu(URL(TEST_ENDPOINT + "/status/500"))
    easy.reset()
    _ = easy.url(TEST_ENDPOINT + "/get").write_function(_discard)
    easy.perform()
    assert_equal(easy.response_code(), 200)


# ── share ─────────────────────────────────────────────────────────────────────

def test_share_cookies_between_handles() raises -> None:
    var share = Share()
    _ = share.share(ShareData.cookie)

    var first = Easy()
    _ = first.url(TEST_ENDPOINT + "/cookies/set?flavor=mojo").cookie_file(None).share(share).write_function(_discard)
    first.perform()

    var body = List[UInt8]()
    var second = Easy()
    _ = (
        second.url(TEST_ENDPOINT + "/cookies")
        .cookie_file(None)
        .share(share)
        .write_function(_collect)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    second.perform()
    assert_true("mojo" in String(unsafe_from_utf8=body))


def test_share_outlives_its_variable() raises -> None:
    var easy = Easy()
    var share = Share()
    _ = share.share(ShareData.dns).share(ShareData.ssl_session)
    _ = easy.share(share)
    _ = share^
    _ = easy.url(TEST_ENDPOINT + "/get").write_function(_discard)
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_share_in_use_cannot_change() raises -> None:
    var share = Share()
    var easy = Easy()
    _ = easy.share(share)
    var code = 0
    try:
        _ = share.share(ShareData.cookie)
    except e:
        code = Int(e.code)
    # Mojo destroys `easy` after its last use, which would detach it from the share first.
    _ = easy^
    assert_equal(code, Int(CURLSHE_IN_USE))


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
