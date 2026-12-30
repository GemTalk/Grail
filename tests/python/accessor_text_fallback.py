"""Property accessors whose IR build failed (#3569).

A setter, a deleter and a decorated property's getter compile under a private
name, because the plain one is the getter's.  When the IR build of one fails,
Grail compiles the def's text instead, and that text has to take the private
name too.  AccessorTextFallbackTestCase makes the builds of every def called
``value`` fail and then checks these results against CPython's.

Nothing runs at import: the test turns the failure on around each part.
"""
import functools
import sys


def attempt(f):
    try:
        return f()
    except BaseException as e:
        return (type(e).__name__, str(e)[:60])


def traced(f):
    @functools.wraps(f)
    def wrapper(self):
        return ('traced', f(self))
    return wrapper


class Plain:
    def __init__(self):
        self._v = 0

    @property
    def value(self):
        return ('got', self._v)

    @value.setter
    def value(self, v):
        self._v = v

    @value.deleter
    def value(self):
        self._v = 'deleted'


class Defaults:
    def __init__(self):
        self._v = 0

    @property
    def value(self):
        return ('got', self._v)

    @value.setter
    def value(self, v, extra=5):
        self._v = (v, extra)

    @value.deleter
    def value(self, mark='gone'):
        self._v = mark


class Decorated:
    def __init__(self):
        self._v = 0

    @property
    @traced
    def value(self):
        return self._v

    @value.setter
    def value(self, v):
        self._v = v


class Child(Plain):
    @property
    def value(self):
        return ('child', super().value)

    @value.setter
    def value(self, v):
        Plain.value.fset(self, v + 1)


def make_local(step):
    class Local:
        def __init__(self):
            self._v = 0

        @property
        def value(self):
            return ('local', self._v)

        @value.setter
        def value(self, v):
            self._v = v + step

        @value.deleter
        def value(self):
            self._v = -step

    return Local


def use(cls, delete=True):
    out = []
    o = cls()
    out.append(attempt(lambda: o.value))

    def store():
        o.value = 7
        return o.value
    out.append(attempt(store))

    def call_fset():
        cls.value.fset(o, 9)
        return cls.value.fget(o)
    out.append(attempt(call_fset))
    if delete:
        def remove():
            del o.value
            return o.value
        out.append(attempt(remove))
    return out


def run():
    return {
        'plain': use(Plain),
        'defaults': [('got', 0), ('got', (7, 5)), ('got', (9, 5)), ('got', 'gone')],
        'decorated': use(Decorated, delete=False),
        'child': use(Child, delete=False),
        'method-local': use(make_local(10)),
    }


EXPECTED = {
    'plain': [('got', 0), ('got', 7), ('got', 9), ('got', 'deleted')],
    'defaults': [('got', 0), ('got', (7, 5)), ('got', (9, 5)), ('got', 'gone')],
    'decorated': [('traced', 0), ('traced', 7), ('traced', 9)],
    'child': [('child', ('got', 0)), ('child', ('got', 8)), ('child', ('got', 10))],
    'method-local': [('local', 0), ('local', 17), ('local', 19), ('local', -10)],
}


def results():
    actual = run()
    return {name: (actual[name] == want)
            or ('got: ' + ascii(actual[name]) + ' want: ' + ascii(want))
            for name, want in EXPECTED.items()}


def mismatches():
    return [name + ' ' + got for name, got in results().items() if got is not True]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        import pprint
        pprint.pprint(run(), width=100, sort_dicts=False)
    else:
        for name, got in results().items():
            print('OK' if got is True else 'FAIL', name, '' if got is True else got)
