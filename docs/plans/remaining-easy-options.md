# Plan: the remaining `Easy` options and info getters

**Status: done.** All phases (0.0 to 6) are committed on the `1.3.0` branch.
Measured with `pixi run option_coverage` against the `curl/curl.h` of libcurl
8.24.0 in the pixi environment, not counting deprecated names:

| | Have a method | Left out on purpose | Total |
| --- | --- | --- | --- |
| `CURLOPT_*` options | 276 | 11 | 287 |
| `CURLINFO_*` codes | 67 | 2 | 69 |

The ones left out are listed under Out of scope, and in `NOT_WRAPPED` and
`NOT_WRAPPED_INFOS` in `scripts/option_coverage.py`.

When the plan was written (2026-12-18), `Easy` had methods for 146 of 312
options, deprecated ones included, and 30 of 69 info codes.

mojo-curl does not support deprecated libcurl options or info codes. Phase 0.0
removes the ones it exposes today. The other phases take the remaining options
in order of value to an HTTP client, after groundwork that removes the
repetition the later phases would otherwise copy over and over.

## Out of scope

**Already covered by another method.** Do not add these.

| Option | Covered by |
| --- | --- |
| `TIMEOUT`, `CONNECTTIMEOUT` | `timeout`, `connect_timeout` (`_MS` versions) |
| `RESUME_FROM`, `INFILESIZE`, `MAXFILESIZE` | the `_LARGE` versions |
| `TIMEVALUE` | `time_value` (`TIMEVALUE_LARGE`) |
| `USERPWD`, `PROXYUSERPWD` | `username`/`password`, `proxy_username`/`proxy_password` |
| `CURLINFO_FILETIME` | `file_time` (`FILETIME_T`) |

**Left out by decision (Phase 5).** `scripts/option_coverage.py` lists these in
`NOT_WRAPPED`, with the covered-by options above.

| Option | Why |
| --- | --- |
| `ERRORBUFFER` | Every handle sets it itself; the text is in `CurlError.detail` |
| `STDERR` | `debug_function` receives the same output |
| `PRIVATE`, `CURLINFO_PRIVATE` | Only useful with the multi interface; add them with multi support |

**Deprecated in libcurl.** Never add an option, info code, function or type
that `curl.h` marks with `CURLOPTDEPRECATED` or `CURL_DEPRECATED`, and remove
the ones mojo-curl has (Phase 0.0). Most have a replacement, which is the one to
implement:

| Deprecated | Use instead |
| --- | --- |
| `PUT` | `upload` |
| `HTTPPOST`, `curl_formadd` and the rest of the form API | `mime_post` |
| `PROGRESSFUNCTION` | `XFERINFOFUNCTION` (Phase 3) |
| `IOCTLFUNCTION`, `IOCTLDATA` | `SEEKFUNCTION`, `SEEKDATA` (Phase 3) |
| `PROTOCOLS`, `REDIR_PROTOCOLS` | `PROTOCOLS_STR`, `REDIR_PROTOCOLS_STR` (Phase 1) |
| `SOCKS5_GSSAPI_SERVICE` | `PROXY_SERVICE_NAME` (Phase 1) |
| `DNS_USE_GLOBAL_CACHE` | `SHARE` (Phase 5) |
| `CURLINFO_SIZE_*`, `SPEED_*`, `CONTENT_LENGTH_*` (`double`) | their `_T` versions, which `Easy` already uses |
| `CURLINFO_LASTSOCKET` | `CURLINFO_ACTIVESOCKET` (Phase 6) |
| `CURLINFO_TLS_SESSION` | `CURLINFO_TLS_SSL_PTR` (Phase 6) |
| `CURLINFO_PROTOCOL` | `CURLINFO_SCHEME` (`get_scheme`) |
| `EGDSOCKET`, `RANDOM_FILE`, `CONV_*`, `KRBLEVEL`, `TLSAUTH_*`, `PROXY_TLSAUTH_*`, `SSL_ENABLE_NPN`, `SSL_FALSESTART`, `STREAM_DEPENDS`, `STREAM_DEPENDS_E` | nothing: libcurl ignores them or removed the feature |

