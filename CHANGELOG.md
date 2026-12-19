# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
While the version is below 1.0.0, a minor version bump may include breaking changes.

## [Unreleased]

### Added

- `Multi`, which runs many transfers at once on one thread. It owns each `Easy`
  and its `TransferHandler` until the transfer ends, then returns them in a
  `FinishedTransfer`. Transfers can be cancelled, and connection limits and
  multiplexing can be set. `MultiError`, `MultiHandler`, `TransferId` and
  `CancelledTransfer` are the other types it uses. `Multi()` without a type of
  handler keeps the callbacks set on each handle, such as with `write_function`.
  `handler(id)` and `info(id)` look inside a running transfer, and `poll` can also
  wait for other sockets, given as `WaitSocket`. `pause(id)` and `resume(id)` hold
  a transfer back, and a handler can pause its own transfer with
  `TransferHandler.ready_to_receive` and `ready_to_send`. `waker()` returns a `MultiWaker`, which makes `poll` return
  early from another thread.
- `TransferHandler.wants_body`, which can be set to `False` to keep the handle's
  own write callback, and `NoHandler`, which sets no callbacks at all.
- In `mojo_curl.curl.functions`, `curl_easy_pause` and the `curl_multi_*`
  functions `Multi` uses. In `mojo_curl.curl.types`, the missing `CURLM_*`,
  `CURLMOPT_*`, `CURLMNWC_*` and `CURLPAUSE_*` constants.

### Changed

- `CURLMsg.data` is now an `Int` holding the bytes of the C union, instead of a
  pointer that could not be null. Read the transfer's code with `CURLMsg.result()`.

## [0.6.0] - Unreleased

### Added

- `Easy.perform_with(closure)`, which performs a transfer and passes the body to
  a Mojo closure. There is no user data pointer to cast, and what the closure
  captures stays alive until the transfer ends. It raises the new
  `TransferError`, which holds either a `CurlError` or the closure's own error.
- `TransferHandler`, a trait for `Easy.perform_with(handler)` whose methods
  receive the body, headers, progress and debug output of a transfer, and provide
  and rewind the data of an upload. They share state through the handler's
  fields. `TransferProgress`, `DebugKind` and `SeekResult` are the types they use.
- `Mime` and `MimePart`, with `Easy.new_mime` and `Easy.mime_post`, for
  multipart (`multipart/form-data`) bodies such as form fields and file uploads.
  `MimePart.encoder` takes a `MimeEncoding`, such as `MimeEncoding.base64`.
- `Easy.header_function` and `header_data`, to receive each response header line
  as it arrives.
- `Easy.debug_function` and `debug_data`, to receive libcurl's verbose output
  instead of having it printed to stderr.
- `Easy.unix_socket_path` and `abstract_unix_socket`, to connect through a Unix
  domain socket.
- `Easy.ssl_verify_status` (OCSP stapling), `tls13_ciphers`,
  `proxy_tls13_ciphers` and `proxy_pinned_public_key`.
- `Easy.bytes_downloaded` and `bytes_uploaded`, the number of body bytes a
  transfer actually moved.
- `Option` constants for every libcurl option that is not deprecated, such as
  `Option.XFER_INFO_FUNCTION`, `PROXY_HEADER` and `HSTS`, with the matching
  `CURLOPT_*` constants in `mojo_curl.curl.types`, and `Info.SIZE_DELIVERED`.
  Options without an `Easy` method can be set with `Easy.set_option`.
- `Easy.set_callback[option](callback)`, which sets any callback option, and
  checks at compile time that `option` takes a callback.
- In `mojo_curl.curl.types`, the callback types `curl_closesocket_callback`,
  `curl_resolver_start_callback`, `curl_prereq_callback`,
  `curl_trailer_callback`, `curl_hstsread_callback`, `curl_hstswrite_callback`,
  `curl_sshkeycallback` and `curl_sshhostkeycallback`; the structs
  `curl_hstsentry`, `curl_index` and `curl_khkey`; and the `CURLSTScode`,
  `curl_khtype`, `curl_khstat` and `curl_khmatch` values, plus
  `CURL_PREREQFUNC_OK` and `CURL_PREREQFUNC_ABORT`.
