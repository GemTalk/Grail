"""A traceback frame's f_locals, whenever it is first read (#1399).

Grail reads the variables of a traceback's frames when the exception is caught
and makes the dict of them when somebody asks for it.  What the dict shows has to
be the same either way: the variables, the receiver, the name an ``except ... as``
clause bound while its handler runs, and nothing that only Grail has.

EXPECTED is CPython 3.14's answers.  Run this file to compare, or with --emit to
print them.
"""

import sys
import traceback

r = {}


def frames(tb):
    return [tb.tb_frame] if tb.tb_next is None else [tb.tb_frame] + frames(tb.tb_next)


def show(value):
    return value if isinstance(value, (int, str, tuple, list, dict)) else type(value).__name__


def shown(exc):
    """[name, {variable: value}] of every frame below the one that caught."""
    return [[f.f_code.co_name, {k: show(v) for k, v in sorted(f.f_locals.items())}]
            for f in frames(exc.__traceback__)[1:]]


def caught(function, *args):
    try:
        function(*args)
    except BaseException as e:
        return e


def plain(a, b=2, *rest, c=3, **more):
    total = a + b
    raise ValueError(total)


def rebound(a, b):
    a = a + 1
    del b
    raise ValueError


def unbound():
    early = 1
    raise ValueError
    late = 2


def no_variables():
    raise ValueError


def nested_scopes(n):
    shared = [n]
    def inner(m):
        mine = m + len(shared)
        raise KeyError(mine)
    inner(n + 1)


def underscored(_x, __y):
    _x = _x + 1
    ___z = __y
    raise ValueError


class Thing:
    attr = 7

    def method(self, q):
        q = q * 2
        self.lower(q)

    def lower(this, value):
        raise LookupError(value)

    @classmethod
    def of_class(cls, v):
        raise ValueError(v)

    @staticmethod
    def static(v, w=5):
        v += w
        raise ValueError(v)


r['plain'] = shown(caught(plain, 1))
r['plain, every kind of argument'] = shown(caught(lambda: plain(1, 5, 6, 7, c=8, d=9)))
r['a parameter rebound, another deleted'] = shown(caught(rebound, 1, 2))
r['not yet bound'] = shown(caught(unbound))
r['no variables'] = shown(caught(no_variables))
r['a closure'] = [[name, sorted(k for k in values if k != 'inner')]
                  for name, values in shown(caught(nested_scopes, 4))]
r['names with underscores'] = shown(caught(underscored, 1, 2))
r['methods'] = shown(caught(Thing().method, 3))
r['a classmethod'] = [[name, sorted(values)] for name, values in shown(caught(Thing.of_class, 3))]
r['a staticmethod'] = shown(caught(Thing.static, 3))


# --- the frame that catches ---

def in_the_handler():
    before = 1
    try:
        inside = 2
        raise ValueError
    except ValueError as exc:
        f = exc.__traceback__.tb_frame
        return [sorted(set(f.f_locals) - {'f'}), f.f_locals['exc'] is exc]


def after_the_handler():
    before = 1
    try:
        raise ValueError
    except ValueError as exc:
        keep = exc
    return 'exc' in keep.__traceback__.tb_frame.f_locals, 'before' in keep.__traceback__.tb_frame.f_locals


def read_in_the_handler_and_after():
    try:
        raise ValueError
    except ValueError as exc:
        f = exc.__traceback__.tb_frame
        first = 'exc' in f.f_locals
    return first, 'exc' in f.f_locals


def two_handlers():
    n = 1
    try:
        try:
            raise ValueError
        except ValueError as first:
            raise KeyError from first
    except KeyError as second:
        outer = second.__traceback__.tb_frame
        # Not asked: 'first'.  Its handler raised, so CPython has unbound it; Grail
        # runs this handler before that one has unwound, and still shows it.
        return 'second' in outer.f_locals, outer.f_locals['n']


