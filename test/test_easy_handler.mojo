from harness import TEST_ENDPOINT, run_suite
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import (
    CurlList,
    DebugKind,
    Easy,
    Option,
    Result,
    SeekResult,
    TransferError,
    TransferHandler,
    TransferProgress,
)


# ── helpers ───────────────────────────────────────────────────────────────────


def _callback_error(mut easy: Easy, mut handler: Some[TransferHandler]) raises -> String:
    """Runs a transfer that should fail because the handler raised, and returns that error's message."""
    try:
        easy.perform_with(handler)
    except e:
        match e:
            case TransferError.callback(error):
                return String(error)
            case TransferError.curl(error):
                raise Error("expected the handler's error, got ", error)
    raise Error("perform_with should fail")


def _curl_error(mut easy: Easy, mut handler: Some[TransferHandler]) raises -> Result:
    """Runs a transfer that should fail in libcurl, and returns its code."""
    try:
        easy.perform_with(handler)
    except e:
        match e:
            case TransferError.curl(error):
                return error.code
            case TransferError.callback(error):
                raise Error("expected a libcurl error, got ", error)
    raise Error("perform_with should fail")


# ── body and header ───────────────────────────────────────────────────────────


struct _Download(TransferHandler):
    comptime wants_header = True
    var headers: String
    var bytes: Int
    var lines_before_body: Int
    var lines: Int

    def __init__(out self):
        self.headers = String()
        self.bytes = 0
        self.lines_before_body = -1
        self.lines = 0

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.headers += String(from_utf8_lossy=line)
        self.lines += 1

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        if self.lines_before_body < 0:
            self.lines_before_body = self.lines
        self.bytes += len(chunk)


def test_header_and_body_share_state() raises -> None:
    var download = _Download()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/5000")
    easy.perform_with(download)
    assert_equal(download.bytes, 5000)
    assert_true(download.headers.startswith("HTTP/"), "the status line comes first")
    assert_true(download.headers.endswith("\r\n\r\n"), "the blank line comes last")
    assert_equal(download.lines_before_body, download.lines)


struct _HeaderOff(TransferHandler):
    var calls: Int

    def __init__(out self):
        self.calls = 0

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.calls += 1


def test_method_is_not_called_unless_wanted() raises -> None:
    var handler = _HeaderOff()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/10")
    # The default `on_body` discards the body.
    easy.perform_with(handler)
    assert_equal(handler.calls, 0)
    assert_equal(easy.response_code(), 200)


struct _FailHeader(TransferHandler):
    comptime wants_header = True
    var calls: Int

    def __init__(out self):
        self.calls = 0

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.calls += 1
        raise Error("bad header")

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.calls += 1


def test_header_error_is_raised() raises -> None:
    var handler = _FailHeader()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/10")
    assert_equal(_callback_error(easy, handler), "bad header")
    assert_equal(handler.calls, 1, "nothing is called after an error")


# ── read and seek ─────────────────────────────────────────────────────────────


struct _Upload(TransferHandler):
    comptime wants_read = True
    var data: List[UInt8]
    var position: Int
    var seeks: Int
    var response: List[UInt8]

    def __init__(out self, text: StringSpan):
        self.data = List[UInt8](text.as_bytes())
        self.position = 0
        self.seeks = 0
        self.response = List[UInt8]()

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        var count = min(len(buffer), len(self.data) - self.position)
        for i in range(count):
            buffer[i] = self.data[self.position + i]
        self.position += count
        return count

    def on_seek(mut self, position: Int) raises -> SeekResult:
        self.position = position
        self.seeks += 1
        return SeekResult.ok

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.response.extend(chunk)


def test_read_sends_upload() raises -> None:
    var upload = _Upload("hello from a handler")
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/put")
        .upload()
        .read_file_size(len(upload.data))
        .http_headers(CurlList({"Content-Type": "text/plain"}))
    )
    easy.perform_with(upload)
    assert_true("hello from a handler" in String(from_utf8_lossy=upload.response))
    assert_equal(upload.seeks, 0)


