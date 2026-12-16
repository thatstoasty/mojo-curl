"""Global CURL FFI API singleton instance."""

from mojo_curl.curl.handle import curl_handle
from mojo_curl.curl.types import CURL_GLOBAL_DEFAULT, CURLE_OK, MutExternalPointer
from std import os
from std.ffi import _get_global
from std.memory.alloc import unsafe_alloc


def _init_global() -> Optional[MutExternalPointer[NoneType]]:
    var ptr = unsafe_alloc[curl_handle](1)
    ptr.unsafe_write(curl_handle())
    var result = ptr[]._curl_global_init(CURL_GLOBAL_DEFAULT)
    if result != CURLE_OK:
        os.abort(t"libcurl global init failed")
    return ptr.unsafe_bitcast[NoneType]()


def _destroy_global(lib: Optional[MutExternalPointer[NoneType]]):
    guard case .some(ptr) = lib else:
        return

    var p = ptr.unsafe_bitcast[curl_handle]()
    p[]._curl_global_cleanup()
    # Deliberately leak the OwnedDLHandles held by `curl_handle` by freeing the
    # allocation without running the destructor. `dlclose()`ing libcurl at
    # process exit unloads it and its TLS backend on Linux, whose ELF
    # destructors then run after `curl_global_cleanup()` has already torn that
    # state down, crashing inside ld.so. The OS reclaims the mappings at exit
    # anyway; this is the standard treatment for dlopen'd libs with global state.
    p.unsafe_free()


@always_inline
def curl() -> ref[MutUntrackedOrigin] curl_handle:
    """Initializes or gets the global curl binding.

    It is freed automatically on program exit.

    Returns:
        A reference to the global curl binding.
    """
    return _get_global["curl", _init_global, _destroy_global]().value().unsafe_bitcast[curl_handle]()[]
