from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.functions import curl_slist_append
from mojo_curl.curl.types import (
    CURL,
    CURL_CHUNK_BGN_FUNC_OK,
    CURL_CHUNK_END_FUNC_OK,
    CURL_FNMATCHFUNC_MATCH,
    CURL_PREREQFUNC_ABORT,
    CURL_PREREQFUNC_OK,
    CURL_PROGRESSFUNC_CONTINUE,
    CURL_SEEKFUNC_OK,
    CURL_SOCKOPT_OK,
    CURL_TRAILERFUNC_OK,
    CURL_WRITEFUNC_ERROR,
    CURLSTS_DONE,
    CURLSTS_OK,
    CURLcode,
    CURLSTScode,
    ImmExternalPointer,
    MutExternalPointer,
    curl_hstsentry,
    curl_index,
    curl_off_t,
    curl_slist,
    curl_sockaddr,
    curl_socket_t,
    curlsocktype,
)
from std.collections.string.string import CStringSpan
from std.ffi import c_char, c_int, c_long, c_size_t, external_call
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import Easy, HSTSControl, HTTPVersion, Result


# ── helpers ───────────────────────────────────────────────────────────────────

def _scheme() -> String:
    return String(TEST_ENDPOINT.split("://")[0])


def _host() -> String:
    return String(String(TEST_ENDPOINT.split("://")[1]).split(":")[0])


def _discard(
    contents: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    return size * nmemb


def _expect_error(mut easy: Easy, code: Result) raises -> None:
    try:
        easy.perform()
    except e:
        assert_equal(e.code, code)
        return
    raise Error(String("perform should fail with ", code))


# ── progress ──────────────────────────────────────────────────────────────────

def _count_progress(
    clientp: Optional[MutExternalPointer[NoneType]], dltotal: curl_off_t, dlnow: curl_off_t, ultotal: curl_off_t, ulnow: curl_off_t
) abi("C") -> c_int:
    clientp.value().unsafe_bitcast[Int]()[] += 1
    return 0


def _abort_progress(
    clientp: Optional[MutExternalPointer[NoneType]], dltotal: curl_off_t, dlnow: curl_off_t, ultotal: curl_off_t, ulnow: curl_off_t
) abi("C") -> c_int:
    return 1


def _continue_progress(
    clientp: Optional[MutExternalPointer[NoneType]], dltotal: curl_off_t, dlnow: curl_off_t, ultotal: curl_off_t, ulnow: curl_off_t
) abi("C") -> c_int:
    clientp.value().unsafe_bitcast[Int]()[] += 1
    return CURL_PROGRESSFUNC_CONTINUE


def test_progress_function_can_continue_to_default() raises -> None:
    var calls = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/bytes/1024")
        .write_function(_discard)
        .progress()
        .progress_function(_continue_progress)
        .progress_data(Pointer(to=calls).unsafe_bitcast[NoneType]())
    )
    # Any other non-zero value would abort the transfer.
    easy.perform()
    assert_true(calls > 0)


