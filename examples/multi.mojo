from mojo_curl import Easy, Multi, TransferHandler


struct Download(Movable, TransferHandler):
    """Collects a response body, and remembers which attempt this is."""

    var body: List[UInt8]
    var attempt: Int

    def __init__(out self, attempt: Int = 1):
        self.body = List[UInt8]()
        self.attempt = attempt

    def on_body(mut self, chunk: Span[UInt8, _]) raises:
        self.body.extend(chunk)


def main() raises:
    var multi = Multi[Download]()
    for path in ["get", "uuid", "status/503", "delay/1"]:
        var easy = Easy()
        _ = easy.url(String("https://httpbin.org/", path)).fail_on_error()
        _ = multi.add(easy^, Download())

    # `multi.run(closure)` is a shorter way to write this loop, if there is nothing else to do meanwhile.
    while len(multi) > 0:
        _ = multi.perform()
        while True:
            var next = multi.next_finished()
            if not next:
                break
            var done = next.take()
            if case .some(error) = done.error:
                print(done.easy.effective_url(), "failed on attempt", done.handler.attempt, "-", error)
                if done.handler.attempt < 3:
                    # Try again with the same handle.
                    var easy, handler = done^.into_parts()
                    _ = multi.add(easy^, Download(handler.attempt + 1))
            else:
                print(done.easy.effective_url(), len(done.handler.body), "bytes")
        if len(multi) > 0:
            _ = multi.poll(1000)