- Enums for options that take one of a set of values: `UseSSL`, `FTPSSLAuth`,
  `FTPFileMethod`, `FTPSSLCCC`, `RTSPRequest`, `GSSAPIDelegation` and
  `HeaderOption`.
- Bitflag types for options that take a set of flags: `Auth`, `SSHAuth`,
  `AltSvcControl`, `HSTSControl`, `WSOption`, `MimeOption` and `UploadFlag`.
  Flags combine with `|` and `&`, `in` tests for one, and printing one writes
  the libcurl constant names. `SSLOption` gains the same operators, so its
  options can now be combined.
- In `mojo_curl.curl.types`, the `CURLFTPAUTH_*`, `CURLFTPMETHOD_*`,
  `CURLFTPSSL_CCC_*`, `CURL_RTSPREQ_*`, `CURLHEADER_*`, `CURLALTSVC_*`,
  `CURLHSTS_*`, `CURLWS_RAW_MODE`, `CURLWS_NOAUTOPONG`,
  `CURLMIMEOPT_FORMESCAPE` and `CURLULFLAG_*` constants, plus
  `CURLAUTH_NEGOTIATE`, `CURLAUTH_GSSAPI` and `CURLSSH_AUTH_GSSAPI`.
- `Easy` setters for 44 more options:
  - Connection: `tcp_keep_cnt`, `tcp_fastopen`, `happy_eyeballs_timeout`,
    `max_lifetime_conn`, `upkeep_interval` (with `Easy.upkeep()`, which sends
    the keep-alive messages), `quick_exit`.
  - DNS: `dns_interface`, `dns_local_ip4`, `dns_local_ip6`,
    `dns_shuffle_addresses`.
  - HTTP and protocols: `keep_sending_on_error`, `request_target`,
    `default_protocol`, `disallow_username_in_url`, `stream_weight`,
    `protocols_str`, `redir_protocols_str`, `transfer_text`, `crlf`,
    `header_opt`, `server_response_timeout`, `server_response_timeout_ms`.
  - Proxy: `pre_proxy`, `suppress_connect_headers`, `proxy_transfer_mode`,
    `proxy_service_name`, `service_name`, `haproxy_protocol`,
    `haproxy_client_ip`, `socks5_auth`, `socks5_gssapi_nec`.
  - TLS: `ssl_enable_alpn`, `ssl_ec_curves`, `ssl_signature_algorithms`,
    `ca_cache_timeout`, `ech`, `proxy_ssl_cert_blob`, `proxy_ssl_key_blob`.
  - Authentication: `netrc_file`, `gssapi_delegation`.
  - Alt-Svc and HSTS caches: `alt_svc`, `alt_svc_ctrl`, `hsts`, `hsts_ctrl`.
- `Easy` setters for the remaining list options: `proxy_headers`,
  `http_200_aliases`, `quote`, `pre_quote`, `post_quote`, `mail_rcpt` and
  `telnet_options`. Like `http_headers`, each takes a `CurlList`, which the
  handle owns and frees when it is closed, reset or given another list.
- `Easy` setters for callbacks, each with a setter for the pointer libcurl
  passes it: `progress_function`, `seek_function`, `sockopt_function`,
  `open_socket_function`, `close_socket_function`, `ssl_ctx_function`,
  `prereq_function`, `resolver_start_function`, `trailer_function`,
  `hsts_read_function`, `hsts_write_function`, `fnmatch_function`, and
  `chunk_begin_function` and `chunk_end_function`, which share `chunk_data`.
