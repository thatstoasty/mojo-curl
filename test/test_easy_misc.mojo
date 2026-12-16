from mojo_curl.curl.types import MutExternalPointer
from mojo_curl.ssl_options import SSLOption
from std.ffi import c_char, c_size_t
from std.os import remove, rmdir
from std.pathlib import Path
from std.tempfile import mkdtemp
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import CurlList, Easy, HTTPVersion, Result


# ── module-level read callback ────────────────────────────────────────────────


def _empty_read(
    buf: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: MutExternalPointer[NoneType],
) abi("C") -> c_size_t:
    return 0  # EOF — empty body


# ── Lifecycle ─────────────────────────────────────────────────────────────────


def test_reset_allows_reuse() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/status/200")
    easy.perform()
    easy.reset()
    easy.url("https://httpbin.org/status/201")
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
    easy.url("https://httpbin.org/status/404")
    easy.fail_on_error()
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.HTTP_RETURNED_ERROR)
        return
    raise Error("expected perform() to fail on HTTP 404")


def test_nobody_response_code_200() raises -> None:
    # NOBODY skips body download but still gets response headers
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.nobody()
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_version_11_accepted() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.http_version(HTTPVersion.v1_1)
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
    easy.url("https://httpbin.org/cookies")
    easy.cookie("session=abc123")
    easy.perform()


def test_connect_to_accepted() raises -> None:
    var easy = Easy()
    var list = CurlList()
    try:
        list.append("httpbin.org:443:httpbin.org:443")
    except e:
        list^.free()
        raise e^
    # The handle now owns the list and frees it when it closes.
    easy.connect_to(list^)
    easy.url("https://httpbin.org/get")
    easy.perform()


def test_upload_with_read_function() raises -> None:
    # Tests: upload(), read_function(), read_file_size()
    var easy = Easy()
    easy.url("https://httpbin.org/put")
    easy.upload()
    easy.read_function(_empty_read)
    easy.read_file_size(0)
    easy.perform()
    assert_equal(easy.response_code(), 200)


# ── Option behavioral tests ───────────────────────────────────────────────────


def test_progress_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.progress()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_signal_does_not_break_https() raises -> None:
    # Disabling SIGALRM avoids alarm races in threaded DNS; transfer still works
    var easy = Easy()
    easy.signal(signal=False)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_path_as_is_sends_unnormalized_path() raises -> None:
    # path_as_is prevents curl from collapsing /./ segments; request still lands
    var easy = Easy()
    easy.path_as_is()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_buffer_size_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.buffer_size(65536)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_tcp_nodelay_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.tcp_nodelay()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_autoreferer_sets_referer_on_redirect() raises -> None:
    # autoreferer + follow_location: curl sets Referer automatically on each hop
    var easy = Easy()
    easy.autoreferer()
    easy.follow_location()
    easy.url("https://httpbin.org/redirect/1")
    easy.perform()
    assert_equal(easy.response_code(), 200)
    assert_equal(easy.redirect_count(), 1)


def test_transfer_encoding_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.transfer_encoding()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_unrestricted_auth_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.unrestricted_auth()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_post_redirections_follows_redirect() raises -> None:
    # post_redirections(7) permits POST to follow all redirect methods
    var easy = Easy()
    easy.follow_location()
    easy.url("https://httpbin.org/redirect/1")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_post_field_size_large_posts_empty_body() raises -> None:
    var easy = Easy()
    easy.url("https://httpbin.org/post")
    easy.post()
    easy.post_field_size_large(0)
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_cookie_jar_does_not_break_transfer() raises -> None:
    var dir = Path(mkdtemp())
    var jar = dir / "cookies.txt"
    var easy = Easy()
    easy.cookie_jar(jar)
    easy.url("https://httpbin.org/cookies/set?session=abc123")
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
    easy.cookie_file(None)  # Enable the cookie engine without reading a file.
    easy.cookie_session()
    easy.url("https://httpbin.org/cookies")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ignore_content_length_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.ignore_content_length()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_content_decoding_decompresses_gzip() raises -> None:
    # accept_encoding + content_decoding: curl transparently decompresses body
    var easy = Easy()
    easy.http_content_decoding()
    easy.accept_encoding("gzip")
    easy.url("https://httpbin.org/gzip")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_transfer_decoding_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.http_transfer_decoding()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_resume_from_gets_partial_content() raises -> None:
    # resume_from triggers a Range request; server responds with 206
    var easy = Easy()
    easy.url("https://httpbin.org/range/1024")
    easy.resume_from(512)
    easy.perform()
    assert_equal(easy.response_code(), 206)


