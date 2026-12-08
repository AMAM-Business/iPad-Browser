from http.server import BaseHTTPRequestHandler, HTTPServer


class FixtureHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path == "/":
            content = """
                <h1>Browser scroll fixture</h1>
                <div style="height: 180vh"></div>
                <a href="/second">Open second page</a>
            """
        elif self.path == "/second":
            content = "<h1>Second page loaded</h1>"
        else:
            self.send_error(404)
            return

        body = (
            '<!doctype html><meta name="viewport" content="width=device-width, initial-scale=1">'
            + content
        ).encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", 18765), FixtureHandler).serve_forever()