- `Easy` setters for the options of other protocols:
  - FTP: `ftp_port`, `append`, `dir_list_only`, `ftp_account`,
    `ftp_alternative_to_user`, `ftp_create_missing_dirs`, `ftp_file_method`,
    `ftp_skip_pasv_ip`, `ftp_ssl_ccc`, `ftp_use_eprt`, `ftp_use_epsv`,
    `ftp_use_pret`, `ftp_ssl_auth`, `use_ssl` and `accept_timeout`.
  - SFTP, SCP and `file://`: `new_file_perms` and `new_directory_perms`.
  - Mail: `mail_from`, `mail_auth`, `mail_rcpt_allow_fails`, `login_options`,
    `sasl_authzid`, `sasl_ir`, `xoauth2_bearer` (also used for HTTP bearer
    auth) and `upload_flags`.
  - SSH: `ssh_auth_types`, `ssh_public_key_file`, `ssh_private_key_file`,
    `ssh_known_hosts`, `ssh_host_public_key_md5`, `ssh_host_public_key_sha256`,
    `ssh_compression`, and `ssh_key_function` and `ssh_host_key_function` with
    their data setters.
  - RTSP: `rtsp_request`, `rtsp_session_id`, `rtsp_stream_uri`,
    `rtsp_transport`, `rtsp_client_cseq`, `rtsp_server_cseq`, and
    `interleave_function` with `interleave_data`.
  - TFTP: `tftp_block_size` and `tftp_no_options`.
  - `ws_options` for WebSocket and `mime_options` for MIME bodies.
  - HTTP message signatures: `httpsig_algorithm`, `httpsig_key`,
    `httpsig_key_id` and `httpsig_headers`.
- `FTPCreateDirs` and `HTTPSigAlgorithm` enums, and in `mojo_curl.curl.types`
  the `CURLFTP_CREATE_DIR*` and `CURLHTTPSIG_*` constants they use.
- `CurlError.detail`, libcurl's detailed message for a failed transfer, such as
  which host could not be resolved. Every `Easy` handle now gives libcurl an
  error buffer (`CURLOPT_ERRORBUFFER`), and `perform` and `upkeep` put its text
  in the error they raise, which also appears when the error is printed.
- `Share`, with `ShareData` and `ShareError`, to share cookies, the DNS cache,
  TLS sessions, connections, the public suffix list or the HSTS cache between
  handles, and `Easy.share` to use one. Copies of a `Share` refer to the same
  libcurl share handle, and each handle using it keeps it alive.
- `URL`, with `URLPart`, `URLFlag` and `URLError`, over libcurl's URL API: parse
  a URL, get, set and clear its parts, and resolve relative URLs. `Easy.curlu`
  transfers a `URL` instead of the string given to `Easy.url`.
- In `mojo_curl.curl`, bindings for `curl_share_init`, `curl_share_setopt`,
  `curl_share_cleanup`, `curl_share_strerror`, `curl_url`, `curl_url_cleanup`,
  `curl_url_dup`, `curl_url_get`, `curl_url_set` and `curl_url_strerror`, and the
  `CURLU`, `CURLUcode`, `CURLUPart`, `CURLUE_*`, `CURLUPART_*`, `CURLU_*`,
  `CURL_LOCK_DATA_PSL` and `CURL_LOCK_DATA_HSTS` declarations.
- `Easy` getters for the remaining transfer information:
  - Request and response: `effective_method`, `negotiated_http_version`,
    `used_referer`, `retry_after`, `num_connects`, `used_proxy`, `proxy_error`,
    `conn_id`, `xfer_id` and `bytes_delivered`.
  - Auth: `http_auth_available`, `http_auth_used`, `proxy_auth_available` and
    `proxy_auth_used`, which return `Auth`.
  - TLS: `ssl_verify_result`, `proxy_ssl_verify_result`, `ssl_engines`,
    `ca_info_default`, `ca_path_default`, `certificate_info` (the chain
    collected with `cert_info`) and `unsafe_tls_session_info`.
  - Timings in microseconds, as `Int64`: `total_time_us`, `name_lookup_time_us`,
    `connect_time_us`, `app_connect_time_us`, `pre_transfer_time_us`,
    `post_transfer_time_us`, `start_transfer_time_us`, `redirect_time_us` and
    `queue_time_us`; and `early_data_sent`. The existing seconds getters are
    unchanged.
  - `active_socket`, and for other protocols `ftp_entry_path`,
    `received_rtsp_session_id`, `next_rtsp_client_cseq`, `next_rtsp_server_cseq`
    and `received_rtsp_cseq`.
