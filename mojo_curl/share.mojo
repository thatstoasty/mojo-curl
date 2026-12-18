"""Share data, such as cookies and the DNS cache, between easy handles."""

from mojo_curl.curl.functions import (
    curl_share_cleanup,
    curl_share_init,
    curl_share_setopt,
    curl_share_setopt_callback,
    curl_share_strerror,
)
from mojo_curl.curl.types import (
    CURL_LOCK_DATA_CONNECT,
    CURL_LOCK_DATA_COOKIE,
    CURL_LOCK_DATA_DNS,
    CURL_LOCK_DATA_HSTS,
    CURL_LOCK_DATA_PSL,
    CURL_LOCK_DATA_SSL_SESSION,
    CURLSH,
    CURLSHE_OK,
    CURLSHOPT_LOCKFUNC,
    CURLSHOPT_SHARE,
    CURLSHOPT_UNLOCKFUNC,
    CURLSHOPT_UNSHARE,
    CURLSHOPT_USERDATA,
    CURLSHcode,
    curl_lock_function,
    curl_unlock_function,
)
from mojo_curl.error import OutOfMemoryError
from std.collections.string.string import CStringSpan
from std.ffi import c_long
from std.memory import ArcPointer


enum ShareData(Equatable, ImplicitlyCopyable, Writable):
    """Data a `Share` can share between easy handles."""

    case cookie
    """Cookies. Each handle still needs the cookie engine on, for example with `cookie_file("")`."""

    case dns
    """The DNS cache."""

    case ssl_session
    """TLS session IDs, so later connections can resume sessions."""

    case connect
    """The connection cache, so handles can reuse each other's connections."""

    case psl
    """The public suffix list."""

    case hsts
    """The HSTS cache."""

    def code(self) -> c_long:
        """Returns the raw `CURL_LOCK_DATA_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .cookie:
                return c_long(CURL_LOCK_DATA_COOKIE)
            case .dns:
                return c_long(CURL_LOCK_DATA_DNS)
            case .ssl_session:
                return c_long(CURL_LOCK_DATA_SSL_SESSION)
            case .connect:
                return c_long(CURL_LOCK_DATA_CONNECT)
            case .psl:
                return c_long(CURL_LOCK_DATA_PSL)
            case .hsts:
                return c_long(CURL_LOCK_DATA_HSTS)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .cookie:
                writer.write("CURL_LOCK_DATA_COOKIE")
            case .dns:
                writer.write("CURL_LOCK_DATA_DNS")
            case .ssl_session:
                writer.write("CURL_LOCK_DATA_SSL_SESSION")
            case .connect:
                writer.write("CURL_LOCK_DATA_CONNECT")
            case .psl:
                writer.write("CURL_LOCK_DATA_PSL")
            case .hsts:
                writer.write("CURL_LOCK_DATA_HSTS")


@fieldwise_init
struct ShareError(Copyable, Writable):
    """A share handle call failed with a `CURLSHcode`."""

    var code: CURLSHcode
    """The `CURLSHcode` libcurl returned, such as `CURLSHE_IN_USE`."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the code and libcurl's description of it.

        Args:
            writer: The writer to write to.
        """
        writer.write("ShareError(", self.code, "): ", CStringSpan(unsafe_from_ptr=curl_share_strerror(self.code)))


struct _ShareHandle(Movable):
    """Owns a libcurl share handle, and frees it when destroyed."""

    var handle: CURLSH
    """The libcurl share handle."""

    def __init__(out self) raises OutOfMemoryError:
        guard case .some(handle) = curl_share_init() else:
            raise OutOfMemoryError("curl_share_init")
        self.handle = handle

    def __deinit__(deinit self):
        # Every `Easy` that used this handle holds a reference to it, so none is left to make
        # this fail with `CURLSHE_IN_USE`.
        _ = curl_share_cleanup(self.handle)


struct Share(Copyable):
    """Shares data, such as cookies and the DNS cache, between easy handles.

    Choose what to share with `share()`, then give the share to each handle with
    `Easy.share()`:

    ```mojo
    from mojo_curl import Easy, Share, ShareData

    var share = Share()
    _ = share.share(ShareData.dns).share(ShareData.ssl_session)
    var first = Easy()
    var second = Easy()
    _ = first.share(share)
    _ = second.share(share)
    ```

    Copies refer to the same libcurl share handle, which is freed when the last copy
    and the last handle using it are gone.

    Handles that use one share from several threads at once need `lock_function` and
    `unlock_function` set. Handles used from one thread do not.

    This wraps libcurl's share interface (`curl_share_init`).
    """

    var _inner: ArcPointer[_ShareHandle]
    """The share handle, counted so it lives as long as any copy or `Easy` using it."""

    def __init__(out self) raises OutOfMemoryError:
        """Creates a share that shares nothing yet.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate the share handle.
        """
        self._inner = ArcPointer(_ShareHandle())

    def unsafe_ptr(self) -> CURLSH:
        """Returns the libcurl share handle (`CURLSH *`).

        Returns:
            The handle. It stays valid while this share or a copy of it exists.
        """
        return self._inner[].handle

    def share[origin: MutOrigin, //](ref[origin] self, data: ShareData) raises ShareError -> ref[origin] Self:
        """Start sharing `data` between the handles that use this share.

        Set what to share before giving the share to any handle.

        This corresponds to `CURLSHOPT_SHARE`.

        Args:
            data: The data to share.

        Returns:
            A reference to this share, for chaining.

        Raises:
            ShareError: If libcurl cannot share it, for example `CURLSHE_IN_USE` when a
                handle already uses this share, or `CURLSHE_NOT_BUILT_IN`.
        """
        _check(curl_share_setopt(self.unsafe_ptr(), CURLSHOPT_SHARE, data.code()))
        return self

    def unshare[origin: MutOrigin, //](ref[origin] self, data: ShareData) raises ShareError -> ref[origin] Self:
        """Stop sharing `data`.

        This corresponds to `CURLSHOPT_UNSHARE`.

        Args:
            data: The data to stop sharing.

        Returns:
            A reference to this share, for chaining.

        Raises:
            ShareError: If libcurl cannot stop sharing it, for example `CURLSHE_IN_USE`
                when a handle uses this share.
        """
        _check(curl_share_setopt(self.unsafe_ptr(), CURLSHOPT_UNSHARE, data.code()))
        return self

    def lock_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_lock_function) raises ShareError -> ref[origin] Self:
        """Set the callback that locks shared data before a handle uses it.

        Only needed when handles using this share run in several threads at once. It
        gets the handle, the data to lock (`curl_lock_data`), whether shared or single
        access is wanted (`curl_lock_access`), and the pointer set with `user_data`.

        This corresponds to `CURLSHOPT_LOCKFUNC`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_lock_function`.

        Returns:
            A reference to this share, for chaining.

        Raises:
            ShareError: If libcurl rejects the option.
        """
        _check(curl_share_setopt_callback(self.unsafe_ptr(), CURLSHOPT_LOCKFUNC, callback))
        return self

    def unlock_function[
        origin: MutOrigin, //
    ](ref[origin] self, callback: curl_unlock_function) raises ShareError -> ref[origin] Self:
        """Set the callback that unlocks shared data the lock callback locked.

        This corresponds to `CURLSHOPT_UNLOCKFUNC`.

        Args:
            callback: The callback, a C function (`abi("C")`) of type `curl_unlock_function`.

        Returns:
            A reference to this share, for chaining.

        Raises:
            ShareError: If libcurl rejects the option.
        """
        _check(curl_share_setopt_callback(self.unsafe_ptr(), CURLSHOPT_UNLOCKFUNC, callback))
        return self

    def user_data[
        origin: MutOrigin, //
    ](ref[origin] self, data: MutPointer[NoneType, _]) raises ShareError -> ref[origin] Self:
        """Set the pointer passed to the lock and unlock callbacks as their last argument.

        libcurl only passes it on, so it must stay valid while the callbacks can run.

        This corresponds to `CURLSHOPT_USERDATA`.

        Args:
            data: The pointer to pass.

        Returns:
            A reference to this share, for chaining.

        Raises:
            ShareError: If libcurl rejects the option.
        """
        var ptr = data.unsafe_origin_cast[MutUntrackedOrigin]()
        _check(curl_share_setopt(self.unsafe_ptr(), CURLSHOPT_USERDATA, Optional(ptr)))
        return self


def _check(code: CURLSHcode) raises ShareError:
    if code != CURLSHE_OK:
        raise ShareError(code)
