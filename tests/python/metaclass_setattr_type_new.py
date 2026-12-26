"""type.__new__ builds a class without calling its metaclass's __setattr__.

CPython's ``type.__new__`` copies the namespace into the new class's dict;
no ``__setattr__`` and no metaclass property setter runs.  Grail built the
class from the class body first and then replayed, through the ordinary
attribute store, every name the metaclass's ``__new__`` added and
``__qualname__``, so a metaclass ``__setattr__`` saw those stores: one that
transforms values corrupted them, and one that refuses blocked the class
(#3180).  An assignment made AFTER the class exists still goes through it.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def recorded_during_build():
    seen = []

    class Meta(type):
        def __new__(mcls, name, bases, ns):
            ns['added'] = 'x'
            return super().__new__(mcls, name, bases, ns)

        def __setattr__(cls, name, value):
            seen.append(name)
            super().__setattr__(name, value)

    class C(metaclass=Meta):
        y = 1
    return [seen, C.added, C.y, C.__qualname__]


def transforming_setattr():
    class Upper(type):
        def __new__(mcls, name, bases, ns):
            ns['added'] = 'x'
            return super().__new__(mcls, name, bases, ns)

        def __setattr__(cls, name, value):
            if isinstance(value, str):
                value = value.upper()
            super().__setattr__(name, value)

    class c(metaclass=Upper):
        pass
    return [c.added, c.__qualname__, c.__name__]


def refusing_setattr():
    class Frozen(type):
        def __new__(mcls, name, bases, ns):
            ns['added'] = 1
            return super().__new__(mcls, name, bases, ns)

        def __setattr__(cls, name, value):
            raise AttributeError('read-only class: ' + name)

    try:
        class C(metaclass=Frozen):
            y = 2
    except AttributeError as e:
        return 'raised ' + str(e)
    try:
        C.z = 3
    except AttributeError as e:
        later = str(e)
    else:
        later = None
    return [C.added, C.y, later]


def later_assignment_still_hooked():
    seen = []

    class Meta(type):
        def __setattr__(cls, name, value):
            seen.append((name, value))
            super().__setattr__(name, value)

    class C(metaclass=Meta):
        pass
    C.later = 5
    return [seen, C.later]


def metaclass_property_setter_not_called():
    calls = []

    class Meta(type):
        def __new__(mcls, name, bases, ns):
            ns['_hidden'] = 'from new'
            return super().__new__(mcls, name, bases, ns)

        @property
        def _hidden(cls):
            return 'property'

        @_hidden.setter
        def _hidden(cls, value):
            calls.append(value)

    class C(metaclass=Meta):
        pass
    return [calls, C.__dict__.get('_hidden')]


def three_argument_call_not_hooked():
    seen = []

    class Meta(type):
        def __setattr__(cls, name, value):
            seen.append(name)
            super().__setattr__(name, value)

    C = Meta('C', (), {'a': 1, '__qualname__': 'Outer.C'})
    return [seen, C.a, C.__qualname__]


def three_argument_call_over_a_metaclass_base():
    # The metaclass is recorded on the base, so the new class inherits it:
    # a store into the class built here used to reach the hook.
    seen = []

    class Meta(type):
        def __setattr__(cls, name, value):
            seen.append(name)
            super().__setattr__(name, value)

    class Base(metaclass=Meta):
        pass

    class Upper(type):
        def __setattr__(cls, name, value):
            if isinstance(value, str):
                value = value.upper()
            super().__setattr__(name, value)

    class UpperBase(metaclass=Upper):
        pass

    del seen[:]
    C = Meta('C', (Base,), {'a': 1, '__qualname__': 'Outer.C'})
    D = type('D', (Base,), {'b': 2})
    E = Upper('E', (UpperBase,), {'s': 'low'})
    return [seen, C.a, C.__qualname__, D.b, type(D).__name__, E.s]


def _results():
    out = {}
    checks = {
        'recorded_during_build': recorded_during_build,
        'transforming_setattr': transforming_setattr,
        'refusing_setattr': refusing_setattr,
        'later_assignment_still_hooked': later_assignment_still_hooked,
        'metaclass_property_setter_not_called': metaclass_property_setter_not_called,
        'three_argument_call_not_hooked': three_argument_call_not_hooked,
        'three_argument_call_over_a_metaclass_base':
            three_argument_call_over_a_metaclass_base,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'recorded_during_build': [[], 'x', 1, 'recorded_during_build.<locals>.C'],
    'transforming_setattr': ['x', 'transforming_setattr.<locals>.c', 'c'],
    'refusing_setattr': [1, 2, 'read-only class: z'],
    'later_assignment_still_hooked': [[('later', 5)], 5],
    'metaclass_property_setter_not_called': [[], 'from new'],
    'three_argument_call_not_hooked': [[], 1, 'Outer.C'],
    'three_argument_call_over_a_metaclass_base':
        [[], 1, 'Outer.C', 2, 'Meta', 'low'],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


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
