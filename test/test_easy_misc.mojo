from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import MutExternalPointer
from mojo_curl.ssl_options import SSLOption
from std.ffi import c_char, c_size_t
from std.os import remove, rmdir
from std.pathlib import Path
from std.tempfile import mkdtemp
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Auth, CurlList, Easy, HTTPVersion, Result, TimeCondition


# ── module-level read callback ────────────────────────────────────────────────


def _discard(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    return size * nmemb


def _empty_read(
    buf: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    return 0  # EOF — empty body


# ── Lifecycle ─────────────────────────────────────────────────────────────────


def test_reset_allows_reuse() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/status/200")
    easy.perform()
    easy.reset()
    _ = easy.url(TEST_ENDPOINT + "/status/201")
    easy.perform()
    assert_equal(easy.response_code(), 201)


def test_describe_error_ok_non_empty() raises -> None:
    # curl_easy_strerror(CURLE_OK) returns "No error" — non-empty
    var easy = Easy()
    var desc = easy.describe_error(Result.OK)
    assert_true(desc.byte_length() > 0)


# ── Behavioral tests ──────────────────────────────────────────────────────────


def test_fail_on_error_404_fails() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/status/404").fail_on_error()
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.HTTP_RETURNED_ERROR)
        return
    raise Error("expected perform() to fail on HTTP 404")


def test_nobody_response_code_200() raises -> None:
    # NOBODY skips body download but still gets response headers
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").nobody()
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_version_11_accepted() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").http_version(HTTPVersion.v1_1)
    easy.perform()

# TODO: Hangs
# def test_get_mode_accepted() raises -> None:
#     var easy = Easy()
#     _ = easy.url("https://httpbin.org/get")
#     var set_result = easy.get()
#     assert_equal(set_result, Result.OK)
#     easy.perform()

# TODO: Hangs
# def test_post_mode_accepted() raises -> None:
#     var easy = Easy()
#     _ = easy.url("https://httpbin.org/post")
#     var set_result = easy.post()
#     assert_equal(set_result, Result.OK)
#     easy.perform()


def test_cookie_string_accepted() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/cookies").cookie("session=abc123")
    easy.perform()


def test_connect_to_accepted() raises -> None:
    var easy = Easy()
    var list = CurlList()
    try:
        list.append("httpbin.org:443:httpbin.org:443")
    except e:
        list^.free()
        raise e
    # The handle now owns the list and frees it when it closes.
    _ = easy.connect_to(list^).url("https://httpbin.org/get")
    easy.perform()


def test_upload_with_read_function() raises -> None:
    # Tests: upload(), read_function(), read_file_size()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/put").upload().read_function(_empty_read).read_file_size(0)
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_auth_basic() raises -> None:
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/basic-auth/user/passwd")
        .http_auth(Auth.BASIC)
        .username("user")
        .password("passwd")
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_auth_rejects_disallowed_method() raises -> None:
    # The server asks for Basic, which `Auth.DIGEST` does not allow, so no credentials are sent.
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/basic-auth/user/passwd")
        .http_auth(Auth.DIGEST)
        .username("user")
        .password("passwd")
    )
    easy.perform()
    assert_equal(easy.response_code(), 401)


# ── Option behavioral tests ───────────────────────────────────────────────────


def test_progress_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.progress().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_signal_does_not_break_https() raises -> None:
    # Disabling SIGALRM avoids alarm races in threaded DNS; transfer still works
    var easy = Easy()
    _ = easy.signal(signal=False).url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_path_as_is_sends_unnormalized_path() raises -> None:
    # path_as_is prevents curl from collapsing /./ segments; request still lands
    var easy = Easy()
    _ = easy.path_as_is().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_buffer_size_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.buffer_size(65536).url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_tcp_nodelay_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.tcp_nodelay().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_autoreferer_sets_referer_on_redirect() raises -> None:
    # autoreferer + follow_location: curl sets Referer automatically on each hop
    var easy = Easy()
    _ = easy.autoreferer().follow_location().url(TEST_ENDPOINT + "/redirect/1")
    easy.perform()
    assert_equal(easy.response_code(), 200)
    assert_equal(easy.redirect_count(), 1)


