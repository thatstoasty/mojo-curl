from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import (
    CURL_WRITEFUNC_PAUSE,
    CURLM_BAD_FUNCTION_ARGUMENT,
    CURLM_INTERNAL_ERROR,
    MutExternalPointer,
    curl_socket_t,
)
from std.ffi import c_char, c_int, c_size_t, external_call
from std.testing import TestSuite, assert_equal, assert_false, assert_raises, assert_true
from std.time import perf_counter_ns, sleep

from mojo_curl import (
    CurlList,
    DebugKind,
    Easy,
    FinishedTransfer,
    HTTPVersion,
    Multi,
    MultiHandler,
    MultiWaker,
    NoHandler,
    Result,
    SeekResult,
    Share,
    ShareData,
    TransferHandler,
    TransferId,
    WaitSocket,
)


struct _Collector(Movable, TransferHandler):
    """Collects a body, and can refuse it or record when it is destroyed."""

    comptime wants_header = True
    var body: List[UInt8]
    var header_lines: Int
    var refuse: Bool
    var destroyed: Optional[Pointer[Int, MutUntrackedOrigin]]

    def __init__(out self, *, refuse: Bool = False):
        self.body = List[UInt8]()
        self.header_lines = 0
        self.refuse = refuse
        self.destroyed = None

    def __init__(out self, mut destroyed: Int):
        self = Self()
        self.destroyed = Pointer(to=destroyed).unsafe_origin_cast[MutUntrackedOrigin]()

    def __deinit__(deinit self):
        if case .some(count) = self.destroyed:
            count[] += 1

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.header_lines += 1

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        if self.refuse:
            raise Error("refused")
        self.body.extend(chunk)


struct _Upload(Movable, TransferHandler):
    """Uploads text, and collects the response."""

    comptime wants_read = True
    var data: String
    var position: Int
    var response: List[UInt8]

    def __init__(out self, var data: String):
        self.data = data^
        self.position = 0
        self.response = List[UInt8]()

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        var bytes = self.data.as_bytes()
        var count = min(len(buffer), len(bytes) - self.position)
        for i in range(count):
            buffer[i] = bytes[self.position + i]
        self.position += count
        return count

    def on_seek(mut self, position: Int) raises -> SeekResult:
        self.position = position
        return SeekResult.ok

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.response.extend(chunk)


struct _DebugRaiser(Movable, TransferHandler):
    """Raises from `on_debug`, which cannot abort a transfer, after the body is done."""

    comptime wants_debug = True
    var calls: Int

    def __init__(out self):
        self.calls = 0

    def on_debug(mut self, kind: DebugKind, data: Span[UInt8, _]) raises:
        self.calls += 1
        raise Error("debug refused")


def _easy(path: String) raises -> Easy:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + path)
    return easy^


def _describe(transfer: FinishedTransfer[_]) -> String:
    """How a transfer ended: `ok`, `curl <code>` or `callback <message>`."""
    try:
        transfer.raise_if_error()
    except e:
        match e:
            case .curl(error):
                return String("curl ", error.code.value)
            case .callback(error):
                return String("callback ", error)
    return "ok"


def test_runs_transfers_at_the_same_time() raises -> None:
    var multi = Multi[_Collector]()
    var sizes = Dict[TransferId, Int]()
    for i in range(5):
        var id = multi.add(_easy(String("/bytes/", 1000 * (i + 1))), _Collector())
        sizes[id] = 1000 * (i + 1)
    assert_equal(len(multi), 5)
    # Nothing can finish within the first call, so all of them are running at once.
    assert_equal(multi.perform(), 5)

    var finished = 0

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut finished, imm sizes}:
        assert_equal(_describe(done), "ok")
        assert_equal(done.easy.response_code(), 200)
        assert_equal(len(done.handler.body), sizes[done.id])
        assert_true(done.handler.header_lines > 2)
        finished += 1

    multi.run(on_finished)
    assert_equal(finished, 5)
    assert_equal(len(multi), 0)