- `ProxyError`, the reason a SOCKS proxy handshake failed, and
  `HTTPVersion.from_code`.
- In `mojo_curl.curl.types`, `curl_certinfo`, `CURLproxycode` and the `CURLPX_*`
  constants. `curl_tlssessioninfo` can now be constructed and copied.
- In `mojo_curl.curl.types`, the remaining callback return codes:
  `CURL_WRITEFUNC_ERROR`, `CURL_PROGRESSFUNC_CONTINUE`, `CURL_PUSH_OK`,
  `CURL_PUSH_DENY` and `CURL_PUSH_ERROROUT`.

### Changed

- **Breaking:** `curl_xferinfo_callback` takes its first argument as
  `MutExternalPointer[NoneType]`, matching C's `void *clientp`, so a progress
  callback can write through it. Callbacks declared with
  `ImmExternalPointer[NoneType]` need that parameter changed.
- **Breaking:** in `mojo_curl.curl.types`, the user data argument of every
  callback type is now `Optional[MutExternalPointer[NoneType]]`, because libcurl
  passes null when no data pointer is set. So are the first two arguments of
  `curl_resolver_start_callback` and the per-socket pointer of
  `curl_socket_callback`. The known key of `curl_sshkeycallback` is now
  `Optional[ImmExternalPointer[curl_khkey]]`, and is null when the host is not in
  the known hosts file. Callbacks need the same change in their signatures. When
  unset, a write callback gets C's `stdout` and a read callback gets C's `stdin`,
  not null.
- **Breaking:** the `perm`, `user`, `group` and `target` fields of
  `curl_fileinfo.strings` are now `Optional`, because libcurl can leave them null.
- **Breaking:** `Easy.http_auth` and `Easy.proxy_auth` take `Auth` instead of
  `Int`. Replace `easy.http_auth(Int(CURLAUTH_BASIC | CURLAUTH_DIGEST))` with
  `easy.http_auth(Auth.BASIC | Auth.DIGEST)`.
- **Breaking:** `Easy.set_option` no longer takes callbacks. Replace
  `easy.set_option(Option.WRITE_FUNCTION, callback)` with
  `easy.set_callback[Option.WRITE_FUNCTION](callback)`. In
  `mojo_curl.curl.functions`, the callback overloads of `curl_easy_setopt` are
  replaced by `curl_easy_setopt_callback`.
- **Breaking:** in `mojo_curl.curl.types`, five constants are renamed to match
  `curl.h`: `CURLOPT_PREREQ_FUNCTION`, `CURLOPT_PREREQ_DATA`,
  `CURLOPT_MAX_LIFETIME_CONN`, `CURLOPT_SSH_HOST_KEY_FUNCTION` and
  `CURLOPT_SSH_HOST_KEY_DATA` are now `CURLOPT_PREREQFUNCTION`,
  `CURLOPT_PREREQDATA`, `CURLOPT_MAXLIFETIME_CONN`, `CURLOPT_SSH_HOSTKEYFUNCTION`
  and `CURLOPT_SSH_HOSTKEYDATA`. The `Option` names are unchanged.
- `CURLOPT_XFERINFODATA` and `CURLOPT_SERVER_RESPONSE_TIMEOUT` are now the
  primary names, as in `curl.h`; `CURLOPT_PROGRESSDATA` and
  `CURLOPT_FTP_RESPONSE_TIMEOUT` remain as aliases.