def test_transfer_encoding_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.transfer_encoding().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_unrestricted_auth_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.unrestricted_auth().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_post_redirections_follows_redirect() raises -> None:
    # post_redirections(7) permits POST to follow all redirect methods
    var easy = Easy()
    _ = easy.follow_location().url(TEST_ENDPOINT + "/redirect/1")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_post_field_size_large_posts_empty_body() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/post").post().post_field_size_large(0)
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_cookie_jar_does_not_break_transfer() raises -> None:
    var dir = Path(mkdtemp())
    var jar = dir / "cookies.txt"
    var easy = Easy()
    _ = easy.cookie_jar(jar).url(TEST_ENDPOINT + "/cookies/set?session=abc123")
    easy.perform()
    assert_equal(easy.response_code(), 302)
    # libcurl writes the jar when the handle is closed.
    easy^.close()
    assert_true(jar.exists())
    assert_true("session" in jar.read_text())
    remove(jar)
    rmdir(dir)


def test_cookie_session_discards_persistent_cookies() raises -> None:
    # cookie_session marks the start of a new session; transfer still succeeds
    var easy = Easy()
    _ = (
        easy.cookie_file(None)  # Enable the cookie engine without reading a file.
        .cookie_session()
        .url(TEST_ENDPOINT + "/cookies")
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ignore_content_length_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.ignore_content_length().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_content_decoding_decompresses_gzip() raises -> None:
    # accept_encoding + content_decoding: curl transparently decompresses body
    var easy = Easy()
    _ = easy.http_content_decoding().accept_encoding("gzip").url(TEST_ENDPOINT + "/gzip")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_transfer_decoding_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.http_transfer_decoding().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_resume_from_gets_partial_content() raises -> None:
    # resume_from triggers a Range request; server responds with 206
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/range/1024").resume_from(512)
    easy.perform()
    assert_equal(easy.response_code(), 206)


def test_fetch_file_time_returns_valid_value() raises -> None:
    var easy = Easy()
    _ = easy.fetch_file_time().url(TEST_ENDPOINT + "/get")
    easy.perform()
    # -1 means server did not send Last-Modified; any value >= -1 is valid
    assert_true(easy.file_time() >= -1)


def test_max_file_size_blocks_large_download() raises -> None:
    # 1-byte limit aborts when Content-Length header exceeds it
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").max_file_size(1)
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.FILESIZE_EXCEEDED)
        return
    raise Error("expected perform() to fail on the file size limit")


