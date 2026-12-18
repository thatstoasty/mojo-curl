"""Multipart (MIME) request bodies, for use with `Easy.mime_post`."""

from mojo_curl._bitflags import _FlagWriter
from mojo_curl.curl.functions import (
    curl_mime_addpart,
    curl_mime_data,
    curl_mime_encoder,
    curl_mime_file_name,
    curl_mime_filedata,
    curl_mime_free,
    curl_mime_headers,
    curl_mime_name,
    curl_mime_type,
)
from mojo_curl.curl.types import CURLMIMEOPT_FORMESCAPE, CURLcode, MutExternalPointer, curl_mime, curl_mimepart
from mojo_curl.error import CurlError, OutOfMemoryError
from mojo_curl.list import CurlList
from mojo_curl.result import Result
from std.ffi import c_char, c_int, c_long, c_size_t
from std.pathlib import Path


struct Mime(Movable):
    """The parts of a multipart (MIME) body, such as an HTML form with a file upload.

    Create one with `Easy.new_mime`, add parts with `add_part`, then hand it to
    `Easy.mime_post`, which takes ownership. A `Mime` that is never posted frees
    itself when it is destroyed, including when a setter raises before the post.

    ```mojo
    from mojo_curl import Easy

    def main() raises:
        var easy = Easy()
        var mime = easy.new_mime()
        _ = mime.add_part().name("field").data("value")
        _ = mime.add_part().name("upload").data("hello").file_name("hello.txt").content_type("text/plain")
        _ = easy.url("https://httpbin.org/post").mime_post(mime^)
        easy.perform()
    ```
    """

    var data: Optional[MutExternalPointer[curl_mime]]
    """The underlying `curl_mime` structure, or `None` for an empty placeholder."""

    def __init__(out self):
        """Create an empty placeholder that holds no `curl_mime` structure.

        Parts cannot be added to it. Use `Easy.new_mime` to create a usable `Mime`.
        """
        self.data = None

    def __init__(out self, *, unsafe_from_ptr: MutExternalPointer[curl_mime]):
        """Take ownership of a `curl_mime` structure.

        Args:
            unsafe_from_ptr: A structure from `curl_mime_init` that nothing else frees.
        """
        self.data = unsafe_from_ptr

    def __deinit__(deinit self):
        """Free the structure and every part in it."""
        if case .some(data) = self.data:
            curl_mime_free(data)

    def free(deinit self):
        """Free the structure and every part in it now, rather than when it is destroyed."""
        if case .some(data) = self.data:
            curl_mime_free(data)

    def add_part(mut self) raises OutOfMemoryError -> MimePart[origin_of(self)]:
        """Append a new, empty part.

        The part belongs to this `Mime`: it stays valid until the `Mime` is freed.

        Returns:
            The new part. Set its name and contents with its methods.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate the part, or this is an empty placeholder.
        """
        guard case .some(data) = self.data else:
            raise OutOfMemoryError("curl_mime_addpart")
        guard case .some(part) = curl_mime_addpart(data) else:
            raise OutOfMemoryError("curl_mime_addpart")
        return MimePart(Pointer(to=self), part)


