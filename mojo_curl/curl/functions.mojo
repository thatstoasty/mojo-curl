"""Mojo functions for the libcurl C API, calling the symbols `curl_handle` loaded."""

from mojo_curl.curl.api import curl
from mojo_curl.curl.types import (
    CURL,
    CURLINFO,
    CURLM,
    CURLSH,
    CURLU,
    CURLcode,
    CURLHcode,
    CURLMcode,
    CURLMoption,
    CURLMsg,
    CURLoption,
    CURLSHcode,
    CURLSHoption,
    CURLUcode,
    CURLUPart,
    ImmExternalPointer,
    MutExternalPointer,
    curl_header,
    curl_mime,
    curl_mimepart,
    curl_slist,
    curl_waitfd,
)
from std import ffi
from std.ffi import CompilationTarget, _DLCallable, c_char, c_double, c_int, c_long, c_size_t, c_uint
from std.memory import MutPointer
from std.sys import size_of


comptime _VARIADIC_ARGS_ON_STACK = CompilationTarget.is_apple_silicon()
"""Whether C passes variadic arguments on the stack instead of in registers.

`get_function` can only make fixed-argument calls. On Linux (x86-64 and AArch64)
a variadic argument goes in the same register a fixed one in its position would,
so calling a variadic C function as if it took that many fixed arguments works.
Apple's ARM64 ABI instead passes every variadic argument on the stack. A call
there fills the eight argument registers (x0-x7) first, the fixed arguments then
`_VARIADIC_PAD` values, so the arguments after them land on the stack where
the callee looks for them.
"""
comptime _VARIADIC_PAD: Int64 = 0
"""Filler for an argument register the callee never reads (see `_VARIADIC_ARGS_ON_STACK`)."""


def _call_variadic[
    T: AnyType
](
    func: _DLCallable[CURLcode, ImmUntrackedOrigin], easy: MutPointer[NoneType, _], code: c_int, parameter: T
) -> CURLcode:
    """Call `curl_easy_setopt` or `curl_easy_getinfo`, whose third argument is variadic.

    Both take two fixed arguments, so on Apple ARM64 six pad values fill the rest of
    x0-x7 and push `parameter` onto the stack (see `_VARIADIC_ARGS_ON_STACK`). Every
    variadic argument these functions take is a `long`, a `curl_off_t` or a pointer,
    so `parameter` must be a 64-bit integer or a pointer.

    Parameters:
        T: The type of the variadic argument.

    Args:
        func: The stored `curl_easy_setopt` or `curl_easy_getinfo` function.
        easy: The curl easy handle.
        code: The `CURLoption` or `CURLINFO` value.
        parameter: The variadic argument.

    Returns:
        CURLcode result code.
    """
    comptime if _VARIADIC_ARGS_ON_STACK:
        return func(
            easy,
            code,
            _VARIADIC_PAD,
            _VARIADIC_PAD,
            _VARIADIC_PAD,
            _VARIADIC_PAD,
            _VARIADIC_PAD,
            _VARIADIC_PAD,
            parameter,
        )
    else:
        return func(easy, code, parameter)


# Global libcurl functions
def curl_global_init(flags: c_long) -> CURLcode:
    """Global libcurl initialization.

    Args:
        flags: Bitmask of global initialization options (e.g. `CURL_GLOBAL_DEFAULT`).

    Returns:
        CURLcode result code.
    """
    return curl()._curl_global_init(flags)


def curl_global_cleanup():
    """Global libcurl cleanup."""
    curl()._curl_global_cleanup()


def curl_version() -> ImmExternalPointer[c_char]:
    """Return the version string of libcurl.

    Returns:
        A pointer to a string containing the libcurl version information.
    """
    return curl()._curl_version()


# Easy interface functions
def curl_easy_init() -> Optional[CURL]:
    """Start a libcurl easy session.

    Returns:
        A new CURL easy handle, or NULL on error.
    """
    return curl()._curl_easy_init()


# setopt functions
def curl_easy_setopt(easy: MutPointer[NoneType, _], option: CURLoption, parameter: ImmPointer[c_char, _]) -> CURLcode:
    """Set a string option for a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        option: The option to set.
        parameter: The string parameter to set.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_setopt, easy, option, parameter)


def curl_easy_setopt(easy: MutPointer[NoneType, _], option: CURLoption, parameter: c_long) -> CURLcode:
    """Set a long/integer option for a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        option: The option to set.
        parameter: The long/integer parameter to set.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_setopt, easy, option, parameter)


