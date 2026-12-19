from harness import TEST_ENDPOINT, run_suite
from mojo_curl.curl.types import (
    CURL,
    CURLKHMATCH_OK,
    CURLKHSTAT_FINE,
    ImmExternalPointer,
    MutExternalPointer,
    curl_khkey,
    curl_khmatch,
)
from std.ffi import c_char, c_int, c_size_t
from std.os import remove, rmdir
from std.pathlib import Path
from std.tempfile import mkdtemp
from std.testing import TestSuite, assert_equal, assert_true

from mojo_curl import (
    FTPSSLCCC,
    Auth,
    CurlError,
    Easy,
    FTPCreateDirs,
    FTPFileMethod,
    FTPSSLAuth,
    HTTPSigAlgorithm,
    MimeOption,
    Result,
    RTSPRequest,
    SSHAuth,
    UploadFlag,
    UseSSL,
    WSOption,
)


# ── helpers ───────────────────────────────────────────────────────────────────

def _accept_or_not_built_in(e: CurlError) raises -> None:
    # libcurl may be built without a protocol, or predate an option.
    assert_true(e.code == Result.NOT_BUILT_IN or e.code == Result.UNKNOWN_OPTION)


struct _Upload(Movable):
    var data: List[UInt8]
    var position: Int

    def __init__(out self, text: StringSpan):
        self.data = List[UInt8](text.as_bytes())
        self.position = 0


def _read_upload(
    buffer: MutExternalPointer[c_char], size: c_size_t, nitems: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    var upload = userdata.value().unsafe_bitcast[_Upload]()
    var count = min(Int(size * nitems), len(upload[].data) - upload[].position)
    for i in range(count):
        buffer.unsafe_offset(i)[] = c_char(upload[].data[upload[].position + i])
    upload[].position += count
    return c_size_t(count)


def _discard(
    contents: MutExternalPointer[c_char], size: c_size_t, nmemb: c_size_t, userdata: Optional[MutExternalPointer[NoneType]]
) abi("C") -> c_size_t:
    return size * nmemb


# ── file:// uploads ───────────────────────────────────────────────────────────

def test_new_file_perms_apply_to_file_upload() raises -> None:
    var dir = Path(mkdtemp())
    var path = dir / "perms.txt"
    var upload = _Upload("hello")
    var easy = Easy()
    _ = (
        easy.url("file://" + String(path))
        .upload()
        .read_function(_read_upload)
        .read_data(Pointer(to=upload).unsafe_bitcast[NoneType]())
        .new_file_perms(0o600)
    )
    easy.perform()
    # libcurl reads `upload` through a pointer Mojo cannot see, so keep it alive until here.
    _ = upload^
    assert_equal(path.stat().st_mode & 0o777, 0o600)
    remove(path)
    rmdir(dir)


# ── HTTP bearer token ─────────────────────────────────────────────────────────

def test_xoauth2_bearer_sent_with_bearer_auth() raises -> None:
    var easy = Easy()
    _ = (
        easy.url(TEST_ENDPOINT + "/bearer")
        .http_auth(Auth.BEARER)
        .xoauth2_bearer("mojo-curl-token")
        .write_function(_discard)
    )
    easy.perform()
    assert_equal(easy.response_code(), 200)


# ── options accepted ──────────────────────────────────────────────────────────
# There are no FTP, mail, SSH, RTSP or TFTP servers to test against, so these
# only check that libcurl accepts each option.

def test_ftp_options_accepted() raises -> None:
    var easy = Easy()
    try:
        _ = (
            easy.ftp_port("-")
            .append()
            .dir_list_only()
            .ftp_account("account")
            .ftp_alternative_to_user("SITE AUTH")
            .ftp_create_missing_dirs(FTPCreateDirs.create_retry)
            .ftp_file_method(FTPFileMethod.single_cwd)
            .ftp_skip_pasv_ip()
            .ftp_ssl_ccc(FTPSSLCCC.passive)
            .ftp_use_eprt(enable=False)
            .ftp_use_epsv(enable=False)
            .ftp_use_pret()
            .ftp_ssl_auth(FTPSSLAuth.tls)
            .use_ssl(UseSSL.attempt)
            .accept_timeout(5000)
            .new_directory_perms(0o700)
        )
    except e:
        _accept_or_not_built_in(e)


def test_mail_options_accepted() raises -> None:
    var easy = Easy()
    try:
        _ = (
            easy.mail_from("<alice@example.com>")
            .mail_auth("<>")
            .mail_rcpt_allow_fails()
            .login_options("AUTH=PLAIN")
            .sasl_authzid("bob")
            .sasl_ir()
            .upload_flags(UploadFlag.SEEN | UploadFlag.FLAGGED)
        )
    except e:
        _accept_or_not_built_in(e)


def _ssh_key(
    easy: CURL,
    known: Optional[ImmExternalPointer[curl_khkey]],
    found: ImmExternalPointer[curl_khkey],
    key_match: curl_khmatch,
    clientp: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_int:
    return CURLKHSTAT_FINE


def _ssh_host_key(
    clientp: Optional[MutExternalPointer[NoneType]], key_type: c_int, key: ImmExternalPointer[c_char], key_len: c_size_t
) abi("C") -> c_int:
    return CURLKHMATCH_OK


def test_ssh_options_accepted() raises -> None:
    var state = 0
    var easy = Easy()
    try:
        _ = (
            easy.ssh_auth_types(SSHAuth.PUBLICKEY | SSHAuth.PASSWORD)
            .ssh_public_key_file(Path("/nonexistent/id.pub"))
            .ssh_private_key_file(Path("/nonexistent/id"))
            .ssh_known_hosts(Path("/nonexistent/known_hosts"))
            .ssh_host_public_key_md5("00112233445566778899aabbccddeeff")
            .ssh_host_public_key_sha256("47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=")
            .ssh_compression()
            .ssh_key_function(_ssh_key)
            .ssh_key_data(Pointer(to=state).unsafe_bitcast[NoneType]())
            .ssh_host_key_function(_ssh_host_key)
            .ssh_host_key_data(Pointer(to=state).unsafe_bitcast[NoneType]())
        )
    except e:
        _accept_or_not_built_in(e)


def test_rtsp_options_accepted() raises -> None:
    var state = 0
    var easy = Easy()
    try:
        _ = (
            easy.rtsp_request(RTSPRequest.describe)
            .rtsp_session_id("12345678")
            .rtsp_stream_uri("rtsp://example.com/stream")
            .rtsp_transport("RTP/AVP;unicast;client_port=4588-4589")
            .rtsp_client_cseq(1)
            .rtsp_server_cseq(1)
            .interleave_function(_discard)
            .interleave_data(Pointer(to=state).unsafe_bitcast[NoneType]())
        )
    except e:
        _accept_or_not_built_in(e)


def test_tftp_ws_and_mime_options_accepted() raises -> None:
    var easy = Easy()
    try:
        _ = easy.tftp_block_size(1024).tftp_no_options()
    except e:
        _accept_or_not_built_in(e)
    try:
        _ = easy.ws_options(WSOption.NO_AUTO_PONG)
    except e:
        _accept_or_not_built_in(e)
    _ = easy.mime_options(MimeOption.FORM_ESCAPE)


def test_httpsig_options_accepted() raises -> None:
    var easy = Easy()
    try:
        _ = (
            easy.httpsig_algorithm(HTTPSigAlgorithm.hmac_sha256)
            .httpsig_key("secret")
            .httpsig_key_id("key-1")
            .httpsig_headers("@method @authority @path")
        )
    except e:
        _accept_or_not_built_in(e)


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
