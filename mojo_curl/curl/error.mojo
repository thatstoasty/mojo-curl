"""Errors from loading the libcurl shared library."""


@fieldwise_init
struct LibraryPathNotSetError(Copyable, Writable):
    """No libcurl path was given and none could be found."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes how to tell mojo_curl where libcurl is.

        Args:
            writer: The writer to write to.
        """
        writer.write(
            "The path to the libcurl library is not set. Set the path as either a compilation variable with `-D"
            " LIBCURL_LIB_PATH=/path/to/libcurl.dylib` or `-D LIBCURL_LIB_PATH=/path/to/libcurl.so`."
            " Or set the `LIBCURL_LIB_PATH` environment variable to the path to the libcurl library like"
            " `LIBCURL_LIB_PATH=/path/to/libcurl.dylib` or `LIBCURL_LIB_PATH=/path/to/libcurl.so`."
            " Or run through `pixi run` so that `$CONDA_PREFIX/lib` contains it."
        )


@fieldwise_init
struct LibraryOpenError(Copyable, Writable):
    """`dlopen` could not load the libcurl library."""

    var path: String
    """The path that was loaded."""
    var reason: String
    """Why loading failed, as the dynamic loader reported it."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the path and the reason.

        Args:
            writer: The writer to write to.
        """
        writer.write("Could not load libcurl from ", self.path, ": ", self.reason)


@fieldwise_init
struct SymbolNotFoundError(Copyable, Writable):
    """The loaded libcurl does not export a function mojo_curl needs."""

    var name: StaticString
    """The C function name, e.g. `"curl_easy_upkeep"`."""

    def write_to(self, mut writer: Some[Writer]):
        """Writes the missing function's name.

        Args:
            writer: The writer to write to.
        """
        writer.write(self.name, " is not exported by the loaded libcurl; it may be older than mojo_curl supports.")


__union LibraryLoadError(Copyable, Writable):
    """Why the libcurl library could not be loaded."""

    case path_not_set(LibraryPathNotSetError)
    """No path to libcurl was given or found."""

    case open_failed(LibraryOpenError)
    """The library at the path could not be loaded."""

    case missing_symbol(SymbolNotFoundError)
    """The library loaded but lacks a function mojo_curl calls."""

    @implicit
    def __init__(out self, var error: LibraryPathNotSetError):
        """Wraps a `LibraryPathNotSetError`.

        Args:
            error: The error to wrap.
        """
        self = Self.path_not_set(error^)

    @implicit
    def __init__(out self, var error: LibraryOpenError):
        """Wraps a `LibraryOpenError`.

        Args:
            error: The error to wrap.
        """
        self = Self.open_failed(error^)

    @implicit
    def __init__(out self, var error: SymbolNotFoundError):
        """Wraps a `SymbolNotFoundError`.

        Args:
            error: The error to wrap.
        """
        self = Self.missing_symbol(error^)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the underlying error.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .path_not_set(e):
                writer.write(e)
            case .open_failed(e):
                writer.write(e)
            case .missing_symbol(e):
                writer.write(e)