def curl_easy_setopt(
    easy: MutPointer[NoneType, _], option: CURLoption, parameter: Optional[Pointer[NoneType, _]]
) -> CURLcode:
    """Set a pointer option for a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        option: The option to set.
        parameter: The pointer parameter to set.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_setopt, easy, option, parameter)


def curl_easy_setopt_callback[
    F: RegisterPassable
](easy: MutPointer[NoneType, _], option: CURLoption, callback: F) -> CURLcode:
    """Set a callback option (`CURLOPTTYPE_FUNCTIONPOINT`) for a curl easy handle by calling libcurl directly.

    This takes every callback type, so it has its own name: as an overload of
    `curl_easy_setopt` it would also take integers meant for the `c_long` overload.

    Parameters:
        F: The callback's function type, such as `curl_write_callback`. It must be a
            C function pointer, so it must be the size of a pointer.

    Args:
        easy: The curl easy handle.
        option: The callback option to set.
        callback: The callback function to set.

    Returns:
        CURLcode result code.
    """
    comptime assert size_of[F]() == size_of[MutExternalPointer[NoneType]](), "a callback must be a C function pointer"
    return _call_variadic(curl()._curl_easy_setopt, easy, option, callback)


# getinfo functions
def curl_easy_getinfo(
    easy: MutPointer[NoneType, _], info: CURLINFO, parameter: MutPointer[Optional[MutExternalPointer[c_char]], _]
) -> CURLcode:
    """Get string info from a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        info: The info to get.
        parameter: Pointer to store the retrieved string info.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_getinfo, easy, info, parameter)


def curl_easy_getinfo(easy: MutPointer[NoneType, _], info: CURLINFO, parameter: MutPointer[c_long, _]) -> CURLcode:
    """Get long info from a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        info: The info to get.
        parameter: Pointer to store the retrieved long info.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_getinfo, easy, info, parameter)


def curl_easy_getinfo(easy: MutPointer[NoneType, _], info: CURLINFO, parameter: MutPointer[c_int, _]) -> CURLcode:
    """Get socket info (`CURLINFO_SOCKET`) from a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        info: The info to get.
        parameter: Pointer to store the retrieved `curl_socket_t`.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_getinfo, easy, info, parameter)


def curl_easy_getinfo(easy: MutPointer[NoneType, _], info: CURLINFO, parameter: MutPointer[c_double, _]) -> CURLcode:
    """Get float info from a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        info: The info to get.
        parameter: Pointer to store the retrieved float info.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_getinfo, easy, info, parameter)


def curl_easy_getinfo(
    easy: MutPointer[NoneType, _], info: CURLINFO, ptr: MutPointer[Optional[MutExternalPointer[NoneType]], _]
) -> CURLcode:
    """Get long info from a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        info: The info to get.
        ptr: Pointer to store the retrieved pointer info.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_getinfo, easy, info, ptr)


def curl_easy_getinfo(
    easy: MutPointer[NoneType, _], info: CURLINFO, ptr: MutPointer[Optional[MutExternalPointer[curl_slist]], _]
) -> CURLcode:
    """Get long info from a curl easy handle by calling libcurl directly.

    Args:
        easy: The curl easy handle.
        info: The info to get.
        ptr: Pointer to store the retrieved curl_slist pointer info.

    Returns:
        CURLcode result code.
    """
    return _call_variadic(curl()._curl_easy_getinfo, easy, info, ptr)


def curl_easy_perform(easy: MutPointer[NoneType, _]) -> CURLcode:
    """Perform a blocking file transfer.

    Args:
        easy: The curl easy handle.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_easy_perform(easy)


def curl_easy_pause(easy: MutPointer[NoneType, _], action: c_int) -> CURLcode:
    """Pause or continue a transfer. This may call its callbacks.

    Args:
        easy: The curl easy handle.
        action: The directions to pause, such as `CURLPAUSE_RECV`. The others continue.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_easy_pause(easy, action)


def curl_easy_cleanup(easy: MutPointer[NoneType, _]):
    """End a libcurl easy handle.

    Args:
        easy: The curl easy handle to clean up.
    """
    curl()._curl_easy_cleanup(easy)