def test_manual_loop_can_add_transfers() raises -> None:
    var multi = Multi[_Collector]()
    _ = multi.add(_easy("/bytes/10"), _Collector())
    var finished = 0
    while len(multi) > 0:
        _ = multi.perform()
        while True:
            var next = multi.next_finished()
            if not next:
                break
            var done = next.take()
            finished += 1
            assert_equal(len(done.handler.body), 10 * finished)
            # Run the same handle again, with its handler.
            if finished < 3:
                var easy, handler = done^.into_parts()
                _ = multi.add(easy^, handler^)
        if len(multi) > 0:
            _ = multi.poll(1000)
    assert_equal(finished, 3)


def test_failures_stay_apart() raises -> None:
    var multi = Multi[_Collector]()
    var good = multi.add(_easy("/bytes/100"), _Collector())
    var refused = multi.add(_easy("/bytes/100"), _Collector(refuse=True))
    var unreachable_easy = Easy()
    # Nothing listens on port 1.
    _ = unreachable_easy.url("http://127.0.0.1:1/")
    var unreachable = multi.add(unreachable_easy^, _Collector())

    var outcomes = Dict[TransferId, String]()
    var detail = String()

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut outcomes, mut detail}:
        outcomes[done.id] = _describe(done)
        if case .some(error) = done.error:
            detail += String(error)

    multi.run(on_finished)
    assert_equal(outcomes[good], "ok")
    assert_equal(outcomes[refused], "callback refused")
    assert_equal(outcomes[unreachable], String("curl ", Result.COULDNT_CONNECT.value))
    assert_true("127.0.0.1" in detail, "keeps libcurl's detailed message")


def test_debug_error_is_reported() raises -> None:
    var multi = Multi[_DebugRaiser]()
    _ = multi.add(_easy("/bytes/10"), _DebugRaiser())
    var outcome = String()
    var calls = 0

    def on_finished(mut multi: Multi[_DebugRaiser], var done: FinishedTransfer[_DebugRaiser]) raises {mut outcome, mut calls}:
        outcome = _describe(done)
        calls = done.handler.calls

    multi.run(on_finished)
    assert_equal(outcome, "callback debug refused")
    assert_equal(calls, 1)


def test_uploads() raises -> None:
    var multi = Multi[_Upload]()
    for i in range(3):
        var text = String("upload number ", i)
        var easy = _easy("/put")
        _ = easy.upload().read_file_size(text.byte_length()).http_headers(CurlList({"Content-Type": "text/plain"}))
        _ = multi.add(easy^, _Upload(text))
    var finished = 0

    def on_finished(mut multi: Multi[_Upload], var done: FinishedTransfer[_Upload]) raises {mut finished}:
        assert_equal(_describe(done), "ok")
        assert_true(done.handler.data in String(from_utf8_lossy=done.handler.response))
        finished += 1

    multi.run(on_finished)
    assert_equal(finished, 3)


def test_returned_easy_works_alone() raises -> None:
    var multi = Multi[_Collector]()
    _ = multi.add(_easy("/bytes/10"), _Collector())
    while len(multi) > 0:
        _ = multi.perform()
        var next = multi.next_finished()
        if next:
            var done = next.take()
            # The handler is no longer connected, so this body goes nowhere.
            done.easy.perform()
            assert_equal(done.easy.response_code(), 200)
            assert_equal(len(done.handler.body), 10)
        else:
            _ = multi.poll(1000)


def test_cancel() raises -> None:
    var multi = Multi[_Collector]()
    var slow = multi.add(_easy("/delay/5"), _Collector())
    var fast = multi.add(_easy("/bytes/10"), _Collector())
    _ = multi.perform()
    _ = multi.poll(100)
    _ = multi.perform()

    var cancelled = multi.cancel(slow)
    assert_true(Bool(cancelled))
    var transfer = cancelled.take()
    assert_equal(len(transfer.handler.body), 0)
    # The handle can be used again.
    _ = transfer.easy.url(TEST_ENDPOINT + "/bytes/10")
    transfer.easy.perform()
    assert_equal(transfer.easy.response_code(), 200)

    assert_false(Bool(multi.cancel(slow)), "cancelled already")
    var ids = List[TransferId]()

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut ids}:
        ids.append(done.id)

    multi.run(on_finished)
    assert_equal(len(ids), 1)
    assert_true(ids[0] == fast)
    assert_false(Bool(multi.cancel(fast)), "finished already")


