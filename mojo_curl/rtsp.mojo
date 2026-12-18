"""RTSP request types."""

from mojo_curl.curl.types import (
    CURL_RTSPREQ_ANNOUNCE,
    CURL_RTSPREQ_DESCRIBE,
    CURL_RTSPREQ_GET_PARAMETER,
    CURL_RTSPREQ_OPTIONS,
    CURL_RTSPREQ_PAUSE,
    CURL_RTSPREQ_PLAY,
    CURL_RTSPREQ_RECEIVE,
    CURL_RTSPREQ_RECORD,
    CURL_RTSPREQ_SET_PARAMETER,
    CURL_RTSPREQ_SETUP,
    CURL_RTSPREQ_TEARDOWN,
)
from std.ffi import c_long


enum RTSPRequest(Equatable, ImplicitlyCopyable, Writable):
    """The RTSP request to send, for `Easy.rtsp_request()` (`CURLOPT_RTSP_REQUEST`)."""

    case options
    """`OPTIONS`: ask which requests the server supports."""

    case describe
    """`DESCRIBE`: get the description of the media."""

    case announce
    """`ANNOUNCE`: send a description to the server."""

    case setup
    """`SETUP`: set up a stream's transport."""

    case play
    """`PLAY`: start sending data."""

    case pause
    """`PAUSE`: stop sending data for now."""

    case teardown
    """`TEARDOWN`: end the session."""

    case get_parameter
    """`GET_PARAMETER`: read a parameter, or keep the session alive."""

    case set_parameter
    """`SET_PARAMETER`: set a parameter."""

    case record
    """`RECORD`: start recording."""

    case receive
    """Receive interleaved RTP data on the current connection."""

    def code(self) -> c_long:
        """Returns the raw `CURL_RTSPREQ_*` value.

        Returns:
            The value libcurl uses for this case.
        """
        match self:
            case .options:
                return c_long(CURL_RTSPREQ_OPTIONS)
            case .describe:
                return c_long(CURL_RTSPREQ_DESCRIBE)
            case .announce:
                return c_long(CURL_RTSPREQ_ANNOUNCE)
            case .setup:
                return c_long(CURL_RTSPREQ_SETUP)
            case .play:
                return c_long(CURL_RTSPREQ_PLAY)
            case .pause:
                return c_long(CURL_RTSPREQ_PAUSE)
            case .teardown:
                return c_long(CURL_RTSPREQ_TEARDOWN)
            case .get_parameter:
                return c_long(CURL_RTSPREQ_GET_PARAMETER)
            case .set_parameter:
                return c_long(CURL_RTSPREQ_SET_PARAMETER)
            case .record:
                return c_long(CURL_RTSPREQ_RECORD)
            case .receive:
                return c_long(CURL_RTSPREQ_RECEIVE)

    def write_to(self, mut writer: Some[Writer]):
        """Writes the libcurl constant name.

        Args:
            writer: The writer to write to.
        """
        match self:
            case .options:
                writer.write("CURL_RTSPREQ_OPTIONS")
            case .describe:
                writer.write("CURL_RTSPREQ_DESCRIBE")
            case .announce:
                writer.write("CURL_RTSPREQ_ANNOUNCE")
            case .setup:
                writer.write("CURL_RTSPREQ_SETUP")
            case .play:
                writer.write("CURL_RTSPREQ_PLAY")
            case .pause:
                writer.write("CURL_RTSPREQ_PAUSE")
            case .teardown:
                writer.write("CURL_RTSPREQ_TEARDOWN")
            case .get_parameter:
                writer.write("CURL_RTSPREQ_GET_PARAMETER")
            case .set_parameter:
                writer.write("CURL_RTSPREQ_SET_PARAMETER")
            case .record:
                writer.write("CURL_RTSPREQ_RECORD")
            case .receive:
                writer.write("CURL_RTSPREQ_RECEIVE")
