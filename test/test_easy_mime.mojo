from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import MutExternalPointer
from std import os
from std.ffi import c_char, c_size_t
from std.pathlib import Path
from std.testing import TestSuite, assert_equal, assert_true
from std.time import sleep

from mojo_curl import CurlList, Easy, MimeEncoding, Result


def _buffer_callback(
    contents: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    var realsize = size * nmemb
    var buf = userdata.value().unsafe_bitcast[List[UInt8]]()
    buf[].extend(Span(unsafe_ptr=contents.unsafe_bitcast[UInt8](), length=Int(realsize)))
    return realsize


def _perform(mut easy: Easy) raises:
    """Perform the request, retrying while httpbin rate-limits body-echo requests (HTTP 429)."""
    easy.perform()
    var retries = 0
    while easy.response_code() == 429 and retries < 3:
        sleep(1.1)
        easy.perform()
        retries += 1


def _assert_field(text: String, name: String, value: String) raises:
    """Assert that httpbin's response reports the form field or file `name` with `value`.

    httpbin.org returns the value as a string, and go-httpbin as an array of one string.
    """
    var key = String('"', name, '":')
    var quoted = String('"', value, '"')
    var after_key = text.split(key)
    for i in range(1, len(after_key)):
        if after_key[i].lstrip(" \n[").startswith(quoted):
            return
    raise Error(t"expected {key} {quoted} in {text}")


def test_mime_post_sends_fields_and_files() raises -> None:
    var body = List[UInt8]()
    var easy = Easy()
    var mime = easy.new_mime()
    _ = mime.add_part().name("greeting").data("hello")
    _ = mime.add_part().name("upload").data("file contents").file_name("note.txt").content_type("text/plain")
    _ = (
        easy.url(TEST_ENDPOINT + "/post")
        .mime_post(mime^)
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    _perform(easy)
    assert_equal(easy.response_code(), 200)
    var text = String(unsafe_from_utf8=body)
    _assert_field(text, "greeting", "hello")
    _assert_field(text, "upload", "file contents")
    assert_true("multipart/form-data" in text, text)


def test_mime_part_bytes_and_headers() raises -> None:
    var body = List[UInt8]()
    var easy = Easy()
    var mime = easy.new_mime()
    var bytes: List[UInt8] = [UInt8(ord("a")), UInt8(ord("b")), UInt8(ord("c"))]
    _ = mime.add_part().name("raw").data(Span(bytes)).headers(CurlList({"X-Part": "one"}))
    _ = (
        easy.url(TEST_ENDPOINT + "/post")
        .mime_post(mime^)
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    _perform(easy)
    assert_equal(easy.response_code(), 200)
    _assert_field(String(unsafe_from_utf8=body), "raw", "abc")


def test_mime_file_data_reads_file() raises -> None:
    var path = Path(os.getenv("TMPDIR", "/tmp")) / "mojo_curl_mime_test.txt"
    with open(path, "w") as f:
        f.write("from a file")
    var body = List[UInt8]()
    var easy = Easy()
    var mime = easy.new_mime()
    _ = mime.add_part().name("doc").file_data(path)
    _ = (
        easy.url(TEST_ENDPOINT + "/post")
        .mime_post(mime^)
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    _perform(easy)
    os.remove(path)
    assert_equal(easy.response_code(), 200)
    var text = String(unsafe_from_utf8=body)
    # A part with a file name is reported under "files".
    _assert_field(text, "doc", "from a file")


def test_mime_file_data_missing_file_raises() raises -> None:
    var easy = Easy()
    var mime = easy.new_mime()
    var part = mime.add_part()
    try:
        _ = part.file_data(Path("/nonexistent/mojo-curl-missing.txt"))
    except e:
        assert_equal(e.code, Result.READ_ERROR)
        return
    raise Error("file_data should fail for a missing file")


def test_mime_encoder_accepts_every_encoding() raises -> None:
    var easy = Easy()
    var mime = easy.new_mime()
    var part = mime.add_part()
    for encoding in [
        MimeEncoding.binary,
        MimeEncoding.eight_bit,
        MimeEncoding.seven_bit,
        MimeEncoding.base64,
        MimeEncoding.quoted_printable,
        MimeEncoding.none,
    ]:
        _ = part.encoder(encoding)


def test_mime_base64_encoder_encodes_data() raises -> None:
    var body = List[UInt8]()
    var easy = Easy()
    var mime = easy.new_mime()
    _ = mime.add_part().name("greeting").data("hello").encoder(MimeEncoding.base64)
    _ = (
        easy.url(TEST_ENDPOINT + "/post")
        .mime_post(mime^)
        .write_function(_buffer_callback)
        .write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    )
    _perform(easy)
    assert_equal(easy.response_code(), 200)
    var text = String(unsafe_from_utf8=body)
    # httpbin does not decode the transfer encoding, so it echoes the base64 text.
    _assert_field(text, "greeting", "aGVsbG8=")


def test_mime_encoding_writes_header_name() raises -> None:
    assert_equal(String(MimeEncoding.quoted_printable), "quoted-printable")
    assert_equal(String(MimeEncoding.eight_bit), "8bit")


def test_mime_freed_without_posting() raises -> None:
    var easy = Easy()
    var mime = easy.new_mime()
    _ = mime.add_part().name("unused").data("x")
    mime^.free()


def test_mime_destroyed_without_posting() raises -> None:
    var easy = Easy()
    var mime = easy.new_mime()
    _ = mime.add_part().name("unused").data("x")


def test_mime_post_replaced_and_reset() raises -> None:
    var easy = Easy()
    var first = easy.new_mime()
    _ = first.add_part().name("a").data("1")
    _ = easy.mime_post(first^)
    var second = easy.new_mime()
    _ = second.add_part().name("b").data("2")
    # Replacing the body frees the first one; reset frees the second.
    _ = easy.mime_post(second^)
    easy.reset()


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