- `Easy.time_value` sets `CURLOPT_TIMEVALUE_LARGE`, and `Easy.file_time` reads
  `CURLINFO_FILETIME_T` and returns `Int64`, so both handle times after 2038.

- Every `Easy` option setter, including `set_option`, now returns a reference to
  the handle, so setters can be chained: `easy.url(url).follow_location().verbose()`.
  Mojo warns when a call's result is unused, so a setter call on its own line
  needs `_ = ` in front to silence the warning.

### Removed

mojo-curl no longer exposes options, info codes or C declarations that libcurl
marks as deprecated.

- **Breaking:** `Easy.egd_socket` and `Easy.random_file`. libcurl ignores
  `CURLOPT_EGDSOCKET` and `CURLOPT_RANDOM_FILE` since 7.84.0, so calls to them
  can be deleted.
- **Breaking:** the `Option` constants `PROGRESS_FUNCTION` (use
  `XFERINFOFUNCTION`), `IOCTL_FUNCTION` and `IOCTL_DATA` (use `SEEK_FUNCTION`
  and `SEEK_DATA`), `PROTOCOLS` and `REDIR_PROTOCOLS` (use `PROTOCOLS_STR` and
  `REDIR_PROTOCOLS_STR`), `SOCKS5_GSSAPI_SERVICE` (use `PROXY_SERVICE_NAME`),
  `DNS_USE_GLOBAL_CACHE`, `EGD_SOCKET`, `RANDOM_FILE`, `KRB_LEVEL`,
  `TLS_AUTH_USERNAME`, `TLS_AUTH_PASSWORD`, `TLS_AUTH_TYPE` and the three
  `CONV_*_FUNCTION` constants.
- **Breaking:** the `Info` constants `SIZE_DOWNLOAD`, `SIZE_UPLOAD`,
  `SPEED_DOWNLOAD`, `SPEED_UPLOAD`, `CONTENT_LENGTH_DOWNLOAD` and
  `CONTENT_LENGTH_UPLOAD`. Use their `_T` versions with `get_info_off_t`, or
  the `Easy` getters, which already read them.
- **Breaking:** in `mojo_curl.curl.types`, the matching `CURLOPT_*` and
  `CURLINFO_*` constants (plus `CURLOPT_HTTPPOST`, `CURLOPT_PUT`,
  `CURLINFO_LASTSOCKET`, `CURLINFO_PROTOCOL` and `CURLINFO_TLS_SESSION`); the
  form API (`curl_httppost`, `curl_forms`, `curl_formget_callback`,
  `CURLformoption`, `CURLFORMcode`, and the `CURLFORM_*`, `CURL_FORMADD_*` and
  `CURL_HTTPPOST_*` constants; use `Mime`); `curl_progress_callback`,
  `curl_ioctl_callback`, `curliocmd`, `curlioerr` with their values, and
  `curl_conv_callback`; and `CURLPROTO_HTTP`, `CURLPROTO_HTTPS` and
  `CURLPROTO_FILE`.

## [0.5.0] - Unreleased

This release removes the C shim library, replaces `Result` return codes with
typed errors, and fixes several memory-safety bugs. It contains many breaking
changes; see **Migrating from 0.4.x** below.

### Migrating from 0.4.x

- Setters and `perform()` raise `CurlError` instead of returning a `Result`.
  `_ = easy.url(...)` still compiles, because setters now return the handle
  (see **Changed** under Unreleased). Replace
  `if easy.perform() != Result.OK: ...` with `easy.perform()`, or catch the
  error and check `e.code`.
- Pass lists to `http_headers`, `resolve` and `connect_to` with `^`
  (`easy.http_headers(headers^)`) and stop calling `free()` on them.
- Rename `post_fields` to `unsafe_post_fields`, or switch to `post_fields_copy`.
- Replace integer arguments with the new enums, for example
  `easy.ip_resolve(IPResolve.v6)` instead of `easy.ip_resolve(2)`.