def test_cancel_finished_transfer_drops_result() raises -> None:
    var multi = Multi[_Collector]()
    var id = multi.add(_easy("/bytes/10"), _Collector())
    while multi.perform() > 0:
        _ = multi.poll(1000)
    var cancelled = multi.cancel(id)
    assert_equal(len(cancelled.take().handler.body), 10)
    assert_false(Bool(multi.next_finished()))


def test_destroying_stops_transfers() raises -> None:
    var destroyed = 0
    var multi = Multi[_Collector]()
    for _ in range(3):
        _ = multi.add(_easy("/delay/5"), _Collector(destroyed))
    _ = multi.perform()
    _ = multi.poll(100)
    _ = multi.perform()
    assert_equal(destroyed, 0)
    var moved = multi^
    assert_equal(len(moved), 3)
    _ = moved^
    assert_equal(destroyed, 3)


def test_cancel_all() raises -> None:
    var destroyed = 0
    var multi = Multi[_Collector]()
    for _ in range(3):
        _ = multi.add(_easy("/delay/5"), _Collector(destroyed))
    _ = multi.perform()
    multi.cancel_all()
    assert_equal(destroyed, 3)
    assert_equal(len(multi), 0)
    assert_equal(multi.perform(), 0)


def test_closure_error_keeps_other_transfers() raises -> None:
    var multi = Multi[_Collector]()
    for _ in range(3):
        _ = multi.add(_easy("/bytes/10"), _Collector())

    def fail(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises:
        raise Error("stop here")

    with assert_raises(contains="stop here"):
        multi.run(fail)
    assert_equal(len(multi), 2)
    var finished = 0

    def count(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut finished}:
        finished += 1

    multi.run(count)
    assert_equal(finished, 2)


def test_failed_multi_refuses_to_continue() raises -> None:
    var multi = Multi[_Collector]()
    _ = multi.add(_easy("/bytes/10"), _Collector())
    # `curl_multi_perform` cannot be made to fail from here, so pretend that it did.
    multi._failure = CURLM_INTERNAL_ERROR
    with assert_raises(contains="MultiError(4)"):
        _ = multi.perform()
    with assert_raises(contains="MultiError(4)"):
        _ = multi.add(_easy("/bytes/10"), _Collector())
    assert_equal(len(multi), 1)

    multi.cancel_all()
    _ = multi.add(_easy("/bytes/10"), _Collector())
    assert_equal(multi.perform(), 1)


def test_poll() raises -> None:
    var multi = Multi[_Collector]()
    assert_equal(multi.poll(0), 0)
    var code = c_int(0)
    try:
        _ = multi.poll(-1)
    except e:
        code = e.code
    assert_equal(code, CURLM_BAD_FUNCTION_ARGUMENT)
    # A failed `poll` does not stop the `Multi`.
    assert_equal(multi.perform(), 0)


def test_connection_limit_queues_transfers() raises -> None:
    var multi = Multi[_Collector]()
    _ = (
        multi.max_total_connections(1)
        .max_host_connections(1)
        .max_cached_connections(1)
        .max_concurrent_streams(10)
        .multiplex(False)
    )
    for _ in range(4):
        _ = multi.add(_easy("/bytes/10"), _Collector())
    var connections = 0
    var finished = 0

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut connections, mut finished}:
        assert_equal(_describe(done), "ok")
        connections += Int(done.easy.num_connects())
        finished += 1

    multi.run(on_finished)
    assert_equal(finished, 4)
    assert_equal(connections, 1)


def test_multiplexing_shares_a_connection() raises -> None:
    var multi = Multi[_Collector]()
    for _ in range(4):
        var easy = Easy()
        # HTTP/2 is negotiated over TLS, so this needs the real httpbin.
        _ = easy.url("https://httpbin.org/get").http_version(HTTPVersion.v2_tls).pipe_wait()
        _ = multi.add(easy^, _Collector())
    var connections = 0
    var finished = 0

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut connections, mut finished}:
        assert_equal(_describe(done), "ok")
        connections += Int(done.easy.num_connects())
        finished += 1

    multi.run(on_finished)
    assert_equal(finished, 4)
    assert_equal(connections, 1)


