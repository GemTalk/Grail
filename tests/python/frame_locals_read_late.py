"""f_locals of a frame that sys._getframe() answered, read late (#3276).

A walk of the stack no longer makes the dict of every frame's variables: the
first read of f_locals makes it.  These read it after the function returned,
after other walks, for outer frames, and more than once.

f_globals finds the frame's module by its file and remembers it, so the last
check replaces that module in sys.modules, takes it out, and imports it again.
"""
import os
import sys
import tempfile
import types


def names(frame):
    return sorted(k for k in frame.f_locals if not k.startswith('__'))


def plain(a, b=2, *args, k=3, **kw):
    total = a + b
    return sys._getframe()


def read_after_return():
    f = plain(1, 5, 6, k=7, z=8)
    return [f.f_locals[n] for n in ('a', 'b', 'args', 'k', 'kw', 'total')], names(f)


def outer_frames_after_return():
    def inner(x):
        y = x + 1
        return sys._getframe()

    def middle(p):
        q = p * 2
        return inner(q)
    f = middle(4)
    return dict(f.f_locals), names(f.f_back), f.f_back.f_locals['q']


class C:
    def __init__(self):
        self.tag = 'c'

    def m(self, v):
        w = v
        return sys._getframe()

    @classmethod
    def cm(cls, v):
        return sys._getframe()

    @staticmethod
    def sm(v):
        return sys._getframe()

    def rebinds(self, v):
        v = v + 1
        return sys._getframe()


def methods():
    c = C()
    f, g, h, r = c.m(1), C.cm(2), C.sm(3), c.rebinds(4)
    return [names(f), f.f_locals['self'] is c, names(g), g.f_locals['cls'] is C,
            dict(h.f_locals), names(r), r.f_locals['v']]


def second_read():
    f = plain(1)
    first = dict(f.f_locals)
    for _ in range(3):
        sys._getframe()
    return first == dict(f.f_locals), first['total']


def second_read_frame():
    """Not a check: StackFrameIdentityTestCase reads the frame it answers."""
    local = 1
    f = plain(1)
    return f


def after_other_calls():
    f = plain(1)
    g = plain(10)
    def deeper(n):
        return n and deeper(n - 1)
    deeper(5)
    return g.f_locals['a'], g.f_locals['total']


def running_frame_stays_live():
    f = sys._getframe()
    before = 'late' in f.f_locals
    late = 1
    return before, 'late' in f.f_locals, f.f_locals['late']


def unbound_names_are_left_out():
    f = sys._getframe()
    seen = names(f)
    if seen is None:
        never = 1
    after = 2
    return seen, names(f)


def no_variables():
    return sys._getframe()


def empty():
    f = no_variables()
    return dict(f.f_locals), f.f_locals == {}


def recursive(n):
    here = n * 10
    if n == 0:
        return sys._getframe()
    return recursive(n - 1)


def each_level():
    f, out = recursive(3), []
    while f.f_code.co_name == 'recursive':
        out.append((f.f_locals['n'], f.f_locals['here']))
        f = f.f_back
    return out


def in_a_generator():
    def gen(a):
        b = a + 1
        yield sys._getframe()
        b = 0
    it = gen(3)
    f = next(it)
    return dict(f.f_locals)


def handler_name():
    try:
        raise ValueError('v')
    except ValueError as e:
        f = sys._getframe()
        bound = 'e' in f.f_locals
    return bound, 'e' in f.f_locals


def globals_of_a_replaced_module():
    name, out = 'frame_locals_read_late_other', []
    with tempfile.TemporaryDirectory() as d:
        with open(os.path.join(d, name + '.py'), 'w') as f:
            f.write('import sys\nmark = 1\ndef f():\n    return sys._getframe()\n')
        sys.path.insert(0, d)
        try:
            first = __import__(name)
            out.append(first.f().f_globals['mark'])
            first.mark = 2
            out.append(first.f().f_globals['mark'])
            sys.modules[name] = types.ModuleType(name)
            out.append(first.f().f_globals['mark'])
            del sys.modules[name]
            out.append(first.f().f_globals['mark'])
            second = __import__(name)
            second.mark = 3
            out.append(second.f().f_globals['mark'])
            out.append(second.f().f_globals['__name__'] == name)
        finally:
            sys.path.remove(d)
            sys.modules.pop(name, None)
    return out


r = {}
for fn in (read_after_return, outer_frames_after_return, methods, second_read,
           after_other_calls, running_frame_stays_live, unbound_names_are_left_out,
           empty, each_level, in_a_generator, handler_name,
           globals_of_a_replaced_module):
    try:
        r[fn.__name__] = fn()
    except Exception as e:
        r[fn.__name__] = '%s: %s' % (type(e).__name__, e)
r['module_frame_is_its_globals'] = sys._getframe().f_locals is globals() or \
    sys._getframe().f_locals == globals()
r['in_a_module_comprehension'] = [
    sorted(sys._getframe().f_locals) for zed in [1]][0]

EXPECTED = {
    'read_after_return': ([1, 5, (6,), 7, {'z': 8}, 6], ['a', 'args', 'b', 'k', 'kw', 'total']),
    'outer_frames_after_return': ({'x': 8, 'y': 9}, ['inner', 'p', 'q'], 8),
    'methods': [['self', 'v', 'w'], True, ['cls', 'v'], True, {'v': 3}, ['self', 'v'], 5],
    'second_read': (True, 3),
    'after_other_calls': (10, 12),
    'running_frame_stays_live': (False, True, 1),
    'unbound_names_are_left_out': (['f'], ['after', 'f', 'seen']),
    'empty': ({}, True),
    'each_level': [(0, 0), (1, 10), (2, 20), (3, 30)],
    'in_a_generator': {'a': 3, 'b': 4},
    'handler_name': (True, False),
    'globals_of_a_replaced_module': [1, 2, 2, 2, 3, True],
    'module_frame_is_its_globals': True,
    'in_a_module_comprehension': ['zed'],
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
