"""CURL linked list structure for HTTP headers."""

from mojo_curl.curl.functions import curl_slist_append, curl_slist_free_all
from mojo_curl.curl.types import MutExternalPointer, curl_slist
from mojo_curl.error import OutOfMemoryError
from std.ffi.cstring import CStringSpan


def _build_header_string(key: String, value: String) -> String:
    """Builds a header string in the format "Key: Value" or "Key;" if the value is empty.

    Args:
        key: The header key.
        value: The header value.

    Returns:
        A formatted header string.
    """
    var key_byte_length = key.byte_length()
    var value_byte_length = value.byte_length()
    var capacity_to_reserve = (key_byte_length + 2) if value_byte_length == 0 else (
        value_byte_length + key_byte_length + 2
    )
    var header = String(capacity_bytes=capacity_to_reserve)  # +2 for ": " or ";"
    header.write(key)
    if value_byte_length > 0:
        header.write(": ")
        header.write(value)
    else:
        header.write(";")
    return header^


struct CurlList(
    Boolable, Defaultable, not Deinitable else "CurlList must be explicitly destroyed using the `free` method."
):
    """Represents a linked list of HTTP headers for use with libcurl."""

    var data: Optional[MutExternalPointer[curl_slist]]
    """The underlying pointer to the `curl_slist` structure."""

    def __init__(out self):
        """Initialize an empty CurlList."""
        self.data = None

    def __init__(out self, headers: Dict[String, String]) raises OutOfMemoryError:
        """Initialize a CurlList from a dictionary of headers.

        Args:
            headers: A dictionary mapping header names to values.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate a list node.
        """
        self.data = None
        for pair in headers.items():
            var header = _build_header_string(pair.key, pair.value)
            try:
                self.append(header.as_c_string_span())
            except e:
                self^.free()
                raise e^

    def __init__(
        out self,
        var headers: List[String],
        var values: List[String],
        __dict_literal__: NoneType,
    ) raises OutOfMemoryError:
        """Initialize a CurlList from separate lists of header names and values.

        Args:
            headers: A list of header names.
            values: A list of header values (paired with headers list).
            __dict_literal__: Internal parameter for dict literal syntax.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate a list node.
        """
        self.data = None
        for pair in zip(headers, values):
            var header = _build_header_string(pair[0], pair[1])
            try:
                self.append(header.as_c_string_span())
            except e:
                self^.free()
                raise e^

    def __bool__(self) -> Bool:
        """Check if the list is non-empty.

        Returns:
            True if the list has elements, False if it is empty.
        """
        return Bool(self.data)

    def is_empty(self) -> Bool:
        """Checks if the list is empty.

        Returns:
            True if the list is empty, False otherwise.
        """
        return not self.data

    def append(mut self, var value: String) raises OutOfMemoryError:
        """Appends a value to the string list.

        Args:
            value: The string value to append.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate a list node.
        """
        guard case .some(ptr) = curl_slist_append(self.data, value.as_c_string_span().ptr()) else:
            raise OutOfMemoryError("curl_slist_append")
        self.data = ptr

    def append(mut self, value: CStringSpan) raises OutOfMemoryError:
        """Appends a value to the string list.

        Args:
            value: The string value to append.

        Raises:
            OutOfMemoryError: If libcurl cannot allocate a list node.
        """
        guard case .some(ptr) = curl_slist_append(self.data, value.ptr()) else:
            raise OutOfMemoryError("curl_slist_append")
        self.data = ptr

    def free(deinit self):
        """Frees the memory allocated for the string list."""
        if case .some(data) = self.data:
            curl_slist_free_all(data)

    def unsafe_release(deinit self):
        """Give up ownership of the list without freeing it.

        Call this only after handing the list to libcurl in a way that makes
        libcurl free it, such as `curl_mime_headers` with `take_ownership` set.
        """
        pass

    def unsafe_ptr[origin: Origin, //](ref[origin] self) -> Optional[Pointer[curl_slist, origin]]:
        """Retrieves a pointer to the underlying memory.

        Returns:
            The pointer to the underlying memory.
        """
        guard case .some(data) = self.data else:
            return None
        return data.unsafe_mut_cast[origin.mut]().unsafe_origin_cast[origin]()

    @always_inline
    def __iter__(ref self) -> _CurlListIterator[origin_of(self)]:
        """Create an iterator over the list.

        Returns:
            An iterator over the header strings in the list.
        """
        return _CurlListIterator(Pointer(to=self))


@fieldwise_init
struct _CurlListIterator[origin: Origin](Copyable, Iterable, Iterator):
    """Iterator for traversing the elements of a CurlList.

    This struct provides iteration support for CurlList, allowing you to iterate
    over header strings in the list.
    """

    # TODO: Not sure if it's safe to use external origin string slices?
    comptime Element = CStringSpan[MutUntrackedOrigin]
    """The element type yielded by this iterator."""
    comptime IteratorType[iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]]: Iterator = Self
    """The iterator type for the associated iterable."""

    var src: Pointer[CurlList, Self.origin]
    """Pointer to the source CurlList being iterated."""
    var curr: Optional[MutExternalPointer[curl_slist]]
    """Pointer to the current node in the curl_slist."""

    def __init__(out self, src: Pointer[CurlList, Self.origin]):
        """Initialize the iterator with a pointer to a CurlList.

        Args:
            src: Pointer to the CurlList to iterate over.
        """
        self.src = src
        self.curr = src[].data

    def __iter__(ref self) -> Self.IteratorType[origin_of(self)]:
        """Create an iterator from this iterator (for iteration protocol).

        Returns:
            A copy of this iterator.
        """
        return self.copy()

    def __next__(mut self) raises StopIteration -> Self.Element:
        """Returns the next header string in the list.

        Returns:
            A CStringSpan pointing to the current header string.

        Raises:
            StopIteration: When there are no more nodes in the list.
        """
        guard case .some(node) = self.curr else:
            raise StopIteration()
        var data = node[].data
        self.curr = node[].next
        return CStringSpan(unsafe_from_ptr=data)
