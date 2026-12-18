"""CURL option wrapper for setting options on CURL easy handles."""

from mojo_curl.curl.types import (
    CURLOPT_ABSTRACT_UNIX_SOCKET,
    CURLOPT_ACCEPT_ENCODING,
    CURLOPT_ACCEPTTIMEOUT_MS,
    CURLOPT_ADDRESS_SCOPE,
    CURLOPT_ALTSVC,
    CURLOPT_ALTSVC_CTRL,
    CURLOPT_APPEND,
    CURLOPT_AUTOREFERER,
    CURLOPT_AWS_SIGV4,
    CURLOPT_BUFFERSIZE,
    CURLOPT_CA_CACHE_TIMEOUT,
    CURLOPT_CAINFO,
    CURLOPT_CAINFO_BLOB,
    CURLOPT_CAPATH,
    CURLOPT_CERTINFO,
    CURLOPT_CHUNK_BGN_FUNCTION,
    CURLOPT_CHUNK_DATA,
    CURLOPT_CHUNK_END_FUNCTION,
    CURLOPT_CLOSESOCKETDATA,
    CURLOPT_CLOSESOCKETFUNCTION,
    CURLOPT_CONNECT_ONLY,
    CURLOPT_CONNECT_TO,
    CURLOPT_CONNECTTIMEOUT,
    CURLOPT_CONNECTTIMEOUT_MS,
    CURLOPT_COOKIE,
    CURLOPT_COOKIEFILE,
    CURLOPT_COOKIEJAR,
    CURLOPT_COOKIELIST,
    CURLOPT_COOKIESESSION,
    CURLOPT_COPYPOSTFIELDS,
    CURLOPT_CRLF,
    CURLOPT_CRLFILE,
    CURLOPT_CURLU,
    CURLOPT_CUSTOMREQUEST,
    CURLOPT_DEBUGDATA,
    CURLOPT_DEBUGFUNCTION,
    CURLOPT_DEFAULT_PROTOCOL,
    CURLOPT_DIRLISTONLY,
    CURLOPT_DISALLOW_USERNAME_IN_URL,
    CURLOPT_DNS_CACHE_TIMEOUT,
    CURLOPT_DNS_INTERFACE,
    CURLOPT_DNS_LOCAL_IP4,
    CURLOPT_DNS_LOCAL_IP6,
    CURLOPT_DNS_SERVERS,
    CURLOPT_DNS_SHUFFLE_ADDRESSES,
    CURLOPT_DOH_SSL_VERIFYHOST,
    CURLOPT_DOH_SSL_VERIFYPEER,
    CURLOPT_DOH_SSL_VERIFYSTATUS,
    CURLOPT_DOH_URL,
    CURLOPT_ECH,
    CURLOPT_ERRORBUFFER,
    CURLOPT_EXPECT_100_TIMEOUT_MS,
    CURLOPT_FAILONERROR,
    CURLOPT_FILE,
    CURLOPT_FILETIME,
    CURLOPT_FNMATCH_DATA,
    CURLOPT_FNMATCH_FUNCTION,
    CURLOPT_FOLLOWLOCATION,
    CURLOPT_FORBID_REUSE,
    CURLOPT_FRESH_CONNECT,
    CURLOPT_FTP_ACCOUNT,
    CURLOPT_FTP_ALTERNATIVE_TO_USER,
    CURLOPT_FTP_CREATE_MISSING_DIRS,
    CURLOPT_FTP_FILEMETHOD,
    CURLOPT_FTP_SKIP_PASV_IP,
    CURLOPT_FTP_SSL_CCC,
    CURLOPT_FTP_USE_EPRT,
    CURLOPT_FTP_USE_EPSV,
    CURLOPT_FTP_USE_PRET,
    CURLOPT_FTPPORT,
    CURLOPT_FTPSSLAUTH,
    CURLOPT_GSSAPI_DELEGATION,
    CURLOPT_HAPPY_EYEBALLS_TIMEOUT_MS,
    CURLOPT_HAPROXY_CLIENT_IP,
    CURLOPT_HAPROXYPROTOCOL,
    CURLOPT_HEADER,
    CURLOPT_HEADERDATA,
    CURLOPT_HEADERFUNCTION,
    CURLOPT_HEADEROPT,
    CURLOPT_HSTS,
    CURLOPT_HSTS_CTRL,
    CURLOPT_HSTSREADDATA,
    CURLOPT_HSTSREADFUNCTION,
    CURLOPT_HSTSWRITEDATA,
    CURLOPT_HSTSWRITEFUNCTION,
    CURLOPT_HTTP09_ALLOWED,
    CURLOPT_HTTP200ALIASES,
    CURLOPT_HTTP_CONTENT_DECODING,
    CURLOPT_HTTP_TRANSFER_DECODING,
    CURLOPT_HTTP_VERSION,
    CURLOPT_HTTPAUTH,
    CURLOPT_HTTPGET,
    CURLOPT_HTTPHEADER,
    CURLOPT_HTTPPROXYTUNNEL,
    CURLOPT_HTTPSIG_ALGORITHM,
    CURLOPT_HTTPSIG_HEADERS,
    CURLOPT_HTTPSIG_KEY,
    CURLOPT_HTTPSIG_KEYID,
    CURLOPT_IGNORE_CONTENT_LENGTH,
    CURLOPT_INFILE,
    CURLOPT_INFILESIZE,
    CURLOPT_INFILESIZE_LARGE,
    CURLOPT_INTERFACE,
    CURLOPT_INTERLEAVEDATA,
    CURLOPT_INTERLEAVEFUNCTION,
    CURLOPT_IPRESOLVE,
    CURLOPT_ISSUERCERT,
    CURLOPT_ISSUERCERT_BLOB,
    CURLOPT_KEEP_SENDING_ON_ERROR,
    CURLOPT_KEYPASSWD,
    CURLOPT_LOCALPORT,
    CURLOPT_LOCALPORTRANGE,
    CURLOPT_LOGIN_OPTIONS,
    CURLOPT_LOW_SPEED_LIMIT,
    CURLOPT_LOW_SPEED_TIME,
    CURLOPT_MAIL_AUTH,
    CURLOPT_MAIL_FROM,
    CURLOPT_MAIL_RCPT,
    CURLOPT_MAIL_RCPT_ALLOWFAILS,
    CURLOPT_MAX_RECV_SPEED_LARGE,
    CURLOPT_MAX_SEND_SPEED_LARGE,
    CURLOPT_MAXAGE_CONN,
    CURLOPT_MAXCONNECTS,
    CURLOPT_MAXFILESIZE,
    CURLOPT_MAXFILESIZE_LARGE,
    CURLOPT_MAXLIFETIME_CONN,
    CURLOPT_MAXREDIRS,
    CURLOPT_MIME_OPTIONS,
    CURLOPT_MIMEPOST,
    CURLOPT_NETRC,
    CURLOPT_NETRC_FILE,
    CURLOPT_NEW_DIRECTORY_PERMS,
    CURLOPT_NEW_FILE_PERMS,
    CURLOPT_NOBODY,
    CURLOPT_NOPROGRESS,
    CURLOPT_NOPROXY,
    CURLOPT_NOSIGNAL,
    CURLOPT_OPENSOCKETDATA,
    CURLOPT_OPENSOCKETFUNCTION,
    CURLOPT_PASSWORD,
    CURLOPT_PATH_AS_IS,
    CURLOPT_PINNEDPUBLICKEY,
    CURLOPT_PIPEWAIT,
    CURLOPT_PORT,
    CURLOPT_POST,
    CURLOPT_POSTFIELDS,
    CURLOPT_POSTFIELDSIZE,
    CURLOPT_POSTFIELDSIZE_LARGE,
    CURLOPT_POSTQUOTE,
    CURLOPT_POSTREDIR,
    CURLOPT_PRE_PROXY,
    CURLOPT_PREQUOTE,
    CURLOPT_PREREQDATA,
    CURLOPT_PREREQFUNCTION,
    CURLOPT_PRIVATE,
    CURLOPT_PROTOCOLS_STR,
    CURLOPT_PROXY,
    CURLOPT_PROXY_CAINFO,
    CURLOPT_PROXY_CAINFO_BLOB,
    CURLOPT_PROXY_CAPATH,
    CURLOPT_PROXY_CRLFILE,
    CURLOPT_PROXY_ISSUERCERT,
    CURLOPT_PROXY_ISSUERCERT_BLOB,
    CURLOPT_PROXY_KEYPASSWD,
    CURLOPT_PROXY_PINNEDPUBLICKEY,
    CURLOPT_PROXY_SERVICE_NAME,
    CURLOPT_PROXY_SSL_CIPHER_LIST,
    CURLOPT_PROXY_SSL_OPTIONS,
    CURLOPT_PROXY_SSL_VERIFYHOST,
    CURLOPT_PROXY_SSL_VERIFYPEER,
    CURLOPT_PROXY_SSLCERT,
    CURLOPT_PROXY_SSLCERT_BLOB,
    CURLOPT_PROXY_SSLCERTTYPE,
    CURLOPT_PROXY_SSLKEY,
    CURLOPT_PROXY_SSLKEY_BLOB,
    CURLOPT_PROXY_SSLKEYTYPE,
    CURLOPT_PROXY_SSLVERSION,
    CURLOPT_PROXY_TLS13_CIPHERS,
    CURLOPT_PROXY_TRANSFER_MODE,
    CURLOPT_PROXYAUTH,
    CURLOPT_PROXYHEADER,
    CURLOPT_PROXYPASSWORD,
    CURLOPT_PROXYPORT,
    CURLOPT_PROXYTYPE,
    CURLOPT_PROXYUSERNAME,
    CURLOPT_PROXYUSERPWD,
    CURLOPT_QUICK_EXIT,
    CURLOPT_QUOTE,
    CURLOPT_RANGE,
    CURLOPT_READFUNCTION,
    CURLOPT_REDIR_PROTOCOLS_STR,
    CURLOPT_REFERER,
    CURLOPT_REQUEST_TARGET,
    CURLOPT_RESOLVE,
    CURLOPT_RESOLVER_START_DATA,
    CURLOPT_RESOLVER_START_FUNCTION,
    CURLOPT_RESUME_FROM,
    CURLOPT_RESUME_FROM_LARGE,
    CURLOPT_RTSP_CLIENT_CSEQ,
    CURLOPT_RTSP_REQUEST,
    CURLOPT_RTSP_SERVER_CSEQ,
    CURLOPT_RTSP_SESSION_ID,
    CURLOPT_RTSP_STREAM_URI,
    CURLOPT_RTSP_TRANSPORT,
    CURLOPT_SASL_AUTHZID,
    CURLOPT_SASL_IR,
    CURLOPT_SEEKDATA,
    CURLOPT_SEEKFUNCTION,
    CURLOPT_SERVER_RESPONSE_TIMEOUT,
    CURLOPT_SERVER_RESPONSE_TIMEOUT_MS,
    CURLOPT_SERVICE_NAME,
    CURLOPT_SHARE,
    CURLOPT_SOCKOPTDATA,
    CURLOPT_SOCKOPTFUNCTION,
    CURLOPT_SOCKS5_AUTH,
    CURLOPT_SOCKS5_GSSAPI_NEC,
    CURLOPT_SSH_AUTH_TYPES,
    CURLOPT_SSH_COMPRESSION,
    CURLOPT_SSH_HOST_PUBLIC_KEY_MD5,
    CURLOPT_SSH_HOST_PUBLIC_KEY_SHA256,
    CURLOPT_SSH_HOSTKEYDATA,
    CURLOPT_SSH_HOSTKEYFUNCTION,
    CURLOPT_SSH_KEYDATA,
    CURLOPT_SSH_KEYFUNCTION,
    CURLOPT_SSH_KNOWNHOSTS,
    CURLOPT_SSH_PRIVATE_KEYFILE,
    CURLOPT_SSH_PUBLIC_KEYFILE,
    CURLOPT_SSL_CIPHER_LIST,
    CURLOPT_SSL_CTX_DATA,
    CURLOPT_SSL_CTX_FUNCTION,
    CURLOPT_SSL_EC_CURVES,
    CURLOPT_SSL_ENABLE_ALPN,
    CURLOPT_SSL_OPTIONS,
    CURLOPT_SSL_SESSIONID_CACHE,
    CURLOPT_SSL_SIGNATURE_ALGORITHMS,
    CURLOPT_SSL_VERIFYHOST,
    CURLOPT_SSL_VERIFYPEER,
    CURLOPT_SSL_VERIFYSTATUS,
    CURLOPT_SSLCERT,
    CURLOPT_SSLCERT_BLOB,
    CURLOPT_SSLCERTTYPE,
    CURLOPT_SSLENGINE,
    CURLOPT_SSLENGINE_DEFAULT,
    CURLOPT_SSLKEY,
    CURLOPT_SSLKEY_BLOB,
    CURLOPT_SSLKEYTYPE,
    CURLOPT_SSLVERSION,
    CURLOPT_STDERR,
    CURLOPT_STREAM_WEIGHT,
    CURLOPT_SUPPRESS_CONNECT_HEADERS,
    CURLOPT_TCP_FASTOPEN,
    CURLOPT_TCP_KEEPALIVE,
    CURLOPT_TCP_KEEPCNT,
    CURLOPT_TCP_KEEPIDLE,
    CURLOPT_TCP_KEEPINTVL,
    CURLOPT_TCP_NODELAY,
    CURLOPT_TELNETOPTIONS,
    CURLOPT_TFTP_BLKSIZE,
    CURLOPT_TFTP_NO_OPTIONS,
    CURLOPT_TIMECONDITION,
    CURLOPT_TIMEOUT,
    CURLOPT_TIMEOUT_MS,
    CURLOPT_TIMEVALUE,
    CURLOPT_TIMEVALUE_LARGE,
    CURLOPT_TLS13_CIPHERS,
    CURLOPT_TRAILERDATA,
    CURLOPT_TRAILERFUNCTION,
    CURLOPT_TRANSFER_ENCODING,
    CURLOPT_TRANSFERTEXT,
    CURLOPT_UNIX_SOCKET_PATH,
    CURLOPT_UNRESTRICTED_AUTH,
    CURLOPT_UPKEEP_INTERVAL_MS,
    CURLOPT_UPLOAD,
    CURLOPT_UPLOAD_BUFFERSIZE,
    CURLOPT_UPLOAD_FLAGS,
    CURLOPT_URL,
    CURLOPT_USE_SSL,
    CURLOPT_USERAGENT,
    CURLOPT_USERNAME,
    CURLOPT_USERPWD,
    CURLOPT_VERBOSE,
    CURLOPT_WILDCARDMATCH,
    CURLOPT_WRITEFUNCTION,
    CURLOPT_WRITEHEADER,
    CURLOPT_WS_OPTIONS,
    CURLOPT_XFERINFODATA,
    CURLOPT_XFERINFOFUNCTION,
    CURLOPT_XOAUTH2_BEARER,
)
from std.ffi import c_int


