"""html.escape and html.unescape take any str: one holding a lone surrogate, or a str subclass's.

A str holding a lone surrogate is what Python makes of a file name that is
not UTF-8 (PEP 383), and http.server's directory listing escapes the
request path after decoding it with ``errors='surrogatepass'``.  Grail's
native ``html.escape`` used a GemStone string operation such a str does not
have, and the error it raised is no Python exception: it killed the
server's request thread, and test_httpservers' undecodable-name tests hung
until the suite's timeout.  ``html.unescape`` had the same gap, and a str
subclass's instance reached the same operation in both.

The listing checks run http.server's own ``list_directory``: on an ordinary
directory with such a request path, and with ``os.listdir`` answering such a
file name.  They are the routes test_httpservers' undecodable-name tests
take, without needing a file system that holds an undecodable name, which
macOS does not.

An exception is recorded as its type and message.  Every expectation was
measured against CPython 3.14 with ``--emit``, and is the same whether the
file runs as ``__main__`` or is imported.
"""

import html
import http.server
import os
import sys
import tempfile
import urllib.parse

RESULTS = {}


class Tag(str):
    pass


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def shown(s):
    # ascii() keeps a lone surrogate printable, and the type says whether a
    # str subclass came back as a plain str.
    return (type(s).__name__, ascii(s))


def escape_a_surrogate():
    s = '\udce7w&<>"\'\udcf0'
    return (shown(html.escape(s)), shown(html.escape(s, quote=False)),
            shown(html.escape(s, False)), shown(html.escape('\udce7')))


def escape_a_str_subclass():
    t = Tag('a&b<c>"d\'')
    return (shown(html.escape(t)), shown(html.escape(t, quote=False)),
            shown(html.escape(Tag(''))))


def escape_not_a_str():
    return outcome(lambda: html.escape(5))


def unescape_a_surrogate():
    return (shown(html.unescape('\udce7&amp;\udcf0&lt;x&gt;&#65;&#x42')),
            shown(html.unescape('&\udce7amp;')),
            shown(html.unescape('&amp\udce7;')),
            shown(html.unescape('\udce7 no reference')))


def unescape_a_str_subclass():
    return (shown(html.unescape(Tag('x&amp;y&lt;'))),
            shown(html.unescape(Tag('no reference'))))


def unescape_not_a_str():
    return outcome(lambda: html.unescape(5)), outcome(lambda: html.unescape(['&']))


def unquoted_then_escaped():
    path = urllib.parse.unquote('/%ED%B3%A7w.dir/&', errors='surrogatepass')
    return shown(path), shown(html.escape(path, quote=False))


class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, path):
        self.path = path
        self.sent = []

    def send_response(self, code, message=None):
        self.sent.append(int(code))

    def send_header(self, keyword, value):
        pass

    def end_headers(self):
        pass


def directory_listing():
    directory = tempfile.mkdtemp()
    with open(os.path.join(directory, 'a&b.txt'), 'w') as f:
        f.write('x')
    handler = Handler('/%ED%B3%A7w.dir/')
    body = outcome(lambda: handler.list_directory(directory).read())
    if isinstance(body, str):
        return body
    enc = sys.getfilesystemencoding()
    prefix = 'listing for /\udce7w.dir/</'.encode(enc, 'surrogateescape')
    return (handler.sent, prefix + b'title>' in body, prefix + b'h1>' in body,
            b'a&amp;b.txt</a>' in body)


def listing_an_undecodable_name():
    # A file name that is not UTF-8, as os.listdir answers it on Linux.  macOS
    # cannot hold one, so os.listdir is answered here for this one directory.
    directory = tempfile.mkdtemp()
    name = '@test_\udce7w\udcf0.txt'
    real = os.listdir
    os.listdir = lambda path: [name] if path == directory else real(path)
    try:
        handler = Handler('/')
        body = outcome(lambda: handler.list_directory(directory).read())
    finally:
        os.listdir = real
    if isinstance(body, str):
        return body
    return (handler.sent, b'href="%40test_%ED%B3%A7w%ED%B3%B0.txt"' in body,
            b'>@test_\xe7w\xf0.txt</a>' in body)


ACTUAL = {
    'escape a str holding a lone surrogate': escape_a_surrogate(),
    "escape a str subclass's instance": escape_a_str_subclass(),
    'escape something not a str': escape_not_a_str(),
    'unescape a str holding a lone surrogate': unescape_a_surrogate(),
    "unescape a str subclass's instance": unescape_a_str_subclass(),
    'unescape something not a str': unescape_not_a_str(),
    'a path unquoted with surrogatepass, then escaped': unquoted_then_escaped(),
    "http.server lists a directory for that path": directory_listing(),
    'http.server lists a file name that is not UTF-8': listing_an_undecodable_name(),
}

EXPECTED = {'escape a str holding a lone surrogate': (('str', "'\\udce7w&amp;&lt;&gt;&quot;&#x27;\\udcf0'"),
                                                     ('str', '\'\\udce7w&amp;&lt;&gt;"\\\'\\udcf0\''),
                                                     ('str', '\'\\udce7w&amp;&lt;&gt;"\\\'\\udcf0\''),
                                                     ('str', "'\\udce7'")),
           "escape a str subclass's instance": (('str', "'a&amp;b&lt;c&gt;&quot;d&#x27;'"),
                                                ('str', '\'a&amp;b&lt;c&gt;"d\\\'\''),
                                                ('str', "''")),
           'escape something not a str': "AttributeError: 'int' object has no attribute 'replace'",
           'unescape a str holding a lone surrogate': (('str', "'\\udce7&\\udcf0<x>AB'"),
                                                       ('str', "'&\\udce7amp;'"),
                                                       ('str', "'&\\udce7;'"),
                                                       ('str', "'\\udce7 no reference'")),
           "unescape a str subclass's instance": (('str', "'x&y<'"), ('Tag', "'no reference'")),
           'unescape something not a str': ("TypeError: argument of type 'int' is not a container or "
                                            'iterable',
                                            "TypeError: expected string or bytes-like object, got 'list'"),
           'a path unquoted with surrogatepass, then escaped': (('str', "'/\\udce7w.dir/&'"),
                                                                ('str', "'/\\udce7w.dir/&amp;'")),
           'http.server lists a directory for that path': ([200], True, True, True),
           'http.server lists a file name that is not UTF-8': ([200], True, True)}


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + repr(_got)[:200] + ' want: ' + repr(_want)[:200])


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            if got is True:
                print('OK', name)
            else:
                print('FAIL', name, got)