def curl_easy_strerror(code: CURLcode) -> ImmExternalPointer[c_char]:
    """Return string describing error code.

    Args:
        code: The CURLcode error code to get the string for.

    Returns:
        A pointer to a string describing the error code.
    """
    return curl()._curl_easy_strerror(code)


# String list functions
def curl_slist_append(
    list: Optional[MutExternalPointer[curl_slist]], string: ImmPointer[c_char, _]
) -> Optional[MutExternalPointer[curl_slist]]:
    """Append a string to a curl string list.

    Args:
        list: The existing string list (can be NULL).
        string: The string to append.

    Returns:
        A pointer to the new list, or NULL on error.
    """
    return curl()._curl_slist_append(list, string)


def curl_slist_free_all(list: MutExternalPointer[curl_slist]):
    """Free an entire curl string list.

    Args:
        list: The string list to free.
    """
    curl()._curl_slist_free_all(list)


def curl_easy_header(
    easy: MutPointer[NoneType, _],
    name: ImmPointer[c_char, _],
    index: c_size_t,
    origin: c_uint,
    request: c_int,
    hout: MutPointer[Optional[MutExternalPointer[curl_header]], _],
) -> CURLHcode:
    """Get a specific header from a curl easy handle.

    Args:
        easy: The curl easy handle.
        name: The name of the header to retrieve.
        index: The index of the header to retrieve (0-based).
        origin: The origin bitmask to filter headers.
        request: The request number to filter headers.
        hout: Pointer to store the retrieved header.

    Returns:
        CURLHcode result code.
    """
    return curl()._curl_easy_header(easy, name, index, origin, request, hout)


def curl_easy_nextheader(
    easy: MutPointer[NoneType, _],
    origin: c_uint,
    request: c_int,
    prev: Optional[MutExternalPointer[curl_header]],
) -> Optional[MutExternalPointer[curl_header]]:
    """Get the next header in the list for a curl easy handle.

    Args:
        easy: The curl easy handle.
        origin: The origin bitmask to filter headers.
        request: The request number to filter headers.
        prev: The previous header in the list (NULL to start from the beginning).

    Returns:
        A pointer to the next header in the list, or NULL if there are no more headers.
    """
    return curl()._curl_easy_nextheader(easy, origin, request, prev)


def curl_easy_escape(
    easy: MutPointer[NoneType, _], string: ImmPointer[c_char, _], length: c_int
) -> Optional[MutExternalPointer[c_char]]:
    """URL-encode a string using curl easy handle.

    Args:
        easy: The curl easy handle.
        string: The string to encode.
        length: The length of the string (or 0 to calculate it automatically).

    Returns:
        A pointer to the URL-encoded string, or NULL on error.
    """
    return curl()._curl_easy_escape(easy, string, length)


def curl_easy_duphandle(easy: MutPointer[NoneType, _]) -> Optional[CURL]:
    """Creates a new curl session handle with the same options set for the handle
    passed in. Duplicating a handle could only be a matter of cloning data and
    options, internal state info and things like persistent connections cannot
    be transferred. It is useful in multi-threaded applications when you can run
    curl_easy_duphandle() for each new thread to avoid a series of identical
    curl_easy_setopt() invokes in every thread.

    Args:
        easy: The curl easy handle to duplicate.

    Returns:
        A new curl easy handle that is a duplicate of the original, or NULL on error.
    """
    return curl()._curl_easy_duphandle(easy)


def curl_easy_reset(easy: MutPointer[NoneType, _]):
    """Re-initializes a curl handle to the default values. This puts back the
    handle to the same state as it was in when it was just created.

    It does keep: live connections, the Session ID cache, the DNS cache and the
    cookies.

    Args:
        easy: The curl easy handle to reset.
    """
    curl()._curl_easy_reset(easy)