- Lowercase the `HTTPVersion` cases (`HTTPVersion.V1_1` is now `HTTPVersion.v1_1`).
- Remove calls to `Easy.cleanup()`; the handle is freed when it is destroyed.
- Pass a path, or `None`, to `cookie_file` and `cookie_jar`.
- Rename the `-D CURL_LIB_PATH` define to `-D LIBCURL_LIB_PATH`.
- Import the low-level bindings from `mojo_curl.curl` instead of `mojo_curl.c`.

### Added

- Typed errors, exported from `mojo_curl`:
  - `CurlError`: a failed libcurl call, with the `CURLcode` in `.code`.
  - `InfoError`: a union of `.curl(CurlError)` and
    `.unavailable(InfoUnavailableError)`, for info getters that have no value.
  - `HeaderError`: a failed header lookup, with the reason from `.result()`.
  - `EasyInitError` and `OutOfMemoryError`.
  - In `mojo_curl.curl`, `LibraryLoadError` and its cases, used in the message
    shown when libcurl cannot be loaded.
- `Easy.header(name, index=0, origin=HeaderOrigin.HEADER)` returns a single
  response header (`curl_easy_header`).
- Enums for options that take one of a fixed set of values: `IPResolve`,
  `ProxyType`, `NetRC` and `TimeCondition`. Each has `code()` for the raw
  libcurl value, and printing one shows the libcurl constant name.
- `HTTPVersion.v3_only`, and the `ProxyType` cases `https`, `https2` and `https3`.
- `Easy.get_info_off_t()` for `curl_off_t` information.
- `Info.SIZE_UPLOAD_T` and `Info.SIZE_DOWNLOAD_T`.
- `Info.SPEED_DOWNLOAD`, `Info.SPEED_UPLOAD`, `Info.CONTENT_LENGTH_DOWNLOAD` and
  `Info.CONTENT_LENGTH_UPLOAD`: libcurl's deprecated `double` codes, under their
  correct names.
- `CURLAUTH_BEARER` and `CURLAUTH_HTTPSIG`, plus the `CURLHE_*`,
  `CURL_HTTP_VERSION_3ONLY` and `CURLPROXY_HTTPS*` constants.
- A binding for `curl_free`.
- `pixi run cabi_check` checks the size, alignment and field offsets of
  mojo-curl's C structs, typedefs and constants against `curl.h`.
- `pixi run test_readme_examples` compiles the README's code examples.
- A pre-commit hook that reports unused imports.

### Changed

- **Breaking:** libcurl's variadic functions (`curl_easy_setopt`,
  `curl_easy_getinfo`) are called directly, so the `curl_wrapper` shim library
  is no longer needed or installed.
- **Breaking:** the low-level bindings moved from `mojo_curl.c` to
  `mojo_curl.curl`:
  - the `curl_ffi()` accessor is now `curl()`;
  - the bindings struct is now `curl_handle`, and resolves every libcurl
    function once, when it loads;
  - the C functions are also available as free functions in
    `mojo_curl.curl.functions`.
- **Breaking:** `perform()` and every option setter raise `CurlError` instead of
  returning a `Result`.
- **Breaking:** the info getters raise `CurlError` or `InfoError` instead of a
  generic `Error`. String getters such as `redirect_url()` raise
  `InfoError.unavailable` when libcurl has no value.
- **Breaking:** `http_headers`, `resolve` and `connect_to` take ownership of the
  `CurlList`. libcurl reads the list for the life of the handle, so the handle
  keeps it alive and frees it when closed, reset, or given another list. An empty
  list now clears the option.
- **Breaking:** `post_fields` is renamed to `unsafe_post_fields`, because libcurl
  reads the buffer during `perform()` without copying it. Prefer
  `post_fields_copy`.
- **Breaking:** `HTTPVersion`, `SSLVersion` and `CurlHeaderResult` are enums, and
  their cases are lowercase.
- **Breaking:** `ssl_version`, `proxy_ssl_version`, `ssl_min_max_version` and
  `proxy_ssl_min_max_version` take `SSLVersion`; `ip_resolve`, `proxy_type`,
  `netrc` and `time_condition` take the new enums instead of `Int`.