def test_read_sends_large_upload() raises -> None:
    var upload = _Upload("x" * 300_000)
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/put").upload().read_file_size(len(upload.data))
    easy.perform_with(upload)
    assert_equal(Int(easy.bytes_uploaded()), 300_000)


def test_seek_rewinds_upload_on_redirect() raises -> None:
    # A 307 redirect makes libcurl send the body again, so it must rewind the upload.
    var upload = _Upload("sent twice")
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/redirect-to?url=%2Fput&status_code=307")
        .follow_location()
        .upload()
        .read_file_size(len(upload.data))
        .http_headers(CurlList({"Content-Type": "text/plain"}))
    )
    easy.perform_with(upload)
    assert_true(upload.seeks > 0)
    assert_true("sent twice" in String(from_utf8_lossy=upload.response))


struct _NoSeek(TransferHandler):
    comptime wants_read = True
    var sent: Bool

    def __init__(out self):
        self.sent = False

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        if self.sent:
            return 0
        self.sent = True
        buffer[0] = 65
        return 1


def test_default_seek_fails_rewind() raises -> None:
    var handler = _NoSeek()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/redirect-to?url=%2Fput&status_code=307").follow_location().upload().read_file_size(1)
    assert_true(_curl_error(easy, handler) == Result.SEND_FAIL_REWIND)


@fieldwise_init
struct _BadRead(TransferHandler):
    comptime wants_read = True
    var result: Int

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        if self.result == 0:
            raise Error("no data")
        return self.result if self.result < 0 else len(buffer) + self.result


def test_read_errors_are_raised() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/put").upload().read_file_size(5)
    var failing = _BadRead(0)
    assert_equal(_callback_error(easy, failing), "no data")
    var negative = _BadRead(-1)
    assert_true(_callback_error(easy, negative).startswith("on_read returned -1"))
    var too_many = _BadRead(1)
    assert_true(_callback_error(easy, too_many).startswith("on_read returned "))


struct _FailSeek(TransferHandler):
    comptime wants_read = True

    def __init__(out self):
        pass

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        buffer[0] = 65
        return 1

    def on_seek(mut self, position: Int) raises -> SeekResult:
        raise Error("cannot rewind")


def test_seek_error_is_raised() raises -> None:
    var handler = _FailSeek()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/redirect-to?url=%2Fput&status_code=307").follow_location().upload().read_file_size(1)
    assert_equal(_callback_error(easy, handler), "cannot rewind")


# ── progress ──────────────────────────────────────────────────────────────────


struct _Progress(TransferHandler):
    comptime wants_progress = True
    var fail: Bool
    var calls: Int
    var downloaded: Int64
    var total: Int64

    def __init__(out self, *, fail: Bool = False):
        self.fail = fail
        self.calls = 0
        self.downloaded = 0
        self.total = 0

    def on_progress(mut self, progress: TransferProgress) raises:
        self.calls += 1
        self.downloaded = progress.downloaded
        self.total = progress.download_total
        if self.fail:
            raise Error("cancelled")


def test_progress_reports_byte_counts() raises -> None:
    var handler = _Progress()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/5000")
    easy.perform_with(handler)
    assert_equal(handler.downloaded, 5000)
    assert_equal(handler.total, 5000)


def test_progress_error_is_raised() raises -> None:
    var handler = _Progress(fail=True)
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/5000")
    assert_equal(_callback_error(easy, handler), "cancelled")
    assert_equal(handler.calls, 1)


# ── debug ─────────────────────────────────────────────────────────────────────


struct _Debug(TransferHandler):
    comptime wants_debug = True
    var fail: Bool
    var calls: Int
    var body: Int
    var sent: String
    var text: Int
    var header_in: Int
    var data_in: Int

    def __init__(out self, *, fail: Bool = False):
        self.fail = fail
        self.calls = 0
        self.body = 0
        self.sent = String()
        self.text = 0
        self.header_in = 0
        self.data_in = 0

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.body += len(chunk)

    def on_debug(mut self, kind: DebugKind, data: Span[UInt8, _]) raises:
        self.calls += 1
        if self.fail:
            raise Error("debug failed")
        match kind:
            case .header_out:
                self.sent += String(from_utf8_lossy=data)
            case .text:
                self.text += 1
            case .header_in:
                self.header_in += 1
            case .data_in:
                self.data_in += len(data)
            case _:
                pass