def curl_easy_recv(
    easy: MutPointer[NoneType, _],
    buffer: MutPointer[NoneType, _],
    buflen: c_size_t,
    n: MutPointer[c_size_t, _],
) -> CURLcode:
    """Receives data from the connected socket.
    Use after successful curl_easy_perform() with `CURLOPT_CONNECT_ONLY` option.

    Args:
        easy: The curl easy handle.
        buffer: Pointer to the buffer to receive data.
        buflen: The size of the buffer.
        n: Pointer to store the number of bytes received.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_easy_recv(easy, buffer, buflen, n)


def curl_easy_send(
    easy: MutPointer[NoneType, _],
    buffer: ImmPointer[NoneType, _],
    buflen: c_size_t,
    n: MutPointer[c_size_t, _],
) -> CURLcode:
    """Sends data over the connected socket.
    Use after successful curl_easy_perform() with `CURLOPT_CONNECT_ONLY` option.

    Args:
        easy: The curl easy handle.
        buffer: Pointer to the data to send.
        buflen: The size of the data to send.
        n: Pointer to store the number of bytes sent.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_easy_send(easy, buffer, buflen, n)


def curl_easy_upkeep(easy: MutPointer[NoneType, _]) -> CURLcode:
    """Performs connection upkeep for the given session handle.

    Args:
        easy: The curl easy handle.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_easy_upkeep(easy)


def curl_free(ptr: MutExternalPointer[NoneType]):
    """Free memory that libcurl allocated and handed to the caller.

    Use it for the strings `curl_easy_escape` and similar functions return.

    Args:
        ptr: The memory to free.
    """
    curl()._curl_free(ptr)


# MIME functions
def curl_mime_init(easy: MutPointer[NoneType, _]) -> Optional[MutExternalPointer[curl_mime]]:
    """Create a MIME structure for a multipart body.

    Args:
        easy: The curl easy handle the structure will be used with.

    Returns:
        The new structure, or NULL on error.
    """
    return curl()._curl_mime_init(easy)


def curl_mime_free(mime: MutExternalPointer[curl_mime]):
    """Free a MIME structure and all of its parts.

    Args:
        mime: The structure to free.
    """
    curl()._curl_mime_free(mime)


def curl_mime_addpart(mime: MutExternalPointer[curl_mime]) -> Optional[MutExternalPointer[curl_mimepart]]:
    """Append a new empty part to a MIME structure.

    Args:
        mime: The structure to add the part to.

    Returns:
        The new part, owned by `mime`, or NULL on error.
    """
    return curl()._curl_mime_addpart(mime)


def curl_mime_name(part: MutExternalPointer[curl_mimepart], name: ImmPointer[c_char, _]) -> CURLcode:
    """Set a MIME part's field name. libcurl copies the string.

    Args:
        part: The part.
        name: The field name, or NULL to remove it.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_name(part, name)


def curl_mime_file_name(part: MutExternalPointer[curl_mimepart], file_name: ImmPointer[c_char, _]) -> CURLcode:
    """Set a MIME part's remote file name. libcurl copies the string.

    Args:
        part: The part.
        file_name: The file name, or NULL to remove it.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_file_name(part, file_name)


def curl_mime_type(part: MutExternalPointer[curl_mimepart], mimetype: ImmPointer[c_char, _]) -> CURLcode:
    """Set a MIME part's content type. libcurl copies the string.

    Args:
        part: The part.
        mimetype: The content type, or NULL to remove it.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_type(part, mimetype)


def curl_mime_encoder(part: MutExternalPointer[curl_mimepart], encoding: Optional[ImmPointer[c_char, _]]) -> CURLcode:
    """Set a MIME part's transfer encoding. libcurl copies the string.

    Args:
        part: The part.
        encoding: The encoding name (`binary`, `8bit`, `7bit`, `base64` or `quoted-printable`), or `None`
            for no encoding.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_encoder(part, encoding)


def curl_mime_data(
    part: MutExternalPointer[curl_mimepart], data: ImmPointer[c_char, _], datasize: c_size_t
) -> CURLcode:
    """Set a MIME part's body from memory. libcurl copies the bytes.

    Args:
        part: The part.
        data: The bytes.
        datasize: The number of bytes in `data`.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_data(part, data, datasize)


