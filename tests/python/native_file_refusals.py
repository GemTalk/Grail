"""io's files refuse what CPython's C files refuse.

CPython's FileIO, buffered and text files come from C (_io), and test_io's
CMiscIOTest and CTextIOWrapperTest check behaviour that only C's have.
Grail's files are its own (GrailIOBase and its subclasses), and differed:

* pickling one failed with a PicklingError on its GsFile, where C's refuse
  with TypeError, naming the type (_PyIOBase_cannot_pickle);
* iter() of a closed file answered the file, where C's is ValueError;
* tell() during ``for line in f`` answered the read-ahead position, where
  C's text file refuses with OSError until the loop reaches the end of the
  file, or the file is flushed or seeked;
* ``io.TextIOWrapper.__new__(io.TextIOWrapper)`` wrapped the class itself as
  a buffer and failed inside __init__, where C's allocates a wrapper that
  __init__ makes usable.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import io
import os
import pickle
import sys
import tempfile

EXPECTED = {
    'a loop left early keeps tell() off': ['OSError: telling position disabled by next() call', 'OSError: telling position disabled by next() call', 'OSError: telling position disabled by next() call'],
    'every pickle protocol refuses a text file': ['TypeError'],
    'flush() or seek() turns tell() back on': [True, 0, 6],
    'io.TextIOWrapper.__new__ allocates an uninitialized wrapper': [True, 'repr raised', 'read raised', 'xy\n'],
    'io.TextIOWrapper.__new__ with no class is TypeError': 'object.__new__(): not enough arguments',
    'iter() of a closed file is ValueError': {'text': ['ValueError', 'I/O operation on closed file.'], 'buffered writer': ['ValueError', 'I/O operation on closed file.'], 'raw': ['ValueError', 'I/O operation on closed file.'], 'buffered reader': ['ValueError', 'I/O operation on closed file.'], 'buffered random': ['ValueError', 'I/O operation on closed file.'], 'text reader': ['ValueError', 'I/O operation on closed file.']},
    'pickling a file is TypeError naming its type': {'text': ['TypeError', "cannot pickle 'TextIOWrapper' instances"], 'buffered writer': ['TypeError', "cannot pickle 'BufferedWriter' instances"], 'raw': ['TypeError', "cannot pickle 'FileIO' instances"], 'buffered reader': ['TypeError', "cannot pickle 'BufferedReader' instances"], 'buffered random': ['TypeError', "cannot pickle 'BufferedRandom' instances"]},
    'tell() inside a for loop is OSError, and works at the end': [['OSError: telling position disabled by next() call', 'OSError: telling position disabled by next() call', 'OSError: telling position disabled by next() call'], 6],
}


def _with_file(body):
    with tempfile.TemporaryDirectory() as d:
        return body(os.path.join(d, 'f'))


_KINDS = (('text', dict(mode='w', encoding='utf-8')),
          ('buffered writer', dict(mode='wb')),
          ('raw', dict(mode='wb', buffering=0)),
          ('buffered reader', dict(mode='rb')),
          ('buffered random', dict(mode='w+b')))


def check_pickling_a_file_is_typeerror():
    def body(path):
        out = {}
        for name, kw in _KINDS:
            with open(path, **kw) as f:
                try:
                    pickle.dumps(f, 2)
                    out[name] = 'pickled'
                except Exception as e:
                    out[name] = [type(e).__name__, str(e)]
        return out
    return _with_file(body)


def check_every_protocol_refuses():
    def body(path):
        kinds = set()
        with open(path, 'w', encoding='utf-8') as f:
            for protocol in range(pickle.HIGHEST_PROTOCOL + 1):
                try:
                    pickle.dumps(f, protocol)
                    kinds.add('pickled')
                except Exception as e:
                    kinds.add(type(e).__name__)
        return sorted(kinds)
    return _with_file(body)


def check_iter_of_a_closed_file():
    def body(path):
        out = {}
        for name, kw in _KINDS + (('text reader', dict(mode='r', encoding='utf-8')),):
            f = open(path, **kw)
            f.close()
            try:
                iter(f)
                out[name] = 'no error'
            except Exception as e:
                out[name] = [type(e).__name__, str(e)]
        return out
    return _with_file(body)


def _lines(path):
    with open(path, 'w', encoding='utf-8') as f:
        f.write('a\nb\nc\n')


def _try_tell(f):
    try:
        return f.tell()
    except OSError as e:
        return 'OSError: %s' % e


def check_tell_inside_a_for_loop():
    def body(path):
        _lines(path)
        with open(path, 'r+', encoding='utf-8') as f:
            inside = [_try_tell(f) for line in f]
            return [inside, _try_tell(f)]
    return _with_file(body)


def check_a_loop_left_early_keeps_tell_off():
    def body(path):
        _lines(path)
        out = []
        with open(path, 'r+', encoding='utf-8') as f:
            for line in f:
                break
            out.append(_try_tell(f))
            f.readline()
            out.append(_try_tell(f))
            try:
                f.seek(0, 1)
                out.append('seek(0, 1) moved')
            except OSError as e:
                out.append('OSError: %s' % e)
        return out
    return _with_file(body)


def check_flush_or_seek_turns_tell_back_on():
    def body(path):
        _lines(path)
        out = []
        with open(path, 'r+', encoding='utf-8') as f:
            for line in f:
                break
            f.flush()
            out.append(_try_tell(f) == len('a\nb\nc\n') or _try_tell(f))
            for line in f:
                break
            f.seek(0)
            out.append(_try_tell(f))
            for line in f:
                break
            f.seek(0, 2)
            out.append(_try_tell(f))
        return out
    return _with_file(body)


def check_textiowrapper_new_allocates_an_uninitialized_wrapper():
    t = io.TextIOWrapper.__new__(io.TextIOWrapper)
    out = [isinstance(t, io.TextIOWrapper)]
    try:
        repr(t)
        out.append('repr answered')
    except Exception:
        out.append('repr raised')
    try:
        t.read(0)
        out.append('read answered')
    except (ValueError, AttributeError):
        out.append('read raised')
    t.__init__(io.BytesIO(b'xy\n'), encoding='utf-8')
    out.append(t.read())
    return out


def check_textiowrapper_new_with_no_class():
    try:
        io.TextIOWrapper.__new__()
        return 'answered'
    except TypeError as e:
        return str(e)


def _results():
    checks = {
        'pickling a file is TypeError naming its type': check_pickling_a_file_is_typeerror,
        'every pickle protocol refuses a text file': check_every_protocol_refuses,
        'iter() of a closed file is ValueError': check_iter_of_a_closed_file,
        'tell() inside a for loop is OSError, and works at the end': check_tell_inside_a_for_loop,
        'a loop left early keeps tell() off': check_a_loop_left_early_keeps_tell_off,
        'flush() or seek() turns tell() back on': check_flush_or_seek_turns_tell_back_on,
        'io.TextIOWrapper.__new__ allocates an uninitialized wrapper': check_textiowrapper_new_allocates_an_uninitialized_wrapper,
        'io.TextIOWrapper.__new__ with no class is TypeError': check_textiowrapper_new_with_no_class,
    }
    out = {}
    for name, check in checks.items():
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


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in sorted(_results().items()):
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
