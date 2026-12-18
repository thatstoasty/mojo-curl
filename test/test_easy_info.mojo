from harness import TEST_ENDPOINT, run_suite
from std.sys import CompilationTarget
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Easy, Info, Result


# All tests perform a GET to {TEST_ENDPOINT}/get and then query info
# getters. Timing values are cumulative from the start of the transfer.


def test_request_size_is_positive() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.request_size() > 0)


def test_local_ip_is_set() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    var ip = easy.local_ip()
    assert_true(ip.byte_length() > 0)


def test_local_port_is_positive() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.local_port() > 0)


def test_total_time_is_positive() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.total_time() > 0.0)


def test_namelookup_time_is_nonnegative() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.namelookup_time() >= 0.0)


def test_connect_time_is_nonnegative() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.connect_time() >= 0.0)


def test_pretransfer_time_is_nonnegative() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.pretransfer_time() >= 0.0)


def test_starttransfer_time_is_nonnegative() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.starttransfer_time() >= 0.0)


def test_appconnect_time_positive_for_tls() raises -> None:
    # TLS handshake time must be > 0 for any HTTPS connection
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_true(easy.appconnect_time() > 0.0)


def test_speed_download_is_nonnegative() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_true(easy.speed_download() >= 0)


def test_size_getters_read_integer_codes() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/bytes/1024")
    easy.nobody()  # HEAD: headers only, so Content-Length is known without a body.
    easy.perform()
    assert_equal(easy.download_size(), 1024)
    assert_equal(easy.get_info_off_t(Info.SIZE_DOWNLOAD_T), 0)
    # The deprecated double code reports the same length.
    assert_equal(easy.get_info_float(Info.CONTENT_LENGTH_DOWNLOAD), 1024.0)


def test_os_errno_reports_refused_connection() raises -> None:
    # A successful transfer can still report a nonzero errno: libcurl keeps the errno of any
    # failed connection attempt, such as an IPv6 attempt failing with ENETUNREACH before IPv4
    # succeeds. So check a connection that is certain to fail instead.
    comptime ECONNREFUSED = 61 if CompilationTarget.is_macos() else 111
    var easy = Easy()
    easy.url("http://127.0.0.1:1/")
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.COULDNT_CONNECT)
    assert_equal(Int(easy.os_errno()), ECONNREFUSED)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
