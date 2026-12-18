from harness import TEST_ENDPOINT, run_suite
from std.testing import TestSuite, assert_equal, assert_false, assert_true

from mojo_curl import CurlList, Easy


def test_http_headers_set_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    var headers = CurlList({
        "X-Custom-Header": "test-value",
        "Accept": "application/json",
    })
    _ = easy.http_headers(headers^)
    easy.perform()


def test_response_headers_not_empty() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    var hdrs = easy.headers()
    assert_true(len(hdrs) > 0)


def test_response_headers_has_content_type() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/json")
    easy.perform()
    var hdrs = easy.headers()
    var lower_headers = {pair.key.lower() : pair.value for pair in hdrs.items()}
    assert_true("content-type" in lower_headers, "content-type header not in headers")
    assert_true("json" in lower_headers["content-type"], "content-type header was not json")


def test_show_header_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").show_header(show=True)
    easy.perform()


def test_referer_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").referer(TEST_ENDPOINT + "/referrer")
    easy.perform()


def test_follow_location_follows_redirect() raises -> None:
    var easy = Easy()
    # /redirect/1 returns a 302 to /get
    _ = easy.url(TEST_ENDPOINT + "/redirect/1").follow_location()
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_headers_after_redirect_are_from_final_response() raises -> None:
    var easy = Easy()
    # /redirect/1 returns a 302 (with a `location` header) to /get.
    _ = easy.url(TEST_ENDPOINT + "/redirect/1").follow_location()
    easy.perform()
    var hdrs = easy.headers()
    var lower_headers = {pair.key.lower() : pair.value for pair in hdrs.items()}
    assert_false("location" in lower_headers)
    assert_true("json" in lower_headers["content-type"])


def test_redirect_count_after_follow() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/redirect/2").follow_location()
    easy.perform()
    assert_equal(easy.redirect_count(), 2)


def test_redirect_url_without_follow() raises -> None:
    var easy = Easy()
    # Do NOT follow the redirect so redirect_url is populated
    _ = easy.url(TEST_ENDPOINT + "/redirect-to?url=" + TEST_ENDPOINT + "/get")
    easy.perform()
    var code = easy.response_code()
    if (code // 100) == 3:
        var rurl = easy.redirect_url()
        assert_true(rurl.byte_length() > 0)


def test_http_headers_remove_accept() raises -> None:
    # Empty value removes the header
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    var headers = CurlList({"Accept": ""})
    _ = easy.http_headers(headers^)
    easy.perform()


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
