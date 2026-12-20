"""A server thread ends when it should: two hangs that test_xmlrpc found.

1. ``socketserver``: a ``shutdown()`` that arrives before ``serve_forever()``
   has started must still stop it.  Grail's own 240-line socketserver reset
   the request flag when ``serve_forever()`` began and did not wait in
   ``shutdown()``, so a server whose thread had not yet run served forever
   and ``join()`` never returned (test_docxmlrpc's tearDown).  socketserver
   is now CPython's.

2. ``http.client``: a keep-alive response lets go of its socket once its body
   is read, so closing the connection really closes the socket and the
   server sees EOF.  CPython's refcounting closed the forgotten
   ``sock.makefile()`` of an earlier response at once; Grail has none, so the
   socket stayed open and the server waited for the next request forever
   (test_xmlrpc's GzipServerTestCase).  ``isclosed()`` is True once the body
   is read, as in CPython.

Every wait is bounded, so a regression shows as a row, not a hang.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import http.client
import http.server
import socketserver
import sys
import threading

r = {}


def t(label, f):
    try:
        r[label] = repr(f())
    except Exception as e:
        r[label] = '%s: %s' % (type(e).__name__, e)


# --- 1. shutdown() before serve_forever() runs ---------------------------

def shutdown_first():
    srv = socketserver.TCPServer(('127.0.0.1', 0), socketserver.BaseRequestHandler)
    th = threading.Thread(target=srv.serve_forever, daemon=True)
    th.start()
    srv.shutdown()
    th.join(5)
    alive = th.is_alive()
    if alive:
        srv.shutdown()
    srv.server_close()
    return 'still serving' if alive else 'stopped'


def shutdown_later():
    srv = socketserver.TCPServer(('127.0.0.1', 0), socketserver.BaseRequestHandler)
    th = threading.Thread(target=srv.serve_forever, kwargs={'poll_interval': 0.05},
                          daemon=True)
    th.start()
    threading.Event().wait(0.2)
    srv.shutdown()
    th.join(5)
    alive = th.is_alive()
    srv.server_close()
    return 'still serving' if alive else 'stopped'


t('shutdown before serve_forever runs', shutdown_first)
t('shutdown while serving', shutdown_later)


# --- 2. keep-alive responses release the socket --------------------------

class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def do_GET(self):
        body = ('body of %s' % self.path).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def keepalive():
    srv = http.server.HTTPServer(('127.0.0.1', 0), Handler)
    th = threading.Thread(target=srv.handle_request, daemon=True)
    th.start()
    conn = http.client.HTTPConnection('127.0.0.1', srv.server_address[1], timeout=10)
    seen = []
    conn.request('GET', '/one')
    r1 = conn.getresponse()
    seen.append(('isclosed before read', r1.isclosed()))
    seen.append(('body', r1.read()))
    seen.append(('isclosed after read', r1.isclosed()))
    seen.append(('read again', r1.read()))
    conn.request('GET', '/two')
    r2 = conn.getresponse()
    seen.append(('part', r2.read(3)))
    seen.append(('isclosed after part', r2.isclosed()))
    seen.append(('rest', r2.read(100)))
    seen.append(('isclosed after rest', r2.isclosed()))
    conn.close()
    th.join(5)
    seen.append(('server thread', 'still waiting' if th.is_alive() else 'ended'))
    srv.server_close()
    return seen


for label, value in keepalive():
    r['keep-alive: ' + label] = repr(value)

EXPECTED = {
    'keep-alive: body': "b'body of /one'",
    'keep-alive: isclosed after part': 'False',
    'keep-alive: isclosed after read': 'True',
    'keep-alive: isclosed after rest': 'True',
    'keep-alive: isclosed before read': 'False',
    'keep-alive: part': "b'bod'",
    'keep-alive: read again': "b''",
    'keep-alive: rest': "b'y of /two'",
    'keep-alive: server thread': "'ended'",
    'shutdown before serve_forever runs': "'stopped'",
    'shutdown while serving': "'stopped'",
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %s, CPython %s' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in sorted(EXPECTED):
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in sorted(set(r) - set(EXPECTED)):
            print('FAIL %s is not in EXPECTED' % extra)