def test_with_share() raises -> None:
    var multi = Multi[_Collector]()
    var share = Share()
    _ = share.share(ShareData.dns).share(ShareData.connect)
    for _ in range(3):
        var easy = _easy("/bytes/10")
        _ = easy.share(share)
        _ = multi.add(easy^, _Collector())
    var finished = 0

    # Dropping the handles here frees the share before the `Multi`.
    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut finished}:
        assert_equal(_describe(done), "ok")
        finished += 1

    multi.run(on_finished)
    assert_equal(finished, 3)


def _count_close(data: Optional[MutExternalPointer[NoneType]], socket: curl_socket_t) abi("C") -> c_int:
    data.value().unsafe_bitcast[Int]()[] += 1
    return external_call["close", c_int](socket)


def test_connection_closes_after_its_easy() raises -> None:
    var closed = 0
    var multi = Multi[_Collector]()
    var easy = _easy("/bytes/10")
    _ = easy.close_socket_function(_count_close).close_socket_data(Pointer(to=closed).unsafe_bitcast[NoneType]())
    _ = multi.add(easy^, _Collector())

    def drop(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises:
        pass

    multi.run(drop)
    # The pooled connection outlives its handle, so `close_socket_data` must outlive the `Multi`.
    # Connecting may already have closed sockets, such as for an IPv6 address that does not answer.
    var before = closed
    _ = multi^
    assert_equal(closed, before + 1)


def _append(
    ptr: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, data: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    var bytes = Span(unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size * nmemb))
    data.value().unsafe_bitcast[List[UInt8]]()[].extend(bytes)
    return size * nmemb


def _refuse(
    ptr: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, data: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    return 0


def test_without_handler_uses_callbacks_of_handle() raises -> None:
    var first = List[UInt8]()
    var second = List[UInt8]()
    var headers = List[UInt8]()
    var multi = Multi()
    var easy = _easy("/bytes/10")
    _ = easy.write_function(_append).write_data(Pointer(to=first).unsafe_bitcast[NoneType]())
    _ = easy.header_function(_append).header_data(Pointer(to=headers).unsafe_bitcast[NoneType]())
    _ = multi.add(easy^)
    easy = _easy("/bytes/20")
    _ = easy.write_function(_append).write_data(Pointer(to=second).unsafe_bitcast[NoneType]())
    var second_id = multi.add(easy^)
    easy = _easy("/bytes/30")
    _ = easy.write_function(_refuse)
    var refused_id = multi.add(easy^)

    var finished = 0

    def on_finished(mut multi: Multi[NoHandler], var done: FinishedTransfer[NoHandler]) raises {mut finished, imm second_id, imm refused_id}:
        finished += 1
        if done.id == refused_id:
            assert_equal(_describe(done), String("curl ", Result.WRITE_ERROR.value))
            return
        assert_equal(_describe(done), "ok")
        if done.id == second_id:
            # The handle keeps its callbacks.
            done.easy.perform()

    multi.run(on_finished)
    assert_equal(finished, 3)
    assert_equal(len(first), 10)
    assert_equal(len(second), 40)
    assert_true("200" in String(from_utf8_lossy=headers))


def test_without_handler_cancel_and_destroy() raises -> None:
    var body = List[UInt8]()
    var multi = Multi()
    var ids = List[TransferId]()
    for _ in range(2):
        var easy = _easy("/delay/5")
        _ = easy.write_function(_append).write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
        ids.append(multi.add(easy^))
    _ = multi.perform()
    var cancelled = multi.cancel(ids[0])
    var transfer = cancelled.take()
    # The handle keeps its callbacks.
    _ = transfer.easy.url(TEST_ENDPOINT + "/bytes/10")
    transfer.easy.perform()
    _ = multi^
    assert_equal(len(body), 10)


def test_run_closure_can_add_and_cancel() raises -> None:
    var multi = Multi[_Collector]()
    var slow = multi.add(_easy("/delay/5"), _Collector())
    _ = multi.add(_easy("/bytes/10"), _Collector())
    var sizes = List[Int]()

    def on_finished(
        mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]
    ) raises {mut sizes, imm slow}:
        assert_equal(_describe(done), "ok")
        sizes.append(len(done.handler.body))
        if len(sizes) < 3:
            # Run the same handle again. Its handler keeps collecting.
            var easy, handler = done^.into_parts()
            _ = multi.add(easy^, handler^)
        else:
            assert_true(Bool(multi.cancel(slow)))

    multi.run(on_finished)
    assert_equal(len(sizes), 3)
    assert_equal(sizes[2], 30)
    assert_equal(len(multi), 0)


def test_handler_and_info_of_running_transfer() raises -> None:
    var multi = Multi[_Collector]()
    # Sends 1 byte at once, then 1 about every half second.
    var id = multi.add(_easy("/drip?numbytes=5&duration=2&delay=0"), _Collector())
    var info = multi.info(id)
    assert_equal(info.value().response_code, 0)
    assert_equal(info.value().progress.downloaded, 0)

    var seen = 0
    while seen == 0:
        _ = multi.perform()
        if case .some(handler) = multi.handler(id):
            seen = len(handler[].body)
        _ = multi.poll(100)
    info = multi.info(id)
    assert_equal(info.value().response_code, 200)
    assert_equal(info.value().progress.downloaded, Int64(seen))
    assert_true(seen < 5, "the transfer is still running")
    assert_true(info.value().times.total > 0)

    # Changes reach the running transfer.
    if case .some(handler) = multi.handler(id):
        handler[].refuse = True
    var outcome = String()

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut outcome}:
        outcome = _describe(done)

    multi.run(on_finished)
    assert_equal(outcome, "callback refused")
    assert_false(Bool(multi.handler(id)))
    assert_false(Bool(multi.info(id)))


