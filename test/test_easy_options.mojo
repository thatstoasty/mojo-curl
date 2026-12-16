from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Easy, IpResolve, Netrc


# ── Behavior options ──────────────────────────────────────────────────────────

def test_verbose_returns_ok() raises -> None:
    var easy = Easy()
    easy.verbose(verbose=True)
    easy.url("https://httpbin.org/get")
    easy.perform()


def test_accept_encoding_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.accept_encoding("gzip")
    easy.perform()


# ── Connection options ────────────────────────────────────────────────────────

def test_dns_cache_timeout_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.dns_cache_timeout(60)
    easy.perform()


def test_timeout_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.timeout(10_000)
    easy.perform()


def test_connect_timeout_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.connect_timeout(5_000)
    easy.perform()


def test_ip_resolve_any_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    # CURL_IPRESOLVE_WHATEVER = 0
    easy.ip_resolve(IpResolve.any)
    easy.perform()


def test_tcp_keepalive_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.tcp_keepalive(enable=True)
    easy.perform()


def test_tcp_keepidle_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.tcp_keepalive(enable=True)
    easy.tcp_keepidle(60)
    easy.perform()


def test_tcp_keepintvl_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.tcp_keepalive(enable=True)
    easy.tcp_keepintvl(30)
    easy.perform()


def test_max_connects_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.max_connects(1)
    easy.perform()


def test_set_local_port_range_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.set_local_port(0)
    easy.local_port_range(1)
    easy.perform()


def test_max_redirections_returns_ok() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/redirect/1")
    easy.follow_location()
    easy.max_redirections(5)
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
#         raise e^
#     _ = easy.url("https://httpbin.org/get")
#     var result = easy.perform()
#     hosts^.free()
#     assert_equal(result, Result.OK)


# ── Protocol options ──────────────────────────────────────────────────────────

def test_range_bytes() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/range/1024")
    easy.range("0-511")
    easy.perform()
    # Server returns 206 Partial Content for a byte-range request
    assert_equal(easy.response_code(), 206)


# ── Cookie options ────────────────────────────────────────────────────────────

def test_cookie_file_enables_engine() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/cookies/set?session=abc")
    easy.follow_location()
    easy.cookie_file(None)  # Enable the cookie engine without reading a file.
    easy.perform()


def test_cookie_list_adds_cookie() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.cookie_file(None)  # Enable the cookie engine without reading a file.
    easy.cookie_list(".httpbin.org\tTRUE\t/\tFALSE\t4102444800\tsession\tabc")
    easy.perform()


def test_cookies_returns_list() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/cookies/set?k=v")
    easy.follow_location()
    easy.cookie_file(None)  # Enable the cookie engine without reading a file.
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
    easy.url("https://httpbin.org/get")
    # CURL_NETRC_OPTIONAL = 1
    easy.netrc(Netrc.optional)
    easy.perform()


def main() raises -> None:
    TestSuite.discover_tests[__functions_in_module()]().run()
