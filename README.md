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

Then run the following commands in your terminal:

```bash
pixi add mojo-curl && pixi install
```

This will add `mojo-curl` to your project's dependencies and install it along with its dependencies.

### Building mojo-curl from source

There's two ways to build `mojo-curl` from source: directly from the Git repository or by cloning the repository locally.

#### Building from source: Git

Run the following commands in your terminal:

```bash
pixi add mojo-curl --git "https://github.com/thatstoasty/mojo-curl.git" --tag "v0.5.0" && pixi install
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
from mojo_curl.result import Result

def main() raises:
    var easy = Easy()

    # Set the URL to request
    _ = easy.url("https://httpbin.org/get")

    # Perform the request (response goes to stdout by default)
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))

```

### Using a write callback

Define a callback function to handle received data instead of printing to stdout:

```mojo
from std.ffi import c_char, c_size_t

from mojo_curl import Easy, Result
from mojo_curl.curl.types import MutExternalPointer

def write_callback(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: MutExternalPointer[NoneType],
) abi("C") -> c_size_t:
    # The data is not NUL-terminated, so read exactly `size * nmemb` bytes.
    var data = Span(unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(size * nmemb))
    print(StringSpan(unsafe_from_utf8=data), end="")
    return size * nmemb

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    _ = easy.write_function(write_callback)
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
```

### Setting custom HTTP headers

Use `CurlList` to attach headers to your request:

```mojo
from mojo_curl import Easy, CurlList
from mojo_curl.result import Result

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")

    # Headers are passed as a dictionary
    var headers = CurlList({
        "User-Agent": "mojo-curl/1.0",
        "Accept": "application/json",
    })
    _ = easy.http_headers(headers)

    var result = easy.perform()
    if result != Result.OK:
        headers^.free()
        raise Error(easy.describe_error(result))

    headers^.free()
```

### Reading response headers

After performing a request, you can read the response headers:

```mojo
from mojo_curl import Easy
from mojo_curl.result import Result

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))

    var response_headers = easy.headers()
    for pair in response_headers.items():
        print(String(pair.key, ": ", pair.value))
```

### Making a POST request

```mojo
from mojo_curl import Easy
from mojo_curl.result import Result

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/post")
    # `post_fields_copy` copies the body, so it can be built from a temporary.
    var body = String("field1=", 1, "&field2=", 2)
    _ = easy.post_fields_copy(body.as_bytes())

    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
```

`post_fields` sends the bytes without copying them, so they must stay alive until
`perform()` returns. Mojo destroys a value right after its last use, so keep the
buffer alive past `perform()` (for example with `_ = data^`), or use `post_fields_copy`.

### Choosing protocol settings

Options that take one of a fixed set of libcurl values use enums instead of
plain integers:

| Enum | Setters | Cases |
| --- | --- | --- |
| `HTTPVersion` | `http_version` | `none`, `v1_0`, `v1_1`, `v2_0`, `v2_tls`, `v2_prior_knowledge`, `v3`, `v3_only` |
| `SSLVersion` | `ssl_version`, `proxy_ssl_version`, `ssl_min_max_version`, `proxy_ssl_min_max_version` | `default`, `tlsv1`, `sslv2`, `sslv3`, `tlsv1_0`, `tlsv1_1`, `tlsv1_2`, `tlsv1_3` |
| `IpResolve` | `ip_resolve` | `any`, `v4`, `v6` |
| `ProxyType` | `proxy_type` | `http`, `http_1_0`, `https`, `https2`, `https3`, `socks4`, `socks4a`, `socks5`, `socks5_hostname` |
| `Netrc` | `netrc` | `ignored`, `optional`, `required` |
| `TimeCondition` | `time_condition` | `none`, `if_modified_since`, `if_unmodified_since`, `last_modified` |

Each enum's `code()` returns the raw libcurl value, and printing one shows the
libcurl constant name (for example `CURL_HTTP_VERSION_2TLS`).

```mojo
from mojo_curl import Easy, HTTPVersion, IpResolve, Result, SSLVersion

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    _ = easy.http_version(HTTPVersion.v2_tls)
    _ = easy.ip_resolve(IpResolve.v4)
    # Require TLS 1.2 or 1.3.
    _ = easy.ssl_min_max_version(SSLVersion.tlsv1_2, SSLVersion.tlsv1_3)

    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
```

### Enabling verbose output

Useful for debugging requests and seeing the full protocol exchange:

```mojo
from mojo_curl import Easy
from mojo_curl.result import Result

def main() raises:
    var easy = Easy()

    _ = easy.url("https://httpbin.org/get")
    _ = easy.verbose()
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))
```


## Error handling

Transfers and option setters return a `Result` (libcurl's `CURLcode`), which you
compare against constants such as `Result.OK`. `easy.describe_error(result)`
gives libcurl's description of a code.

Methods that raise use typed errors, all exported from `mojo_curl`:

| Error | Raised by | Meaning |
| --- | --- | --- |
| `EasyInitError` | `Easy()` | libcurl could not create the handle. |
| `CurlError` | numeric info getters such as `response_code()`, `total_time()`, `cookies()` | libcurl returned an error code, stored in `.code`. |
| `InfoError` | string info getters such as `effective_url()`, `redirect_url()`, `content_type()` | Either `.curl(CurlError)`, or `.unavailable(InfoUnavailableError)` when libcurl has no value, for example `redirect_url()` without a redirect. |
| `OutOfMemoryError` | `CurlList.append()`, the `CurlList` constructors, `escape()` | libcurl could not allocate memory. |
| `EmptyListError` | `resolve()`, `connect_to()` | The list passed in was empty. |

All of them are `Writable`, so a function declared plain `raises` can call these
methods and let the error propagate. To handle a case, catch it and `match` on it:

```mojo
from mojo_curl import Easy, Result

def main() raises:
    var easy = Easy()
    _ = easy.url("https://httpbin.org/get")
    var result = easy.perform()
    if result != Result.OK:
        raise Error(easy.describe_error(result))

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
