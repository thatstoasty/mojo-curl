from harness import run_suite
from mojo_curl.curl.types import CURLUE_NO_QUERY
from std.testing import TestSuite, assert_equal, assert_raises, assert_true

from mojo_curl import URL, URLError, URLFlag, URLPart


def test_get_parts() raises -> None:
    var url = URL("https://user:secret@example.com:8443/a/b?x=1#top")
    assert_equal(url.get(URLPart.scheme), "https")
    assert_equal(url.get(URLPart.user), "user")
    assert_equal(url.get(URLPart.password), "secret")
    assert_equal(url.get(URLPart.host), "example.com")
    assert_equal(url.get(URLPart.port), "8443")
    assert_equal(url.get(URLPart.path), "/a/b")
    assert_equal(url.get(URLPart.query), "x=1")
    assert_equal(url.get(URLPart.fragment), "top")


def test_default_port_flag() raises -> None:
    var url = URL("https://example.com/")
    assert_equal(url.get(URLPart.port, URLFlag.DEFAULT_PORT), "443")


def test_missing_part_raises_its_code() raises -> None:
    var url = URL("https://example.com/")
    try:
        _ = url.get(URLPart.query)
    except e:
        assert_equal(e.code, CURLUE_NO_QUERY)
        return
    raise Error("get should fail for a missing query")


def test_malformed_url_raises() raises -> None:
    with assert_raises():
        _ = URL("https://exa mple.com/")


def test_guess_scheme() raises -> None:
    var url = URL("example.com", URLFlag.GUESS_SCHEME)
    assert_equal(String(url), "http://example.com/")


def test_set_and_clear_parts() raises -> None:
    var url = URL("https://example.com/search?q=mojo#results")
    _ = url.set(URLPart.path, "/docs").clear(URLPart.query).clear(URLPart.fragment).set(URLPart.port, "8080")
    assert_equal(String(url), "https://example.com:8080/docs")


def test_build_from_empty() raises -> None:
    var url = URL()
    _ = url.set(URLPart.scheme, "https").set(URLPart.host, "example.com").set(URLPart.path, "/x")
    assert_equal(String(url), "https://example.com/x")


def test_set_url_resolves_relative() raises -> None:
    var url = URL("https://example.com/a/b/c")
    _ = url.set(URLPart.url, "../d")
    assert_equal(String(url), "https://example.com/a/d")


def test_encode_and_append_query() raises -> None:
    var url = URL("https://example.com/?a=1")
    _ = url.set(URLPart.query, "b=x y", URLFlag.URLENCODE | URLFlag.APPENDQUERY)
    assert_equal(url.get(URLPart.query), "a=1&b=x+y")
    assert_equal(url.get(URLPart.query, URLFlag.URLDECODE), "a=1&b=x y")


def test_copy_is_independent() raises -> None:
    var url = URL("https://example.com/one")
    var copy = url.copy()
    _ = copy.set(URLPart.path, "/two")
    assert_equal(String(url), "https://example.com/one")
    assert_equal(String(copy), "https://example.com/two")


def test_empty_url_writes_error() raises -> None:
    var url = URL()
    assert_true(String(url).startswith("<URLError("))


def test_flags_write_names() raises -> None:
    assert_equal(String(URLFlag.URLENCODE | URLFlag.APPENDQUERY), "CURLU_URLENCODE | CURLU_APPENDQUERY")
    assert_equal(String(URLFlag.NONE), "0")


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