def test_poll_waits_for_other_sockets() raises -> None:
    var pipe: List[c_int] = [-1, -1]
    assert_equal(external_call["pipe", c_int](pipe.unsafe_ptr()), 0)
    var multi = Multi()
    var sockets: List[WaitSocket] = [WaitSocket(pipe[0], wait_read=True)]
    assert_equal(multi.poll(0, sockets), 0)
    assert_false(sockets[0].can_read)

    var byte: List[UInt8] = [1]
    assert_equal(external_call["write", Int](pipe[1], byte.unsafe_ptr(), 1), 1)
    sockets.append(WaitSocket(pipe[1], wait_write=True))
    # Returns at once, or the test times out.
    assert_equal(multi.poll(1_000_000, sockets), 2)
    assert_true(sockets[0].can_read and not sockets[0].can_write)
    assert_true(sockets[1].can_write and not sockets[1].can_read)

    # Read the byte again: an earlier result does not stay set.
    assert_equal(external_call["read", Int](pipe[0], byte.unsafe_ptr(), 1), 1)
    assert_equal(multi.poll(0, sockets), 1)
    assert_false(sockets[0].can_read)
    _ = external_call["close", c_int](pipe[0])
    _ = external_call["close", c_int](pipe[1])


struct _SlowUpload(Movable, TransferHandler):
    """Uploads `size` bytes in small pieces."""

    comptime wants_read = True
    var size: Int
    var sent: Int
    var body: List[UInt8]

    def __init__(out self, size: Int):
        self.size = size
        self.sent = 0
        self.body = List[UInt8]()

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.body.extend(chunk)

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        var count = min(100, len(buffer), self.size - self.sent)
        for i in range(count):
            buffer[i] = UInt8(ord("x"))
        self.sent += count
        return count


def _perform_for[H: MultiHandler](mut multi: Multi[H], seconds: Float64) raises:
    var end = perf_counter_ns() + Int(seconds * 1e9)
    while perf_counter_ns() < end:
        _ = multi.perform()
        _ = multi.poll(50)


