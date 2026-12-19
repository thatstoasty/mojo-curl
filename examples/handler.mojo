from mojo_curl import CurlList, Easy, SeekResult, TransferHandler


struct Upload(TransferHandler):
    """Uploads text, and collects the response."""

    comptime wants_header = True
    comptime wants_read = True
    var data: String
    var position: Int
    var header_lines: Int
    var response: List[UInt8]

    def __init__(out self, var data: String):
        self.data = data^
        self.position = 0
        self.header_lines = 0
        self.response = List[UInt8]()

    def on_read(mut self, buffer: Span[mut=True, UInt8, _]) raises -> Int:
        var bytes = self.data.as_bytes()
        var count = min(len(buffer), len(bytes) - self.position)
        for i in range(count):
            buffer[i] = bytes[self.position + i]
        self.position += count
        return count

    def on_seek(mut self, position: Int) raises -> SeekResult:
        self.position = position
        return SeekResult.ok

    def on_header(mut self, line: Span[UInt8, _]) raises:
        self.header_lines += 1

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.response.extend(chunk)


def main() raises:
    var upload = Upload("hello from mojo-curl")
    var easy = Easy()
    _ = (
        easy.url("https://httpbin.org/put")
        .upload()
        .read_file_size(upload.data.byte_length())
        .http_headers(CurlList({"Content-Type": "text/plain"}))
    )
    easy.perform_with(upload)
    print("received", upload.header_lines, "header lines")
    print(String(from_utf8_lossy=upload.response))
