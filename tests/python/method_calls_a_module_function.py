"""A method's call of a function of its own module (#3551).

Such a call compiles as a direct send to the module, as it does in a
module-level def, when nothing else is bound to the name.  It must still see
everything a read of the global sees: a rebinding, a decorator's wrapper, a
deletion, a def whose statement has not run; and it must not take a class's
or a function's own name for the module's.

EXPECTED is CPython 3.14's output (--emit prints it).
"""

import sys
import traceback


def outcome(fn, *args, **kwargs):
    try:
        return fn(*args, **kwargs)
    except Exception as exc:
        return type(exc).__name__, str(exc)


def none():
    return 'none'


def two(a, b):
    return ('two', a, b)


def defaults(a, b=2, *rest, c=3, **more):
    return (a, b, rest, c, sorted(more.items()))


def rebound(x):
    return ('first', x)


def deleted():
    return 'here'


def wrap(fn):
    def wrapper(*args):
        return ('wrapped', fn(*args))
    return wrapper


@wrap
def decorated(x):
    return x


def shadowed():
    return 'module'


def in_class():
    return 'module'


def fails(x):
    raise ValueError(x)


def __private():
    return 'module private'


def recorder(log, tag):
    log.append(tag)
    return tag


def swap():
    global rebound
    rebound = lambda x: ('swapped', x)


def swap_len():
    globals()['len'] = lambda x: ('swapped', x)
    return 'ab'


def def_rebinds_in_an_argument():
    global rebound
    old = rebound
    try:
        return rebound(swap()), rebound(3)
    finally:
        rebound = old


class C:
    in_class_body = none()

    def in_class(self):
        return 'method'

    from_class_body = in_class(None)

    if True:
        def conditional(self, x=two(1, 2)):
            return x, two(3, 4)

    def calls(self):
        return [none(), two(1, 2), defaults(1), defaults(1, 5, 6, c=7, d=8),
                defaults(b=1, a=0), two(b=1, a=2), two(*[1, 2]), two(**{'a': 1, 'b': 2})]

    def wrong_count(self):
        return two(1)

    def wrong_keyword(self):
        return two(1, 2, z=3)

    def missing_default(self):
        return defaults()

    def rebound(self):
        return rebound(1)

    def deleted(self):
        return deleted()

    def decorated(self):
        return decorated(1)

    def late(self):
        return late(1)

    def names_the_module_function(self):
        return in_class()

    def parameter(self, shadowed):
        return shadowed()

    def local(self):
        shadowed = lambda: 'local'
        return shadowed()

    def nested(self):
        def inner():
            return two('in', 'ner')
        return inner(), (lambda: none())(), [two(i, i) for i in range(2)]

    def nested_def_shadows(self):
        def shadowed():
            return 'nested'
        return shadowed()

    def declared(self):
        global rebound
        return rebound(2)

    @staticmethod
    def static():
        return two('s', 't')

    @classmethod
    def klass(cls):
        return two('c', cls.__name__)

    @property
    def prop(self):
        return none()

    @property
    def settable(self):
        return self._settable

    @settable.setter
    def settable(self, value):
        self._settable = two(value, none())

    def generator(self):
        yield none()
        yield two(1, 2)

    def order(self):
        log = []
        two(recorder(log, 'a'), recorder(log, 'b'))
        return log

    def rebinds_in_an_argument(self):
        global rebound
        old = rebound
        try:
            return rebound(swap()), rebound(3)
        finally:
            rebound = old

    def shadows_a_builtin_in_an_argument(self):
        try:
            return len(swap_len()), len('abc')
        finally:
            del globals()['len']

    def trace(self):
        try:
            fails('boom')
        except ValueError as exc:
            return [(f.name, f.line) for f in traceback.extract_tb(exc.__traceback__)]

    def private(self):
        return __private()


