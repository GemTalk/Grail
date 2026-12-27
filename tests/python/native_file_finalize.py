"""A file collected while open warns ResourceWarning, flushes and closes.

CPython's io classes close a file that is collected open, after warning
``ResourceWarning: unclosed file <repr>``, naming the outermost file, and
close() flushes first, through the attribute.  Grail's native files had no
destructor: a dropped file warned nothing, a subclass's ``super().__del__``
raised AttributeError, and close() never called flush.

Every check builds its file inside a function, so it is garbage when the
function returns, then collects: CPython finalizes it as the last reference
goes, and Grail at the collection.  The ResourceWarning is hidden by default
(warnings' default filters, #3409), so each check that wants to see it asks
for it.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import gc
import io
import os
import shutil
import sys
import tempfile
import warnings

EXPECTED = {
    'a buffered file collected open is flushed': b'buffered',
    'a buffered file collected open warns, naming it': (1, True),
    'a closed file collected is quiet': 0,
    'a closefd=False file collected is quiet and leaves its descriptor': (0, True),
    'a raw FileIO collected open warns and closes': (1, True, b'raw'),
    "a subclass's __del__ reaches close and then flush": ['del', 'close', 'flush'],
    'a text file collected open is flushed': b'text',
    'a text file collected open warns, naming the text file': (1, True),
    'a wrapper made over a raw file is flushed before the raw file closes': b'pending',
    'close() calls flush first': ['flush', 'closed after'],
    'close() closes even when flush raises, and raises it': ('OSError', True),
    'without a filter of its own, the warning is ignored': 0,
}

_DIR = tempfile.mkdtemp()


def _path(name):
    return os.path.join(_DIR, name)


def _collect():
    gc.collect()
    gc.collect()


def _read(path):
    with open(path, 'rb') as f:
        return f.read()


def _resource_warnings(make):
    """Run make() with ResourceWarnings recorded; answer them."""
    with warnings.catch_warnings(record=True) as w:
        warnings.simplefilter('always', ResourceWarning)
        make()
        _collect()
    return [x for x in w if issubclass(x.category, ResourceWarning)]


def _raw():
    p = _path('raw')

    def make():
        f = io.FileIO(p, 'w')
        f.write(b'raw')

    w = _resource_warnings(make)
    return (len(w), 'unclosed file' in str(w[0].message) if w else None, _read(p))


def _buffered_warning():
    p = _path('buffered')
    reprs = []

    def make():
        f = open(p, 'wb')
        reprs.append(repr(f))
        f.write(b'buffered')

    w = _resource_warnings(make)
    return (len(w), bool(w) and reprs[0] in str(w[0].message))


def _buffered_flushed():
    _buffered_warning()
    return _read(_path('buffered'))


def _text_warning():
    p = _path('text')
    reprs = []

    def make():
        f = open(p, 'w', encoding='utf-8')
        reprs.append(repr(f))
        f.write('text')

    w = _resource_warnings(make)
    return (len(w), bool(w) and reprs[0] in str(w[0].message))


def _text_flushed():
    _text_warning()
    return _read(_path('text'))


def _closefd_false():
    fd = os.open(_path('borrowed'), os.O_RDWR | os.O_CREAT)
    try:
        def make():
            io.FileIO(fd, 'r', closefd=False)

        w = _resource_warnings(make)
        try:
            os.fstat(fd)
            still_open = True
        except OSError:
            still_open = False
        return (len(w), still_open)
    finally:
        try:
            os.close(fd)
        except OSError:
            pass


def _closed_quiet():
    p = _path('closed')

    def make():
        f = open(p, 'wb')
        f.close()

    return len(_resource_warnings(make))


def _subclass_del():
    record = []
    p = _path('subclass')

    class MyFileIO(io.FileIO):
        def __del__(self):
            record.append('del')
            try:
                f = super().__del__
            except AttributeError:
                pass
            else:
                f()

        def close(self):
            record.append('close')
            super().close()

        def flush(self):
            record.append('flush')
            super().flush()

    def make():
        f = MyFileIO(p, 'wb')
        f.write(b'x')

    _resource_warnings(make)
    return record


def _close_flushes_first():
    record = []
    f = io.FileIO(_path('flushfirst'), 'wb')

    def flush():
        record.append('flush')

    f.flush = flush
    f.close()
    record.append('closed after' if f.closed else 'open after')
    return record


def _flush_raises():
    f = io.FileIO(_path('flushraises'), 'wb')

    def flush():
        raise OSError('flush failed')

    f.flush = flush
    try:
        f.close()
    except OSError as exc:
        raised = type(exc).__name__
    else:
        raised = None
    closed = f.closed
    f.flush = lambda: None
    return (raised, closed)


def _wrapper_over_raw():
    p = _path('wrapped')

    def make():
        raw = io.FileIO(p, 'w')
        b = io.BufferedWriter(raw)
        b.write(b'pending')

    _resource_warnings(make)
    return _read(p)


def _default_ignores():
    p = _path('default')

    def make():
        f = open(p, 'wb')
        f.write(b'd')

    with warnings.catch_warnings(record=True) as w:
        make()
        _collect()
    return len([x for x in w if issubclass(x.category, ResourceWarning)])


CHECKS = [
    ('a raw FileIO collected open warns and closes', _raw),
    ('a buffered file collected open warns, naming it', _buffered_warning),
    ('a buffered file collected open is flushed', _buffered_flushed),
    ('a text file collected open warns, naming the text file', _text_warning),
    ('a text file collected open is flushed', _text_flushed),
    ('a closefd=False file collected is quiet and leaves its descriptor',
     _closefd_false),
    ('a closed file collected is quiet', _closed_quiet),
    ("a subclass's __del__ reaches close and then flush", _subclass_del),
    ('close() calls flush first', _close_flushes_first),
    ('close() closes even when flush raises, and raises it', _flush_raises),
    ('a wrapper made over a raw file is flushed before the raw file closes',
     _wrapper_over_raw),
    ('without a filter of its own, the warning is ignored', _default_ignores),
]


def _results():
    out = {}
    try:
        for key, check in CHECKS:
            try:
                out[key] = check()
            except BaseException as exc:
                out[key] = 'raised %s: %s' % (type(exc).__name__, exc)
    finally:
        shutil.rmtree(_DIR, ignore_errors=True)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        # RESULTS already ran the checks and removed the directory: run them
        # again in a fresh one for the values to emit.
        _DIR = tempfile.mkdtemp()
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