struct MimePart[origin: MutOrigin](ImplicitlyCopyable):
    """One part of a `Mime`, returned by `Mime.add_part`.

    The part belongs to its `Mime`, which keeps it alive. Every setter copies its
    argument into libcurl and returns the part, so setters can be chained.

    Parameters:
        origin: The origin of the `Mime` that owns this part.
    """

    var _mime: Pointer[Mime, Self.origin]
    """The owning `Mime`, held so the part cannot outlive it."""
    var part: MutExternalPointer[curl_mimepart]
    """The underlying `curl_mimepart`."""

    def __init__(out self, mime: Pointer[Mime, Self.origin], part: MutExternalPointer[curl_mimepart]):
        """Wrap a part of `mime`.

        Args:
            mime: The `Mime` that owns the part.
            part: The part, from `curl_mime_addpart`.
        """
        self._mime = mime
        self.part = part

    def name(self, var name: String) raises CurlError -> Self:
        """Set the part's field name, as in `Content-Disposition: form-data; name="..."`.

        Args:
            name: The field name.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl rejects the name.
        """
        Result(curl_mime_name(self.part, name.as_c_string_span().ptr())).raise_if_error()
        return self

    def data(self, data: Span[UInt8, _]) raises CurlError -> Self:
        """Set the part's contents from memory. libcurl copies the bytes.

        Args:
            data: The bytes to send.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl cannot store the data.
        """
        var ptr = data.unsafe_ptr().unsafe_bitcast[c_char]()
        Result(curl_mime_data(self.part, ptr, c_size_t(len(data)))).raise_if_error()
        return self

    def data(self, text: StringSpan) raises CurlError -> Self:
        """Set the part's contents from text. libcurl copies the bytes.

        Args:
            text: The text to send.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl cannot store the data.
        """
        return self.data(text.as_bytes())

    def file_data(self, path: Path) raises CurlError -> Self:
        """Set the part's contents to a file, which libcurl reads during the transfer.

        This also sets the part's remote file name to the file's base name; call
        `file_name` afterwards to send a different one.

        Args:
            path: The file to send. It must exist when this is called, and still
                exist when the transfer runs.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If the file cannot be read (`Result.READ_ERROR`).
        """
        var p = String(path)
        Result(curl_mime_filedata(self.part, p.as_c_string_span().ptr())).raise_if_error()
        return self

    def file_name(self, var file_name: String) raises CurlError -> Self:
        """Set the remote file name, as in `Content-Disposition: ...; filename="..."`.

        Args:
            file_name: The file name to send.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl rejects the name.
        """
        Result(curl_mime_file_name(self.part, file_name.as_c_string_span().ptr())).raise_if_error()
        return self

    def content_type(self, var content_type: String) raises CurlError -> Self:
        """Set the part's `Content-Type`, such as `"image/png"`.

        Args:
            content_type: The content type.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl rejects the type.
        """
        Result(curl_mime_type(self.part, content_type.as_c_string_span().ptr())).raise_if_error()
        return self

    def encoder(self, encoding: MimeEncoding) raises CurlError -> Self:
        """Set the part's `Content-Transfer-Encoding`, and encode its data with it.

        Args:
            encoding: The encoding, or `MimeEncoding.none` for none (the default).

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl rejects the encoding.
        """
        var result: CURLcode
        if encoding == MimeEncoding.none:
            # A null encoding turns encoding off.
            result = curl_mime_encoder(self.part, Optional[ImmPointer[c_char, ImmStaticOrigin]](None))
        else:
            var name = String(encoding)
            # libcurl copies the name.
            result = curl_mime_encoder(self.part, name.as_c_string_span().ptr())
        Result(result).raise_if_error()
        return self

    def headers(self, var headers: CurlList) raises CurlError -> Self:
        """Set custom headers for this part. The part takes ownership of the list.

        Args:
            headers: The header lines, such as `"X-Custom: value"`. libcurl frees
                the list with the part; on error it is freed here.

        Returns:
            This part, for chaining.

        Raises:
            CurlError: If libcurl rejects the headers.
        """
        var list = headers.data
        var result = Result(curl_mime_headers(self.part, list, c_int(1)))
        if result != Result.OK:
            headers^.free()
            raise CurlError(result)
        # libcurl now owns the list and frees it with the part.
        headers^.unsafe_release()
        return self


@fieldwise_init
struct MimeOption(Equatable, TrivialRegisterPassable, Writable):
    """MIME settings, for `Easy.mime_options()` (`CURLOPT_MIME_OPTIONS`).

    Combine flags with `|`, and test for one with `in`.
    """

    var bits: c_long
    """The raw bits passed to libcurl."""

    comptime FORM_ESCAPE = Self(CURLMIMEOPT_FORMESCAPE)
    """Escape form field and file names with backslashes instead of percent-encoding them."""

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
        flags.write(writer, UInt64(CURLMIMEOPT_FORMESCAPE), "CURLMIMEOPT_FORMESCAPE")
        flags.finish(writer, "0")


enum MimeEncoding(Equatable, ImplicitlyCopyable, Writable):
    """A MIME part's `Content-Transfer-Encoding`, for `MimePart.encoder()` (`curl_mime_encoder`).

    libcurl encodes the part's data with it, except for `binary`, `eight_bit` and
    `seven_bit`, which only set the header.
    """

    case none
    """No encoding and no header. This is the default."""

    case binary
    """`binary`: send the data as it is."""

    case eight_bit
    """`8bit`: send the data as it is. libcurl does not check it."""

    case seven_bit
    """`7bit`: send the data as it is. The transfer fails if a byte is not 7-bit ASCII."""

    case base64
    """`base64`: encode the data as base64, in lines of 76 characters."""

    case quoted_printable
    """`quoted-printable`: encode the data as quoted-printable, in lines of at most 76 characters."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the encoding's name, as it appears in the header, or `none`.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .none:
                writer.write("none")
            case .binary:
                writer.write("binary")
            case .eight_bit:
                writer.write("8bit")
            case .seven_bit:
                writer.write("7bit")
            case .base64:
                writer.write("base64")
            case .quoted_printable:
                writer.write("quoted-printable")
