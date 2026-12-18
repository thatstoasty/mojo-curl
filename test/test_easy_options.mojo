from harness import TEST_ENDPOINT, run_suite
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Easy, IpResolve, Netrc


# ── Behavior options ──────────────────────────────────────────────────────────

def test_verbose_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.verbose().url(TEST_ENDPOINT + "/get")
    easy.perform()


def test_accept_encoding_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").accept_encoding("gzip")
    easy.perform()


# ── Connection options ────────────────────────────────────────────────────────

def test_dns_cache_timeout_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").dns_cache_timeout(60)
    easy.perform()


def test_timeout_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").timeout(10_000)
    easy.perform()


def test_connect_timeout_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").connect_timeout(5_000)
    easy.perform()


def test_ip_resolve_any_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    # CURL_IPRESOLVE_WHATEVER = 0
    _ = easy.ip_resolve(IpResolve.any)
    easy.perform()


def test_tcp_keep_alive_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").tcp_keep_alive(enable=True)
    easy.perform()


def test_tcp_keep_idle_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").tcp_keep_alive(enable=True).tcp_keep_idle(60)
    easy.perform()


def test_tcp_keep_intvl_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").tcp_keep_alive(enable=True).tcp_keep_intvl(30)
    easy.perform()


def test_max_connects_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").max_connects(1)
    easy.perform()


def test_set_local_port_range_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").set_local_port(0).local_port_range(1)
    easy.perform()


def test_max_redirections_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/redirect/1").follow_location().max_redirections(5)
    easy.perform()


# def test_resolve_overrides_dns() raises -> None:
#     # Map httpbin.org:443 to a known IP so curl skips DNS lookup
#     var easy = Easy()
#     var hosts = CurlList()
#     try:
#         hosts.append("httpbin.org:443:54.211.60.7")
#         _ = easy.resolve(hosts)
#     except e:
#         hosts^.free()
#         raise e
#     _ = easy.url("https://httpbin.org/get")
#     var result = easy.perform()
#     hosts^.free()
#     assert_equal(result, Result.OK)


# ── Protocol options ──────────────────────────────────────────────────────────

def test_range_bytes() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/range/1024").range("0-511")
    easy.perform()
    # Server returns 206 Partial Content for a byte-range request
    assert_equal(easy.response_code(), 206)


# ── Cookie options ────────────────────────────────────────────────────────────

def test_cookie_file_enables_engine() raises -> None:
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/cookies/set?session=abc")
        .follow_location()
        .cookie_file(None)  # Enable the cookie engine without reading a file.
    )
    easy.perform()


def test_cookie_list_adds_cookie() raises -> None:
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .cookie_file(None)  # Enable the cookie engine without reading a file.
        .cookie_list(".httpbin.org\tTRUE\t/\tFALSE\t4102444800\tsession\tabc")
    )
    easy.perform()


def test_cookies_returns_list() raises -> None:
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/cookies/set?k=v")
        .follow_location()
        .cookie_file(None)  # Enable the cookie engine without reading a file.
    )
    easy.perform()
    var jar = easy.cookies()
    # The jar is valid (may or may not contain cookies depending on redirect handling)
    jar^.free()


# ── Utility ───────────────────────────────────────────────────────────────────

def test_escape_encodes_spaces() raises -> None:
    var easy = Easy()
    var encoded = easy.escape("hello world")
    assert_true("hello" in encoded)
    assert_true("world" in encoded)
    # Space should be encoded (as %20 or +)
    assert_true(" " not in encoded)


def test_netrc_returns_ok() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get")
    # CURL_NETRC_OPTIONAL = 1
    _ = easy.netrc(Netrc.optional)
    easy.perform()


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
