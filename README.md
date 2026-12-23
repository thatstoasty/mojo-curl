# mojo-curl

![Mojo Version](https://img.shields.io/badge/Mojo%F0%9F%94%A5-1.3.0-orange)
![Build Status](https://github.com/thatstoasty/mojo-curl/actions/workflows/build.yml/badge.svg)
![Test Status](https://github.com/thatstoasty/mojo-curl/actions/workflows/test.yml/badge.svg)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

## Adding the `mojo-curl` package to your project

### Prerequisite: Enabling `pixi-build` backends

First, you'll need to enable `pixi-build` backends for your project. Add the following to your `pixi.toml` under the workspace key:

```toml
preview = ["pixi-build"]
```

Also, ensure that Modular's `mojo-forge` Conda channel is included in your `Pixi` project's workspace channel list. You can add it with:

```bash
pixi workspace channel add "https://forge.mojolang.org"
```

### Installing it from `mojo-forge`

Add `mojo-curl` to your project's dependencies and install it from Modular's `mojo-forge` Conda channel with the following command:

```bash
pixi add mojo-curl && pixi install
```

This will add `mojo-curl` to your project's dependencies and install it along with its dependencies.

### Building mojo-curl from source

There's two ways to build `mojo-curl` from source: directly from the Git repository or by cloning the repository locally.

#### Building from source: Git

Run the following commands in your terminal:

```bash
pixi add mojo-curl --git "https://github.com/thatstoasty/mojo-curl.git" --tag "v0.7.2" && pixi install
```

#### Building from source: Local

```bash
# Clone the repository to your local machine
git clone https://github.com/thatstoasty/mojo-curl.git

# Add the package to your project from the local path
pixi add -s ./path/to/mojo-curl && pixi install
```

## Configuring library paths

`mojo-curl` loads `libcurl` dynamically at runtime.

### Default behavior

By default, it looks in your project's Pixi environment:

| Library | macOS | Linux |
| --- | --- | --- |
| libcurl | `.pixi/envs/default/lib/libcurl.dylib` | `.pixi/envs/default/lib/libcurl.so` |

If you installed `mojo-curl` via Pixi (as described above), libcurl will already be in the expected location and no additional configuration is needed.

### Custom library paths

If libcurl is in a different location, you can override the path using either **environment variables** or **compile-time defines**.

#### Environment variables

Set `LIBCURL_LIB_PATH` before running your program:

```bash
export LIBCURL_LIB_PATH="/usr/lib/libcurl.so"
mojo run my_program.mojo
```

#### Compile-time defines

Pass the path as `-D` flags when compiling or running:

```bash
mojo run -D LIBCURL_LIB_PATH="/usr/lib/libcurl.so" my_program.mojo
```

Compile-time defines take priority over environment variables. If neither is set, the default Pixi environment paths are used.

## Usage

### Making a simple GET request

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()

    # Set the URL to request. Setters return the handle so they can be chained;
    # assign the result to `_` to discard it.
    _ = easy.url("https://httpbin.org/get")

    # Perform the request (response goes to stdout by default).
    # Setters and `perform` raise a `CurlError` if libcurl reports a failure.
    easy.perform()
```

Every option setter returns a reference to the handle, so several can be set in
one statement:

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get").follow_location().timeout(10_000)
    easy.perform()
```

### Using a write callback

To handle received data instead of printing it to stdout, pass a closure to
`perform_with`. It is called with each piece of the body as it arrives, and
captures whatever it needs:

```mojo
from mojo_curl import Easy

def main() raises:
    var body = List[UInt8]()

    # Mark the closure `raises`. Raising an error aborts the transfer.
    def on_body(chunk: Span[UInt8, _]) raises {mut body}:
        body.extend(chunk)

    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    easy.perform_with(on_body)
    print(String(from_utf8_lossy=body))
```

If the closure raises, `perform_with` raises `TransferError.callback` with that
error; if libcurl fails, it raises `TransferError.curl`.

When you need more than one callback, pass a `TransferHandler` instead. Its
methods share state through its fields:

```mojo
from mojo_curl import Easy, TransferHandler, TransferProgress

struct Download(TransferHandler):
    # Every method except `on_body` is only called if it is switched on.
    comptime wants_header = True
    comptime wants_progress = True
    var headers: String
    var body: List[UInt8]

    def __init__(out self):
        self.headers = String()
        self.body = List[UInt8]()

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.headers += String(from_utf8_lossy=line)

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.body.extend(chunk)

    def on_progress(mut self, progress: TransferProgress) raises:
        if progress.downloaded > 1_000_000:
            raise Error("the response is too large")

def main() raises:
    var download = Download()
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    easy.perform_with(download)
    print(download.headers, len(download.body), "bytes")
```

| Method | Switched on by | Called to |
| --- | --- | --- |
| `on_body` | On unless `wants_body` is `False` | Receive a piece of the response body |
| `ready_to_receive` | Like `on_body` | Ask whether `on_body` can take more data, or pause (only with `Multi`) |
| `on_header` | `wants_header` | Receive one response header line |
| `on_read`, `on_seek` | `wants_read` | Provide the data of an upload, and rewind it |
| `ready_to_send` | `wants_read` | Ask whether `on_read` has data yet, or pause (only with `Multi`) |
| `on_progress` | `wants_progress` | Report the bytes moved so far |
| `on_debug` | `wants_debug` | Receive libcurl's verbose output |

Each method has a default, so define only those you need, with exactly the
signature in `TransferHandler`: a method that differs is never called.

`write_function` takes a C callback instead, with the same signature as in
libcurl. Nothing checks the type or the lifetime of the pointer given to
`write_data`, so prefer `perform_with` when the callback needs data of its own:

```mojo
from std.ffi import c_char, c_size_t

from mojo_curl import Easy
from mojo_curl.curl.types import MutExternalPointer

def write_callback(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    # The data is not NUL-terminated, so read exactly `size * nmemb` bytes.
    var data = Span(unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size * nmemb))
    print(StringSpan(unsafe_from_utf8=data), end="")
    return size * nmemb

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get").write_function(write_callback)
    easy.perform()
```

### Running many transfers at once

`Multi` runs any number of transfers at the same time on one thread. Give it each
`Easy` with a `TransferHandler`, and it owns both until the transfer ends. `run`
then passes each finished transfer to a closure:

```mojo
from mojo_curl import Easy, FinishedTransfer, Multi, TransferHandler

struct Download(Movable, TransferHandler):
    var body: List[UInt8]

    def __init__(out self):
        self.body = List[UInt8]()

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.body.extend(chunk)

def main() raises:
    var multi = Multi[Download]()
    # Optional: transfers over the limit wait for a connection.
    _ = multi.max_host_connections(4)
    for path in ["get", "uuid", "ip"]:
        var easy = Easy()
        _ = easy.url(String("https://httpbin.org/", path))
        _ = multi.add(easy^, Download())

    def on_finished(mut multi: Multi[Download], var done: FinishedTransfer[Download]) raises:
        if case .some(error) = done.error:
            print("Transfer", done.id, "failed:", error)
        else:
            print(done.easy.effective_url(), done.easy.response_code(), len(done.handler.body), "bytes")

    multi.run(on_finished)
```

One transfer failing, or its handler raising, does not affect the others. All
transfers in a `Multi` use the same type of handler, and a slow handler holds up
every transfer.

The closure also gets the `Multi`, so it can `add` more transfers, such as a retry,
or `cancel` others. While a transfer runs, `info(id)` tells how far it has come, with
its times, addresses and sizes, and `handler(id)` gives access to its handler.

To do other work in between, write the loop yourself with `perform`, `next_finished` and `poll`, as shown in
[`examples/multi.mojo`](examples/multi.mojo). `poll` can also wait for your own sockets:
pass it a list of `WaitSocket`.

`pause(id)` holds a transfer back without closing its connection, and `resume(id)`
continues it. A handler can also pause its own transfer: return `False` from
`ready_to_receive` while it cannot take more data, or from `ready_to_send` while it
has none to upload. libcurl keeps the data, and asks again after `resume(id)`. A
transfer's `timeout` keeps counting while it is paused.

Use a `Multi` from one thread at a time. Another thread can still interrupt `poll`,
for example after it put work in a queue: give it a copy of `multi.waker()`, and call
`wakeup()` on it. That is safe even if the `Multi` is already destroyed.

To use callbacks set with `write_function` instead, leave out the type of handler
and call `add(easy)`. As with `Easy`, nothing keeps the pointer given to
`write_data` valid, and here it must stay valid until the transfer has ended:

```mojo
from std.ffi import c_char, c_size_t

from mojo_curl import Easy, FinishedTransfer, Multi, NoHandler
from mojo_curl.curl.types import MutExternalPointer

def append(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    var data = Span(unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size * nmemb))
    userdata.value().unsafe_bitcast[List[UInt8]]()[].extend(data)
    return size * nmemb

def main() raises:
    var body = List[UInt8]()
    var multi = Multi()
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get").write_function(append)
    _ = easy.write_data(Pointer(to=body).unsafe_bitcast[NoneType]())
    _ = multi.add(easy^)

    def on_finished(mut multi: Multi[NoHandler], var done: FinishedTransfer[NoHandler]) raises:
        done.raise_if_error()

    multi.run(on_finished)
    # Using `body` after `run` keeps it alive while the transfer runs.
    print(String(from_utf8_lossy=body))
```

Two parts of libcurl's multi interface are not supported yet, and may be added later:

- **Event loops:** driving a `Multi` from your own event loop, such as epoll or
  kqueue, with `curl_multi_socket_action` and the socket and timer callbacks.
- **Mixed handlers:** transfers with different types of handler in one `Multi`.

### Setting custom HTTP headers

Use `CurlList` to attach headers to your request. libcurl keeps reading the list
during every transfer, so `http_headers` (like `resolve` and `connect_to`) takes
ownership of it:

```mojo
from mojo_curl import CurlList, Easy

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")

    # Headers are passed as a dictionary
    var headers = CurlList({
        "User-Agent": "mojo-curl/1.0",
        "Accept": "application/json",
    })
    # The handle takes ownership of the list and frees it when it is closed,
    # reset, or given another list.
    _ = easy.http_headers(headers^)

    easy.perform()
```

### Reading response headers

After performing a request, you can read the response headers:

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")
    easy.perform()

    # One header (matched case-insensitively).
    print("Content-Type:", easy.header("content-type"))

    # Every header.
    var response_headers = easy.headers()
    for pair in response_headers.items():
        print(String(pair.key, ": ", pair.value))
```

`header()` raises a `HeaderError` when the header is absent;
`e.result()` returns the `CurlHeaderResult`, such as `CurlHeaderResult.missing`.

### Making a POST request

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()

    # `post_fields_copy` copies the body, so it can be built from a temporary.
    var body = String("field1=", 1, "&field2=", 2)
    _ = easy.url("https://httpbin.org/post").post_fields_copy(body.as_bytes())

    easy.perform()
```

`unsafe_post_fields` sends the bytes without copying them, so they must stay
alive until `perform()` returns. Mojo destroys a value right after its last use,
so keep the buffer alive past `perform()` (for example with `_ = data^`).
Prefer `post_fields_copy` unless avoiding the copy matters.

### Uploading a multipart form

`mime_post` sends a `multipart/form-data` body, like an HTML form with a file
input. The handle takes ownership of the `Mime`:

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()
    var mime = easy.new_mime()
    _ = mime.add_part().name("name").data("Ada")
    _ = mime.add_part().name("notes").data("hello").file_name("notes.txt").content_type("text/plain")
    # `file_data` instead reads a file from disk during the transfer.
    _ = easy.url("https://httpbin.org/post").mime_post(mime^)
    easy.perform()
```

### Connecting through a Unix socket

```mojo
from std.pathlib import Path

from mojo_curl import Easy

def main() raises:
    var easy = Easy()
    # The URL still sets the Host header and path.
    _ = easy.url("http://localhost/version").unix_socket_path(Path("/var/run/docker.sock"))
    try:
        easy.perform()
    except e:
        print("Could not reach the socket:", e)
```

### Choosing protocol settings

Options that take one of a fixed set of libcurl values use enums instead of
plain integers:

| Enum | Setters | Cases |
| --- | --- | --- |
| `HTTPVersion` | `http_version` | `none`, `v1_0`, `v1_1`, `v2_0`, `v2_tls`, `v2_prior_knowledge`, `v3`, `v3_only` |
| `SSLVersion` | `ssl_version`, `proxy_ssl_version`, `ssl_min_max_version`, `proxy_ssl_min_max_version` | `default`, `tlsv1`, `sslv2`, `sslv3`, `tlsv1_0`, `tlsv1_1`, `tlsv1_2`, `tlsv1_3` |
| `IPResolve` | `ip_resolve` | `any`, `v4`, `v6` |
| `ProxyType` | `proxy_type` | `http`, `http_1_0`, `https`, `https2`, `https3`, `socks4`, `socks4a`, `socks5`, `socks5_hostname` |
| `NetRC` | `netrc` | `ignored`, `optional`, `required` |
| `TimeCondition` | `time_condition` | `none`, `if_modified_since`, `if_unmodified_since`, `last_modified` |

Each enum's `code()` returns the raw libcurl value, and printing one shows the
libcurl constant name (for example `CURL_HTTP_VERSION_2TLS`).

```mojo
from mojo_curl import Easy, HTTPVersion, IPResolve, SSLVersion

def main() raises:
    var easy = Easy()
    _ = (
        easy.url("https://httpbin.org/get")
        .http_version(HTTPVersion.v2_tls)
        .ip_resolve(IPResolve.v4)
        # Require TLS 1.2 or 1.3.
        .ssl_min_max_version(SSLVersion.tlsv1_2, SSLVersion.tlsv1_3)
    )

    easy.perform()
```

### Enabling verbose output

Useful for debugging requests and seeing the full protocol exchange:

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get").verbose()
    easy.perform()
```

## Error handling

mojo-curl reports failures by raising typed errors, all exported from `mojo_curl`:

| Error | Raised by | Meaning |
| --- | --- | --- |
| `EasyInitError` | `Easy()` | libcurl could not create the handle. |
| `CurlError` | `perform()`, every option setter, and numeric info getters such as `response_code()` and `total_time()` | libcurl returned an error code. `.code` is the `Result` (libcurl's `CURLcode`), such as `Result.COULDNT_CONNECT`, and printing the error includes libcurl's description. |
| `InfoError` | string info getters such as `effective_url()`, `redirect_url()`, `content_type()` | Either `.curl(CurlError)`, or `.unavailable(InfoUnavailableError)` when libcurl has no value, for example `redirect_url()` without a redirect. |
| `HeaderError` | `header()` | The header is missing, `index` is out of range, or libcurl failed. `.result()` gives the `CurlHeaderResult`. |
| `MultiError` | `Multi` methods | The `Multi` itself failed. How each transfer ended is in `FinishedTransfer.error`. |
| `OutOfMemoryError` | `CurlList.append()`, the `CurlList` constructors, `escape()` | libcurl could not allocate memory. |

All of them are `Writable`, so a function declared plain `raises` can call these
methods and let the error propagate. To handle one, catch it. A `CurlError`
carries the code:

```mojo
from mojo_curl import Easy, Result

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/status/404").fail_on_error()
    try:
        easy.perform()
    except e:
        if e.code == Result.HTTP_RETURNED_ERROR:
            print("The server answered with an error status:", e)
        else:
            raise e
```

`InfoError` is a union, so `match` on it:

```mojo
from mojo_curl import Easy

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    easy.perform()

    try:
        print("Redirected to", easy.redirect_url())
    except e:
        match e:
            case .unavailable(_):
                print("The response was not a redirect.")
            case .curl(err):
                raise Error(err)
```

If libcurl cannot be loaded at all, mojo-curl aborts with a message naming the
cause: no library path set, the library failed to load, or the library lacks a
function mojo-curl needs (it may be too old).
