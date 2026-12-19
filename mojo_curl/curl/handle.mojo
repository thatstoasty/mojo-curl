"""Raw C bindings to libcurl library."""

from mojo_curl.curl.error import LibraryLoadError, LibraryOpenError, LibraryPathNotSetError, SymbolNotFoundError
from mojo_curl.curl.types import (
    CURL,
    CURLM,
    CURLSH,
    CURLU,
    CURLcode,
    CURLHcode,
    CURLMcode,
    CURLMsg,
    CURLSHcode,
    CURLUcode,
    ImmExternalPointer,
    MutExternalPointer,
    curl_header,
    curl_mime,
    curl_mimepart,
    curl_slist,
)
from std import ffi, os
from std.ffi import RTLD, OwnedDLHandle, _DLCallable, c_char
from std.sys import CompilationTarget, get_defined_string


def _find_libcurl_library() raises LibraryPathNotSetError -> String:
    """Locate ``libcurl`` via ``$LIBCURL_LIB_PATH`` or ``$CONDA_PREFIX`` (pixi).

    Returns:
        Library path string for ``OwnedDLHandle``.

    Raises:
        LibraryPathNotSetError: If neither ``LIBCURL_LIB_PATH`` nor ``CONDA_PREFIX`` is set.
    """
    var path = os.getenv("LIBCURL_LIB_PATH")
    if path != "":
        return path

    var prefix = os.getenv("CONDA_PREFIX", "")
    if prefix == "":
        raise LibraryPathNotSetError()
    comptime if CompilationTarget.is_macos():
        return String(t"{prefix}/lib/libcurl.dylib")
    else:
        return String(t"{prefix}/lib/libcurl.so")


def _open_libcurl() raises LibraryLoadError -> OwnedDLHandle:
    """Load libcurl from the `-D LIBCURL_LIB_PATH` define, or else from `_find_libcurl_library`.

    Returns:
        A handle to the loaded library.

    Raises:
        LibraryLoadError: If no path is known or the library at it cannot be loaded.
    """
    var path = String(get_defined_string["LIBCURL_LIB_PATH", ""]())
    if path == "":
        try:
            path = _find_libcurl_library()
        except e:
            raise LibraryLoadError(e^)
    try:
        return OwnedDLHandle(path, RTLD.LAZY)
    except e:
        raise LibraryOpenError(path, String(e))


def _resolve[
    T: RegisterPassable
](ref lib: OwnedDLHandle, name: StaticString) raises SymbolNotFoundError -> _DLCallable[T, ImmUntrackedOrigin]:
    """Looks up a C function in the libcurl library.

    The returned callable is tied to `lib` by origin. `curl_handle` stores both the
    handle and every callable in the process-global binding, which is never freed
    before exit, so the callables can never outlive the handle; the origin is
    widened to untracked so they can be stored as fields.

    Parameters:
        T: The function's C return type.

    Args:
        lib: The loaded libcurl library.
        name: The C symbol name.

    Returns:
        A callable for the function.

    Raises:
        SymbolNotFoundError: If the symbol is not exported by the library.
    """
    try:
        return rebind[_DLCallable[T, ImmUntrackedOrigin]](lib.get_function[T](String(name)))
    except:
        raise SymbolNotFoundError(name)