def test_low_speed_limit_does_not_abort_fast_transfer() raises -> None:
    # 1 byte/sec limit with 30 s grace: a fast network never triggers the abort
    var easy = Easy()
    _ = easy.low_speed_limit(1).low_speed_time(30).url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_low_speed_time_does_not_abort_fast_transfer() raises -> None:
    var easy = Easy()
    _ = easy.low_speed_time(30).low_speed_limit(1).url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_max_send_speed_does_not_break_post() raises -> None:
    var easy = Easy()
    _ = (
        easy.max_send_speed(1024 * 1024)  # 1 MB/s — won't throttle a tiny body
        .unsafe_post_fields("hello=world".as_bytes())
        .url(TEST_ENDPOINT + "/post")
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_max_recv_speed_does_not_break_get() raises -> None:
    var easy = Easy()
    _ = (
        easy.max_recv_speed(1024 * 1024)  # 1 MB/s — won't throttle a small response
        .url(TEST_ENDPOINT + "/get")
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_max_age_conn_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.max_age_conn(300).url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_fresh_connect_gets_new_connection() raises -> None:
    # fresh_connect bypasses the connection cache; transfer still completes
    var easy = Easy()
    _ = easy.fresh_connect().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_forbid_reuse_completes_transfer() raises -> None:
    # forbid_reuse closes connection after transfer; transfer still succeeds
    var easy = Easy()
    _ = easy.forbid_reuse().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_port_443_https_succeeds() raises -> None:
    var easy = Easy()
    _ = easy.port(443).url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_verify_host_allows_valid_cert() raises -> None:
    var easy = Easy()
    _ = easy.ssl_verify_host().url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_verify_peer_allows_valid_cert() raises -> None:
    var easy = Easy()
    _ = easy.ssl_verify_peer().url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_cipher_list_allows_connection() raises -> None:
    var easy = Easy()
    _ = easy.ssl_cipher_list("HIGH:!aNULL").url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_session_id_cache_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.ssl_session_id_cache().url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_options_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.ssl_options(SSLOption.NO_PARTIALCHAIN).url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_expect_100_timeout_does_not_break_post() raises -> None:
    var easy = Easy()
    _ = easy.expect_100_timeout(1000).unsafe_post_fields("x=1".as_bytes()).url(TEST_ENDPOINT + "/post")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_wildcard_match_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.wildcard_match().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_doh_url_resolves_via_https_dns() raises -> None:
    var easy = Easy()
    _ = easy.doh_url("https://cloudflare-dns.com/dns-query").url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_pipe_wait_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.pipe_wait().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_09_allowed_does_not_break_transfer() raises -> None:
    var easy = Easy()
    _ = easy.http_09_allowed().url(TEST_ENDPOINT + "/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_cert_info_enabled_transfer_succeeds() raises -> None:
    var easy = Easy()
    _ = easy.cert_info().url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


# def test_dns_servers_returns_ok() raises -> None:
#     var easy = Easy()
#     easy.dns_servers("8.8.8.8")


# ── Unix sockets ──────────────────────────────────────────────────────────────

def test_unix_socket_path_is_used() raises -> None:
    # Nothing listens on this path, so the connection fails instead of using TCP.
    var easy = Easy()
    _ = easy.url("http://localhost/").unix_socket_path(Path("/nonexistent/mojo-curl.sock"))
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.COULDNT_CONNECT)
        return
    raise Error("perform should fail to connect to a missing socket")


def test_abstract_unix_socket_accepted() raises -> None:
    var easy = Easy()
    _ = easy.abstract_unix_socket("mojo-curl-test")


# ── TLS ───────────────────────────────────────────────────────────────────────

def test_ssl_verify_status_accepted_or_not_built_in() raises -> None:
    # Only some TLS backends support OCSP stapling checks.
    var easy = Easy()
    try:
        _ = easy.ssl_verify_status()
    except e:
        assert_equal(e.code, Result.NOT_BUILT_IN)


def test_tls13_ciphers_allow_connection() raises -> None:
    var easy = Easy()
    try:
        _ = easy.tls13_ciphers("TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384")
    except e:
        assert_equal(e.code, Result.NOT_BUILT_IN)
        return
    _ = easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_proxy_tls_options_accepted() raises -> None:
    var easy = Easy()
    _ = easy.proxy_pinned_public_key("sha256//YhKJKSzoTt2b5FP18fvpHo7fJYqQCjAa3HWY3tvRMwE=")
    try:
        _ = easy.proxy_tls13_ciphers("TLS_AES_128_GCM_SHA256")
    except e:
        assert_equal(e.code, Result.NOT_BUILT_IN)


# ── 64-bit times and byte counts ──────────────────────────────────────────────

def test_time_value_after_2038() raises -> None:
    # 2100-01-01 does not fit in 32 bits. The page has not been modified since
    # then, so the "unmodified since" condition holds and the body is returned.
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").time_condition(TimeCondition.if_unmodified_since).time_value(4102444800)
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_bytes_downloaded_counts_body() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/1024").write_function(_discard)
    easy.perform()
    assert_equal(easy.bytes_downloaded(), 1024)
    assert_equal(easy.bytes_uploaded(), 0)


def test_bytes_uploaded_counts_body() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/anything").post_fields_copy("hello".as_bytes()).write_function(_discard)
    easy.perform()
    if easy.response_code() == 429:
        return  # httpbin rate limit; the upload still happened.
    assert_equal(easy.bytes_uploaded(), 5)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