## Checklist for every option

1. The option is not deprecated in `curl.h`.
2. The `CURLOPT_*` constant exists in `mojo_curl/curl/types.mojo`, with a
   docstring. `pixi run cabi_check` proves its value matches `curl.h`.
3. An `Option` constant exists in `mojo_curl/option.mojo`.
4. The `Easy` method uses the chaining signature
   `def name[origin: MutOrigin, //](ref[origin] self, ...) raises CurlError -> ref[origin] Self`,
   and its docstring has `Args`, `Returns` ("A reference to this handle, for
   chaining.") and `Raises`, and names the `CURLOPT_*` it sets.
5. Values from a fixed set take an enum or bitflag type, not `Int` (see 0.4).
6. Anything libcurl keeps a pointer to (lists, buffers, structures) is owned by
   the handle and freed on `close`, `reset` and replacement (see 0.2).
7. A test: perform a transfer that shows the effect where httpbin can, otherwise
   check that libcurl accepts the option (see Testing).
8. A CHANGELOG entry under `[Unreleased]`.
9. `pixi run -e lint lint_docs`, `check_imports`, `cabi_check`, `tests` and
   `test_readme_examples` all pass.

## Phase 0: groundwork

### 0.0 Remove deprecated support

This is a breaking change. List each removal under a `### Removed` heading in
the CHANGELOG, with its replacement from the table above.

**Public `Easy` methods.** Remove `egd_socket` (`CURLOPT_EGDSOCKET`) and
`random_file` (`CURLOPT_RANDOM_FILE`). libcurl deprecated both in 7.84.0 and
ignores them, so no caller loses behavior. Remove the commented-out `put` and
`httppost` stubs too.

**`Option` constants.** Remove `CONV_FROM_NETWORK_FUNCTION`,
`CONV_FROM_UTF8_FUNCTION`, `CONV_TO_NETWORK_FUNCTION`, `DNS_USE_GLOBAL_CACHE`,
`EGD_SOCKET`, `IOCTL_DATA`, `IOCTL_FUNCTION`, `KRB_LEVEL`, `PROGRESS_FUNCTION`,
`PROTOCOLS`, `RANDOM_FILE`, `REDIR_PROTOCOLS`, `SOCKS5_GSSAPI_SERVICE`,
`TLS_AUTH_PASSWORD`, `TLS_AUTH_TYPE` and `TLS_AUTH_USERNAME`. These are public,
since `set_option` accepts any `Option`.

**`Info` constants.** Remove `CONTENT_LENGTH_DOWNLOAD`, `CONTENT_LENGTH_UPLOAD`,
`SIZE_DOWNLOAD`, `SIZE_UPLOAD`, `SPEED_DOWNLOAD` and `SPEED_UPLOAD` (the
`double` versions). No `Easy` method uses them.

**C bindings in `mojo_curl/curl/types.mojo`.**
- The `CURLOPT_*` constants for every option above, plus `CURLOPT_HTTPPOST` and
  `CURLOPT_PUT`.
- `CURLINFO_CONTENT_LENGTH_DOWNLOAD`, `CONTENT_LENGTH_UPLOAD`, `SIZE_DOWNLOAD`,
  `SIZE_UPLOAD`, `SPEED_DOWNLOAD`, `SPEED_UPLOAD`, `LASTSOCKET`, `PROTOCOL` and
  `TLS_SESSION`.
- The form API: `curl_httppost`, `curl_forms`, `curl_formget_callback`, and the
  `CURL_HTTPPOST_*`, `CURLFORM_*` and `CURL_FORMADD_*` constants. Remove the
  `curl_httppost` and `curl_forms` entries from `STRUCTS` in
  `scripts/cabi_check.py`.
- `curl_progress_callback`, `curl_ioctl_callback`, `curliocmd`, `curlioerr`
  with their `CURLIOE_*` and `CURLIOCMD_*` values, and `curl_conv_callback`.
- `CURLPROTO_HTTP`, `CURLPROTO_HTTPS` and `CURLPROTO_FILE`. They are only
  inputs to the deprecated `PROTOCOLS` options; `PROTOCOLS_STR` takes names.

Keep `curl_xferinfo_callback` and `curl_seek_callback`, which Phase 3 needs.

**Keeping it that way.** Make `scripts/option_coverage.py` (0.5) fail when
`Option`, `Info` or `types.mojo` names anything `curl.h` marks deprecated, and
run it in the lint workflow. libcurl keeps deprecating options, so a libcurl
upgrade then flags the next removals.

### 0.1 to 0.5

These have no user-visible features but make every later phase smaller.

### 0.1 Constants

54 of the remaining options have neither an `Option` constant nor a
`CURLOPT_*` constant in `types.mojo`, and 2 more lack only the `CURLOPT_*`
constant. Add all of them in one change, so later phases only add methods.
`cabi_check` validates every value.

Missing from `types.mojo` and `Option`: `ACCEPTTIMEOUT_MS`, `ALTSVC`,
`ALTSVC_CTRL`, `CURLU`, `DEFAULT_PROTOCOL`, `DISALLOW_USERNAME_IN_URL`,
`DNS_INTERFACE`, `DNS_LOCAL_IP4`, `DNS_LOCAL_IP6`, `DNS_SHUFFLE_ADDRESSES`,
`HAPPY_EYEBALLS_TIMEOUT_MS`, `HAPROXYPROTOCOL`, `HEADEROPT`, `HSTS`,
`HSTSREADDATA`, `HSTSREADFUNCTION`, `HSTSWRITEDATA`, `HSTSWRITEFUNCTION`,
`HSTS_CTRL`, `HTTPSIG_ALGORITHM`, `HTTPSIG_HEADERS`, `HTTPSIG_KEY`,
`HTTPSIG_KEYID`, `KEEP_SENDING_ON_ERROR`, `LOGIN_OPTIONS`, `MAIL_AUTH`,
`MAIL_RCPT_ALLOWFAILS`, `MAXLIFETIME_CONN`, `PREREQDATA`, `PREREQFUNCTION`,
`PRE_PROXY`, `PROXYHEADER`, `PROXY_SERVICE_NAME`, `REQUEST_TARGET`,
`RESOLVER_START_DATA`, `RESOLVER_START_FUNCTION`, `SASL_AUTHZID`, `SASL_IR`,
`SERVICE_NAME`, `SOCKS5_AUTH`, `SSH_COMPRESSION`, `SSH_HOSTKEYDATA`,
`SSH_HOSTKEYFUNCTION`, `SSL_EC_CURVES`, `SSL_ENABLE_ALPN`, `STREAM_WEIGHT`,
`SUPPRESS_CONNECT_HEADERS`, `TCP_FASTOPEN`, `TFTP_NO_OPTIONS`, `TRAILERDATA`,
`TRAILERFUNCTION`, `UPKEEP_INTERVAL_MS`, `XFERINFOFUNCTION`, `XOAUTH2_BEARER`.

Missing from `types.mojo` only (an `Option` alias already exists):
`SERVER_RESPONSE_TIMEOUT` (as `FTP_RESPONSE_TIMEOUT`), `XFERINFODATA` (as
`PROGRESSDATA`).

Also add `CURLINFO_SIZE_DELIVERED` to `Info`.

### 0.2 Owned lists

Today `Easy` has one `CurlList` field per list option (`_http_headers`,
`_resolve`, `_connect_to`), and `close` and `reset` free each by hand. Seven
more list options are coming: `HTTP200ALIASES`, `MAIL_RCPT`, `QUOTE`,
`PREQUOTE`, `POSTQUOTE`, `PROXYHEADER`, `TELNETOPTIONS`.

`CurlList` must be freed explicitly, so it cannot go in a `Dict` or `List`.
Move the lists into one `_OwnedLists` struct with a field per option and two
methods:

- `replace(mut self, option: Option, var list: CurlList)`: frees the old list
  for `option` and stores the new one.
- `free(deinit self)`: frees them all.

Then every list setter is the same three lines: `_set_list_option`, raise and
free `list` on error, `self._lists.replace(option, list^)`. Move the existing
three setters onto it in the same change.

### 0.3 One generic callback path

Each callback type currently needs its own `curl_easy_setopt` overload in
`functions.mojo`, `InnerEasy.set_option` overload and `Easy.set_option`
overload. About 14 callbacks are left. Replace the per-type overloads with one
generic overload in each layer, `set_option[F: RegisterPassable](option, callback: F)`,
with a compile-time check that the size of `F` is 8 bytes (a function pointer).
`_call_variadic` is already generic.

Add the callback types that are missing from `types.mojo`:
`curl_closesocket_callback`, `curl_resolver_start_callback`,
`curl_prereq_callback`, `curl_trailer_callback`, `curl_hstsread_callback`,
`curl_hstswrite_callback`, `curl_sshkeycallback`, `curl_sshhostkeycallback`,
plus the structs they take (`curl_hstsentry`, `curl_index`, `curl_khkey`). Add
each struct to `STRUCTS` in `scripts/cabi_check.py`. `INTERLEAVEFUNCTION` uses
the existing write callback type.

### 0.4 Enums and bitflags

Follow `ProxyType` (a choice of one value, with `code()` and `write_to`) and
`SSLOption` (bitflags). New types:

| Type | Kind | Used by | C constants |
| --- | --- | --- | --- |
| `UseSSL` | enum | `use_ssl` | `CURLUSESSL_*` (already in `types.mojo`) |
| `FtpSslAuth` | enum | `ftp_ssl_auth` | `CURLFTPAUTH_*` (add) |
| `FtpFileMethod` | enum | `ftp_file_method` | `CURLFTPMETHOD_*` (add) |
| `FtpSslCcc` | enum | `ftp_ssl_ccc` | `CURLFTPSSL_CCC_*` (add) |
| `RtspRequest` | enum | `rtsp_request` | `CURL_RTSPREQ_*` (add) |
| `GssapiDelegation` | enum | `gssapi_delegation` | `CURLGSSAPI_DELEGATION_*` |
| `HeaderOption` | enum | `header_opt` | `CURLHEADER_*` (add) |
| `Auth` | bitflags | `http_auth`, `proxy_auth`, `socks5_auth` | `CURLAUTH_*` |
| `SshAuth` | bitflags | `ssh_auth_types` | `CURLSSH_AUTH_*` |
| `AltSvcControl` | bitflags | `alt_svc_ctrl` | `CURLALTSVC_*` (add) |
| `HstsControl` | bitflags | `hsts_ctrl` | `CURLHSTS_*` (add) |
| `WsOption` | bitflags | `ws_options` | `CURLWS_*` (add) |
| `MimeOption` | bitflags | `mime_options` | `CURLMIMEOPT_*` (add) |
| `UploadFlag` | bitflags | `upload_flags` | `CURLULFLAG_*` (add) |

`http_auth` and `proxy_auth` take `Int` today. Changing them to `Auth` is a
breaking change (decision 1).

### 0.5 Keep the coverage script

The script that produced these numbers is not in the repository. Add it as
`scripts/option_coverage.py`, with a pixi task, so each phase can re-run it.
It parses `CURLOPT(...)`, `CURLOPTDEPRECATED(...)`, the `CURLINFO` enum and the
`#define` aliases in `curl.h`, maps `Option`/`Info` names back to C names, and
reports which ones no `Easy` method other than `set_option`/`get_info*` uses,
and which deprecated names mojo-curl still declares (see 0.0).

## Phase 1: plain HTTP and network options

Scalars and strings, so each is a few lines plus a test. Needs 0.1 only.

- **Connection and DNS:** `happy_eyeballs_timeout`, `tcp_fastopen`,
  `tcp_keep_cnt`, `max_lifetime_conn`, `upkeep_interval` (with
  `curl_easy_upkeep`, which is already bound), `dns_interface`,
  `dns_local_ip4`, `dns_local_ip6`, `dns_shuffle_addresses`, `quick_exit`.
- **HTTP behavior:** `keep_sending_on_error`, `request_target`,
  `default_protocol`, `disallow_username_in_url`, `stream_weight`,
  `protocols_str`, `redir_protocols_str`, `transfer_text`, `crlf`.
- **Proxy:** `pre_proxy`, `suppress_connect_headers`, `proxy_transfer_mode`,
  `proxy_service_name`, `service_name`, `haproxy_protocol`,
  `haproxy_client_ip`, `socks5_auth`, `socks5_gssapi_nec`.
- **TLS:** `ssl_enable_alpn`, `ssl_ec_curves`, `ssl_signature_algorithms`,
  `ca_cache_timeout`, `ech`, `proxy_ssl_cert_blob`, `proxy_ssl_key_blob`
  (through the existing `set_option_blob`).
- **Auth and misc:** `netrc_file`, `gssapi_delegation`, `header_opt`,
  `server_response_timeout`, `server_response_timeout_ms`.
- **Alt-Svc and HSTS caches:** `alt_svc` (file path), `alt_svc_ctrl`, `hsts`
  (file path), `hsts_ctrl`.

About 45 options. Mostly testable against httpbin by performing a request;
the rest by checking libcurl accepts the value.

## Phase 2: list options

Needs 0.2. `proxy_headers` (`PROXYHEADER`, used with
`header_opt(HeaderOption.separate)`), `http_200_aliases`, `quote`,
`pre_quote`, `post_quote`, `mail_rcpt`, `telnet_options`. The FTP and mail
ones move with their protocol in Phase 4 if that ships separately.

## Phase 3: callbacks

Needs 0.3. Each callback setter comes with its `*_data` setter.

1. **`progress_function`** (`XFERINFOFUNCTION`, `XFERINFODATA`). Docstrings
   already point readers to it, and `progress(progress=True)` must be on for
   libcurl to call it.
2. **Upload rewinding:** `seek_function`/`seek_data`. Needed to retry or follow
   redirects with a `read_function` upload.
3. **Sockets:** `sockopt_function`, `open_socket_function`,
   `close_socket_function`, with data setters.
4. **TLS context:** `ssl_ctx_function`/`ssl_ctx_data`. OpenSSL only; document
   that the context pointer is backend-specific.
5. **Request lifecycle:** `prereq_function`, `resolver_start_function`,
   `trailer_function`.
6. **HSTS storage:** `hsts_read_function`, `hsts_write_function`.
7. **Wildcard transfers:** `chunk_begin_function`, `chunk_end_function`,
   `chunk_data`, `fnmatch_function`, `fnmatch_data`. These only matter with
   `wildcard_match` on FTP.
8. `interleave_function`/`interleave_data` move with RTSP, and
   `ssh_key_function`/`ssh_host_key_function` with SSH, in Phase 4.

Test each with httpbin where a transfer triggers it (progress, seek on a
redirected upload, sockopt, open and close socket, prereq, resolver start,
trailers with a chunked upload). The HSTS callbacks need an HTTPS response with
`Strict-Transport-Security`, which httpbin can send through
`/response-headers`.

## Phase 4: other protocols

Each pack is independent and can ship on its own. libcurl builds may leave a
protocol out: setting its options then raises `NOT_BUILT_IN` or
`UNKNOWN_OPTION`, so tests accept those (see Testing).

- **FTP (21):** `ftp_port`, `append`, `dir_list_only`, `ftp_account`,
  `ftp_alternative_to_user`, `ftp_create_missing_dirs`, `ftp_file_method`,
  `ftp_skip_pasv_ip`, `ftp_ssl_ccc`, `ftp_use_eprt`, `ftp_use_epsv`,
  `ftp_use_pret`, `ftp_ssl_auth`, `use_ssl`, `accept_timeout`,
  `new_file_perms`, `new_directory_perms`, `upload_flags`, plus the Phase 2
  quote lists and the Phase 3 wildcard callbacks.
- **Mail (SMTP, IMAP, POP3):** `mail_from`, `mail_rcpt`, `mail_auth`,
  `mail_rcpt_allow_fails`, `login_options`, `sasl_authzid`, `sasl_ir`,
  `xoauth2_bearer` (also used by HTTP bearer auth, so consider moving it to
  Phase 1).
- **SSH (SCP, SFTP):** `ssh_auth_types`, `ssh_public_key_file`,
  `ssh_private_key_file`, `ssh_known_hosts`, `ssh_host_public_key_md5`,
  `ssh_host_public_key_sha256`, `ssh_compression`, `ssh_key_function`,
  `ssh_host_key_function`, with data setters. `new_file_perms` and
  `new_directory_perms` also apply to SFTP.
- **RTSP:** `rtsp_request`, `rtsp_session_id`, `rtsp_stream_uri`,
  `rtsp_transport`, `rtsp_client_cseq`, `rtsp_server_cseq`,
  `interleave_function`/`interleave_data`.
- **TFTP:** `tftp_block_size`, `tftp_no_options`.
- **Telnet:** `telnet_options` (Phase 2 list).
- **WebSocket:** `ws_options`. Sending and receiving frames needs
  `curl_ws_send`/`curl_ws_recv`, which is a separate feature.
- **MIME:** `mime_options`.
- **HTTP signatures:** `httpsig_algorithm`, `httpsig_headers`, `httpsig_key`,
  `httpsig_key_id`. Check which libcurl release added these before exposing
  them; on older libraries they raise `UNKNOWN_OPTION`.

## Phase 5: options that need new types

Each of these is a design task, not just a method.

- **`ERRORBUFFER`** (decision 2): libcurl writes a detailed message into a
  256-byte buffer the caller owns. The handle could own the buffer and attach
  its contents to every `CurlError` it raises, which would improve every error
  message, or expose it as `error_buffer() -> String`.
- **`STDERR`**: takes a C `FILE *`. Needs `fopen`/`fclose` bindings and an
  owned file. Lower priority now that `debug_function` exists; it may be
  enough to remove the docstring reference to `stderr`.
- **`PRIVATE`** with **`CURLINFO_PRIVATE`**: an opaque pointer stored on the
  handle, mostly useful with the multi interface. Pair it with multi support.
- **`SHARE`**: needs a `Share` type over `curl_share_init`,
  `curl_share_setopt` and `curl_share_cleanup`, to share cookies, DNS and TLS
  sessions between handles. The lock callback types are already in
  `types.mojo`.
- **`CURLU`**: needs a `Url` type over the `curl_url_*` API (parse, get and
  set parts). Worth doing as its own feature; `url()` covers the common case.

## Phase 6: info getters

All need only a method, except where noted. The `Info` constants exist apart
from `SIZE_DELIVERED`.

- **Request and response:** `effective_method`, `http_version` (returns the
  existing `HTTPVersion`), `referer`, `retry_after` (seconds), `num_connects`,
  `used_proxy`, `proxy_error` (returns a new `ProxyError` enum over `CURLPX_*`),
  `conn_id`, `xfer_id`, `size_delivered`.
- **Auth:** `http_auth_available`, `http_auth_used`, `proxy_auth_available`,
  `proxy_auth_used`. Return `Auth` from 0.4.
- **TLS:** `ssl_verify_result`, `proxy_ssl_verify_result`, `ssl_engines`
  (returns a `CurlList` through `get_info_curl_slist`), `ca_info_default` and
  `ca_path_default` (`CURLINFO_CAINFO`/`CAPATH`).
  - `cert_info` (`CURLINFO_CERTINFO`) walks `curl_cert_info` and returns
    `List[List[String]]`; it needs `cert_info(enable=True)` before the transfer.
  - `tls_session` (`CURLINFO_TLS_SSL_PTR`) returns `curl_tlssessioninfo`; mark
    it unsafe, since the pointer inside is backend-specific.
- **Microsecond timings (decision 3):** `TOTAL_TIME_T`, `NAMELOOKUP_TIME_T`,
  `CONNECT_TIME_T`, `APPCONNECT_TIME_T`, `PRETRANSFER_TIME_T`,
  `POSTTRANSFER_TIME_T`, `STARTTRANSFER_TIME_T`, `REDIRECT_TIME_T`,
  `QUEUE_TIME_T`, plus `EARLYDATA_SENT_T` (bytes, not time).
- **Sockets:** `active_socket` (`CURLINFO_ACTIVESOCKET`). libcurl writes a
  `curl_socket_t`, so it needs a new `get_info` overload in `InnerEasy` that
  reads a `c_int`.
- **Other protocols:** `ftp_entry_path`, `rtsp_session_id`,
  `rtsp_client_cseq`, `rtsp_server_cseq`, `rtsp_cseq_recv`. Ship with their
  Phase 4 packs.

## Decisions to make before starting

1. **`Auth` bitflags.** Change `http_auth` and `proxy_auth` from `Int` to
   `Auth` now (breaking), or add the typed form beside the `Int` one?
2. **Error buffer.** Attach `ERRORBUFFER` text to every `CurlError`
   automatically, or only offer an `error_buffer()` getter?
   *Decided:* attach it. `CurlError.detail` holds it, for `perform` and `upkeep`.
3. **Timing units.** The existing timing getters return `Float64` seconds. For
   the `_T` versions: add `*_us() -> Int64` getters, return a duration type, or
   switch the existing getters to the `_T` values and keep returning seconds?
   *Decided:* add `*_us() -> Int64` getters; the seconds getters stay as they are.
4. **Oldest supported libcurl.** The library is loaded at run time, so an older
   libcurl than the 8.24 headers raises `UNKNOWN_OPTION` for newer options.
   Decide on a minimum version and mention it in each newer option's docstring.
5. **Protocol packs.** Which of FTP, mail, SSH, RTSP, TFTP and telnet are in
   scope at all.
   *Decided:* all of them (Phase 4).

## Testing

- **httpbin** covers most of Phases 1, 3 and 6. It rate-limits body-echo
  requests to 2 per second, so POST tests go through a helper that retries on
  HTTP 429. Keep that helper's signature to `mut easy: Easy`: passing the
  response buffer into it as `mut` left the buffer empty in the mime tests.
- **Options with no server to test against** (other protocols, TLS backend
  features): check that setting the option raises nothing, or raises only
  `NOT_BUILT_IN` or `UNKNOWN_OPTION`. Where an error can be provoked locally,
  test that instead, as `test_unix_socket_path_is_used` does with a missing
  socket.
- Phase 4 could use local servers in CI (for example a Python FTP server and
  an SSH container). That is a separate decision.

## Suggested order and size

| Step | Contents | Rough size |
| --- | --- | --- |
| 0 | Phase 0.0 | Removals, 1 PR (breaking) |
| 1 | Phase 0.1, 0.5 | Constants only, 1 PR |
| 2 | Phase 0.2, 0.3, 0.4 | Refactor and new types, 1 PR |
| 3 | Phase 1 | ~45 methods, 1–2 PRs |
| 4 | Phase 3 items 1–4, Phase 2 `proxy_headers` | ~12 methods |
| 5 | Phase 6 (HTTP, auth, TLS, timings) | ~30 getters |
| 6 | Phase 3 items 5–7 | ~12 methods |
| 7 | Phase 4, one pack per PR | ~60 methods |
| 8 | Phase 5, one type per PR | 5 features |

Re-run `scripts/option_coverage.py` after each step and update the table at
the top of this file.
