from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import MutExternalPointer
from std.ffi import c_char, c_size_t
from std.testing import TestSuite, assert_equal, assert_false, assert_true

from mojo_curl import Easy, Result


struct _Tracked:
    """Records when it is destroyed."""

    var calls: Int
    var destroyed: Pointer[Bool, MutUntrackedOrigin]

    def __init__(out self, mut destroyed: Bool):
        self.calls = 0
        self.destroyed = Pointer(to=destroyed).unsafe_origin_cast[MutUntrackedOrigin]()

    def __deinit__(deinit self):
        self.destroyed[] = True


def _collect_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    var buf = userdata.value().unsafe_bitcast[List[UInt8]]()
    buf[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(size * nmemb)))
    return size * nmemb


def _ignore(body: Span[UInt8, _]) raises:
    pass


def test_collects_body_with_several_captures() raises -> None:
    var body = List[UInt8]()
    var calls = 0

    def on_body(chunk: Span[UInt8, _]) raises {mut body, mut calls}:
        body.extend(chunk)
        calls += 1

    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/5000")
    easy.perform_with(on_body)
    assert_equal(len(body), 5000)
    assert_true(calls >= 1)


def test_accepts_plain_function() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/10")
    easy.perform_with(_ignore)
    assert_equal(easy.response_code(), 200)


def test_captures_stay_alive_through_transfer() raises -> None:
    var destroyed = False
    var destroyed_early = False
    var total = 0
    var tracked = _Tracked(destroyed)

    def on_body(chunk: Span[UInt8, _]) raises {mut tracked, mut destroyed_early, mut total, imm destroyed}:
        destroyed_early = destroyed_early or destroyed
        tracked.calls += 1
        total += len(chunk)

    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/5000")
    # This is the last use of `tracked`, so only the call itself keeps it alive.
    easy.perform_with(on_body)
    assert_false(destroyed_early)
    assert_true(destroyed, "destroyed once the transfer is over")
    assert_equal(total, 5000)


def test_raises_callback_error() raises -> None:
    var calls = 0

    def on_body(chunk: Span[UInt8, _]) raises {mut calls}:
        calls += 1
        raise Error("no thanks")

    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/5000")
    var message = String()
    try:
        easy.perform_with(on_body)
    except e:
        match e:
            case .callback(error):
                message = String(error)
            case .curl(error):
                message = String("wrong case: ", error)
    assert_equal(message, "no thanks")
    assert_equal(calls, 1)

    # The handle still works, and does not report the earlier error again.
    var total = 0

    def count(chunk: Span[UInt8, _]) raises {mut total}:
        total += len(chunk)

    easy.perform_with(count)
    assert_equal(total, 5000)


def test_raises_curl_error() raises -> None:
    var easy = Easy()
    # Nothing listens on port 1.
    _ = easy.url("http://127.0.0.1:1/")
    var code = Result.OK
    var detail = String()
    try:
        easy.perform_with(_ignore)
    except e:
        match e:
            case .curl(error):
                code = error.code
                detail = error.detail
            case .callback(error):
                raise Error("wrong case: ", error)
    assert_true(code == Result.COULDNT_CONNECT)
    assert_true(detail.byte_length() > 0, "keeps libcurl's detailed message")


def test_plain_perform_afterwards_discards_body() raises -> None:
    var total = 0

    def count(chunk: Span[UInt8, _]) raises {mut total}:
        total += len(chunk)

    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/100")
    easy.perform_with(count)
    easy.perform()
    assert_equal(total, 100)
    assert_equal(easy.response_code(), 200)


def test_write_function_works_afterwards() raises -> None:
    var easy = Easy()
    _ = easy.url(TEST_ENDPOINT + "/bytes/100")
    easy.perform_with(_ignore)

    var body = List[UInt8]()
    _ = easy.write_function(_collect_callback).write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    easy.perform()
    assert_equal(len(body), 100)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