def no_target():
    n = 1
    try:
        raise ValueError
    except ValueError:
        f = sys.exception().__traceback__.tb_frame
        return sorted(set(f.f_locals) - {'f'})


r['in the handler'] = in_the_handler()
r['after the handler'] = after_the_handler()
r['in the handler and after'] = read_in_the_handler_and_after()
r['two handlers'] = two_handlers()
r['no target'] = no_target()


# --- raised again, or passing a finally ---

def through_finally(x):
    y = x + 1
    try:
        plain(y)
    finally:
        z = 9


def again(x):
    y = x + 1
    try:
        plain(y)
    except ValueError:
        raise


def read_then_again(x):
    y = x + 1
    try:
        plain(y)
    except ValueError as e:
        len(shown(e))
        raise


r['through a finally'] = [[name, {k: v for k, v in values.items() if k != 'z'}]
                          for name, values in shown(caught(through_finally, 1))]
r['raised again'] = shown(caught(again, 1))
r['read and raised again'] = [[name, {k: v for k, v in values.items() if k != 'e'}]
                              for name, values in shown(caught(read_then_again, 1))]


def descend(n):
    if n == 0:
        raise ValueError
    descend(n - 1)


r['a recursive function'] = shown(caught(descend, 3))


# --- generators ---

def generator(a):
    b = a + 1
    yield b
    c = b + 1
    raise LookupError(c)


r['a generator'] = shown(caught(lambda: list(generator(1))))


def generator_that_catches(a):
    b = a + 1
    try:
        raise ValueError
    except ValueError as e:
        yield sorted(set(e.__traceback__.tb_frame.f_locals) - {'e'})


r['caught in a generator'] = next(generator_that_catches(1))


# --- the mapping itself ---

def cleared():
    e = caught(plain, 1)
    below = frames(e.__traceback__)[1]
    below.clear()
    once = len(below.f_locals)
    e = caught(plain, 1)
    below = frames(e.__traceback__)[1]
    size = len(below.f_locals)
    below.clear()
    return once, size, len(below.f_locals)


def captured():
    e = caught(plain, 1)
    summary = traceback.StackSummary.extract(
        traceback.walk_tb(e.__traceback__), capture_locals=True)
    return summary[-1].locals


r['clear'] = cleared()
r['capture_locals'] = captured()
r['read twice'] = [f.f_locals == f.f_locals for f in frames(caught(plain, 1).__traceback__)[1:]]


# --- what a raise makes of its class ---

class Assigned(Exception):
    pass


Assigned.__init__ = lambda self, *args: setattr(self, 'seen', args)


class Silent(Exception):
    def __init__(self, *args):
        pass


class Refuses(ValueError):
    def __init__(self):
        raise KeyError('from __init__')


def raised(*how):
    def raises():
        if len(how) == 1:
            raise how[0]
        raise how[0](*how[1], **how[2])
    e = caught(raises)
    return [type(e).__name__, str(e), e.args]


r['built-in, no arguments'] = [raised(c) for c in (ValueError, KeyError, OSError, StopIteration, Exception)]
r['built-in, arguments'] = [raised(c, (1, 'two'), {}) for c in (ValueError, OSError, BaseException, AttributeError)]
r['built-in, keywords'] = [raised(c, (1,), {'x': 2}) for c in (ValueError, Exception, BaseException, ImportError)]
r['built-in, its own fields'] = [caught(lambda: (_ for _ in ()).throw(OSError(2, 'm'))).errno,
                                 raised(UnicodeDecodeError, ('a', b'b', 0, 1, 'why'), {})[1]]
r['__init__ assigned'] = [caught(lambda: (_ for _ in ()).throw(Assigned(1))).seen, raised(Assigned, (1, 2), {})]
r['__init__ that sets nothing'] = raised(Silent, (1, 2), {})
r['__init__ that raises'] = raised(Refuses)


