"""Safe Mojo callbacks, and the C functions that let libcurl call them."""

from mojo_curl.curl.types import CURL_WRITEFUNC_ERROR, MutExternalPointer
from std.ffi import c_char, c_size_t


comptime WriteCallback = def(body: Span[UInt8, _]) raises -> None
"""A closure that receives a response body piece by piece, as taken by `Easy.perform_with`.

Each piece is only valid during the call, so the closure must copy what it wants to keep.
Raising aborts the transfer.
"""


struct _WriteState[F: WriteCallback, origin: ImmOrigin]:
    """What libcurl's write data pointer points at during `Easy.perform_with`."""

    var callback: Pointer[Self.F, Self.origin]
    """The caller's closure."""
    var error: Optional[Error]
    """The error the closure raised, if any. It cannot pass through libcurl, so it is kept here."""

    def __init__(out self, ref[Self.origin] callback: Self.F):
        """Start with no error.

        Args:
            callback: The caller's closure.
        """
        self.callback = Pointer(to=callback)
        self.error = None


def _write_trampoline[
    F: WriteCallback, origin: ImmOrigin
](
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """Pass received data to the closure in the `_WriteState[F, origin]` that `userdata` points at."""
    guard case .some(data) = userdata else:
        return CURL_WRITEFUNC_ERROR
    # SAFETY: `Easy.perform_with` sets this function together with a state of exactly this type,
    # and replaces both before the state is destroyed.
    ref state = data.unsafe_bitcast[_WriteState[F, origin]]()[]
    var count = size * nmemb
    try:
        state.callback[](Span[UInt8, ImmUntrackedOrigin](unsafe_ptr=ptr.unsafe_bitcast[UInt8](), length=Int(count)))
        return count
    except e:
        state.error = e^
        return CURL_WRITEFUNC_ERROR


def _discard_body(
    ptr: MutExternalPointer[c_char],
    size: c_size_t,
    nmemb: c_size_t,
    userdata: Optional[MutExternalPointer[NoneType]],
) abi("C") -> c_size_t:
    """Accept received data and drop it, without reading `userdata`."""
    return size * nmemb
