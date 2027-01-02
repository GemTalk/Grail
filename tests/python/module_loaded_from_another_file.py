"""A module imported again under its name from ANOTHER file (#1674).

pytest's own tests do it all the time: each writes a module of the same name
into a directory of its own.  The frames of the second module named the first
one's file, so their f_globals was None and a traceback showed the wrong source.

EXPECTED is CPython 3.14's.
"""

import os
import shutil
import sys
import tempfile
import traceback
import warnings

r = {}
top = tempfile.mkdtemp()

SOURCE = '''
import sys, warnings
MARK = %r
BODY = sys._getframe().f_code.co_filename

def boom():
    raise ValueError(MARK)  # %s

def live():
    return sys._getframe()

def warn():
    warnings.warn(MARK)

class C:
    def boom(self):
        raise ValueError(MARK)

    def live(self):
        return sys._getframe()

def outer():
    def inner():
        raise ValueError(MARK)
    inner()
%s'''


def load(tag, extra, package):
    place = os.path.join(top, tag)
    name = 'zz_moved_mod'
    os.mkdir(place)
    if package:
        os.mkdir(os.path.join(place, 'zz_moved_pkg'))
        open(os.path.join(place, 'zz_moved_pkg', '__init__.py'), 'w').close()
        path = os.path.join(place, 'zz_moved_pkg', 'sub.py')
        name = 'zz_moved_pkg.sub'
    else:
        path = os.path.join(place, name + '.py')
    with open(path, 'w') as f:
        f.write(SOURCE % (tag, tag, extra))
    sys.path.insert(0, place)
    try:
        __import__(name)
        return sys.modules[name], path
    finally:
        sys.path.remove(place)
        for each in [n for n in sys.modules if n.startswith('zz_moved')]:
            del sys.modules[each]


def last_frame(call):
    try:
        call()
    except ValueError as e:
        tb = e.__traceback__
        while tb.tb_next:
            tb = tb.tb_next
        line = traceback.extract_tb(e.__traceback__)[-1].line
        return tb.tb_frame, line


def look(tag, extra='', package=False):
    m, path = load(tag, extra, package)
    seen = {'__file__': m.__file__ == path, 'the body': m.BODY == path}
    for name, call in ('def', m.boom), ('method', m.C().boom), ('nested def', m.outer):
        frame, line = last_frame(call)
        seen[name] = (
            frame.f_code.co_filename == path,
            frame.f_globals is not None and frame.f_globals['MARK'] == tag,
            line,
        )
    for name, frame in ('live def', m.live()), ('live method', m.C().live()):
        seen[name] = frame.f_code.co_filename == path and frame.f_globals['MARK'] == tag
    with warnings.catch_warnings(record=True) as caught:
        warnings.simplefilter('always')
        m.warn()
    seen['warning'] = caught[0].filename == path
    for k, v in seen.items():
        r['%s: %s' % (tag, k)] = v


look('first')
look('second')
look('third', 'def more(): pass\n')
look('in a package', package=True)
look('in another', package=True)
shutil.rmtree(top)


EXPECTED = {
    'first: __file__': True,
    'first: the body': True,
    'first: def': (True, True, 'raise ValueError(MARK)  # first'),
    'first: method': (True, True, 'raise ValueError(MARK)'),
    'first: nested def': (True, True, 'raise ValueError(MARK)'),
    'first: live def': True,
    'first: live method': True,
    'first: warning': True,
    'second: __file__': True,
    'second: the body': True,
    'second: def': (True, True, 'raise ValueError(MARK)  # second'),
    'second: method': (True, True, 'raise ValueError(MARK)'),
    'second: nested def': (True, True, 'raise ValueError(MARK)'),
    'second: live def': True,
    'second: live method': True,
    'second: warning': True,
    'third: __file__': True,
    'third: the body': True,
    'third: def': (True, True, 'raise ValueError(MARK)  # third'),
    'third: method': (True, True, 'raise ValueError(MARK)'),
    'third: nested def': (True, True, 'raise ValueError(MARK)'),
    'third: live def': True,
    'third: live method': True,
    'third: warning': True,
    'in a package: __file__': True,
    'in a package: the body': True,
    'in a package: def': (True, True, 'raise ValueError(MARK)  # in a package'),
    'in a package: method': (True, True, 'raise ValueError(MARK)'),
    'in a package: nested def': (True, True, 'raise ValueError(MARK)'),
    'in a package: live def': True,
    'in a package: live method': True,
    'in a package: warning': True,
    'in another: __file__': True,
    'in another: the body': True,
    'in another: def': (True, True, 'raise ValueError(MARK)  # in another'),
    'in another: method': (True, True, 'raise ValueError(MARK)'),
    'in another: nested def': (True, True, 'raise ValueError(MARK)'),
    'in another: live def': True,
    'in another: live method': True,
    'in another: warning': True,
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)