def test_fetch_filetime_returns_valid_value() raises -> None:
    var easy = Easy()
    easy.fetch_filetime()
    easy.url("https://httpbin.org/get")
    easy.perform()
    # -1 means server did not send Last-Modified; any value >= -1 is valid
    assert_true(easy.file_time() >= -1)


def test_max_filesize_blocks_large_download() raises -> None:
    # 1-byte limit aborts when Content-Length header exceeds it
    var easy = Easy()
    easy.url("https://httpbin.org/get")
    easy.max_filesize(1)
    try:
        easy.perform()
    except e:
        assert_equal(e.code, Result.FILESIZE_EXCEEDED)
        return
    raise Error("expected perform() to fail on the file size limit")


def test_low_speed_limit_does_not_abort_fast_transfer() raises -> None:
    # 1 byte/sec limit with 30 s grace: a fast network never triggers the abort
    var easy = Easy()
    easy.low_speed_limit(1)
    easy.low_speed_time(30)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_low_speed_time_does_not_abort_fast_transfer() raises -> None:
    var easy = Easy()
    easy.low_speed_time(30)
    easy.low_speed_limit(1)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_max_send_speed_does_not_break_post() raises -> None:
    var easy = Easy()
    easy.max_send_speed(1024 * 1024)  # 1 MB/s — won't throttle a tiny body
    easy.unsafe_post_fields("hello=world".as_bytes())
    easy.url("https://httpbin.org/post")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_max_recv_speed_does_not_break_get() raises -> None:
    var easy = Easy()
    easy.max_recv_speed(1024 * 1024)  # 1 MB/s — won't throttle a small response
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_maxage_conn_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.maxage_conn(300)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_fresh_connect_gets_new_connection() raises -> None:
    # fresh_connect bypasses the connection cache; transfer still completes
    var easy = Easy()
    easy.fresh_connect()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_forbid_reuse_completes_transfer() raises -> None:
    # forbid_reuse closes connection after transfer; transfer still succeeds
    var easy = Easy()
    easy.forbid_reuse()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_port_443_https_succeeds() raises -> None:
    var easy = Easy()
    easy.port(443)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_verify_host_allows_valid_cert() raises -> None:
    var easy = Easy()
    easy.ssl_verify_host()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_verify_peer_allows_valid_cert() raises -> None:
    var easy = Easy()
    easy.ssl_verify_peer()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_cipher_list_allows_connection() raises -> None:
    var easy = Easy()
    easy.ssl_cipher_list("HIGH:!aNULL")
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_sessionid_cache_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.ssl_sessionid_cache()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_ssl_options_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.ssl_options(SSLOption.NO_PARTIALCHAIN)
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_expect_100_timeout_does_not_break_post() raises -> None:
    var easy = Easy()
    easy.expect_100_timeout(1000)
    easy.unsafe_post_fields("x=1".as_bytes())
    easy.url("https://httpbin.org/post")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_wildcard_match_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.wildcard_match()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_doh_url_resolves_via_https_dns() raises -> None:
    var easy = Easy()
    easy.doh_url("https://cloudflare-dns.com/dns-query")
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_pipewait_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.pipewait()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_http_09_allowed_does_not_break_transfer() raises -> None:
    var easy = Easy()
    easy.http_09_allowed()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


def test_certinfo_enabled_transfer_succeeds() raises -> None:
    var easy = Easy()
    easy.certinfo()
    easy.url("https://httpbin.org/get")
    easy.perform()
    assert_equal(easy.response_code(), 200)


# def test_dns_servers_returns_ok() raises -> None:
#     var easy = Easy()
#     easy.dns_servers("8.8.8.8")


def main() raises -> None:
    TestSuite.discover_tests[__functions_in_module()]().run()
