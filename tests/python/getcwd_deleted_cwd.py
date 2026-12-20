"""os.getcwd() raises FileNotFoundError when the current directory is gone.

Grail's getcwd and getcwdb read the directory through a primitive that answers
the errno on failure, and sent that SmallInteger #asByteArray: an uncatchable
MessageNotUnderstood that ended the program.  CPython raises FileNotFoundError,
errno 2, with no filename.

test_importlib's test_deleted_cwd hit it, and because the error was
uncatchable the test's cleanup never changed back to a live directory, so
every later test in the module that asked for the current directory failed
too: 84 errors.

importlib.machinery.PathFinder also had to follow CPython: a '' entry on the
path is the current directory, and when that is gone it is skipped instead of
raising (bpo-22834).

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import importlib.machinery
import os
import sys
import tempfile

EXPECTED = {
    'getcwd_raises': ('FileNotFoundError', 2, None),
    'getcwd_message': '[Errno 2] No such file or directory',
    'getcwd_is_an_oserror': True,
    'getcwdb_raises': ('FileNotFoundError', 2, None),
    'path_finder_skips_the_deleted_cwd': None,
    'path_finder_searches_the_other_entries': ('getcwd_deleted_cwd_probe', True),
    'chdir_back_restores_getcwd': True,
}

PROBE = 'getcwd_deleted_cwd_probe'


def _raised(fn):
    try:
        fn()
    except BaseException as exc:
        return exc
    return None


def _shape(exc):
    if exc is None:
        return 'no exception'
    return (type(exc).__name__, getattr(exc, 'errno', None),
            getattr(exc, 'filename', None))


def _results():
    out = {}
    old = os.getcwd()
    other = tempfile.mkdtemp()
    with open(os.path.join(other, PROBE + '.py'), 'w') as f:
        f.write('X = 1\n')
    gone = tempfile.mkdtemp()
    try:
        os.chdir(gone)
        os.rmdir(gone)
        exc = _raised(os.getcwd)
        out['getcwd_raises'] = _shape(exc)
        out['getcwd_message'] = str(exc)
        out['getcwd_is_an_oserror'] = isinstance(exc, OSError)
        out['getcwdb_raises'] = _shape(_raised(os.getcwdb))
        out['path_finder_skips_the_deleted_cwd'] = \
            importlib.machinery.PathFinder.find_spec('whatever', [''])
        spec = importlib.machinery.PathFinder.find_spec(PROBE, ['', other])
        out['path_finder_searches_the_other_entries'] = (
            None if spec is None else
            (spec.name, spec.origin == os.path.join(other, PROBE + '.py')))
    finally:
        os.chdir(old)
        os.remove(os.path.join(other, PROBE + '.py'))
        os.rmdir(other)
    out['chdir_back_restores_getcwd'] = os.getcwd() == old
    return out


def _compare():
    try:
        actual = _results()
    except BaseException as exc:
        return {k: 'raised %s: %s' % (type(exc).__name__, exc) for k in EXPECTED}
    return {k: True if actual.get(k, '<missing>') == v else
            'expected %r, got %r' % (v, actual.get(k, '<missing>'))
            for k, v in EXPECTED.items()}


RESULTS = _compare()


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