struct curl_handle(Movable):
    """Raw bindings to the libcurl C API.

    Loads the libcurl shared library and looks up every function it uses once, in
    `__init__`, storing each as a field. The methods call those stored functions.
    """

    var lib: OwnedDLHandle
    """Handle to the dynamically loaded libcurl library."""

    # Function pointers, resolved once in `__init__`. Looking a symbol up with `dlsym` is far more
    # expensive than most of the calls themselves, so it must not happen per call.
    var _curl_global_init: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_global_init`."""
    var _curl_global_cleanup: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_global_cleanup`."""
    var _curl_version: _DLCallable[ImmExternalPointer[c_char], ImmUntrackedOrigin]
    """`curl_version`."""
    var _curl_easy_init: _DLCallable[Optional[CURL], ImmUntrackedOrigin]
    """`curl_easy_init`."""
    var _curl_easy_setopt: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_setopt`."""
    var _curl_easy_getinfo: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_getinfo`."""
    var _curl_easy_pause: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_pause`."""
    var _curl_easy_perform: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_perform`."""
    var _curl_easy_cleanup: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_easy_cleanup`."""
    var _curl_easy_strerror: _DLCallable[ImmExternalPointer[c_char], ImmUntrackedOrigin]
    """`curl_easy_strerror`."""
    var _curl_slist_append: _DLCallable[Optional[MutExternalPointer[curl_slist]], ImmUntrackedOrigin]
    """`curl_slist_append`."""
    var _curl_slist_free_all: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_slist_free_all`."""
    var _curl_easy_header: _DLCallable[CURLHcode, ImmUntrackedOrigin]
    """`curl_easy_header`."""
    var _curl_easy_nextheader: _DLCallable[Optional[MutExternalPointer[curl_header]], ImmUntrackedOrigin]
    """`curl_easy_nextheader`."""
    var _curl_easy_escape: _DLCallable[Optional[MutExternalPointer[c_char]], ImmUntrackedOrigin]
    """`curl_easy_escape`."""
    var _curl_easy_duphandle: _DLCallable[Optional[CURL], ImmUntrackedOrigin]
    """`curl_easy_duphandle`."""
    var _curl_easy_reset: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_easy_reset`."""
    var _curl_easy_recv: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_recv`."""
    var _curl_easy_send: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_send`."""
    var _curl_easy_upkeep: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_easy_upkeep`."""
    var _curl_free: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_free`."""
    var _curl_mime_init: _DLCallable[Optional[MutExternalPointer[curl_mime]], ImmUntrackedOrigin]
    """`curl_mime_init`."""
    var _curl_mime_free: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_mime_free`."""
    var _curl_mime_addpart: _DLCallable[Optional[MutExternalPointer[curl_mimepart]], ImmUntrackedOrigin]
    """`curl_mime_addpart`."""
    var _curl_mime_name: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_name`."""
    var _curl_mime_file_name: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_file_name`."""
    var _curl_mime_type: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_type`."""
    var _curl_mime_encoder: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_encoder`."""
    var _curl_mime_data: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_data`."""
    var _curl_mime_filedata: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_filedata`."""
    var _curl_mime_headers: _DLCallable[CURLcode, ImmUntrackedOrigin]
    """`curl_mime_headers`."""
    var _curl_share_init: _DLCallable[Optional[CURLSH], ImmUntrackedOrigin]
    """`curl_share_init`."""
    var _curl_share_setopt: _DLCallable[CURLSHcode, ImmUntrackedOrigin]
    """`curl_share_setopt`."""
    var _curl_share_cleanup: _DLCallable[CURLSHcode, ImmUntrackedOrigin]
    """`curl_share_cleanup`."""
    var _curl_share_strerror: _DLCallable[ImmExternalPointer[c_char], ImmUntrackedOrigin]
    """`curl_share_strerror`."""
    var _curl_multi_init: _DLCallable[Optional[CURLM], ImmUntrackedOrigin]
    """`curl_multi_init`."""
    var _curl_multi_cleanup: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_cleanup`."""
    var _curl_multi_add_handle: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_add_handle`."""
    var _curl_multi_remove_handle: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_remove_handle`."""
    var _curl_multi_perform: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_perform`."""
    var _curl_multi_poll: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_poll`."""
    var _curl_multi_wakeup: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_wakeup`."""
    var _curl_multi_info_read: _DLCallable[Optional[MutExternalPointer[CURLMsg]], ImmUntrackedOrigin]
    """`curl_multi_info_read`."""
    var _curl_multi_setopt: _DLCallable[CURLMcode, ImmUntrackedOrigin]
    """`curl_multi_setopt`."""
    var _curl_multi_strerror: _DLCallable[ImmExternalPointer[c_char], ImmUntrackedOrigin]
    """`curl_multi_strerror`."""
    var _curl_url: _DLCallable[Optional[CURLU], ImmUntrackedOrigin]
    """`curl_url`."""
    var _curl_url_cleanup: _DLCallable[NoneType, ImmUntrackedOrigin]
    """`curl_url_cleanup`."""
    var _curl_url_dup: _DLCallable[Optional[CURLU], ImmUntrackedOrigin]
    """`curl_url_dup`."""
    var _curl_url_get: _DLCallable[CURLUcode, ImmUntrackedOrigin]
    """`curl_url_get`."""
    var _curl_url_set: _DLCallable[CURLUcode, ImmUntrackedOrigin]
    """`curl_url_set`."""
    var _curl_url_strerror: _DLCallable[ImmExternalPointer[c_char], ImmUntrackedOrigin]
    """`curl_url_strerror`."""

    def __init__(out self):
        """Load libcurl and look up every function this binding calls.

        #### Aborts:
            If libcurl cannot be loaded or does not export one of the functions.
        """
        try:
            self.lib = _open_libcurl()
        except e:
            os.abort(t"Error loading libcurl: {e}")
        try:
            self._curl_global_init = _resolve[CURLcode](self.lib, "curl_global_init")
            self._curl_global_cleanup = _resolve[NoneType](self.lib, "curl_global_cleanup")
            self._curl_version = _resolve[ImmExternalPointer[c_char]](self.lib, "curl_version")
            self._curl_easy_init = _resolve[Optional[CURL]](self.lib, "curl_easy_init")
            self._curl_easy_setopt = _resolve[CURLcode](self.lib, "curl_easy_setopt")
            self._curl_easy_getinfo = _resolve[CURLcode](self.lib, "curl_easy_getinfo")
            self._curl_easy_pause = _resolve[CURLcode](self.lib, "curl_easy_pause")
            self._curl_easy_perform = _resolve[CURLcode](self.lib, "curl_easy_perform")
            self._curl_easy_cleanup = _resolve[NoneType](self.lib, "curl_easy_cleanup")
            self._curl_easy_strerror = _resolve[ImmExternalPointer[c_char]](self.lib, "curl_easy_strerror")
            self._curl_slist_append = _resolve[Optional[MutExternalPointer[curl_slist]]](self.lib, "curl_slist_append")
            self._curl_slist_free_all = _resolve[NoneType](self.lib, "curl_slist_free_all")
            self._curl_easy_header = _resolve[CURLHcode](self.lib, "curl_easy_header")
            self._curl_easy_nextheader = _resolve[Optional[MutExternalPointer[curl_header]]](
                self.lib, "curl_easy_nextheader"
            )
            self._curl_easy_escape = _resolve[Optional[MutExternalPointer[c_char]]](self.lib, "curl_easy_escape")
            self._curl_easy_duphandle = _resolve[Optional[CURL]](self.lib, "curl_easy_duphandle")
            self._curl_easy_reset = _resolve[NoneType](self.lib, "curl_easy_reset")
            self._curl_easy_recv = _resolve[CURLcode](self.lib, "curl_easy_recv")
            self._curl_easy_send = _resolve[CURLcode](self.lib, "curl_easy_send")
            self._curl_easy_upkeep = _resolve[CURLcode](self.lib, "curl_easy_upkeep")
            self._curl_free = _resolve[NoneType](self.lib, "curl_free")
            self._curl_mime_init = _resolve[Optional[MutExternalPointer[curl_mime]]](self.lib, "curl_mime_init")
            self._curl_mime_free = _resolve[NoneType](self.lib, "curl_mime_free")
            self._curl_mime_addpart = _resolve[Optional[MutExternalPointer[curl_mimepart]]](
                self.lib, "curl_mime_addpart"
            )
            self._curl_mime_name = _resolve[CURLcode](self.lib, "curl_mime_name")
            self._curl_mime_file_name = _resolve[CURLcode](self.lib, "curl_mime_filename")
            self._curl_mime_type = _resolve[CURLcode](self.lib, "curl_mime_type")
            self._curl_mime_encoder = _resolve[CURLcode](self.lib, "curl_mime_encoder")
            self._curl_mime_data = _resolve[CURLcode](self.lib, "curl_mime_data")
            self._curl_mime_filedata = _resolve[CURLcode](self.lib, "curl_mime_filedata")
            self._curl_mime_headers = _resolve[CURLcode](self.lib, "curl_mime_headers")
            self._curl_share_init = _resolve[Optional[CURLSH]](self.lib, "curl_share_init")
            self._curl_share_setopt = _resolve[CURLSHcode](self.lib, "curl_share_setopt")
            self._curl_share_cleanup = _resolve[CURLSHcode](self.lib, "curl_share_cleanup")
            self._curl_share_strerror = _resolve[ImmExternalPointer[c_char]](self.lib, "curl_share_strerror")
            self._curl_multi_init = _resolve[Optional[CURLM]](self.lib, "curl_multi_init")
            self._curl_multi_cleanup = _resolve[CURLMcode](self.lib, "curl_multi_cleanup")
            self._curl_multi_add_handle = _resolve[CURLMcode](self.lib, "curl_multi_add_handle")
            self._curl_multi_remove_handle = _resolve[CURLMcode](self.lib, "curl_multi_remove_handle")
            self._curl_multi_perform = _resolve[CURLMcode](self.lib, "curl_multi_perform")
            self._curl_multi_poll = _resolve[CURLMcode](self.lib, "curl_multi_poll")
            self._curl_multi_wakeup = _resolve[CURLMcode](self.lib, "curl_multi_wakeup")
            self._curl_multi_info_read = _resolve[Optional[MutExternalPointer[CURLMsg]]](
                self.lib, "curl_multi_info_read"
            )
            self._curl_multi_setopt = _resolve[CURLMcode](self.lib, "curl_multi_setopt")
            self._curl_multi_strerror = _resolve[ImmExternalPointer[c_char]](self.lib, "curl_multi_strerror")
            self._curl_url = _resolve[Optional[CURLU]](self.lib, "curl_url")
            self._curl_url_cleanup = _resolve[NoneType](self.lib, "curl_url_cleanup")
            self._curl_url_dup = _resolve[Optional[CURLU]](self.lib, "curl_url_dup")
            self._curl_url_get = _resolve[CURLUcode](self.lib, "curl_url_get")
            self._curl_url_set = _resolve[CURLUcode](self.lib, "curl_url_set")
            self._curl_url_strerror = _resolve[ImmExternalPointer[c_char]](self.lib, "curl_url_strerror")
        except e:
            os.abort(t"Error loading libcurl: {e}")