def test_pause_and_resume() raises -> None:
    var multi = Multi[_Collector]()
    # Sends 1 byte about every 0.2 seconds.
    var id = multi.add(_easy("/drip?numbytes=5&duration=1&delay=0"), _Collector())
    assert_false(multi.pause(id), "it has no connection yet")
    while len(multi.handler(id).value()[].body) == 0:
        _ = multi.perform()
        _ = multi.poll(50)
    assert_true(multi.pause(id))
    var seen = len(multi.handler(id).value()[].body)
    assert_true(seen < 5)

    # Another transfer is not held back.
    var other = multi.add(_easy("/bytes/10"), _Collector())
    _perform_for(multi, 1.2)
    assert_equal(len(multi.handler(id).value()[].body), seen)
    var done = multi.next_finished()
    assert_true(done.value().id == other)
    assert_equal(_describe(done.value()), "ok")
    assert_false(Bool(multi.next_finished()))
    assert_false(multi.resume(other), "it is not part of the `Multi` any more")

    assert_true(multi.resume(id))
    var size = 0

    def on_finished(mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]) raises {mut size}:
        assert_equal(_describe(done), "ok")
        size = len(done.handler.body)

    multi.run(on_finished)
    assert_equal(size, 5)


def test_pause_upload() raises -> None:
    comptime SIZE = 100_000
    var multi = Multi[_SlowUpload]()
    var easy = _easy("/put")
    _ = easy.upload().read_file_size(SIZE)
    var id = multi.add(easy^, _SlowUpload(SIZE))
    while multi.handler(id).value()[].sent == 0:
        _ = multi.perform()
        _ = multi.poll(10)
    assert_true(multi.pause(id, receive=False))
    var sent = multi.handler(id).value()[].sent
    assert_true(sent < SIZE, "the upload is still running")
    _perform_for(multi, 0.2)
    assert_equal(multi.handler(id).value()[].sent, sent)
    assert_true(multi.resume(id))
    var finished = 0

    def on_finished(mut multi: Multi[_SlowUpload], var done: FinishedTransfer[_SlowUpload]) raises {mut finished}:
        done.raise_if_error()
        assert_equal(done.easy.response_code(), 200)
        assert_equal(done.handler.sent, SIZE)
        finished += 1

    multi.run(on_finished)
    assert_equal(finished, 1)


def test_resume_after_handler_error_or_timeout() raises -> None:
    var multi = Multi[_Collector]()
    var refused = multi.add(_easy("/drip?numbytes=5&duration=1&delay=0"), _Collector())
    var easy = _easy("/drip?numbytes=5&duration=1&delay=0")
    _ = easy.timeout(300)
    var late = multi.add(easy^, _Collector())
    while len(multi.handler(refused).value()[].body) == 0 or len(multi.handler(late).value()[].body) == 0:
        _ = multi.perform()
        _ = multi.poll(10)
    assert_true(multi.pause(refused))
    assert_true(multi.pause(late))
    # The timeout counts while a transfer is paused.
    _perform_for(multi, 0.5)
    assert_false(multi.resume(late), "it has finished")
    multi.handler(refused).value()[].refuse = True
    assert_true(multi.resume(refused))
    var outcomes = List[String]()

    def on_finished(
        mut multi: Multi[_Collector], var done: FinishedTransfer[_Collector]
    ) raises {mut outcomes, imm late}:
        outcomes.append(String("late " if done.id == late else "refused ", _describe(done)))

    multi.run(on_finished)
    assert_equal(len(outcomes), 2)
    # libcurl does not promise an order.
    assert_true(String("late curl ", Result.OPERATION_TIMEDOUT.value) in outcomes)
    assert_true("refused callback refused" in outcomes)


struct _Bounded(Movable, TransferHandler):
    """Holds one chunk at a time, and pauses until it is taken."""

    var pending: List[UInt8]
    var paused: Int

    def __init__(out self):
        self.pending = List[UInt8]()
        self.paused = 0

    def ready_to_receive(mut self, size: Int) raises -> Bool:
        if not self.pending:
            return True
        self.paused += 1
        return False

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        assert_equal(len(self.pending), 0)
        self.pending.extend(chunk)


