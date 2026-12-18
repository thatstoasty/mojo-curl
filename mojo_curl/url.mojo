"""Parse, change and build URLs with libcurl's URL API."""

from mojo_curl._bitflags import _FlagWriter
from mojo_curl.curl.functions import (
    curl_free,
    curl_url,
    curl_url_cleanup,
    curl_url_dup,
    curl_url_get,
    curl_url_set,
    curl_url_strerror,
)
from mojo_curl.curl.types import (
    CURLU,
    CURLU_ALLOW_SPACE,
    CURLU_APPENDQUERY,
    CURLU_DEFAULT_PORT,
    CURLU_DEFAULT_SCHEME,
    CURLU_DISALLOW_USER,
    CURLU_GET_EMPTY,
    CURLU_GUESS_SCHEME,
    CURLU_NO_AUTHORITY,
    CURLU_NO_DEFAULT_PORT,
    CURLU_NO_GUESS_SCHEME,
    CURLU_NON_SUPPORT_SCHEME,
    CURLU_PATH_AS_IS,
    CURLU_PUNY2IDN,
    CURLU_PUNYCODE,
    CURLU_URLDECODE,
    CURLU_URLENCODE,
    CURLUE_OK,
    CURLUE_OUT_OF_MEMORY,
    CURLUPART_FRAGMENT,
    CURLUPART_HOST,
    CURLUPART_OPTIONS,
    CURLUPART_PASSWORD,
    CURLUPART_PATH,
    CURLUPART_PORT,
    CURLUPART_QUERY,
    CURLUPART_SCHEME,
    CURLUPART_URL,
    CURLUPART_USER,
    CURLUPART_ZONEID,
    CURLUcode,
    MutExternalPointer,
)
from std import os
from std.collections.string.string import CStringSpan
from std.ffi import c_char, c_int, c_long, c_uint