def test_progress_function_called() raises -> None:
    var calls = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/bytes/1024")
        .write_function(_discard)
        .progress()
        .progress_function(_count_progress)
        .progress_data(Pointer(to=calls).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_true(calls > 0)


def test_progress_function_can_abort() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/1024").write_function(_discard).progress().progress_function(_abort_progress)
    _expect_error(easy, Result.ABORTED_BY_CALLBACK)


# ── write ─────────────────────────────────────────────────────────────────────

def _fail_write(
    contents: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    return CURL_WRITEFUNC_ERROR


def test_write_function_can_fail() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/1024").write_function(_fail_write)
    _expect_error(easy, Result.WRITE_ERROR)


# ── seek ──────────────────────────────────────────────────────────────────────

struct _Upload(Movable):
    var data: List[UInt8]
    var position: Int
    var seeks: Int

    def __init__(out self, text: StringSpan):
        self.data = List[UInt8](text.as_bytes())
        self.position = 0
        self.seeks = 0


def _read_upload(
    buffer: MutExternalPointer[c_char], size: c_size_t, nitems: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    var upload = userdata.value().unsafe_bitcast[_Upload]()
    var count = min(Int(size * nitems), len(upload[].data) - upload[].position)
    for i in range(count):
        buffer.unsafe_offset(i)[] = c_char(upload[].data[upload[].position + i])
    upload[].position += count
    return c_size_t(count)


def _seek_upload(userdata: Optional[MutExternalPointer[NoneType]], offset: curl_off_t, origin: c_int) abi("C") -> c_int:
    var upload = userdata.value().unsafe_bitcast[_Upload]()
    upload[].position = Int(offset)
    upload[].seeks += 1
    return CURL_SEEKFUNC_OK


def test_seek_function_rewinds_upload_on_redirect() raises -> None:
    # A 307 redirect makes libcurl send the body again, so it must rewind the upload.
    var upload = _Upload("hello")
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/redirect-to?url=%2Fput&status_code=307")
        .follow_location()
        .upload()
        .read_function(_read_upload)
        .read_data(Pointer(to=upload).unsafe_bitcast[NoneType]())
        .read_file_size(len(upload.data))
        .seek_function(_seek_upload)
        .seek_data(Pointer(to=upload).unsafe_bitcast[NoneType]())
        .write_function(_discard)
    )
    easy.perform()
    assert_true(upload.seeks > 0)


# ── sockets ───────────────────────────────────────────────────────────────────

def _count_sockopt(clientp: Optional[MutExternalPointer[NoneType]], fd: curl_socket_t, purpose: curlsocktype) abi("C") -> c_int:
    clientp.value().unsafe_bitcast[Int]()[] += 1
    return CURL_SOCKOPT_OK


def test_sockopt_function_called() raises -> None:
    var calls = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_discard)
        .sockopt_function(_count_sockopt)
        .sockopt_data(Pointer(to=calls).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_true(calls > 0)


@fieldwise_init
struct _Sockets(Movable):
    var opened: Int
    var closed: Int


def _open_socket(
    clientp: Optional[MutExternalPointer[NoneType]], purpose: curlsocktype, address: MutExternalPointer[curl_sockaddr]
) abi("C") -> curl_socket_t:
    clientp.value().unsafe_bitcast[_Sockets]()[].opened += 1
    return external_call["socket", c_int](address[].family, address[].socktype, address[].protocol)


def _close_socket(clientp: Optional[MutExternalPointer[NoneType]], fd: curl_socket_t) abi("C") -> c_int:
    clientp.value().unsafe_bitcast[_Sockets]()[].closed += 1
    return external_call["close", c_int](fd)


def test_open_and_close_socket_functions_called() raises -> None:
    var sockets = _Sockets(0, 0)
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_discard)
        .open_socket_function(_open_socket)
        .open_socket_data(Pointer(to=sockets).unsafe_bitcast[NoneType]())
        .close_socket_function(_close_socket)
        .close_socket_data(Pointer(to=sockets).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)
    # libcurl closes the connection when the handle is closed.
    easy^.close()
    assert_true(sockets.opened > 0)
    assert_equal(sockets.opened, sockets.closed)


# ── request lifecycle ─────────────────────────────────────────────────────────

def _record_prereq(
    clientp: Optional[MutExternalPointer[NoneType]],
    primary_ip: MutExternalPointer[c_char],
    local_ip: MutExternalPointer[c_char],
    primary_port: c_int,
    local_port: c_int,
) abi("C") -> c_int:
    clientp.value().unsafe_bitcast[Int]()[] = Int(primary_port)
    return CURL_PREREQFUNC_OK


def _abort_prereq(
    clientp: Optional[MutExternalPointer[NoneType]],
    primary_ip: MutExternalPointer[c_char],
    local_ip: MutExternalPointer[c_char],
    primary_port: c_int,
    local_port: c_int,
) abi("C") -> c_int:
    return CURL_PREREQFUNC_ABORT


def test_prereq_function_gets_server_port() raises -> None:
    var port = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_discard)
        .prereq_function(_record_prereq)
        .prereq_data(Pointer(to=port).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_equal(port, Int(easy.primary_port()))


def test_prereq_function_can_abort() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/get").write_function(_discard).prereq_function(_abort_prereq)
    _expect_error(easy, Result.ABORTED_BY_CALLBACK)


def _count_resolver_start(
    resolver_state: Optional[MutExternalPointer[NoneType]], reserved: Optional[MutExternalPointer[NoneType]], userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_int:
    userdata.value().unsafe_bitcast[Int]()[] += 1
    return 0


def test_resolver_start_function_called() raises -> None:
    var calls = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_discard)
        .resolver_start_function(_count_resolver_start)
        .resolver_start_data(Pointer(to=calls).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    assert_true(calls > 0)


# ── trailers ──────────────────────────────────────────────────────────────────

def _add_trailer(
    list: MutExternalPointer[Optional[MutExternalPointer[curl_slist]]], userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_int:
    var header = String("X-Trailer: yes")
    # libcurl copies the string.
    list[] = curl_slist_append(list[], header.as_c_string_span().ptr())
    userdata.value().unsafe_bitcast[Int]()[] += 1
    return CURL_TRAILERFUNC_OK


def test_trailer_function_called_for_chunked_upload() raises -> None:
    # With no size set, an HTTP/1.1 upload is sent chunked, which allows trailers.
    var upload = _Upload("hello")
    var calls = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/put")
        .http_version(HTTPVersion.v1_1)
        .upload()
        .read_function(_read_upload)
        .read_data(Pointer(to=upload).unsafe_bitcast[NoneType]())
        .trailer_function(_add_trailer)
        .trailer_data(Pointer(to=calls).unsafe_bitcast[NoneType]())
        .write_function(_discard)
    )
    easy.perform()
    # libcurl uses `upload` through a pointer Mojo cannot see, so keep it alive until here.
    _ = upload^
    assert_equal(calls, 1)


# ── HSTS ──────────────────────────────────────────────────────────────────────

struct _Hsts(Movable):
    var host: String
    var calls: Int
    var saw_host: Bool

    def __init__(out self, var host: String):
        self.host = host^
        self.calls = 0
        self.saw_host = False


def _read_hsts(easy: CURL, entry: MutExternalPointer[curl_hstsentry], userp: Optional[MutExternalPointer[NoneType]]) abi(
    "C"
) -> CURLSTScode:
    var state = userp.value().unsafe_bitcast[_Hsts]()
    state[].calls += 1
    if state[].calls > 1:
        return CURLSTS_DONE
    var host = state[].host.as_bytes()
    for i in range(len(host)):
        entry[].name.unsafe_offset(i)[] = c_char(host[i])
    entry[].name.unsafe_offset(len(host))[] = 0
    entry[].include_sub_domains = 0
    var expire = "20991231 00:00:00".as_bytes()
    for i in range(len(expire)):
        entry[].expire[i] = c_char(expire[i])
    entry[].expire[len(expire)] = 0
    return CURLSTS_OK


def _write_hsts(
    easy: CURL,
    entry: MutExternalPointer[curl_hstsentry],
    index: MutExternalPointer[curl_index],
    userp: Optional[MutExternalPointer[NoneType]],
) abi("C") -> CURLSTScode:
    var state = userp.value().unsafe_bitcast[_Hsts]()
    state[].calls += 1
    var name = String(CStringSpan(unsafe_from_ptr=entry[].name))
    if name == state[].host:
        state[].saw_host = True
    return CURLSTS_OK


def test_hsts_read_function_upgrades_to_https() raises -> None:
    if _scheme() != "https":
        return
    var state = _Hsts(_host())
    var easy = Easy()
    _ = (
        easy.url("http://" + _host() + "/get")
        .write_function(_discard)
        .hsts_ctrl(HSTSControl.ENABLE)
        .hsts_read_function(_read_hsts)
        .hsts_read_data(Pointer(to=state).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    # libcurl uses `state` through a pointer Mojo cannot see, so keep it alive until here.
    _ = state^
    assert_true(easy.effective_url().startswith("https://"))


def test_hsts_write_function_saves_entry() raises -> None:
    if _scheme() != "https":
        return
    var state = _Hsts(_host())
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/response-headers?Strict-Transport-Security=max-age%3D3600")
        .write_function(_discard)
        .hsts_ctrl(HSTSControl.ENABLE)
        .hsts_write_function(_write_hsts)
        .hsts_write_data(Pointer(to=state).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    # libcurl saves the cache when the handle is closed.
    easy^.close()
    assert_true(state.saw_host)


# ── TLS context and wildcard transfers ────────────────────────────────────────

def _count_ssl_ctx(curl: CURL, ssl_ctx: MutExternalPointer[NoneType], userptr: Optional[MutExternalPointer[NoneType]]) abi(
    "C"
) -> CURLcode:
    userptr.value().unsafe_bitcast[Int]()[] += 1
    return 0


def test_ssl_ctx_function_allows_connection() raises -> None:
    # Only the OpenSSL, wolfSSL and mbedTLS backends call it, so the count may be 0.
    if _scheme() != "https":
        return
    var calls = 0
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/get")
        .write_function(_discard)
        .ssl_ctx_function(_count_ssl_ctx)
        .ssl_ctx_data(Pointer(to=calls).unsafe_bitcast[NoneType]())
    )
    easy.perform()
    # libcurl uses `calls` through a pointer Mojo cannot see, so keep it alive until here.
    _ = calls
    assert_equal(easy.response_code(), 200)


def _chunk_begin(transfer_info: ImmExternalPointer[NoneType], ptr: Optional[MutExternalPointer[NoneType]], remains: c_int) abi(
    "C"
) -> c_long:
    return CURL_CHUNK_BGN_FUNC_OK


def _chunk_end(ptr: Optional[MutExternalPointer[NoneType]]) abi("C") -> c_long:
    return CURL_CHUNK_END_FUNC_OK


def _fnmatch(ptr: Optional[MutExternalPointer[NoneType]], pattern: ImmExternalPointer[c_char], string: ImmExternalPointer[c_char]) abi(
    "C"
) -> c_int:
    return CURL_FNMATCHFUNC_MATCH


def test_wildcard_callbacks_accepted() raises -> None:
    # These only run in FTP wildcard transfers, which the tests have no server for.
    var state = 0
    var easy = Easy()
    _ = (
        easy.wildcard_match()
        .chunk_begin_function(_chunk_begin)
        .chunk_end_function(_chunk_end)
        .chunk_data(Pointer(to=state).unsafe_bitcast[NoneType]())
        .fnmatch_function(_fnmatch)
        .fnmatch_data(Pointer(to=state).unsafe_bitcast[NoneType]())
    )


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