def test_handler_pauses_receiving() raises -> None:
    comptime PATH = "/bytes/100000?seed=7"
    var expected = List[UInt8]()

    def collect(chunk: Span[UInt8, _]) raises {mut expected}:
        expected.extend(chunk)

    var plain = _easy(PATH)
    plain.perform_with(collect)
    assert_equal(len(expected), 100_000)

    var multi = Multi[_Bounded]()
    var id = multi.add(_easy(PATH), _Bounded())
    while len(multi.handler(id).value()[].pending) == 0:
        _ = multi.perform()
        _ = multi.poll(10)
    # Nothing more arrives until the chunk is taken, not even if the transfer is resumed.
    var first = len(multi.handler(id).value()[].pending)
    _perform_for(multi, 0.2)
    assert_true(multi.resume(id))
    _ = multi.perform()
    assert_equal(len(multi.handler(id).value()[].pending), first)
    assert_true(multi.handler(id).value()[].paused >= 2)

    # Every byte arrives once, and in order.
    var body = List[UInt8]()
    while len(multi) > 0:
        _ = multi.perform()
        if case .some(handler) = multi.handler(id):
            body.extend(Span(handler[].pending))
            handler[].pending.clear()
        # This may deliver the next chunk at once.
        _ = multi.resume(id)
        var next = multi.next_finished()
        if next:
            var done = next.take()
            assert_equal(_describe(done), "ok")
            body.extend(Span(done.handler.pending))
    assert_true(body == expected)


struct _LateUpload(Movable, TransferHandler):
    """Uploads 5 bytes once `ready` is set."""

    comptime wants_read = True
    var ready: Bool
    var asked: Int
    var sent: Bool
    var response: List[UInt8]

    def __init__(out self):
        self.ready = False
        self.asked = 0
        self.sent = False
        self.response = List[UInt8]()

    def ready_to_send(mut self) raises -> Bool:
        self.asked += 1
        return self.ready

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        assert_true(self.ready)
        if self.sent:
            return 0
        var data = "hello".as_bytes()
        for i in range(len(data)):
            buffer[i] = data[i]
        self.sent = True
        return len(data)

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.response.extend(chunk)


def test_handler_pauses_sending() raises -> None:
    var multi = Multi[_LateUpload]()
    var easy = _easy("/put")
    _ = easy.upload().read_file_size(5).http_headers(CurlList({"Content-Type": "text/plain"}))
    var id = multi.add(easy^, _LateUpload())
    while multi.handler(id).value()[].asked == 0:
        _ = multi.perform()
        _ = multi.poll(10)
    _perform_for(multi, 0.2)
    assert_false(multi.handler(id).value()[].sent)
    multi.handler(id).value()[].ready = True
    assert_true(multi.resume(id))
    var response = String()

    def on_finished(mut multi: Multi[_LateUpload], var done: FinishedTransfer[_LateUpload]) raises {mut response}:
        assert_equal(_describe(done), "ok")
        response = String(from_utf8_lossy=done.handler.response)

    multi.run(on_finished)
    assert_true("hello" in response, response)


