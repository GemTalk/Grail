"""The built-in fields of an exception are no entries of its __dict__ (#4180)."""
import copy
import pickle
import subprocess
import sys

r = {}
ERRORS = [OSError(1, 'x'), OSError(1, 'x', 'f'), ImportError('m', name='n'), StopIteration(3), SystemExit(2),
          NameError('q', name='z'), UnicodeDecodeError('a', b'b', 0, 1, 'r'), AttributeError('a', name='b', obj=3),
          SyntaxError('m'), BlockingIOError(1, 'x', 3), KeyError(1), ExceptionGroup('m', [ValueError(1)])]
for e in ERRORS:
    k = type(e).__name__ + str(len(r))
    r[k] = vars(e).copy()
    e.extra = 5
    r[k + ' extra'] = vars(e).copy(), repr(e)
    r[k + ' dir'] = 'extra' in dir(e)
e = SyntaxError('m', ('f', 1, 2, 't'))
e.msg = 'changed'
e.extra = 1
for name, c in ('copy', copy.copy(e)), ('pickle', pickle.loads(pickle.dumps(e))):
    r[name] = c.msg, c.args, vars(c).copy()


class S(SyntaxError):
    pass


s = S('m', ('f', 1, 2, 't'))
s.y = 1
s.msg = 'n'
r['subclass'] = vars(s).copy(), s.msg, str(s)
s.__dict__['z'] = 2
r['stored in the dict'] = s.z, vars(s).copy()
s.__dict__ = {'k': 1}
r['replaced'] = s.msg, s.lineno, s.k, vars(s).copy()
r['absent'] = 'msg' in s.__dict__, s.__dict__.get('msg'), len(s.__dict__)
s.__dict__.clear()
r['cleared'] = s.msg, vars(s).copy()
del s.msg
r['deleted'] = s.msg


class E(OSError):
    def __init__(self, *a):
        super().__init__(*a)
        self.mine = 1


e = E(2, 'no')
r['OSError subclass'] = vars(e).copy(), e.errno, 'errno' in dir(e), 'mine' in dir(e)


class N(Exception):
    pass


n = N(1)
n.name, n.errno, n.msg = 2, 3, 4
r['a name another type has'] = vars(n).copy()
n.add_note('x')
r['note'] = vars(n).copy()
r['library'] = vars(subprocess.CalledProcessError(1, 'c')).copy()

EXPECTED = {
    'PermissionError0': {},
    'PermissionError0 extra': ({'extra': 5}, "PermissionError(1, 'x')"),
    'PermissionError0 dir': True,
    'PermissionError3': {},
    'PermissionError3 extra': ({'extra': 5}, "PermissionError(1, 'x')"),
    'PermissionError3 dir': True,
    'ImportError6': {},
    'ImportError6 extra': ({'extra': 5}, "ImportError('m')"),
    'ImportError6 dir': True,
    'StopIteration9': {},
    'StopIteration9 extra': ({'extra': 5}, 'StopIteration(3)'),
    'StopIteration9 dir': True,
    'SystemExit12': {},
    'SystemExit12 extra': ({'extra': 5}, 'SystemExit(2)'),
    'SystemExit12 dir': True,
    'NameError15': {},
    'NameError15 extra': ({'extra': 5}, "NameError('q')"),
    'NameError15 dir': True,
    'UnicodeDecodeError18': {},
    'UnicodeDecodeError18 extra': ({'extra': 5}, "UnicodeDecodeError('a', b'b', 0, 1, 'r')"),
    'UnicodeDecodeError18 dir': True,
    'AttributeError21': {},
    'AttributeError21 extra': ({'extra': 5}, "AttributeError('a')"),
    'AttributeError21 dir': True,
    'SyntaxError24': {},
    'SyntaxError24 extra': ({'extra': 5}, "SyntaxError('m')"),
    'SyntaxError24 dir': True,
    'BlockingIOError27': {},
    'BlockingIOError27 extra': ({'extra': 5}, "BlockingIOError(1, 'x', 3)"),
    'BlockingIOError27 dir': True,
    'KeyError30': {},
    'KeyError30 extra': ({'extra': 5}, 'KeyError(1)'),
    'KeyError30 dir': True,
    'ExceptionGroup33': {},
    'ExceptionGroup33 extra': ({'extra': 5}, "ExceptionGroup('m', [ValueError(1)])"),
    'ExceptionGroup33 dir': True,
    'copy': ('m', ('m', ('f', 1, 2, 't')), {'extra': 1}),
    'pickle': ('m', ('m', ('f', 1, 2, 't')), {'extra': 1}),
    'subclass': ({'y': 1}, 'n', 'n (f, line 1)'),
    'stored in the dict': (2, {'y': 1, 'z': 2}),
    'replaced': ('n', 1, 1, {'k': 1}),
    'absent': (False, None, 1),
    'cleared': ('n', {}),
    'deleted': None,
    'OSError subclass': ({'mine': 1}, 2, True, True),
    'a name another type has': {'name': 2, 'errno': 3, 'msg': 4},
    'note': {'name': 2, 'errno': 3, 'msg': 4, '__notes__': ['x']},
    'library': {'returncode': 1, 'cmd': 'c', 'output': None, 'stderr': None},
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
