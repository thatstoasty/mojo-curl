from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import CURLSSLBACKEND_NONE, MutExternalPointer
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_false, assert_true

from mojo_curl import Auth, Easy, HTTPVersion, InfoError, ProxyError


def _discard(
    contents: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    return size * nmemb


def _assert_unavailable(error: InfoError) raises -> None:
    match error:
        case .unavailable(_):
            pass
        case .curl(e):
            raise Error(t"expected InfoError.unavailable, got {e}")


def _https() -> Bool:
    return TEST_ENDPOINT.startswith("https://")


def _get(path: String) raises -> Easy:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + path).write_function(_discard)
    easy.perform()
    return easy^


# ── request and response ──────────────────────────────────────────────────────

def test_effective_method() raises -> None:
    var easy = _get("/get")
    assert_equal(easy.effective_method(), "GET")
    var custom = Easy()
    _ = custom.url(TEST_ENDPOINT + "/delete").custom_request("DELETE").write_function(_discard)
    custom.perform()
    assert_equal(custom.effective_method(), "DELETE")


def test_negotiated_http_version() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").http_version(HTTPVersion.v1_1).write_function(_discard)
    easy.perform()
    assert_true(easy.negotiated_http_version() == HTTPVersion.v1_1)


def test_http_version_from_code_round_trips() raises -> None:
    for version in [HTTPVersion.none, HTTPVersion.v1_1, HTTPVersion.v2_0, HTTPVersion.v3]:
        assert_true(HTTPVersion.from_code(version.code()).value() == version)
    assert_false(Bool(HTTPVersion.from_code(99)))


def test_used_referer() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").referer("https://example.com/from").write_function(_discard)
    easy.perform()
    assert_equal(easy.used_referer(), "https://example.com/from")


def test_used_referer_unavailable_without_one() raises -> None:
    var easy = _get("/get")
    try:
        _ = easy.used_referer()
    except e:
        _assert_unavailable(e)
        return
    raise Error("used_referer should fail with no Referer header")


def test_retry_after() raises -> None:
    var easy = _get("/response-headers?Retry-After=120")
    assert_equal(easy.retry_after(), 120)


def test_connection_details() raises -> None:
    var easy = _get("/get")
    assert_equal(easy.num_connects(), 1)
    assert_true(easy.conn_id() >= 0)
    assert_true(easy.xfer_id() >= 0)
    assert_false(easy.used_proxy())
    assert_true(easy.proxy_error().value() == ProxyError.ok)


def test_bytes_delivered() raises -> None:
    var easy = _get("/bytes/1024")
    assert_equal(easy.bytes_delivered(), 1024)


# ── auth ──────────────────────────────────────────────────────────────────────

def test_http_auth_available() raises -> None:
    var easy = _get("/basic-auth/user/secret")
    assert_equal(easy.response_code(), 401)
    assert_true(Auth.BASIC in easy.http_auth_available())
    assert_true(easy.proxy_auth_available() == Auth.NONE)


def test_http_auth_used() raises -> None:
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/basic-auth/user/secret")
        .http_auth(Auth.BASIC)
        .username("user")
        .password("secret")
        .write_function(_discard)
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)
    assert_true(easy.http_auth_used() == Auth.BASIC)
    assert_true(easy.proxy_auth_used() == Auth.NONE)


# ── TLS ───────────────────────────────────────────────────────────────────────

def test_ssl_verify_result() raises -> None:
    if not _https():
        return
    var easy = _get("/get")
    assert_equal(easy.ssl_verify_result(), 0)
    assert_equal(easy.proxy_ssl_verify_result(), 0)


def test_ssl_engines_and_ca_defaults() raises -> None:
    var easy = Easy()
    var engines = easy.ssl_engines()
    engines^.free()
    # A build may have no default bundle or directory; then the getter raises.
    try:
        _ = easy.ca_info_default()
    except e:
        _assert_unavailable(e)
    try:
        _ = easy.ca_path_default()
    except e:
        _assert_unavailable(e)


def test_certificate_info() raises -> None:
    if not _https():
        return
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").cert_info().write_function(_discard)
    easy.perform()
    var chain = easy.certificate_info()
    assert_true(len(chain) > 0)
    var has_subject = False
    for line in chain[0]:
        if line.startswith("Subject:"):
            has_subject = True
    assert_true(has_subject)


def test_unsafe_tls_session_info() raises -> None:
    if not _https():
        return
    var easy = _get("/get")
    var session = easy.unsafe_tls_session_info()
    assert_true(session.backend != CURLSSLBACKEND_NONE)


# ── timings ───────────────────────────────────────────────────────────────────

def test_timings_in_microseconds() raises -> None:
    var easy = _get("/get")
    var total = easy.total_time_us()
    assert_true(total > 0)
    assert_true(easy.name_lookup_time_us() <= easy.connect_time_us())
    assert_true(easy.connect_time_us() <= easy.app_connect_time_us() or easy.app_connect_time_us() == 0)
    assert_true(easy.pre_transfer_time_us() <= easy.post_transfer_time_us())
    assert_true(easy.post_transfer_time_us() <= easy.start_transfer_time_us())
    assert_true(easy.start_transfer_time_us() <= total)
    assert_equal(easy.redirect_time_us(), 0)
    assert_true(easy.queue_time_us() >= 0)
    assert_true(easy.early_data_sent() >= 0)
    # The seconds getter reads the same clock, with less precision.
    assert_true(abs(Float64(total) / 1_000_000 - easy.total_time()) < 0.001)


def test_redirect_time_us() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/redirect/1").follow_location().write_function(_discard)
    easy.perform()
    assert_true(easy.redirect_time_us() > 0)


# ── sockets ───────────────────────────────────────────────────────────────────

def test_active_socket_with_connect_only() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT).connect_only()
    easy.perform()
    assert_true(easy.active_socket() >= 0)


def test_active_socket_without_connection() raises -> None:
    var easy = Easy()
    assert_equal(easy.active_socket(), -1)


# ── other protocols ───────────────────────────────────────────────────────────

def test_other_protocol_info_without_transfer() raises -> None:
    var easy = Easy()
    assert_true(easy.next_rtsp_client_cseq() >= 0)
    assert_true(easy.next_rtsp_server_cseq() >= 0)
    assert_true(easy.received_rtsp_cseq() >= 0)
    for getter in [0, 1]:
        try:
            if getter == 0:
                _ = easy.ftp_entry_path()
            else:
                _ = easy.received_rtsp_session_id()
        except e:
            _assert_unavailable(e)
            continue
        raise Error("there is no FTP or RTSP session to report")


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