enum UrlPart(Equatable, ImplicitlyCopyable, Writable):
    """A part of a URL, for `Url.get()` and `Url.set()`."""

    case url
    """The whole URL."""

    case scheme
    """The scheme, such as `https`."""

    case user
    """The user name."""

    case password
    """The password."""

    case options
    """The login options, after `;` in the user part."""

    case host
    """The host name or address."""

    case port
    """The port number."""

    case path
    """The path."""

    case query
    """The query, without the `?`."""

    case fragment
    """The fragment, without the `#`."""

    case zone_id
    """The zone ID of an IPv6 address."""

    def code(self) -> c_long:
        """Returns the raw `CURLUPART_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .url:
                return c_long(CURLUPART_URL)
            case .scheme:
                return c_long(CURLUPART_SCHEME)
            case .user:
                return c_long(CURLUPART_USER)
            case .password:
                return c_long(CURLUPART_PASSWORD)
            case .options:
                return c_long(CURLUPART_OPTIONS)
            case .host:
                return c_long(CURLUPART_HOST)
            case .port:
                return c_long(CURLUPART_PORT)
            case .path:
                return c_long(CURLUPART_PATH)
            case .query:
                return c_long(CURLUPART_QUERY)
            case .fragment:
                return c_long(CURLUPART_FRAGMENT)
            case .zone_id:
                return c_long(CURLUPART_ZONEID)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .url:
                writer.write("CURLUPART_URL")
            case .scheme:
                writer.write("CURLUPART_SCHEME")
            case .user:
                writer.write("CURLUPART_USER")
            case .password:
                writer.write("CURLUPART_PASSWORD")
            case .options:
                writer.write("CURLUPART_OPTIONS")
            case .host:
                writer.write("CURLUPART_HOST")
            case .port:
                writer.write("CURLUPART_PORT")
            case .path:
                writer.write("CURLUPART_PATH")
            case .query:
                writer.write("CURLUPART_QUERY")
            case .fragment:
                writer.write("CURLUPART_FRAGMENT")
            case .zone_id:
                writer.write("CURLUPART_ZONEID")


@fieldwise_init
struct UrlFlag(Equatable, TrivialRegisterPassable, Writable):
    """Flags that change how `Url` parses, gets and sets URLs.

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_uint
    """The raw bits passed to libcurl."""

    comptime NONE = Self(0)
    """No flags."""
    comptime DEFAULT_PORT = Self(CURLU_DEFAULT_PORT)
    """Return the scheme's default port when the URL has none."""
    comptime NO_DEFAULT_PORT = Self(CURLU_NO_DEFAULT_PORT)
    """Act as if no port was set when it is the scheme's default."""
    comptime DEFAULT_SCHEME = Self(CURLU_DEFAULT_SCHEME)
    """Return `https` when the URL has no scheme."""
    comptime NON_SUPPORT_SCHEME = Self(CURLU_NON_SUPPORT_SCHEME)
    """Allow schemes libcurl does not support."""
    comptime PATH_AS_IS = Self(CURLU_PATH_AS_IS)
    """Leave `.` and `..` segments in the path."""
    comptime DISALLOW_USER = Self(CURLU_DISALLOW_USER)
    """Reject URLs with a user name or password."""
    comptime URLDECODE = Self(CURLU_URLDECODE)
    """URL-decode the part on get."""
    comptime URLENCODE = Self(CURLU_URLENCODE)
    """URL-encode the part on set."""
    comptime APPENDQUERY = Self(CURLU_APPENDQUERY)
    """Append the set query to the existing one, with `&`, instead of replacing it."""
    comptime GUESS_SCHEME = Self(CURLU_GUESS_SCHEME)
    """Guess the scheme from the host name when the URL has none, as the curl tool does."""
    comptime NO_AUTHORITY = Self(CURLU_NO_AUTHORITY)
    """Allow an empty authority for unknown schemes."""
    comptime ALLOW_SPACE = Self(CURLU_ALLOW_SPACE)
    """Allow spaces in the URL."""
    comptime PUNYCODE = Self(CURLU_PUNYCODE)
    """Return the host name in punycode."""
    comptime PUNY2IDN = Self(CURLU_PUNY2IDN)
    """Convert a punycode host name to IDN."""
    comptime GET_EMPTY = Self(CURLU_GET_EMPTY)
    """Return empty queries and fragments instead of failing."""
    comptime NO_GUESS_SCHEME = Self(CURLU_NO_GUESS_SCHEME)
    """Fail to get the scheme if it was guessed."""

    def __eq__(self, other: Self) -> Bool:
        """Whether both hold the same bits.

        Args:
            other: The flags to compare with.

        Returns:
            True if the bits are equal.
        """
        return self.bits == other.bits

    def __or__(self, other: Self) -> Self:
        """Combine two sets of flags.

        Args:
            other: The flags to add.

        Returns:
            The flags set in either.
        """
        return Self(self.bits | other.bits)

    def __and__(self, other: Self) -> Self:
        """Keep the flags set in both.

        Args:
            other: The flags to keep.

        Returns:
            The flags set in both.
        """
        return Self(self.bits & other.bits)

    def __contains__(self, other: Self) -> Bool:
        """Whether every flag in `other` is set here.

        Args:
            other: The flags to look for.

        Returns:
            True if all of `other`'s bits are set.
        """
        return (self.bits & other.bits) == other.bits

    def write_to(self, mut writer: Some[Writer]):
        """Writes the set flags as libcurl constant names joined by ` | `.

        Args:
            writer: The writer to write to.
        """
        var flags = _FlagWriter(UInt64(self.bits))
        flags.write(writer, UInt64(CURLU_DEFAULT_PORT), "CURLU_DEFAULT_PORT")
        flags.write(writer, UInt64(CURLU_NO_DEFAULT_PORT), "CURLU_NO_DEFAULT_PORT")
        flags.write(writer, UInt64(CURLU_DEFAULT_SCHEME), "CURLU_DEFAULT_SCHEME")
        flags.write(writer, UInt64(CURLU_NON_SUPPORT_SCHEME), "CURLU_NON_SUPPORT_SCHEME")
        flags.write(writer, UInt64(CURLU_PATH_AS_IS), "CURLU_PATH_AS_IS")
        flags.write(writer, UInt64(CURLU_DISALLOW_USER), "CURLU_DISALLOW_USER")
        flags.write(writer, UInt64(CURLU_URLDECODE), "CURLU_URLDECODE")
        flags.write(writer, UInt64(CURLU_URLENCODE), "CURLU_URLENCODE")
        flags.write(writer, UInt64(CURLU_APPENDQUERY), "CURLU_APPENDQUERY")
        flags.write(writer, UInt64(CURLU_GUESS_SCHEME), "CURLU_GUESS_SCHEME")
        flags.write(writer, UInt64(CURLU_NO_AUTHORITY), "CURLU_NO_AUTHORITY")
        flags.write(writer, UInt64(CURLU_ALLOW_SPACE), "CURLU_ALLOW_SPACE")
        flags.write(writer, UInt64(CURLU_PUNYCODE), "CURLU_PUNYCODE")
        flags.write(writer, UInt64(CURLU_PUNY2IDN), "CURLU_PUNY2IDN")
        flags.write(writer, UInt64(CURLU_GET_EMPTY), "CURLU_GET_EMPTY")
        flags.write(writer, UInt64(CURLU_NO_GUESS_SCHEME), "CURLU_NO_GUESS_SCHEME")
        flags.finish(writer, "0")


@fieldwise_init
struct UrlError(Copyable, Writable):
    """A URL API call failed with a `CURLUcode`."""

    var code: CURLUcode
    """The `CURLUcode` libcurl returned, such as `CURLUE_MALFORMED_INPUT` or `CURLUE_NO_QUERY`."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the code and libcurl's description of it.

        Args:
            writer: The writer to write to.
        """
        writer.write("UrlError(", self.code, "): ", CStringSpan(unsafe_from_ptr=curl_url_strerror(self.code)))


