from harness import TEST_ENDPOINT, run_suite
from std.testing import TestSuite, assert_equal
from std.time import sleep

from mojo_curl import Easy


def _perform(easy: Easy) raises:
    """Perform the request, retrying while httpbin rate-limits it.

    httpbin allows 2 body-echo requests per second per client IP and answers
    429 past that, so tests that run back to back can trip the limit.
    """
    easy.perform()
    var retries = 0
    while easy.response_code() == 429 and retries < 3:
        sleep(1.1)
        easy.perform()
        retries += 1


def test_post_fields() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/post")
    # This is safe because the data passed has an ImmStatic Origin which lives the lifetime of the program.
    easy.unsafe_post_fields("field1=value1&field2=value2".as_bytes())
    _perform(easy)
    assert_equal(easy.response_code(), 200)


def test_post_fields_copy() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/post")
    var data: String = "copied=true&key=value"
    easy.post_fields_copy(data.as_bytes())
    _perform(easy)
    assert_equal(easy.response_code(), 200)


def test_post_field_size() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/post")
    var postdata: String = "name=daniel&project=curl"
    easy.unsafe_post_fields(postdata.as_bytes())
    easy.post_field_size(postdata.byte_length())
    _perform(easy)
    # libcurl read `postdata` during the transfer; keep it alive until now.
    _ = postdata^
    assert_equal(easy.response_code(), 200)


def test_custom_request_put() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/put")
    easy.custom_request("PUT")
    # PUT with no body needs an explicit content-length of 0
    easy.post_field_size(0)
    _perform(easy)
    assert_equal(easy.response_code(), 200)


def test_custom_request_delete() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/delete")
    easy.custom_request("DELETE")
    _perform(easy)
    assert_equal(easy.response_code(), 200)


def test_custom_request_patch() raises -> None:
    var easy = Easy()
    easy.url(TEST_ENDPOINT + "/patch")
    easy.custom_request("PATCH")
    easy.post_field_size(0)
    _perform(easy)
    assert_equal(easy.response_code(), 200)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