ACTUAL = {}
c = C()
ACTUAL['the class body'] = (C.in_class_body, C.from_class_body)
ACTUAL['a conditional method'] = outcome(c.conditional)
for _name in ('calls', 'wrong_count', 'wrong_keyword', 'missing_default', 'decorated',
              'names_the_module_function', 'local', 'nested', 'nested_def_shadows', 'static',
              'klass', 'order', 'rebinds_in_an_argument',
              'shadows_a_builtin_in_an_argument', 'trace', 'private'):
    ACTUAL[_name] = outcome(getattr(c, _name))
ACTUAL['a def rebinds in an argument'] = outcome(def_rebinds_in_an_argument)
ACTUAL['parameter'] = outcome(c.parameter, lambda: 'argument')
ACTUAL['prop'] = c.prop
c.settable = 1
ACTUAL['settable'] = c.settable
ACTUAL['generator'] = list(c.generator())

ACTUAL['a def that has not run'] = outcome(c.late)


def late(x):
    return ('late', x)


ACTUAL['the def has run'] = outcome(c.late)

ACTUAL['before a rebinding'] = (c.rebound(), c.declared())
_first = rebound
rebound = lambda x: ('second', x)
ACTUAL['after a rebinding'] = (c.rebound(), c.declared())
rebound = 5
ACTUAL['rebound to an int'] = outcome(c.rebound)
rebound = _first
ACTUAL['bound back'] = c.rebound()

ACTUAL['before a deletion'] = outcome(c.deleted)
del deleted
ACTUAL['after a deletion'] = outcome(c.deleted)


def in_a_function():
    class Local:
        def call(self):
            return two('lo', 'cal'), none()
    return Local().call()


ACTUAL['a class in a function'] = outcome(in_a_function)

EXPECTED = {'the class body': ('none', 'method'),
 'a conditional method': (('two', 1, 2), ('two', 3, 4)),
 'calls': ['none',
           ('two', 1, 2),
           (1, 2, (), 3, []),
           (1, 5, (6,), 7, [('d', 8)]),
           (0, 1, (), 3, []),
           ('two', 2, 1),
           ('two', 1, 2),
           ('two', 1, 2)],
 'wrong_count': ('TypeError', "two() missing 1 required positional argument: 'b'"),
 'wrong_keyword': ('TypeError', "two() got an unexpected keyword argument 'z'"),
 'missing_default': ('TypeError', "defaults() missing 1 required positional argument: 'a'"),
 'decorated': ('wrapped', 1),
 'names_the_module_function': 'module',
 'local': 'local',
 'nested': (('two', 'in', 'ner'), 'none', [('two', 0, 0), ('two', 1, 1)]),
 'nested_def_shadows': 'nested',
 'static': ('two', 's', 't'),
 'klass': ('two', 'c', 'C'),
 'order': ['a', 'b'],
 'rebinds_in_an_argument': (('first', None), ('swapped', 3)),
 'shadows_a_builtin_in_an_argument': (2, ('swapped', 'abc')),
 'trace': [('trace', "fails('boom')"), ('fails', 'raise ValueError(x)')],
 'private': ('NameError', "name '_C__private' is not defined"),
 'a def rebinds in an argument': (('first', None), ('swapped', 3)),
 'parameter': 'argument',
 'prop': 'none',
 'settable': ('two', 1, 'none'),
 'generator': ['none', ('two', 1, 2)],
 'a def that has not run': ('NameError', "name 'late' is not defined"),
 'the def has run': ('late', 1),
 'before a rebinding': (('first', 1), ('first', 2)),
 'after a rebinding': (('second', 1), ('second', 2)),
 'rebound to an int': ('TypeError', "'int' object is not callable"),
 'bound back': ('first', 1),
 'before a deletion': 'here',
 'after a deletion': ('NameError', "name 'deleted' is not defined"),
 'a class in a function': (('two', 'lo', 'cal'), 'none')}

RESULTS = {}
for _name, _got in ACTUAL.items():
    _want = EXPECTED.get(_name, '<no expectation>')
    RESULTS[_name] = (_got == _want) or ('got: ' + ascii(_got) + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(ACTUAL, width=100, sort_dicts=False)
    else:
        for name, got in RESULTS.items():
            print('OK' if got is True else 'FAIL', name, '' if got is True else got)