def curl_mime_filedata(part: MutExternalPointer[curl_mimepart], file_name: ImmPointer[c_char, _]) -> CURLcode:
    """Set a MIME part's body to a file's contents, read during the transfer.

    Args:
        part: The part.
        file_name: The path of the file. libcurl copies the string.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_filedata(part, file_name)


def curl_mime_headers(
    part: MutExternalPointer[curl_mimepart], headers: Optional[MutExternalPointer[curl_slist]], take_ownership: c_int
) -> CURLcode:
    """Set a MIME part's custom headers.

    Args:
        part: The part.
        headers: The header list, or NULL to remove the headers.
        take_ownership: Non-zero to have libcurl free `headers` with the part.

    Returns:
        CURLcode result code.
    """
    return curl()._curl_mime_headers(part, headers, take_ownership)


# Share functions
def curl_share_init() -> Optional[CURLSH]:
    """Create a share handle.

    Returns:
        The share handle, or `None` if libcurl ran out of memory.
    """
    return curl()._curl_share_init()


def curl_share_setopt(share: CURLSH, option: CURLSHoption, parameter: c_long) -> CURLSHcode:
    """Set an integer option, such as `CURLSHOPT_SHARE`, on a share handle.

    Args:
        share: The share handle.
        option: The option to set.
        parameter: The option's value, such as a `CURL_LOCK_DATA_*` value.

    Returns:
        CURLSHcode result code.
    """
    return _call_variadic(curl()._curl_share_setopt, share, option, parameter)


def curl_share_setopt(
    share: CURLSH, option: CURLSHoption, parameter: Optional[MutExternalPointer[NoneType]]
) -> CURLSHcode:
    """Set a pointer option, such as `CURLSHOPT_USERDATA`, on a share handle.

    Args:
        share: The share handle.
        option: The option to set.
        parameter: The option's value.

    Returns:
        CURLSHcode result code.
    """
    return _call_variadic(curl()._curl_share_setopt, share, option, parameter)


def curl_share_setopt_callback[F: RegisterPassable](share: CURLSH, option: CURLSHoption, callback: F) -> CURLSHcode:
    """Set a callback option, `CURLSHOPT_LOCKFUNC` or `CURLSHOPT_UNLOCKFUNC`, on a share handle.

    Parameters:
        F: The callback's function type. It must be a C function pointer, so it must be the size of a pointer.

    Args:
        share: The share handle.
        option: The option to set.
        callback: The callback function.

    Returns:
        CURLSHcode result code.
    """
    comptime assert size_of[F]() == size_of[MutExternalPointer[NoneType]](), "a callback must be a C function pointer"
    return _call_variadic(curl()._curl_share_setopt, share, option, callback)


def curl_share_cleanup(share: CURLSH) -> CURLSHcode:
    """Free a share handle.

    Args:
        share: The share handle.

    Returns:
        CURLSHcode result code: `CURLSHE_IN_USE` if an easy handle still uses it.
    """
    return curl()._curl_share_cleanup(share)


def curl_share_strerror(code: CURLSHcode) -> ImmExternalPointer[c_char]:
    """Get a description of a share result code.

    Args:
        code: The CURLSHcode.

    Returns:
        The description, owned by libcurl.
    """
    return curl()._curl_share_strerror(code)


# Multi functions
def curl_multi_init() -> Optional[CURLM]:
    """Create a multi handle.

    Returns:
        The multi handle, or `None` if it could not be created.
    """
    return curl()._curl_multi_init()


def curl_multi_cleanup(multi: CURLM) -> CURLMcode:
    """Free a multi handle and close its idle connections.

    Remove every easy handle first. This does not free them. It may call the close socket callback of
    an easy handle that has already been freed, if a connection it opened is still in the pool.

    Args:
        multi: The multi handle.

    Returns:
        CURLMcode result code.
    """
    return curl()._curl_multi_cleanup(multi)


def curl_multi_add_handle(multi: CURLM, easy: CURL) -> CURLMcode:
    """Add an easy handle to a multi handle.

    Args:
        multi: The multi handle.
        easy: The easy handle. Do not perform or change it until it is removed.

    Returns:
        CURLMcode result code: `CURLM_ADDED_ALREADY` if the easy handle is in a multi handle.
    """
    return curl()._curl_multi_add_handle(multi, easy)


def curl_multi_remove_handle(multi: CURLM, easy: CURL) -> CURLMcode:
    """Remove an easy handle from a multi handle, ending its transfer if it is still running.

    Any message about the transfer that has not been read yet is dropped, and a `CURLMsg` about it
    that has been read is no longer valid.

    Args:
        multi: The multi handle.
        easy: The easy handle.

    Returns:
        CURLMcode result code.
    """
    return curl()._curl_multi_remove_handle(multi, easy)


def curl_multi_perform(multi: CURLM, running: MutPointer[c_int, _]) -> CURLMcode:
    """Move every transfer forward as far as possible without blocking.

    Args:
        multi: The multi handle.
        running: Where to store the number of transfers still running.

    Returns:
        CURLMcode result code. It says nothing about single transfers: see `curl_multi_info_read`.
    """
    return curl()._curl_multi_perform(multi, running)


def curl_multi_poll(
    multi: CURLM,
    extra_fds: Optional[MutPointer[curl_waitfd, _]],
    extra_nfds: c_uint,
    timeout_ms: c_int,
    numfds: MutPointer[c_int, _],
) -> CURLMcode:
    """Wait until a transfer has something to do, the timeout passes, or `curl_multi_wakeup` is called.

    Args:
        multi: The multi handle.
        extra_fds: More file descriptors to wait for.
        extra_nfds: The number of `extra_fds`.
        timeout_ms: The longest time to wait, in milliseconds.
        numfds: Where to store the number of file descriptors with activity.

    Returns:
        CURLMcode result code.
    """
    return curl()._curl_multi_poll(multi, extra_fds, extra_nfds, timeout_ms, numfds)


def curl_multi_wakeup(multi: CURLM) -> CURLMcode:
    """Wake up the current or next `curl_multi_poll`. This may be called from any thread.

    Args:
        multi: The multi handle. It must not be freed during the call.

    Returns:
        CURLMcode result code.
    """
    return curl()._curl_multi_wakeup(multi)


def curl_multi_info_read(multi: CURLM, remaining: MutPointer[c_int, _]) -> Optional[MutExternalPointer[CURLMsg]]:
    """Take the next message about a finished transfer.

    Args:
        multi: The multi handle.
        remaining: Where to store the number of messages left.

    Returns:
        The message, or `None` if there is none. It is only valid until the easy handle is removed or
        freed, or the multi handle is freed.
    """
    return curl()._curl_multi_info_read(multi, remaining)


def curl_multi_setopt(multi: CURLM, option: CURLMoption, parameter: c_long) -> CURLMcode:
    """Set an integer option on a multi handle.

    Args:
        multi: The multi handle.
        option: The option to set.
        parameter: The option's value.

    Returns:
        CURLMcode result code.
    """
    return _call_variadic(curl()._curl_multi_setopt, multi, option, parameter)


def curl_multi_strerror(code: CURLMcode) -> ImmExternalPointer[c_char]:
    """Get a description of a multi result code.

    Args:
        code: The CURLMcode.

    Returns:
        The description, owned by libcurl.
    """
    return curl()._curl_multi_strerror(code)


# URL functions
def curl_url() -> Optional[CURLU]:
    """Create an empty URL handle.

    Returns:
        The URL handle, or `None` if libcurl ran out of memory.
    """
    return curl()._curl_url()


def curl_url_cleanup(url: CURLU):
    """Free a URL handle.

    Args:
        url: The URL handle.
    """
    curl()._curl_url_cleanup(url)


def curl_url_dup(url: CURLU) -> Optional[CURLU]:
    """Copy a URL handle.

    Args:
        url: The URL handle to copy.

    Returns:
        The copy, or `None` if libcurl ran out of memory.
    """
    return curl()._curl_url_dup(url)


def curl_url_get(
    url: CURLU, what: CURLUPart, part: MutPointer[Optional[MutExternalPointer[c_char]], _], flags: c_uint
) -> CURLUcode:
    """Get a part of a URL.

    Args:
        url: The URL handle.
        what: The part to get.
        part: Where to store the part. libcurl allocates it; free it with `curl_free`.
        flags: `CURLU_*` flags.

    Returns:
        CURLUcode result code.
    """
    return curl()._curl_url_get(url, what, part, flags)


def curl_url_set(url: CURLU, what: CURLUPart, part: Optional[ImmPointer[c_char, _]], flags: c_uint) -> CURLUcode:
    """Set a part of a URL, or clear it with `None`.

    Args:
        url: The URL handle.
        what: The part to set.
        part: The new value; libcurl copies it.
        flags: `CURLU_*` flags.

    Returns:
        CURLUcode result code.
    """
    return curl()._curl_url_set(url, what, part, flags)


def curl_url_strerror(code: CURLUcode) -> ImmExternalPointer[c_char]:
    """Get a description of a URL result code.

    Args:
        code: The CURLUcode.

    Returns:
        The description, owned by libcurl.
    """
    return curl()._curl_url_strerror(code)
