"""`libcurl` bindings for Mojo!"""

from mojo_curl.auth import Auth, GSSAPIDelegation, HTTPSigAlgorithm, SSHAuth
from mojo_curl.callbacks import DebugKind, NoHandler, SeekResult, TransferHandler, TransferProgress, WriteCallback
from mojo_curl.easy import Easy
from mojo_curl.error import (
    CurlError,
    EasyInitError,
    HeaderError,
    InfoError,
    InfoUnavailableError,
    OutOfMemoryError,
    TransferError,
)
from mojo_curl.ftp import FTPSSLCCC, FTPCreateDirs, FTPFileMethod, FTPSSLAuth
from mojo_curl.header import CurlHeaderResult, HeaderOrigin
from mojo_curl.http import AltSvcControl, HeaderOption, HSTSControl, HTTPVersion, TimeCondition, WSOption
from mojo_curl.info import Info
from mojo_curl.list import CurlList
from mojo_curl.mail import UploadFlag
from mojo_curl.mime import Mime, MimeEncoding, MimeOption, MimePart
from mojo_curl.multi import (
    CancelledTransfer,
    FinishedTransfer,
    Multi,
    MultiError,
    MultiHandler,
    MultiWaker,
    TransferId,
    TransferInfo,
    TransferTimes,
    WaitSocket,
)
from mojo_curl.network import IPResolve, NetRC, ProxyError, ProxyType
from mojo_curl.option import Option
from mojo_curl.result import Result
from mojo_curl.rtsp import RTSPRequest
from mojo_curl.share import Share, ShareData, ShareError
from mojo_curl.ssl import SSLVersion, UseSSL
from mojo_curl.ssl_options import SSLOption
from mojo_curl.url import URL, URLError, URLFlag, URLPart
