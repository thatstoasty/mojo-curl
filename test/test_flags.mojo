from harness import run_suite
from std.testing import TestSuite, assert_equal, assert_false, assert_true

from mojo_curl import (
    FTPSSLCCC,
    AltSvcControl,
    Auth,
    FTPFileMethod,
    FTPSSLAuth,
    GSSAPIDelegation,
    HeaderOption,
    HSTSControl,
    MimeOption,
    RTSPRequest,
    SSHAuth,
    SSLOption,
    UploadFlag,
    UseSSL,
    WSOption,
)


# ── Enums ─────────────────────────────────────────────────────────────────────

def test_enum_codes() raises -> None:
    assert_equal(UseSSL.none.code(), 0)
    assert_equal(UseSSL.all.code(), 3)
    assert_equal(FTPSSLAuth.tls.code(), 2)
    assert_equal(FTPFileMethod.single_cwd.code(), 3)
    assert_equal(FTPSSLCCC.active.code(), 2)
    assert_equal(RTSPRequest.options.code(), 1)
    assert_equal(RTSPRequest.receive.code(), 11)
    assert_equal(GSSAPIDelegation.policy.code(), 1)
    assert_equal(GSSAPIDelegation.always.code(), 2)
    assert_equal(HeaderOption.separate.code(), 1)


def test_enum_write_to() raises -> None:
    assert_equal(String(UseSSL.attempt), "CURLUSESSL_TRY")
    assert_equal(String(FTPFileMethod.no_cwd), "CURLFTPMETHOD_NOCWD")
    assert_equal(String(RTSPRequest.get_parameter), "CURL_RTSPREQ_GET_PARAMETER")
    assert_equal(String(HeaderOption.unified), "CURLHEADER_UNIFIED")


def test_enum_equality() raises -> None:
    assert_true(UseSSL.control == UseSSL.control)
    assert_false(UseSSL.control == UseSSL.all)


# ── Bitflags ──────────────────────────────────────────────────────────────────

def test_flags_combine() raises -> None:
    var auth = Auth.BASIC | Auth.DIGEST
    assert_equal(Int(auth.bits), 3)
    assert_true(Auth.BASIC in auth)
    assert_true(Auth.BASIC | Auth.DIGEST in auth)
    assert_false(Auth.NTLM in auth)
    assert_true((auth & Auth.DIGEST) == Auth.DIGEST)
    assert_true(Auth.BASIC in Auth.ANY)
    assert_false(Auth.BASIC in Auth.ANY_SAFE)


def test_flags_write_to() raises -> None:
    assert_equal(String(Auth.BASIC | Auth.NEGOTIATE), "CURLAUTH_BASIC | CURLAUTH_NEGOTIATE")
    assert_equal(String(Auth.NONE), "CURLAUTH_NONE")
    assert_equal(String(SSHAuth.PUBLICKEY | SSHAuth.AGENT), "CURLSSH_AUTH_PUBLICKEY | CURLSSH_AUTH_AGENT")
    assert_equal(String(HSTSControl.ENABLE), "CURLHSTS_ENABLE")
    assert_equal(String(AltSvcControl(0)), "0")
    # Bits without a name are written in hex.
    assert_equal(String(WSOption.RAW_MODE | WSOption(0x100)), "CURLWS_RAW_MODE | 0x100")


def test_flag_values() raises -> None:
    assert_equal(Int((AltSvcControl.H1 | AltSvcControl.H2 | AltSvcControl.H3).bits), 0x38)
    assert_equal(Int(HSTSControl.READ_ONLY_FILE.bits), 2)
    assert_equal(Int(WSOption.NO_AUTO_PONG.bits), 2)
    assert_equal(Int(MimeOption.FORM_ESCAPE.bits), 1)
    assert_equal(Int(UploadFlag.SEEN.bits), 16)
    assert_equal(Int(SSHAuth.GSSAPI.bits), 32)


def test_ssl_option_combine() raises -> None:
    var option = SSLOption.NO_PARTIALCHAIN | SSLOption.NATIVE_CA
    assert_true(SSLOption.NATIVE_CA in option)
    assert_false(SSLOption.ALLOW_BEAST in option)
    assert_equal(String(option), "CURLSSLOPT_NO_PARTIALCHAIN | CURLSSLOPT_NATIVE_CA")


def main() raises -> None:
    run_suite(TestSuite.discover_tests[__functions_in_module()]())
