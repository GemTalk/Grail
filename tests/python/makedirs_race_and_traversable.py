"""os.makedirs survives a racing mkdir, and Traversable is a Protocol.

test_zipfile's last two failures outside .pyc writing, neither in zipfile:

* os.makedirs(p, exist_ok=True) catches the OSError of a mkdir that some
  other thread or process won, and raises it only when the path is still
  not a directory.  Grail's created each component with an unguarded mkdir,
  so the race raised FileExistsError (test_concurrent_extract_implicit_dir,
  which swaps os.mkdir for one that runs twice).
* importlib.resources.abc.Traversable is a runtime-checkable Protocol, so
  isinstance answers structurally: zipfile.Path and pathlib.Path are
  Traversable without subclassing it (test_interface).  It was a plain class.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import io
import os
import pathlib
import shutil
import sys
import tempfile
import zipfile
from importlib.resources.abc import Traversable

r = {}


def outcome(f):
    try:
        f()
        return 'ok'
    except Exception as e:
        return type(e).__name__


_root = tempfile.mkdtemp()
_orig_mkdir = os.mkdir


def _mkdir_twice(*args, **kwargs):
    _orig_mkdir(*args, **kwargs)
    _orig_mkdir(*args, **kwargs)


os.mkdir = _mkdir_twice
try:
    r['a racing mkdir, str path'] = outcome(
        lambda: os.makedirs(os.path.join(_root, 'a', 'b'), exist_ok=True))
    r['a racing mkdir, bytes path'] = outcome(
        lambda: os.makedirs(os.fsencode(os.path.join(_root, 'c', 'd')), exist_ok=True))
    r['a racing mkdir, every component made'] = (
        os.path.isdir(os.path.join(_root, 'a', 'b'))
        and os.path.isdir(os.path.join(_root, 'c', 'd')))
finally:
    os.mkdir = _orig_mkdir
open(os.path.join(_root, 'file'), 'w').close()
r['a component that is a file'] = outcome(
    lambda: os.makedirs(os.path.join(_root, 'file', 'sub'), exist_ok=True))
shutil.rmtree(_root)

_data = io.BytesIO()
with zipfile.ZipFile(_data, 'w') as _zf:
    _zf.writestr('pkg/a.txt', 'x')
_zpath = zipfile.Path(zipfile.ZipFile(_data))

r['Traversable is a runtime-checkable protocol'] = (
    type(Traversable).__name__, Traversable._is_protocol, Traversable._is_runtime_protocol)
r['Traversable protocol attributes'] = sorted(Traversable.__protocol_attrs__)
r['zipfile.Path is Traversable'] = isinstance(_zpath, Traversable)
r['a zipfile.Path child is Traversable'] = isinstance(_zpath / 'pkg' / 'a.txt', Traversable)
r['pathlib.Path is Traversable'] = isinstance(pathlib.Path('.'), Traversable)
r['a str is not'] = isinstance('x', Traversable)
r['an object is not'] = isinstance(object(), Traversable)
r['Traversable is not instantiable'] = outcome(Traversable)


EXPECTED = {
    'Traversable is a runtime-checkable protocol': ('_ProtocolMeta', True, True),
    'Traversable is not instantiable': 'TypeError',
    'Traversable protocol attributes': ['__truediv__', 'is_dir', 'is_file', 'iterdir', 'joinpath', 'name', 'open', 'read_bytes', 'read_text'],
    'a component that is a file': 'NotADirectoryError',
    'a racing mkdir, bytes path': 'ok',
    'a racing mkdir, every component made': True,
    'a racing mkdir, str path': 'ok',
    'a str is not': False,
    'a zipfile.Path child is Traversable': True,
    'an object is not': False,
    'pathlib.Path is Traversable': True,
    'zipfile.Path is Traversable': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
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