struct Option(TrivialRegisterPassable):
    """CURLoption values for setting options on CURL easy handles."""

    var value: c_int
    """Internal enum value."""

    comptime WRITE_DATA: Self = CURLOPT_FILE
    """The data pointer to pass to the write callback function."""
    comptime FILE: Self = CURLOPT_FILE
    """The data pointer to pass to the write callback function."""
    comptime URL: Self = CURLOPT_URL
    """The URL to fetch."""
    comptime PORT: Self = CURLOPT_PORT
    """The port number to connect to."""
    comptime PROXY: Self = CURLOPT_PROXY
    """The proxy to use for the request."""
    comptime USER_PWD: Self = CURLOPT_USERPWD
    """The user credentials for authentication."""
    comptime PROXY_USER_PWD: Self = CURLOPT_PROXYUSERPWD
    """The proxy user credentials for authentication."""
    comptime RANGE: Self = CURLOPT_RANGE
    """The range of data to fetch."""
    comptime IN_FILE: Self = CURLOPT_INFILE
    """The file to read data from."""
    comptime READ_DATA: Self = CURLOPT_INFILE
    """The data pointer to pass to the read callback function."""
    comptime ERROR_BUFFER: Self = CURLOPT_ERRORBUFFER
    """The buffer to store error messages."""
    comptime WRITE_FUNCTION: Self = CURLOPT_WRITEFUNCTION
    """The callback function for writing data."""
    comptime READ_FUNCTION: Self = CURLOPT_READFUNCTION
    """The callback function for reading data."""
    comptime TIMEOUT: Self = CURLOPT_TIMEOUT
    """The maximum time in seconds to allow the transfer to take."""
    comptime IN_FILE_SIZE: Self = CURLOPT_INFILESIZE
    """The size of the input file."""
    comptime POST_FIELDS: Self = CURLOPT_POSTFIELDS
    """The data to send in a POST request."""
    comptime REFERER: Self = CURLOPT_REFERER
    """The referer URL."""
    comptime FTP_PORT: Self = CURLOPT_FTPPORT
    """The port to use for FTP connections."""
    comptime USERAGENT: Self = CURLOPT_USERAGENT
    """The User-Agent string to send to the server."""
    comptime LOW_SPEED_LIMIT: Self = CURLOPT_LOW_SPEED_LIMIT
    """The transfer speed, in bytes per second, that the transfer should be below during the timeout period."""
    comptime LOW_SPEED_TIME: Self = CURLOPT_LOW_SPEED_TIME
    """The time, in seconds, that the transfer should be below the low speed limit before it is considered too slow."""
    comptime RESUME_FROM: Self = CURLOPT_RESUME_FROM
    """The point, in bytes, from which to resume the transfer."""
    comptime COOKIE: Self = CURLOPT_COOKIE
    """The cookie string to send to the server."""
    comptime HTTP_HEADER: Self = CURLOPT_HTTPHEADER
    """The custom HTTP headers to send to the server."""
    comptime SSL_CERT: Self = CURLOPT_SSLCERT
    """The SSL certificate to use for the connection."""
    comptime KEY_PASSWD: Self = CURLOPT_KEYPASSWD
    """The password for the SSL key."""
    comptime CRLF: Self = CURLOPT_CRLF
    """Whether to convert LF to CRLF in the request."""
    comptime QUOTE: Self = CURLOPT_QUOTE
    """The FTP commands to send after the transfer is complete."""
    comptime WRITE_HEADER: Self = CURLOPT_WRITEHEADER
    """The callback function for writing header data."""
    comptime COOKIE_FILE: Self = CURLOPT_COOKIEFILE
    """The file to read cookies from."""
    comptime SSL_VERSION: Self = CURLOPT_SSLVERSION
    """The SSL version to use."""
    comptime TIME_CONDITION: Self = CURLOPT_TIMECONDITION
    """The time condition for the request."""
    comptime TIME_VALUE: Self = CURLOPT_TIMEVALUE
    """The time value for the request."""
    comptime CUSTOM_REQUEST: Self = CURLOPT_CUSTOMREQUEST
    """The custom request method to use."""
    comptime STDERR: Self = CURLOPT_STDERR
    """The file to write error messages to."""
    comptime POST_QUOTE: Self = CURLOPT_POSTQUOTE
    """The FTP commands to send after a POST request."""
    comptime XFER_INFO_DATA: Self = CURLOPT_XFERINFODATA
    """Custom pointer passed to the progress callback as its first argument."""
    comptime VERBOSE: Self = CURLOPT_VERBOSE
    """Whether to enable verbose output."""
    comptime HEADER: Self = CURLOPT_HEADER
    """Whether to include the header in the output."""
    comptime NO_PROGRESS: Self = CURLOPT_NOPROGRESS
    """Whether to disable the progress meter."""
    comptime NO_BODY: Self = CURLOPT_NOBODY
    """Whether to exclude the body from the output."""
    comptime FAIL_ON_ERROR: Self = CURLOPT_FAILONERROR
    """Whether to fail on HTTP errors."""
    comptime UPLOAD: Self = CURLOPT_UPLOAD
    """Whether to enable uploading."""
    comptime POST: Self = CURLOPT_POST
    """Whether to enable POST requests."""
    comptime DIR_LIST_ONLY: Self = CURLOPT_DIRLISTONLY
    """Whether to list only directories."""
    comptime APPEND: Self = CURLOPT_APPEND
    """Whether to append to the output file."""
    comptime NETRC: Self = CURLOPT_NETRC
    """Whether to use .netrc file for authentication."""
    comptime FOLLOW_LOCATION: Self = CURLOPT_FOLLOWLOCATION
    """Whether to follow redirects."""
    comptime TRANSFER_TEXT: Self = CURLOPT_TRANSFERTEXT
    """Whether to transfer data as text."""
    comptime PROGRESS_DATA: Self = CURLOPT_XFERINFODATA
    """The data to pass to the progress callback."""
    comptime AUTO_REFERER: Self = CURLOPT_AUTOREFERER
    """Whether to automatically set the Referer header."""
    comptime PROXY_PORT: Self = CURLOPT_PROXYPORT
    """The port number of the proxy server."""
    comptime POST_FIELD_SIZE: Self = CURLOPT_POSTFIELDSIZE
    """The size of the POST data."""
    comptime HTTP_PROXY_TUNNEL: Self = CURLOPT_HTTPPROXYTUNNEL
    """Whether to tunnel through the HTTP proxy."""
    comptime INTERFACE: Self = CURLOPT_INTERFACE
    """The network interface to use."""
    comptime SSL_VERIFYPEER: Self = CURLOPT_SSL_VERIFYPEER
    """Whether to verify the peer's SSL certificate."""
    comptime CAINFO: Self = CURLOPT_CAINFO
    """The file containing the CA certificates."""
    comptime MAXREDIRS: Self = CURLOPT_MAXREDIRS
    """The maximum number of redirects to follow."""
    comptime FILE_TIME: Self = CURLOPT_FILETIME
    """Whether to attempt to retrieve the modification time of the remote document."""
    comptime TELNET_OPTIONS: Self = CURLOPT_TELNETOPTIONS
    """The options for the Telnet protocol."""
    comptime MAX_CONNECTS: Self = CURLOPT_MAXCONNECTS
    """The maximum number of simultaneous connections."""
    comptime FRESH_CONNECT: Self = CURLOPT_FRESH_CONNECT
    """Whether to use a new connection."""
    comptime FORBID_REUSE: Self = CURLOPT_FORBID_REUSE
    """Whether to forbid reusing connections."""
    comptime CONNECT_TIMEOUT: Self = CURLOPT_CONNECTTIMEOUT
    """The maximum time in seconds that you allow the connection to the server to take."""
    comptime HEADER_FUNCTION: Self = CURLOPT_HEADERFUNCTION
    """The callback function for writing header data."""
    comptime HTTPGET: Self = CURLOPT_HTTPGET
    """Whether to use HTTP GET."""
    comptime SSL_VERIFY_HOST: Self = CURLOPT_SSL_VERIFYHOST
    """Whether to verify the SSL host."""
    comptime COOKIEJAR: Self = CURLOPT_COOKIEJAR
    """The file to write cookies to."""
    comptime SSL_CIPHER_LIST: Self = CURLOPT_SSL_CIPHER_LIST
    """The list of SSL ciphers to use."""
    comptime HTTP_VERSION: Self = CURLOPT_HTTP_VERSION
    """The HTTP version to use."""
    comptime FTP_USE_EPSV: Self = CURLOPT_FTP_USE_EPSV
    """Whether to use EPSV for FTP."""
    comptime SSL_CERT_TYPE: Self = CURLOPT_SSLCERTTYPE
    """The type of the SSL certificate."""
    comptime SSL_KEY: Self = CURLOPT_SSLKEY
    """The file containing the SSL key."""
    comptime SSL_KEY_TYPE: Self = CURLOPT_SSLKEYTYPE
    """The type of the SSL key."""
    comptime SSL_ENGINE: Self = CURLOPT_SSLENGINE
    """The SSL engine to use."""
    comptime SSL_ENGINE_DEFAULT: Self = CURLOPT_SSLENGINE_DEFAULT
    """The SSL engine to use as default."""
    comptime DNS_CACHE_TIMEOUT: Self = CURLOPT_DNS_CACHE_TIMEOUT
    """The timeout for the DNS cache in seconds."""
    comptime PREQUOTE: Self = CURLOPT_PREQUOTE
    """The FTP commands to send before the transfer."""
    comptime DEBUG_FUNCTION: Self = CURLOPT_DEBUGFUNCTION
    """The callback function for debug messages."""
    comptime DEBUG_DATA: Self = CURLOPT_DEBUGDATA
    """The data to pass to the debug callback."""
    comptime COOKIE_SESSION: Self = CURLOPT_COOKIESESSION
    """Whether to start a new cookie session."""
    comptime CAPATH: Self = CURLOPT_CAPATH
    """The directory containing CA certificates."""
    comptime BUFFER_SIZE: Self = CURLOPT_BUFFERSIZE
    """The buffer size for network I/O."""
    comptime NO_SIGNAL: Self = CURLOPT_NOSIGNAL
    """Whether to disable signal handling."""
    comptime SHARE: Self = CURLOPT_SHARE
    """The share handle for sharing data."""
    comptime PROXY_TYPE: Self = CURLOPT_PROXYTYPE
    """The proxy type to use."""
    comptime ACCEPT_ENCODING: Self = CURLOPT_ACCEPT_ENCODING
    """The Accept-Encoding header to send."""
    comptime PRIVATE: Self = CURLOPT_PRIVATE
    """A private pointer for the user."""
    comptime HTTP200_ALIASES: Self = CURLOPT_HTTP200ALIASES
    """The list of HTTP 200 response codes to treat as success."""
    comptime UNRESTRICTED_AUTH: Self = CURLOPT_UNRESTRICTED_AUTH
    """Whether to allow unrestricted authentication."""
    comptime FTP_USE_EPRT: Self = CURLOPT_FTP_USE_EPRT
    """Whether to use EPRT for FTP."""
    comptime HTTP_AUTH: Self = CURLOPT_HTTPAUTH
    """The HTTP authentication method to use."""
    comptime SSL_CTX_FUNCTION: Self = CURLOPT_SSL_CTX_FUNCTION
    """The callback function for SSL context."""
    comptime SSL_CTX_DATA: Self = CURLOPT_SSL_CTX_DATA
    """The data to pass to the SSL context callback."""
    comptime FTP_CREATE_MISSING_DIRS: Self = CURLOPT_FTP_CREATE_MISSING_DIRS
    """Whether to create missing directories during FTP upload."""
    comptime PROXY_AUTH: Self = CURLOPT_PROXYAUTH
    """The proxy authentication method to use."""
    comptime SERVER_RESPONSE_TIMEOUT: Self = CURLOPT_SERVER_RESPONSE_TIMEOUT
    """The maximum time in seconds to wait for a server response on protocols like FTP and IMAP."""
    comptime FTP_RESPONSE_TIMEOUT: Self = CURLOPT_SERVER_RESPONSE_TIMEOUT
    """The timeout for FTP response in seconds."""
    comptime IP_RESOLVE: Self = CURLOPT_IPRESOLVE
    """The IP address resolution strategy."""
    comptime MAX_FILE_SIZE: Self = CURLOPT_MAXFILESIZE
    """The maximum file size to download."""
    comptime IN_FILE_SIZE_LARGE: Self = CURLOPT_INFILESIZE_LARGE
    """The size of the input file (large)."""
    comptime RESUME_FROM_LARGE: Self = CURLOPT_RESUME_FROM_LARGE
    """The point to resume from (large)."""
    comptime MAX_FILE_SIZE_LARGE: Self = CURLOPT_MAXFILESIZE_LARGE
    """The maximum file size to download (large)."""
    comptime NETRC_FILE: Self = CURLOPT_NETRC_FILE
    """The netrc file to use for authentication."""
    comptime USE_SSL: Self = CURLOPT_USE_SSL
    """Whether to use SSL/TLS."""
    comptime POST_FIELD_SIZE_LARGE: Self = CURLOPT_POSTFIELDSIZE_LARGE
    """The size of the POST data (large)."""
    comptime TCP_NODELAY: Self = CURLOPT_TCP_NODELAY
    """Whether to enable TCP_NODELAY."""
    comptime FTP_SSL_AUTH: Self = CURLOPT_FTPSSLAUTH
    """The FTP SSL authentication method."""
    comptime FTP_ACCOUNT: Self = CURLOPT_FTP_ACCOUNT
    """The FTP account information."""
    comptime COOKIE_LIST: Self = CURLOPT_COOKIELIST
    """The list of cookies to set or manipulate."""
    comptime IGNORE_CONTENT_LENGTH: Self = CURLOPT_IGNORE_CONTENT_LENGTH
    """Whether to ignore the Content-Length header."""
    comptime FTP_SKIP_PASV_IP: Self = CURLOPT_FTP_SKIP_PASV_IP
    """Whether to skip the IP address in PASV response."""
    comptime FTP_FILE_METHOD: Self = CURLOPT_FTP_FILEMETHOD
    """The FTP file method to use."""
    comptime LOCAL_PORT: Self = CURLOPT_LOCALPORT
    """The local port to bind to."""
    comptime LOCAL_PORT_RANGE: Self = CURLOPT_LOCALPORTRANGE
    """The range of local ports to bind to."""
    comptime CONNECT_ONLY: Self = CURLOPT_CONNECT_ONLY
    """Whether to connect only without transferring data."""
    comptime MAX_SEND_SPEED_LARGE: Self = CURLOPT_MAX_SEND_SPEED_LARGE
    """The maximum send speed in bytes per second (large)."""
    comptime MAX_RECV_SPEED_LARGE: Self = CURLOPT_MAX_RECV_SPEED_LARGE
    """The maximum receive speed in bytes per second (large)."""
    comptime FTP_ALTERNATIVE_TO_USER: Self = CURLOPT_FTP_ALTERNATIVE_TO_USER
    """The alternative to the USER command for FTP."""
    comptime SOCKOPT_FUNCTION: Self = CURLOPT_SOCKOPTFUNCTION
    """The callback function for socket options."""
    comptime SOCKOPT_DATA: Self = CURLOPT_SOCKOPTDATA
    """The data to pass to the socket options callback."""
    comptime SSL_SESSIONID_CACHE: Self = CURLOPT_SSL_SESSIONID_CACHE
    """Whether to use the SSL session ID cache."""
    comptime SSH_AUTH_TYPES: Self = CURLOPT_SSH_AUTH_TYPES
    """The SSH authentication types to use."""
    comptime SSH_PUBLIC_KEYFILE: Self = CURLOPT_SSH_PUBLIC_KEYFILE
    """The SSH public key file."""
    comptime SSH_PRIVATE_KEYFILE: Self = CURLOPT_SSH_PRIVATE_KEYFILE
    """The SSH private key file."""
    comptime FTP_SSL_CCC: Self = CURLOPT_FTP_SSL_CCC
    """The FTP SSL CCC mode."""
    comptime TIMEOUT_MS: Self = CURLOPT_TIMEOUT_MS
    """The timeout in milliseconds."""
    comptime CONNECT_TIMEOUT_MS: Self = CURLOPT_CONNECTTIMEOUT_MS
    """The connection timeout in milliseconds."""
    comptime HTTP_TRANSFER_DECODING: Self = CURLOPT_HTTP_TRANSFER_DECODING
    """Whether to automatically decode HTTP transfer encoding."""
    comptime HTTP_CONTENT_DECODING: Self = CURLOPT_HTTP_CONTENT_DECODING
    """Whether to automatically decode HTTP content encoding."""
    comptime NEW_FILE_PERMS: Self = CURLOPT_NEW_FILE_PERMS
    """The permissions for newly created files."""
    comptime NEW_DIRECTORY_PERMS: Self = CURLOPT_NEW_DIRECTORY_PERMS
    """The permissions for newly created directories."""
    comptime POST_REDIR: Self = CURLOPT_POSTREDIR
    """The redirection behavior for POST requests."""
    comptime SSH_HOST_PUBLIC_KEY_MD5: Self = CURLOPT_SSH_HOST_PUBLIC_KEY_MD5
    """The MD5 hash of the SSH host public key."""
    comptime OPEN_SOCKET_FUNCTION: Self = CURLOPT_OPENSOCKETFUNCTION
    """The callback function for opening a socket."""
    comptime OPEN_SOCKET_DATA: Self = CURLOPT_OPENSOCKETDATA
    """The data to pass to the open socket callback."""
    comptime COPY_POST_FIELDS: Self = CURLOPT_COPYPOSTFIELDS
    """The POST fields to send (copied)."""
    comptime PROXY_TRANSFER_MODE: Self = CURLOPT_PROXY_TRANSFER_MODE
    """Whether to use FTP transfer mode through proxy."""
    comptime SEEK_FUNCTION: Self = CURLOPT_SEEKFUNCTION
    """The callback function for seeking in the input."""
    comptime SEEK_DATA: Self = CURLOPT_SEEKDATA
    """The data to pass to the seek callback."""
    comptime CRL_FILE: Self = CURLOPT_CRLFILE
    """The file containing CRL (Certificate Revocation List)."""
    comptime ISSUER_CERT: Self = CURLOPT_ISSUERCERT
    """The issuer certificate file."""
    comptime ADDRESS_SCOPE: Self = CURLOPT_ADDRESS_SCOPE
    """The address scope for IPv6 connections."""
    comptime CERT_INFO: Self = CURLOPT_CERTINFO
    """Whether to get certificate chain information."""
    comptime USERNAME: Self = CURLOPT_USERNAME
    """The username for authentication."""
    comptime PASSWORD: Self = CURLOPT_PASSWORD
    """The password for authentication."""
    comptime PROXY_USERNAME: Self = CURLOPT_PROXYUSERNAME
    """The username for proxy authentication."""
    comptime PROXY_PASSWORD: Self = CURLOPT_PROXYPASSWORD
    """The password for proxy authentication."""
    comptime NO_PROXY: Self = CURLOPT_NOPROXY
    """The list of hosts that should not use a proxy."""
    comptime TFTP_BLK_SIZE: Self = CURLOPT_TFTP_BLKSIZE
    """The block size for TFTP."""
    comptime SOCKS5_GSSAPI_NEC: Self = CURLOPT_SOCKS5_GSSAPI_NEC
    """Whether to use SOCKS5 GSSAPI NEC mode."""
    comptime SSH_KNOWNHOSTS: Self = CURLOPT_SSH_KNOWNHOSTS
    """The SSH known hosts file."""
    comptime SSH_KEY_FUNCTION: Self = CURLOPT_SSH_KEYFUNCTION
    """The callback function for SSH key handling."""
    comptime SSH_KEY_DATA: Self = CURLOPT_SSH_KEYDATA
    """The data to pass to the SSH key callback."""
    comptime MAIL_FROM: Self = CURLOPT_MAIL_FROM
    """The email address to send from."""
    comptime MAIL_RCPT: Self = CURLOPT_MAIL_RCPT
    """The email recipient address."""
    comptime FTP_USE_PRET: Self = CURLOPT_FTP_USE_PRET
    """Whether to use PRET for FTP."""
    comptime RTSP_REQUEST: Self = CURLOPT_RTSP_REQUEST
    """The RTSP request method."""
    comptime RTSP_SESSION_ID: Self = CURLOPT_RTSP_SESSION_ID
    """The RTSP session ID."""
    comptime RTSP_STREAM_URI: Self = CURLOPT_RTSP_STREAM_URI
    """The RTSP stream URI."""
    comptime RTSP_TRANSPORT: Self = CURLOPT_RTSP_TRANSPORT
    """The RTSP transport."""
    comptime RTSP_CLIENT_CSEQ: Self = CURLOPT_RTSP_CLIENT_CSEQ
    """The RTSP client sequence number."""
    comptime RTSP_SERVER_CSEQ: Self = CURLOPT_RTSP_SERVER_CSEQ
    """The RTSP server sequence number."""
    comptime INTERLEAVE_DATA: Self = CURLOPT_INTERLEAVEDATA
    """The data to pass to the interleave callback."""
    comptime INTERLEAVE_FUNCTION: Self = CURLOPT_INTERLEAVEFUNCTION
    """The callback function for interleaved data."""
    comptime WILDCARD_MATCH: Self = CURLOPT_WILDCARDMATCH
    """Whether to enable wildcard matching."""
    comptime CHUNK_BGN_FUNCTION: Self = CURLOPT_CHUNK_BGN_FUNCTION
    """The callback function at the beginning of a chunk."""
    comptime CHUNK_END_FUNCTION: Self = CURLOPT_CHUNK_END_FUNCTION
    """The callback function at the end of a chunk."""
    comptime FN_MATCH_FUNCTION: Self = CURLOPT_FNMATCH_FUNCTION
    """The callback function for file name matching."""
    comptime CHUNK_DATA: Self = CURLOPT_CHUNK_DATA
    """The data to pass to the chunk callbacks."""
    comptime FN_MATCH_DATA: Self = CURLOPT_FNMATCH_DATA
    """The data to pass to the file name match callback."""
    comptime RESOLVE: Self = CURLOPT_RESOLVE
    """The list of host/IP pairs to resolve."""
    comptime TRANSFER_ENCODING: Self = CURLOPT_TRANSFER_ENCODING
    """Whether to enable transfer encoding."""
    comptime CLOSE_SOCKET_FUNCTION: Self = CURLOPT_CLOSESOCKETFUNCTION
    """The callback function for closing a socket."""
    comptime XFER_INFO_FUNCTION: Self = CURLOPT_XFERINFOFUNCTION
    """The progress callback, which gets transfer sizes as `curl_off_t` values."""
    comptime RESOLVER_START_FUNCTION: Self = CURLOPT_RESOLVER_START_FUNCTION
    """The callback called before each name resolution starts."""
    comptime TRAILER_FUNCTION: Self = CURLOPT_TRAILERFUNCTION
    """The callback that supplies trailing headers for a chunked upload."""
    comptime HSTS_READ_FUNCTION: Self = CURLOPT_HSTSREADFUNCTION
    """The callback that loads HSTS entries into libcurl's cache."""
    comptime HSTS_WRITE_FUNCTION: Self = CURLOPT_HSTSWRITEFUNCTION
    """The callback that saves libcurl's HSTS cache entries."""
    comptime CLOSE_SOCKET_DATA: Self = CURLOPT_CLOSESOCKETDATA
    """The data to pass to the close socket callback."""
    comptime GSSAPI_DELEGATION: Self = CURLOPT_GSSAPI_DELEGATION
    """The GSSAPI delegation level."""
    comptime ACCEPT_TIMEOUT_MS: Self = CURLOPT_ACCEPTTIMEOUT_MS
    """The time in milliseconds to wait for an FTP server to connect back in active mode."""
    comptime DNS_SERVERS: Self = CURLOPT_DNS_SERVERS
    """The list of DNS servers to use."""
    comptime MAIL_AUTH: Self = CURLOPT_MAIL_AUTH
    """The `AUTH` address to send with an SMTP `MAIL FROM` command."""
    comptime XOAUTH2_BEARER: Self = CURLOPT_XOAUTH2_BEARER
    """The OAuth 2.0 bearer token to authenticate with."""
    comptime DNS_INTERFACE: Self = CURLOPT_DNS_INTERFACE
    """The network interface that DNS requests are sent from."""
    comptime DNS_LOCAL_IP4: Self = CURLOPT_DNS_LOCAL_IP4
    """The local IPv4 address that DNS requests are sent from."""
    comptime DNS_LOCAL_IP6: Self = CURLOPT_DNS_LOCAL_IP6
    """The local IPv6 address that DNS requests are sent from."""
    comptime LOGIN_OPTIONS: Self = CURLOPT_LOGIN_OPTIONS
    """Protocol-specific login options, such as the IMAP or POP3 authentication mechanism."""
    comptime PROXY_HEADER: Self = CURLOPT_PROXYHEADER
    """A linked list of headers to send to the proxy only."""
    comptime TCP_KEEPALIVE: Self = CURLOPT_TCP_KEEPALIVE
    """Whether to enable TCP keep-alive."""
    comptime TCP_KEEPIDLE: Self = CURLOPT_TCP_KEEPIDLE
    """The TCP keep-alive idle timeout in seconds."""
    comptime TCP_KEEPINTVL: Self = CURLOPT_TCP_KEEPINTVL
    """The TCP keep-alive interval in seconds."""
    comptime SSL_OPTIONS: Self = CURLOPT_SSL_OPTIONS
    """The SSL options."""
    comptime SASL_IR: Self = CURLOPT_SASL_IR
    """Whether to send the SASL initial response in the first authentication message."""
    comptime SSL_ENABLE_ALPN: Self = CURLOPT_SSL_ENABLE_ALPN
    """Whether to use ALPN in the TLS handshake to negotiate HTTP/2."""
    comptime EXPECT_100_TIMEOUT_MS: Self = CURLOPT_EXPECT_100_TIMEOUT_MS
    """The timeout for Expect: 100-continue in milliseconds."""
    comptime HEADER_OPT: Self = CURLOPT_HEADEROPT
    """Whether `CURLOPT_HTTPHEADER` headers are sent to the proxy too, or only to the server."""
    comptime PINNED_PUBLIC_KEY: Self = CURLOPT_PINNEDPUBLICKEY
    """The pinned public key."""
    comptime UNIX_SOCKET_PATH: Self = CURLOPT_UNIX_SOCKET_PATH
    """The path to the Unix domain socket."""
    comptime PROXY_SERVICE_NAME: Self = CURLOPT_PROXY_SERVICE_NAME
    """The authentication service name to use with the proxy."""
    comptime SERVICE_NAME: Self = CURLOPT_SERVICE_NAME
    """The authentication service name to use with the server."""
    comptime DEFAULT_PROTOCOL: Self = CURLOPT_DEFAULT_PROTOCOL
    """The protocol to use when the URL has no scheme."""
    comptime PATH_AS_IS: Self = CURLOPT_PATH_AS_IS
    """Whether to disable path normalization."""
    comptime PIPE_WAIT: Self = CURLOPT_PIPEWAIT
    """Whether to wait for pipe connection."""
    comptime STREAM_WEIGHT: Self = CURLOPT_STREAM_WEIGHT
    """The HTTP/2 stream weight, from 1 to 256."""
    comptime TFTP_NO_OPTIONS: Self = CURLOPT_TFTP_NO_OPTIONS
    """Whether to leave TFTP options out of read and write requests."""
    comptime TCP_FASTOPEN: Self = CURLOPT_TCP_FASTOPEN
    """Whether to use TCP Fast Open."""
    comptime KEEP_SENDING_ON_ERROR: Self = CURLOPT_KEEP_SENDING_ON_ERROR
    """Whether to keep sending the request body after the server responds with an error."""
    comptime CONNECT_TO: Self = CURLOPT_CONNECT_TO
    """The list of host substitutions for connection."""
    comptime PROXY_CAINFO: Self = CURLOPT_PROXY_CAINFO
    """The file containing the proxy CA certificates."""
    comptime PROXY_CAPATH: Self = CURLOPT_PROXY_CAPATH
    """The directory containing proxy CA certificates."""
    comptime PROXY_SSL_VERIFYPEER: Self = CURLOPT_PROXY_SSL_VERIFYPEER
    """Whether to verify the proxy's SSL certificate."""
    comptime PROXY_SSL_VERIFYHOST: Self = CURLOPT_PROXY_SSL_VERIFYHOST
    """Whether to verify the proxy SSL host."""
    comptime PROXY_SSL_VERSION: Self = CURLOPT_PROXY_SSLVERSION
    """The SSL version to use for proxy."""
    comptime PROXY_SSL_CERT: Self = CURLOPT_PROXY_SSLCERT
    """The SSL certificate to use for proxy."""
    comptime PROXY_SSL_CERT_TYPE: Self = CURLOPT_PROXY_SSLCERTTYPE
    """The type of the proxy SSL certificate."""
    comptime PROXY_SSL_KEY: Self = CURLOPT_PROXY_SSLKEY
    """The file containing the proxy SSL key."""
    comptime PROXY_SSL_KEY_TYPE: Self = CURLOPT_PROXY_SSLKEYTYPE
    """The type of the proxy SSL key."""
    comptime PROXY_KEYPASSWD: Self = CURLOPT_PROXY_KEYPASSWD
    """The password for the proxy SSL key."""
    comptime PROXY_SSL_CIPHER_LIST: Self = CURLOPT_PROXY_SSL_CIPHER_LIST
    """The list of SSL ciphers to use for proxy."""
    comptime PROXY_CRL_FILE: Self = CURLOPT_PROXY_CRLFILE
    """The file containing proxy CRL (Certificate Revocation List)."""
    comptime PRE_PROXY: Self = CURLOPT_PRE_PROXY
    """The SOCKS proxy to connect through before connecting to the HTTP(S) proxy."""
    comptime PROXY_SSL_OPTIONS: Self = CURLOPT_PROXY_SSL_OPTIONS
    """The SSL options for proxy."""
    comptime SUPPRESS_CONNECT_HEADERS: Self = CURLOPT_SUPPRESS_CONNECT_HEADERS
    """Whether to hide the proxy's `CONNECT` response headers from the header callback and output."""
    comptime SOCKS5_AUTH: Self = CURLOPT_SOCKS5_AUTH
    """A bitmask of the authentication methods to allow with a SOCKS5 proxy."""
    comptime SSH_COMPRESSION: Self = CURLOPT_SSH_COMPRESSION
    """Whether to ask for SSH compression."""
    comptime HAPPY_EYEBALLS_TIMEOUT_MS: Self = CURLOPT_HAPPY_EYEBALLS_TIMEOUT_MS
    """The head start in milliseconds that IPv6 connection attempts get over IPv4."""
    comptime HAPROXY_PROTOCOL: Self = CURLOPT_HAPROXYPROTOCOL
    """Whether to send an HAProxy PROXY protocol v1 header at the start of the connection."""
    comptime DNS_SHUFFLE_ADDRESSES: Self = CURLOPT_DNS_SHUFFLE_ADDRESSES
    """Whether to shuffle the addresses a host name resolves to before trying them."""
    comptime DISALLOW_USERNAME_IN_URL: Self = CURLOPT_DISALLOW_USERNAME_IN_URL
    """Whether to reject URLs that contain a user name."""
    comptime ABSTRACT_UNIX_SOCKET: Self = CURLOPT_ABSTRACT_UNIX_SOCKET
    """The abstract Unix domain socket path."""
    comptime REQUEST_TARGET: Self = CURLOPT_REQUEST_TARGET
    """The request target to send instead of the path from the URL, such as `*` for `OPTIONS`."""
    comptime DOH_URL: Self = CURLOPT_DOH_URL
    """The DNS over HTTPS URL."""
    comptime CURLU: Self = CURLOPT_CURLU
    """A `CURLU` URL handle to use instead of `CURLOPT_URL`."""
    comptime TRAILER_DATA: Self = CURLOPT_TRAILERDATA
    """Custom pointer passed to the trailer callback as its last argument."""
    comptime ALT_SVC: Self = CURLOPT_ALTSVC
    """The path of the file that caches `Alt-Svc` entries."""
    comptime SASL_AUTHZID: Self = CURLOPT_SASL_AUTHZID
    """The SASL authorization identity to act as."""
    comptime UPLOAD_BUFFER_SIZE: Self = CURLOPT_UPLOAD_BUFFERSIZE
    """The upload buffer size."""
    comptime UPKEEP_INTERVAL_MS: Self = CURLOPT_UPKEEP_INTERVAL_MS
    """How often in milliseconds `curl_easy_upkeep` sends connection keep-alive messages."""
    comptime HTTP09_ALLOWED: Self = CURLOPT_HTTP09_ALLOWED
    """Whether to allow HTTP/0.9."""
    comptime ALT_SVC_CTRL: Self = CURLOPT_ALTSVC_CTRL
    """A bitmask that controls how libcurl uses `Alt-Svc` headers."""
    comptime MAX_AGE_CONN: Self = CURLOPT_MAXAGE_CONN
    """The maximum age of a connection to reuse."""
    comptime MAIL_RCPT_ALLOW_FAILS: Self = CURLOPT_MAIL_RCPT_ALLOWFAILS
    """Whether an SMTP transfer continues when some recipients are rejected."""
    comptime HSTS_CTRL: Self = CURLOPT_HSTS_CTRL
    """A bitmask that controls HSTS (HTTP Strict Transport Security) support."""
    comptime SSL_CERT_BLOB: Self = CURLOPT_SSLCERT_BLOB
    """The SSL certificate as a blob."""
    comptime SSL_KEY_BLOB: Self = CURLOPT_SSLKEY_BLOB
    """The SSL key as a blob."""
    comptime PROXY_SSL_CERT_BLOB: Self = CURLOPT_PROXY_SSLCERT_BLOB
    """The proxy SSL certificate as a blob."""
    comptime PROXY_SSL_KEY_BLOB: Self = CURLOPT_PROXY_SSLKEY_BLOB
    """The proxy SSL key as a blob."""
    comptime ISSUER_CERT_BLOB: Self = CURLOPT_ISSUERCERT_BLOB
    """The issuer certificate as a blob."""
    comptime PROXY_ISSUER_CERT: Self = CURLOPT_PROXY_ISSUERCERT
    """The proxy issuer certificate."""
    comptime SSL_EC_CURVES: Self = CURLOPT_SSL_EC_CURVES
    """The list of elliptic curves to offer in the TLS handshake."""
    comptime HSTS: Self = CURLOPT_HSTS
    """The path of the file that caches HSTS entries."""
    comptime HSTS_READ_DATA: Self = CURLOPT_HSTSREADDATA
    """Custom pointer passed to the HSTS read callback as its last argument."""
    comptime HSTS_WRITE_DATA: Self = CURLOPT_HSTSWRITEDATA
    """Custom pointer passed to the HSTS write callback as its last argument."""
    comptime PROXY_ISSUER_CERT_BLOB: Self = CURLOPT_PROXY_ISSUERCERT_BLOB
    """The proxy issuer certificate as a blob."""
    comptime AWS_SIGV4: Self = CURLOPT_AWS_SIGV4
    """The AWS Signature Version 4 parameters."""
    comptime DOH_SSL_VERIFY_PEER: Self = CURLOPT_DOH_SSL_VERIFYPEER
    """Whether to verify the DNS over HTTPS SSL certificate."""
    comptime DOH_SSL_VERIFY_HOST: Self = CURLOPT_DOH_SSL_VERIFYHOST
    """Whether to verify the DNS over HTTPS SSL host."""
    comptime DOH_SSL_VERIFY_STATUS: Self = CURLOPT_DOH_SSL_VERIFYSTATUS
    """Whether to verify the DNS over HTTPS certificate status."""
    comptime CAINFO_BLOB: Self = CURLOPT_CAINFO_BLOB
    """The CA certificates as a blob."""
    comptime PROXY_CAINFO_BLOB: Self = CURLOPT_PROXY_CAINFO_BLOB
    """The proxy CA certificates as a blob."""
    comptime SSH_HOST_PUBLIC_KEY_SHA256: Self = CURLOPT_SSH_HOST_PUBLIC_KEY_SHA256
    """The SHA256 hash of the SSH host public key."""
    comptime PREREQ_FUNCTION: Self = CURLOPT_PREREQFUNCTION
    """The callback function for pre-request processing."""
    comptime PREREQ_DATA: Self = CURLOPT_PREREQDATA
    """The data to pass to the pre-request callback."""
    comptime MAX_LIFETIME_CONN: Self = CURLOPT_MAXLIFETIME_CONN
    """The maximum lifetime of a connection in milliseconds."""
    comptime MIME_OPTIONS: Self = CURLOPT_MIME_OPTIONS
    """The MIME options."""
    comptime SSH_HOST_KEY_FUNCTION: Self = CURLOPT_SSH_HOSTKEYFUNCTION
    """The callback function for SSH host key verification."""
    comptime SSH_HOST_KEY_DATA: Self = CURLOPT_SSH_HOSTKEYDATA
    """The data to pass to the SSH host key callback."""
    comptime PROTOCOLS_STR: Self = CURLOPT_PROTOCOLS_STR
    """The allowed protocols as a string."""
    comptime REDIR_PROTOCOLS_STR: Self = CURLOPT_REDIR_PROTOCOLS_STR
    """The allowed redirect protocols as a string."""
    comptime WS_OPTIONS: Self = CURLOPT_WS_OPTIONS
    """The WebSocket options."""
    comptime CA_CACHE_TIMEOUT: Self = CURLOPT_CA_CACHE_TIMEOUT
    """The CA certificate cache timeout in seconds."""
    comptime QUICK_EXIT: Self = CURLOPT_QUICK_EXIT
    """Whether to perform a quick exit."""
    comptime HAPROXY_CLIENT_IP: Self = CURLOPT_HAPROXY_CLIENT_IP
    """The client IP to send to HAProxy."""
    comptime SERVER_RESPONSE_TIMEOUT_MS: Self = CURLOPT_SERVER_RESPONSE_TIMEOUT_MS
    """The server response timeout in milliseconds."""
    comptime ECH: Self = CURLOPT_ECH
    """The Encrypted Client Hello settings."""
    comptime TCP_KEEPCNT: Self = CURLOPT_TCP_KEEPCNT
    """The TCP keep-alive probe count."""
    comptime UPLOAD_FLAGS: Self = CURLOPT_UPLOAD_FLAGS
    """The upload flags."""
    comptime HTTPSIG_ALGORITHM: Self = CURLOPT_HTTPSIG_ALGORITHM
    """The algorithm used to sign HTTP messages."""
    comptime SSL_SIGNATURE_ALGORITHMS: Self = CURLOPT_SSL_SIGNATURE_ALGORITHMS
    """The SSL signature algorithms."""
    comptime HTTPSIG_KEY: Self = CURLOPT_HTTPSIG_KEY
    """The key used to sign HTTP messages."""
    comptime HTTPSIG_KEY_ID: Self = CURLOPT_HTTPSIG_KEYID
    """The identifier of the key used to sign HTTP messages."""
    comptime HTTPSIG_HEADERS: Self = CURLOPT_HTTPSIG_HEADERS
    """The headers and other message components to include in HTTP message signatures."""

    @implicit
    def __init__(out self, value: Int):
        """Initialize an Option with an integer value.

        Args:
            value: The integer value corresponding to a CURLoption.
        """
        self.value = c_int(value)

    comptime HEADER_DATA: Self = CURLOPT_HEADERDATA
    """[CURLOPT_HEADERDATA] Pointer passed to the header callback."""
    comptime SSL_VERIFY_STATUS: Self = CURLOPT_SSL_VERIFYSTATUS
    """[CURLOPT_SSL_VERIFYSTATUS] Verify the server certificate's status with OCSP stapling."""
    comptime PROXY_PINNED_PUBLIC_KEY: Self = CURLOPT_PROXY_PINNEDPUBLICKEY
    """[CURLOPT_PROXY_PINNEDPUBLICKEY] Pinned public key for the HTTPS proxy."""
    comptime MIME_POST: Self = CURLOPT_MIMEPOST
    """[CURLOPT_MIMEPOST] Multipart (MIME) body to send."""
    comptime RESOLVER_START_DATA: Self = CURLOPT_RESOLVER_START_DATA
    """Custom pointer passed to the resolver start callback as its last argument."""
    comptime TIME_VALUE_LARGE: Self = CURLOPT_TIMEVALUE_LARGE
    """[CURLOPT_TIMEVALUE_LARGE] 64-bit time value for conditional requests."""
    comptime TLS13_CIPHERS: Self = CURLOPT_TLS13_CIPHERS
    """[CURLOPT_TLS13_CIPHERS] TLS 1.3 cipher suites to use."""
    comptime PROXY_TLS13_CIPHERS: Self = CURLOPT_PROXY_TLS13_CIPHERS
    """[CURLOPT_PROXY_TLS13_CIPHERS] TLS 1.3 cipher suites to use for the HTTPS proxy."""

    @implicit
    def __init__(out self, value: c_int):
        """Initialize an Option with a c_int value.

        Args:
            value: The c_int value corresponding to a CURLoption.
        """
        self.value = value
