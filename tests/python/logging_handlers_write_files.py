"""logging.handlers exists, and a FileHandler writes to its file.

Grail's logging package had no handlers.py, so ``import logging.handlers``
raised ModuleNotFoundError: no RotatingFileHandler, QueueHandler,
MemoryHandler and the rest (#3457).  And its FileHandler was a StreamHandler
that never opened its file, so ``FileHandler(fn)`` and
``basicConfig(filename=fn)`` sent every record to sys.stderr and never
created the file.  handlers.py is now CPython 3.14.8's, over a FileHandler
that is CPython's and a Handler with CPython's lock.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import logging
import logging.handlers
import os
import pkgutil
import queue
import shutil
import sys
import tempfile
import threading


def _in_tempdir(body):
    d = tempfile.mkdtemp()
    old_err = sys.stderr
    sys.stderr = err = io.StringIO()
    try:
        result = body(d)
    finally:
        sys.stderr = old_err
        shutil.rmtree(d, ignore_errors=True)
    return [result, err.getvalue()]


def _logger(name, handler):
    lg = logging.getLogger(name)
    lg.propagate = False
    lg.setLevel(logging.DEBUG)
    for h in list(lg.handlers):
        lg.removeHandler(h)
    lg.addHandler(handler)
    return lg


def _read(path):
    with open(path) as f:
        return f.read()


def check_handlers_module():
    names = ['BaseRotatingHandler', 'RotatingFileHandler',
             'TimedRotatingFileHandler', 'WatchedFileHandler', 'SocketHandler',
             'DatagramHandler', 'SysLogHandler', 'SMTPHandler', 'HTTPHandler',
             'BufferingHandler', 'MemoryHandler', 'QueueHandler',
             'QueueListener']
    h = logging.handlers
    return [h.__name__, [hasattr(h, n) for n in names],
            issubclass(h.RotatingFileHandler, logging.FileHandler),
            issubclass(h.MemoryHandler, logging.Handler)]


def check_name_resolution():
    # test_pkgutil's test_name_resolution resolves names in logging.handlers.
    return [pkgutil.resolve_name('logging.handlers').__name__,
            pkgutil.resolve_name('logging.handlers:RotatingFileHandler').__name__,
            pkgutil.resolve_name('logging.handlers.SysLogHandler').__name__]


def check_file_handler_writes_its_file():
    def body(d):
        fn = os.path.join(d, 'app.log')
        h = logging.FileHandler(fn)
        h.setFormatter(logging.Formatter('%(levelname)s %(message)s'))
        lg = _logger('fixture.file', h)
        lg.info('one %d', 1)
        lg.warning('two')
        h.close()
        lg.removeHandler(h)
        return [h.baseFilename == os.path.abspath(fn), h.mode, h.stream,
                _read(fn)]
    return _in_tempdir(body)


def check_basic_config_filename():
    def body(d):
        fn = os.path.join(d, 'basic.log')
        root = logging.getLogger()
        saved = (root.handlers[:], root.level)
        for h in saved[0]:
            root.removeHandler(h)
        try:
            logging.basicConfig(filename=fn, format='%(message)s',
                                level=logging.INFO)
            logging.info('to the file')
            added = root.handlers[:]
            for h in added:
                h.close()
                root.removeHandler(h)
        finally:
            for h in saved[0]:
                root.addHandler(h)
            root.setLevel(saved[1])
        return [[type(h).__name__ for h in added], _read(fn)]
    return _in_tempdir(body)


def check_delay_and_reopen():
    def body(d):
        fn = os.path.join(d, 'late.log')
        h = logging.FileHandler(fn, mode='a', delay=True)
        before = [h.stream, os.path.exists(fn)]
        lg = _logger('fixture.delay', h)
        lg.error('first')
        opened = os.path.exists(fn)
        h.close()
        # closed in 'a' mode: the next record opens the file again
        lg.error('second')
        h.close()
        lg.removeHandler(h)
        w = logging.FileHandler(os.path.join(d, 'w.log'), mode='w')
        lw = _logger('fixture.w', w)
        lw.error('kept')
        w.close()
        # closed in 'w' mode: a record is dropped rather than truncating
        lw.error('dropped')
        lw.removeHandler(w)
        return [before, opened, _read(fn), _read(os.path.join(d, 'w.log'))]
    return _in_tempdir(body)


def check_rotating_file_handler():
    def body(d):
        fn = os.path.join(d, 'rot.log')
        h = logging.handlers.RotatingFileHandler(fn, maxBytes=30,
                                                 backupCount=2)
        h.setFormatter(logging.Formatter('%(message)s'))
        lg = _logger('fixture.rot', h)
        for i in range(6):
            lg.info('record number %d', i)
        h.close()
        lg.removeHandler(h)
        names = sorted(os.listdir(d))
        return [names, [_read(os.path.join(d, n)) for n in names]]
    return _in_tempdir(body)


def check_queue_handler_and_listener():
    q = queue.Queue()
    stream = io.StringIO()
    target = logging.StreamHandler(stream)
    target.setFormatter(logging.Formatter('%(name)s:%(message)s'))
    listener = logging.handlers.QueueListener(q, target)
    lg = _logger('fixture.queue', logging.handlers.QueueHandler(q))
    listener.start()
    lg.warning('through %s', 'the queue')
    lg.info('and %d more', 1)
    listener.stop()
    return [stream.getvalue(), q.empty()]


def check_memory_handler():
    stream = io.StringIO()
    target = logging.StreamHandler(stream)
    target.setFormatter(logging.Formatter('%(levelname)s:%(message)s'))
    h = logging.handlers.MemoryHandler(3, flushLevel=logging.ERROR,
                                       target=target)
    lg = _logger('fixture.memory', h)
    lg.info('a')
    lg.info('b')
    held = [len(h.buffer), stream.getvalue()]
    lg.error('c')
    flushed = [len(h.buffer), stream.getvalue()]
    lg.info('d')
    h.close()
    lg.removeHandler(h)
    return [held, flushed, stream.getvalue()]


def check_handler_lock():
    h = logging.StreamHandler(io.StringIO())
    seen = []

    class Probe(logging.Handler):
        def emit(self, record):
            # handle() holds the lock around emit: another thread cannot take
            # it, and this one can take it again (an RLock).
            other = []
            t = threading.Thread(
                target=lambda: other.append(self.lock.acquire(blocking=False)))
            t.start()
            t.join()
            again = self.lock.acquire(blocking=False)
            if again:
                self.lock.release()
            seen.append([other, again])

    p = Probe()
    _logger('fixture.lock', p).error('x')
    h.acquire()
    h.release()
    return [hasattr(h, 'lock'), hasattr(h.lock, 'acquire'), seen]


CHECKS = {
    'logging.handlers imports, with its handlers': check_handlers_module,
    'pkgutil resolves names in it': check_name_resolution,
    'a FileHandler writes its file, not stderr': check_file_handler_writes_its_file,
    'basicConfig(filename=) writes the file': check_basic_config_filename,
    'delay opens on the first record; a closed handler reopens unless mode w': check_delay_and_reopen,
    'RotatingFileHandler rotates at maxBytes': check_rotating_file_handler,
    'QueueHandler and QueueListener pass records through': check_queue_handler_and_listener,
    'MemoryHandler buffers, then flushes at capacity or flushLevel': check_memory_handler,
    'a handler has a lock, held around emit': check_handler_lock,
}


EXPECTED = {
    'logging.handlers imports, with its handlers': ['logging.handlers', [True, True, True, True, True, True, True, True, True, True, True, True, True], True, True],
    'pkgutil resolves names in it': ['logging.handlers', 'RotatingFileHandler', 'SysLogHandler'],
    'a FileHandler writes its file, not stderr': [[True, 'a', None, 'INFO one 1\nWARNING two\n'], ''],
    'basicConfig(filename=) writes the file': [[['FileHandler'], 'to the file\n'], ''],
    'delay opens on the first record; a closed handler reopens unless mode w': [[[None, False], True, 'first\nsecond\n', 'kept\n'], ''],
    'RotatingFileHandler rotates at maxBytes': [[['rot.log', 'rot.log.1', 'rot.log.2'], ['record number 5\n', 'record number 4\n', 'record number 3\n']], ''],
    'QueueHandler and QueueListener pass records through': ['fixture.queue:through the queue\nfixture.queue:and 1 more\n', True],
    'MemoryHandler buffers, then flushes at capacity or flushLevel': [[2, ''], [0, 'INFO:a\nINFO:b\nERROR:c\n'], 'INFO:a\nINFO:b\nERROR:c\nINFO:d\n'],
    'a handler has a lock, held around emit': [True, True, [[[False], True]]],
}


def _results():
    out = {}
    for name, check in CHECKS.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


def _compare():
    actual = _results()
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


_EMIT = __name__ == '__main__' and sys.argv[1:] == ['--emit']
RESULTS = None if _EMIT else _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if _EMIT:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
