from harness import TEST_ENDPOINT, run_suite
from std.os import remove, rmdir
from std.pathlib import Path
from std.tempfile import mkdtemp
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import AltSvcControl, Auth, CurlError, Easy, GSSAPIDelegation, HeaderOption, HSTSControl, NetRC, Result


# ── helpers ───────────────────────────────────────────────────────────────────

def _scheme() -> String:
    return String(TEST_ENDPOINT.split("://")[0])


def _authority() -> String:
    """The endpoint without its scheme, such as `httpbin.org` or `localhost:8080`."""
    return String(TEST_ENDPOINT.split("://")[1])


def _host() -> String:
    return String(_authority().split(":")[0])


def _expect_error(mut easy: Easy, code: Result) raises -> None:
    try:
        easy.perform()
    except e:
        assert_equal(e.code, code)
        return
    raise Error(String("perform should fail with ", code))


def _accept_or_not_built_in(e: CurlError) raises -> None:
    # Options that depend on how libcurl was built raise NOT_BUILT_IN, or
    # UNKNOWN_OPTION when the loaded libcurl predates them.
    assert_true(e.code == Result.NOT_BUILT_IN or e.code == Result.UNKNOWN_OPTION)


# ── HTTP and protocols ────────────────────────────────────────────────────────

def test_request_target_replaces_url_path() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").request_target("/status/204")
    easy.perform()
    assert_equal(easy.response_code(), 204)


def test_default_protocol_used_without_scheme() raises -> None:
    var easy = Easy()
    _ = easy.url(_authority() + "/get").default_protocol(_scheme())
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_disallow_username_in_url() raises -> None:
    var easy = Easy()
    _ = easy.url(_scheme() + "://user@" + _authority() + "/get").disallow_username_in_url()
    _expect_error(easy, Result.LOGIN_DENIED)


def test_protocols_str_blocks_other_protocols() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").protocols_str("ftp")
    _expect_error(easy, Result.UNSUPPORTED_PROTOCOL)


def test_redir_protocols_str_blocks_redirect() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/redirect/1").follow_location().redir_protocols_str("ftp")
    _expect_error(easy, Result.UNSUPPORTED_PROTOCOL)


def test_netrc_file_supplies_credentials() raises -> None:
    var dir = Path(mkdtemp())
    var netrc = dir / "netrc"
    netrc.write_text("machine " + _host() + " login user password passwd\n")
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/basic-auth/user/passwd").netrc(NetRC.required).netrc_file(netrc)
    easy.perform()
    assert_equal(easy.response_code(), 200)
    remove(netrc)
    rmdir(dir)


def test_hsts_cache_file_is_written() raises -> None:
    # libcurl only records HSTS for hosts reached over HTTPS.
    if _scheme() != "https":
        return
    var dir = Path(mkdtemp())
    var cache = dir / "hsts.txt"
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/response-headers?Strict-Transport-Security=max-age%3D3600")
        .hsts_ctrl(HSTSControl.ENABLE)
        .hsts(cache)
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)
    # libcurl writes the cache when the handle is closed.
    easy^.close()
    assert_true(_host() in cache.read_text())
    remove(cache)
    rmdir(dir)


# ── Connection ────────────────────────────────────────────────────────────────

def test_upkeep_after_transfer() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").upkeep_interval(1000)
    easy.perform()
    easy.upkeep()


def test_general_options_allow_transfer() raises -> None:
    var dir = Path(mkdtemp())
    var alt_svc = dir / "alt-svc.txt"
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .tcp_keep_cnt(5)
        .happy_eyeballs_timeout(100)
        .max_lifetime_conn(60)
        .dns_shuffle_addresses()
        .quick_exit()
        .keep_sending_on_error()
        .stream_weight(32)
        .transfer_text(enable=False)
        .crlf(enable=False)
        .header_opt(HeaderOption.separate)
        .server_response_timeout(30)
        .server_response_timeout_ms(30_000)
        .suppress_connect_headers()
        .proxy_transfer_mode(enable=False)
        .proxy_service_name("HTTP")
        .service_name("HTTP")
        .socks5_auth(Auth.BASIC)
        .socks5_gssapi_nec(enable=False)
        .ssl_enable_alpn()
        .ca_cache_timeout(3600)
        .gssapi_delegation(GSSAPIDelegation.none)
        .alt_svc_ctrl(AltSvcControl.H1 | AltSvcControl.H2)
        .alt_svc(alt_svc)
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)
    easy^.close()
    if alt_svc.exists():
        remove(alt_svc)
    rmdir(dir)


def test_proxy_options_accepted() raises -> None:
    # Nothing is performed: these only matter with a proxy or a PROXY-protocol server.
    var easy = Easy()
    _ = (
        easy.pre_proxy("socks5://localhost:1080")
        .haproxy_protocol(enable=False)
        .haproxy_client_ip("192.0.2.1")
        .proxy_ssl_cert_blob("not a certificate".as_bytes())
        .proxy_ssl_key_blob("not a key".as_bytes())
    )


def test_tcp_fastopen_accepted_or_not_built_in() raises -> None:
    var easy = Easy()
    try:
        _ = easy.tcp_fastopen()
    except e:
        _accept_or_not_built_in(e)


def test_dns_source_options_need_c_ares() raises -> None:
    # Only libcurl built with c-ares accepts these.
    var easy = Easy()
    try:
        _ = easy.dns_interface("lo0").dns_local_ip4("127.0.0.1").dns_local_ip6("::1")
    except e:
        _accept_or_not_built_in(e)


# ── TLS ───────────────────────────────────────────────────────────────────────

def test_ssl_ec_curves_allow_connection() raises -> None:
    if _scheme() != "https":
        return
    var easy = Easy()
    try:
        _ = easy.ssl_ec_curves("X25519:P-256")
    except e:
        _accept_or_not_built_in(e)
        return
    _ = easy.url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_tls_handshake_options_accepted_or_not_built_in() raises -> None:
    var easy = Easy()
    try:
        _ = easy.ssl_signature_algorithms("ECDSA+SHA256:RSA-PSS+SHA256")
    except e:
        _accept_or_not_built_in(e)
    try:
        _ = easy.ech("false")
    except e:
        _accept_or_not_built_in(e)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