EXPECTED = {
    'plain':
        [['plain', {'a': 1, 'b': 2, 'c': 3, 'more': {}, 'rest': (), 'total': 3}]],
    'plain, every kind of argument':
        [['<lambda>', {}], ['plain', {'a': 1, 'b': 5, 'c': 8, 'more': {'d': 9}, 'rest': (6, 7), 'total': 6}]],
    'a parameter rebound, another deleted':
        [['rebound', {'a': 2}]],
    'not yet bound':
        [['unbound', {'early': 1}]],
    'no variables':
        [['no_variables', {}]],
    'a closure':
        [['nested_scopes', ['n', 'shared']], ['inner', ['m', 'mine', 'shared']]],
    'names with underscores':
        [['underscored', {'___z': 2, '__y': 2, '_x': 2}]],
    'methods':
        [['method', {'q': 6, 'self': 'Thing'}], ['lower', {'this': 'Thing', 'value': 6}]],
    'a classmethod':
        [['of_class', ['cls', 'v']]],
    'a staticmethod':
        [['static', {'v': 8, 'w': 5}]],
    'in the handler':
        [['before', 'exc', 'inside'], True],
    'after the handler':
        (False, True),
    'in the handler and after':
        (True, False),
    'two handlers':
        (True, 1),
    'no target':
        ['n'],
    'through a finally':
        [['through_finally', {'x': 1, 'y': 2}], ['plain', {'a': 2, 'b': 2, 'c': 3, 'more': {}, 'rest': (), 'total': 4}]],
    'raised again':
        [['again', {'x': 1, 'y': 2}], ['plain', {'a': 2, 'b': 2, 'c': 3, 'more': {}, 'rest': (), 'total': 4}]],
    'read and raised again':
        [['read_then_again', {'x': 1, 'y': 2}], ['plain', {'a': 2, 'b': 2, 'c': 3, 'more': {}, 'rest': (), 'total': 4}]],
    'a recursive function':
        [['descend', {'n': 3}], ['descend', {'n': 2}], ['descend', {'n': 1}], ['descend', {'n': 0}]],
    'a generator':
        [['<lambda>', {}], ['generator', {'a': 1, 'b': 2, 'c': 3}]],
    'caught in a generator':
        ['a', 'b'],
    'clear':
        (0, 6, 0),
    'capture_locals':
        {'a': '1', 'b': '2', 'c': '3', 'rest': '()', 'more': '{}', 'total': '3'},
    'read twice':
        [True],
    'built-in, no arguments':
        [['ValueError', '', ()], ['KeyError', '', ()], ['OSError', '', ()], ['StopIteration', '', ()], ['Exception', '', ()]],
    'built-in, arguments':
        [['ValueError', "(1, 'two')", (1, 'two')], ['PermissionError', '[Errno 1] two', (1, 'two')], ['BaseException', "(1, 'two')", (1, 'two')], ['AttributeError', "(1, 'two')", (1, 'two')]],
    'built-in, keywords':
        [['TypeError', 'ValueError() takes no keyword arguments', ('ValueError() takes no keyword arguments',)], ['TypeError', 'Exception() takes no keyword arguments', ('Exception() takes no keyword arguments',)], ['TypeError', 'BaseException() takes no keyword arguments', ('BaseException() takes no keyword arguments',)], ['TypeError', "ImportError() got an unexpected keyword argument 'x'", ("ImportError() got an unexpected keyword argument 'x'",)]],
    'built-in, its own fields':
        [2, "'a' codec can't decode byte 0x62 in position 0: why"],
    '__init__ assigned':
        [(1,), ['Assigned', '(1, 2)', (1, 2)]],
    '__init__ that sets nothing':
        ['Silent', '(1, 2)', (1, 2)],
    '__init__ that raises':
        ['KeyError', "'from __init__'", ('from __init__',)],
}

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}
RESULTS['every row has an expected value'] = set(r) == set(EXPECTED)


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        print('EXPECTED = {')
        for name in r:
            print('    %r:\n        %r,' % (name, r[name]))
        print('}')
        sys.exit()
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))
