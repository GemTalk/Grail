"""A subclass's __init__ that calls the built-in one runs the BUILT-IN one.

``super().__init__()'' and ``Base.__init__(self, ...)'' from a subclass's own
__init__ came back to the subclass's __init__ for UnicodeError and
json.JSONDecoder: their no-argument and one-argument __init__ sent
``___init__:kw:'' to self, and a Python ``def __init__'' taking arguments
compiles to that selector too.  idna's IDNAError is the shape, and every raise
of one ended in RecursionError or a missing-argument TypeError.

Every built-in exception is asked, not only UnicodeError, so another one that
picks up the same self-send fails here.
"""

import builtins
import json

r = {}

FULL = {
    'UnicodeEncodeError': ('ascii', 'abc', 0, 1, 'why'),
    'UnicodeDecodeError': ('ascii', b'abc', 0, 1, 'why'),
    'UnicodeTranslateError': ('abc', 0, 1, 'why'),
}

BASES = [value for name, value in sorted(vars(builtins).items())
         if isinstance(value, type) and issubclass(value, BaseException)
         and name == value.__name__ and 'Group' not in name]


def shapes(base, args):
    """One instance per way a subclass spells the call, as (args, own state)."""

    class Positional(base):
        def __init__(self, label):
            super().__init__(*args)
            self.own = label

    class KeywordOnly(base):
        def __init__(self, label, *, kw=None):
            base.__init__(self, *args)
            self.own = (label, kw)

    class Star(base):
        def __init__(self, *a, **k):
            super().__init__(*args)
            self.own = (a, k)

    class Default(base):
        def __init__(self, label='x'):
            base.__init__(self, *args)
            self.own = label

    class Grandchild(Positional):
        def __init__(self):
            super().__init__('deep')

    built = [Positional(1), KeywordOnly(1, kw=2), Star(1, k=2), Default(), Grandchild()]
    return [(e.args, e.own) for e in built]


OWN = [1, (1, 2), ((1,), {'k': 2}), 'x', 'deep']


def wrong_exceptions():
    wrong = []
    for base in BASES:
        name = base.__name__
        if name in FULL:
            calls = [FULL[name]]
        elif issubclass(base, SyntaxError):
            calls = [(), ('m',)]        # its second argument must be a tuple
        else:
            calls = [(), ('m',), ('m', 2)]
        for args in calls:
            try:
                got = shapes(base, args)
            except Exception as e:
                got = type(e).__name__
            if got != [(args, own) for own in OWN]:
                wrong.append((name, args, got))
    return wrong


r['every_builtin_exception'] = wrong_exceptions()


class IDNAError(UnicodeError):
    """idna.core's own shape, with a subclass that adds nothing."""

    def __init__(self, label, reason):
        super().__init__('%s: %s' % (label, reason))
        self.label = label


class InvalidCodepoint(IDNAError):
    pass


def raised():
    try:
        raise InvalidCodepoint('ab', 'bad')
    except UnicodeError as e:
        return type(e).__name__, e.label, e.args, str(e)


r['an_idna_error_raises_and_is_caught'] = raised()


def fields():
    class Own(UnicodeEncodeError):
        def __init__(self, obj):
            super().__init__('ascii', obj, 1, 2, 'why')

    e = Own('a\xfc')
    return e.encoding, e.object, e.start, e.end, e.reason, str(e)


r['the_fields_are_still_set'] = fields()


def refused():
    class Own(UnicodeEncodeError):
        def __init__(self, obj):
            super().__init__(obj)

    try:
        return Own('x')
    except TypeError as e:
        return str(e)


r['the_arguments_are_still_checked'] = refused()


def decoders():
    class Star(json.JSONDecoder):
        def __init__(self, *a, **k):
            super().__init__()
            self.own = (a, k)

    class Positional(json.JSONDecoder):
        def __init__(self, label):
            json.JSONDecoder.__init__(self)
            self.own = label

    class Hook(json.JSONDecoder):
        def __init__(self, *a, **k):
            super().__init__(object_hook=sorted, *a, **k)

    return (Star(1, k=2).own, Star().decode('[1]'), Positional('q').own,
            Positional('q').strict, Hook().decode('{"b": 1, "a": 2}'),
            json.loads('[1.5]', cls=Star))


r['a_json_decoder_subclass'] = decoders()

EXPECTED = {
    'every_builtin_exception': [],
    'an_idna_error_raises_and_is_caught': ('InvalidCodepoint', 'ab', ('ab: bad',), 'ab: bad'),
    'the_fields_are_still_set': (
        'ascii', 'a\xfc', 1, 2, 'why',
        "'ascii' codec can't encode character '\\xfc' in position 1: why"),
    'the_arguments_are_still_checked': 'function takes exactly 5 arguments (1 given)',
    'a_json_decoder_subclass': (((1,), {'k': 2}), [1], 'q', True, ['a', 'b'], [1.5]),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-44s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