def _pause_once(
    ptr: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, data: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    """Pauses the first time, then counts bytes. -1 means it was not called yet."""
    ref count = data.value().unsafe_bitcast[Int]()[]
    if count < 0:
        count = 0
        return CURL_WRITEFUNC_PAUSE
    count += Int(size * nmemb)
    return size * nmemb


def test_callback_of_handle_can_pause() raises -> None:
    var count = -1
    var multi = Multi()
    var easy = _easy("/bytes/10")
    _ = easy.write_function(_pause_once).write_data(Pointer(to=count).unsafe_bitcast[NoneType]())
    var id = multi.add(easy^)
    _perform_for(multi, 0.3)
    assert_equal(count, 0)
    assert_equal(len(multi), 1)
    assert_true(multi.resume(id))

    def on_finished(mut multi: Multi[NoHandler], var done: FinishedTransfer[NoHandler]) raises:
        assert_equal(_describe(done), "ok")

    multi.run(on_finished)
    assert_equal(count, 10)


def test_info_of_paused_transfer() raises -> None:
    var multi = Multi[_Bounded]()
    var easy = _easy("/redirect-to?url=/bytes/100000")
    _ = easy.follow_location()
    var id = multi.add(easy^, _Bounded())
    var info = multi.info(id).value().copy()
    assert_false(Bool(info.content_type))
    assert_false(Bool(info.primary_ip))
    assert_equal(info.primary_port, 0)
    assert_equal(info.times.start_transfer, 0)
    while multi.handler(id).value()[].paused == 0:
        _ = multi.perform()
        _ = multi.poll(10)
    info = multi.info(id).value().copy()
    assert_equal(info.effective_url, TEST_ENDPOINT + "/bytes/100000")
    assert_equal(info.response_code, 200)
    assert_equal(info.http_connect_code, 0)
    assert_equal(info.content_type.value(), "application/octet-stream")
    assert_equal(info.progress.download_total, 100_000)
    assert_equal(info.redirect_count, 1)
    assert_false(Bool(info.redirect_url))
    assert_true(info.header_size > 0 and info.request_size > 0)
    assert_equal(info.num_connects, 1)
    assert_true(info.primary_ip.value().byte_length() > 0 and info.local_ip.value().byte_length() > 0)
    assert_true(info.primary_port > 0 and info.local_port > 0)
    assert_false(Bool(info.file_time))
    assert_false(info.time_condition_unmet)
    assert_true(0 < info.times.connect <= info.times.start_transfer <= info.times.total)
    assert_true(info.times.redirect > 0)


comptime _ThreadData = Optional[MutExternalPointer[NoneType]]


struct _Wakeups(Movable):
    """What a thread started with `_start_thread` uses."""

    var waker: MultiWaker
    var succeeded: Int
    var failed: Bool

    def __init__(out self, waker: MultiWaker):
        self.waker = waker
        self.succeeded = 0
        self.failed = False


def _wake_once(data: _ThreadData) abi("C") -> _ThreadData:
    """Wake up after a moment, when the main thread is waiting."""
    ref wakeups = data.value().unsafe_bitcast[_Wakeups]()[]
    sleep(0.1)
    try:
        wakeups.succeeded += Int(wakeups.waker.wakeup())
    except:
        wakeups.failed = True
    return None


def _wake_until_destroyed(data: _ThreadData) abi("C") -> _ThreadData:
    ref wakeups = data.value().unsafe_bitcast[_Wakeups]()[]
    try:
        while wakeups.waker.wakeup():
            wakeups.succeeded += 1
    except:
        wakeups.failed = True
    return None


def _start_thread(function: def(_ThreadData) thin abi("C") -> _ThreadData, mut data: _Wakeups) raises -> UInt:
    var thread: UInt = 0
    var pointer = Pointer(to=data).unsafe_bitcast[NoneType]()
    assert_equal(external_call["pthread_create", c_int](Pointer(to=thread), _ThreadData(None), function, pointer), 0)
    return thread


def _join(thread: UInt) raises:
    assert_equal(external_call["pthread_join", c_int](thread, _ThreadData(None)), 0)


def test_waker_on_same_thread() raises -> None:
    var multi = Multi()
    var waker = multi.waker()
    # The next `poll` returns at once, or the test times out.
    assert_true(waker.wakeup())
    assert_true(waker.wakeup())
    assert_equal(multi.poll(1_000_000), 0)
    # Several wakeups count as one.
    var start = perf_counter_ns()
    _ = multi.poll(50)
    assert_true(perf_counter_ns() - start > 30_000_000)
    _ = multi^
    assert_false(waker.wakeup())


def test_waker_from_another_thread() raises -> None:
    var multi = Multi()
    var wakeups = _Wakeups(multi.waker())
    var start = perf_counter_ns()
    var thread = _start_thread(_wake_once, wakeups)
    _ = multi.poll(1_000_000)
    var waited = perf_counter_ns() - start
    _join(thread)
    assert_false(wakeups.failed)
    assert_equal(wakeups.succeeded, 1)
    assert_true(waited > 50_000_000, "`poll` was waiting")


def test_waker_while_multi_is_destroyed() raises -> None:
    for _ in range(100):
        var multi = Multi()
        var first = _Wakeups(multi.waker())
        var second = _Wakeups(multi.waker())
        var threads = (_start_thread(_wake_until_destroyed, first), _start_thread(_wake_until_destroyed, second))
        _ = multi.poll(1000)
        _ = multi^
        _join(threads[0])
        _join(threads[1])
        assert_false(first.failed or second.failed)
        # Something woke `poll`, so at least one wakeup came before the end.
        assert_true(first.succeeded + second.succeeded > 0)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