struct Url(Copyable, Writable):
    """A URL, parsed by libcurl, whose parts can be read and changed.

    ```mojo
    from mojo_curl import Url, UrlPart

    var url = Url("https://example.com/search?q=mojo")
    print(url.get(UrlPart.host))  # example.com
    _ = url.set(UrlPart.path, "/docs").clear(UrlPart.query)
    print(url)  # https://example.com/docs
    ```

    Give one to `Easy.curlu()` to use it for a transfer instead of `Easy.url()`.

    This wraps libcurl's URL API (`curl_url`).
    """

    var _handle: CURLU
    """The libcurl URL handle (`CURLU *`), owned by this value."""

    def __init__(out self) raises UrlError:
        """Creates an empty URL. Set at least the scheme and host before using it.

        Raises:
            UrlError: `CURLUE_OUT_OF_MEMORY` if libcurl cannot allocate the handle.
        """
        guard case .some(handle) = curl_url() else:
            raise UrlError(CURLUE_OUT_OF_MEMORY)
        self._handle = handle

    def __init__(out self, var url: String, flags: UrlFlag = UrlFlag.NONE) raises UrlError:
        """Parses a URL.

        Args:
            url: The URL. It must be absolute unless `flags` lets libcurl guess the scheme.
            flags: How to parse it, such as `UrlFlag.GUESS_SCHEME` or `UrlFlag.NON_SUPPORT_SCHEME`.

        Raises:
            UrlError: If libcurl cannot parse it, such as `CURLUE_MALFORMED_INPUT`.
        """
        self = Self()
        _ = self.set(UrlPart.url, url^, flags)

    def __init__(out self, *, copy: Self):
        """Copies a URL.

        Args:
            copy: The URL to copy.

        #### Aborts:
            If libcurl cannot allocate the copy.
        """
        guard case .some(handle) = curl_url_dup(copy._handle) else:
            os.abort("curl_url_dup could not allocate memory")
        self._handle = handle

    def __deinit__(deinit self):
        """Frees the libcurl URL handle."""
        curl_url_cleanup(self._handle)

    def unsafe_ptr(self) -> CURLU:
        """Returns the libcurl URL handle (`CURLU *`).

        Returns:
            The handle. It stays valid while this value exists.
        """
        return self._handle

    def get(self, part: UrlPart, flags: UrlFlag = UrlFlag.NONE) raises UrlError -> String:
        """Returns a part of the URL.

        Args:
            part: The part to get, or `UrlPart.url` for the whole URL.
            flags: How to get it, such as `UrlFlag.URLDECODE` or `UrlFlag.DEFAULT_PORT`.

        Returns:
            The part.

        Raises:
            UrlError: If the URL has no such part, such as `CURLUE_NO_QUERY`, or it cannot be returned.
        """
        var data: Optional[MutExternalPointer[c_char]] = None
        var code = curl_url_get(self._handle, c_int(part.code()), Pointer(to=data), flags.bits)
        if code != CURLUE_OK:
            raise UrlError(code)
        guard case .some(ptr) = data else:
            raise UrlError(CURLUE_OUT_OF_MEMORY)
        # libcurl allocated the part; copy it, then hand it back to libcurl to free.
        var value = String(unsafe_from_utf8_ptr=ptr)
        curl_free(ptr.unsafe_bitcast[NoneType]())
        return value^

    def set[
        origin: MutOrigin, //
    ](ref[origin] self, part: UrlPart, var value: String, flags: UrlFlag = UrlFlag.NONE) raises UrlError -> ref[
        origin
    ] Self:
        """Sets a part of the URL.

        Setting `UrlPart.url` parses a whole URL. If this URL already has one, a relative
        URL is resolved against it, as a browser follows a link.

        Args:
            part: The part to set.
            value: The new value.
            flags: How to set it, such as `UrlFlag.URLENCODE` or `UrlFlag.APPENDQUERY`.

        Returns:
            A reference to this URL, for chaining.

        Raises:
            UrlError: If the value is not valid for the part, such as `CURLUE_BAD_PORT_NUMBER`.
        """
        # libcurl copies the value.
        var code = curl_url_set(self._handle, c_int(part.code()), value.as_c_string_span().ptr(), flags.bits)
        if code != CURLUE_OK:
            raise UrlError(code)
        return self

    def clear[origin: MutOrigin, //](ref[origin] self, part: UrlPart) raises UrlError -> ref[origin] Self:
        """Removes a part of the URL. Clearing `UrlPart.url` clears every part.

        Args:
            part: The part to remove.

        Returns:
            A reference to this URL, for chaining.

        Raises:
            UrlError: If libcurl cannot clear it.
        """
        var none: Optional[ImmPointer[c_char, ImmStaticOrigin]] = None
        var code = curl_url_set(self._handle, c_int(part.code()), none, 0)
        if code != CURLUE_OK:
            raise UrlError(code)
        return self

    def write_to(self, mut writer: Some[Writer]):
        """Writes the whole URL, or the reason it cannot be built.

        Args:
            writer: The writer to write to.
        """
        try:
            writer.write(self.get(UrlPart.url))
        except e:
            writer.write("<", e, ">")