- **Breaking:** `download_size()`, `upload_size()`, `speed_download()` and
  `speed_upload()` return `Int64` instead of `Float64`. They now use libcurl's
  `curl_off_t` codes, because the `double` codes are deprecated.
- **Breaking:** `escape()` raises `OutOfMemoryError` and returns a `String` that
  mojo-curl owns.
- **Breaking:** `CurlList.append()` and the `CurlList` constructors raise
  `OutOfMemoryError`.
- **Breaking:** `cookie_file` and `cookie_jar` require a path argument. Pass
  `None` to `cookie_file` to enable the cookie engine without reading a file.
  `cookie_jar` no longer writes to standard output by default.
- **Breaking:** the compile-time define for the libcurl path is
  `LIBCURL_LIB_PATH`, matching the environment variable and the README. The old
  `CURL_LIB_PATH` define is ignored.
- **Breaking:** `reset()` requires a mutable `Easy`.
- `curl_sockaddr` uses the standard library's `sockaddr` with the target
  platform's layout, instead of a custom definition.
- **Breaking:** in `mojo_curl.curl.types`, the `HTTPPOST_*` constants are
  renamed `CURL_HTTPPOST_*`, and `CURLSSLBACKEND_QSOSSL` is renamed
  `CURLSSLBACKEND_OBSOLETE4`, matching `curl.h`.
- `curl_slist.next`, `curl_httppost.next` and `curl_httppost.more` are
  `Optional` pointers, since libcurl ends its lists with null.
- If libcurl cannot be loaded, or `curl_global_init` fails, mojo-curl aborts with
  a message naming the cause.
- `CurlList` iteration uses the `__next__` iterator protocol.

### Fixed

- The `*_blob` setters (`ssl_cert_blob`, `ssl_key_blob`, `ssl_ca_info_blob`,
  `proxy_ssl_ca_info_blob`, `issuer_cert_blob`, `proxy_issuer_cert_blob`) passed
  raw bytes where libcurl expects a `struct curl_blob`, so libcurl read invalid
  memory.
- `post_fields` and `post_fields_copy` did not set the data size, so libcurl used
  `strlen` and read past buffers that were not NUL-terminated.
- `Easy.cleanup()` freed the handle a second time when the `Easy` was destroyed.
- `escape()` leaked the string libcurl allocated, and stopped at the first NUL
  byte.
- `http_headers`, `resolve` and `connect_to` let the caller free a list that
  libcurl was still using.
- The `curl_easy_upkeep` binding called `curl_easy_send`.
- `CURLAUTH_ANY` and `CURLAUTH_ANYSAFE` had the wrong values.
- `Info.SPEED_DOWNLOAD_T`, `SPEED_UPLOAD_T`, `CONTENT_LENGTH_DOWNLOAD_T` and
  `CONTENT_LENGTH_UPLOAD_T` pointed at libcurl's `double` codes instead of the
  `curl_off_t` ones.
- `CurlList` iteration looped forever on Mojo versions that no longer call
  `__has_next__`.
- Incorrect docstrings: `CurlHeaderResult` descriptions were shifted by one case,
  `headers()` described the wrong behaviour, `post_fields` named the wrong
  option, and `escape()` told callers to free the result.
- `curl.se` documentation links were misspelled.
- Two README examples did not compile.

### Removed

- **Breaking:** the `shim/` C library (`libcurl_wrapper`) and its build files.
- **Breaking:** `Easy.cleanup()`.
- **Breaking:** the `Int` constructors on `HTTPVersion`, `SSLVersion` and
  `CurlHeaderResult`.

[Unreleased]: https://github.com/thatstoasty/mojo-curl/compare/v0.6.0...HEAD
[0.6.0]: https://github.com/thatstoasty/mojo-curl/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/thatstoasty/mojo-curl/compare/v0.4.7...v0.5.0