def test_debug_reports_each_kind() raises -> None:
    var handler = _Debug()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/100").user_agent("mojo-curl-handler-test")
    easy.perform_with(handler)
    assert_true("mojo-curl-handler-test" in handler.sent)
    assert_true(handler.text > 0)
    assert_true(handler.header_in > 0)
    assert_true(handler.data_in >= 100)
    assert_equal(handler.body, 100)


def test_debug_error_is_raised() raises -> None:
    var handler = _Debug(fail=True)
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/100")
    assert_equal(_callback_error(easy, handler), "debug failed")
    assert_equal(handler.calls, 1)
    assert_equal(handler.body, 0)

    # With no body, no other method can stop the transfer, but the error is still raised.
    _ = easy.set_option(Option.NO_BODY, 1)
    var head = _Debug(fail=True)
    assert_equal(_callback_error(easy, head), "debug failed")
    assert_equal(easy.response_code(), 200)


# ── the handle afterwards ─────────────────────────────────────────────────────


struct _Everything(TransferHandler):
    comptime wants_header = True
    comptime wants_read = True
    comptime wants_progress = True
    comptime wants_debug = True
    var calls: Int
    var sent: Bool

    def __init__(out self):
        self.calls = 0
        self.sent = False

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.calls += 1

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.calls += 1

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        self.calls += 1
        if self.sent:
            return 0
        self.sent = True
        buffer[0] = 65
        return 1

    def on_progress(mut self, progress: TransferProgress) raises:
        self.calls += 1

    def on_debug(mut self, kind: DebugKind, data: Span[UInt8, _]) raises:
        self.calls += 1


def test_handler_is_forgotten_afterwards() raises -> None:
    var handler = _Everything()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/put").upload().read_file_size(1)
    easy.perform_with(handler)
    var calls = handler.calls
    assert_true(calls > 0)

    # The upload has no data source now, which is an error rather than a crash.
    var code = Result.OK
    try:
        easy.perform()
    except e:
        code = e.code
    assert_true(code == Result.ABORTED_BY_CALLBACK)

    _ = easy.upload(enable=False).get().url(TEST_ENDPOINT + "/bytes/100")
    easy.perform()
    assert_equal(easy.response_code(), 200)
    assert_equal(handler.calls, calls)


def test_handle_is_reusable_after_error() raises -> None:
    var failing = _FailHeader()
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/100")
    assert_equal(_callback_error(easy, failing), "bad header")
    var download = _Download()
    easy.perform_with(download)
    assert_equal(download.bytes, 100)


def test_raises_curl_error() raises -> None:
    var handler = _Download()
    var easy = Easy()
    # Nothing listens on port 1.
    _ = easy.url("http://127.0.0.1:1/")
    assert_true(_curl_error(easy, handler) == Result.COULDNT_CONNECT)
    assert_equal(handler.lines, 0)


struct _NeverReady(TransferHandler):
    """Asks to pause receiving or sending."""

    comptime wants_read = True
    var receive: Bool

    def __init__(out self, *, receive: Bool):
        self.receive = receive

    def ready_to_receive(mut self, size: Int) raises -> Bool:
        return self.receive

    def ready_to_send(mut self) raises -> Bool:
        return False


def test_pausing_fails_without_multi() raises -> None:
    # Nothing could resume the transfer, so it must fail rather than hang.
    comptime MESSAGE = "The handler paused the transfer, but only a Multi can resume it"
    var receiver = _NeverReady(receive=False)
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/100")
    assert_equal(_callback_error(easy, receiver), MESSAGE)
    var sender = _NeverReady(receive=True)
    _ = easy.url(TEST_ENDPOINT + "/put").upload().read_file_size(1)
    assert_equal(_callback_error(easy, sender), MESSAGE)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
