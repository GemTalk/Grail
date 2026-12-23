"""A built-in type has no attribute ``new`` (#2748).

A built-in takes a class call through its class-side varargs entry
``_new:kw:``, which is also how a Python ``new`` method is spelled.  So every
built-in answered ``new``: ``(1234).new`` was a handle on int(),
``hasattr(1, 'new')`` was True, and hmac.digest(key, msg, 1234), which CPython
refuses with AttributeError, ran int(b'') and raised ValueError (test_hmac's
last failure, test_hmac_digest_digestmod_parameter).

The rows below the built-ins check what must still work: a ``new`` that a
Python class defines in any form, a module's ``new`` function, __getattr__,
and the class calls that go through ``_new:kw:``.

EXPECTED is CPython 3.14's output, printed by ``--emit``; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import hashlib
import hmac
import random
import sys

r = {}


def outcome(f):
    try:
        v = f()
        return ('ok', v if isinstance(v, (int, str, tuple, bool)) else type(v).__name__)
    except Exception as e:
        return (type(e).__name__, str(e))


r['(1234).new'] = outcome(lambda: (1234).new)
r['int.new'] = outcome(lambda: int.new)
r['(1.5).new'] = outcome(lambda: (1.5).new)
r["'x'.new"] = outcome(lambda: 'x'.new)
r["b'x'.new"] = outcome(lambda: b'x'.new)
r['[].new'] = outcome(lambda: [].new)
r['dict.new'] = outcome(lambda: dict.new)
r['().new'] = outcome(lambda: ().new)
r['type.new'] = outcome(lambda: type.new)
r['type(None).new'] = outcome(lambda: type(None).new)
r['random.Random.new'] = outcome(lambda: random.Random.new)
r['hasattr of int, int, str'] = (hasattr(1, 'new'), hasattr(int, 'new'), hasattr('s', 'new'))
r['getattr with a default'] = (getattr(int, 'new', 'missing'), getattr(5, 'new', 'missing'))
r["'new' in dir(int)"] = 'new' in dir(int)
r['hmac.digest with an int digestmod'] = outcome(lambda: hmac.digest(b'key', b'msg', 1234))


class WithClassmethod:
    @classmethod
    def new(cls, *args):
        return (cls.__name__, args)


r['a @classmethod new, off the class and an instance'] = (
    WithClassmethod.new(1), WithClassmethod().new(2))


class IntWithClassmethod(int):
    @classmethod
    def new(cls, v):
        return cls(v)


r['an int subclass @classmethod new'] = (
    IntWithClassmethod.new(5), type(IntWithClassmethod.new(5)).__name__,
    IntWithClassmethod(3).new(4))


class PlainInt(int):
    pass


r['an int subclass without one'] = (
    outcome(lambda: PlainInt(3).new), outcome(lambda: PlainInt.new))


class DictWithDef(dict):
    def new(self):
        return 'DictWithDef.new'


r['a dict subclass def new'] = DictWithDef().new()


class WithStaticmethod:
    @staticmethod
    def new(x):
        return ('static', x)


r['a @staticmethod new'] = (WithStaticmethod.new(1), WithStaticmethod().new(2))


class StrWithAttr(str):
    new = 7


r['a class attribute new on a str subclass'] = (StrWithAttr.new, StrWithAttr('a').new)


class WithGetattr:
    def __getattr__(self, name):
        return 'getattr:' + name


r['__getattr__ serves new'] = WithGetattr().new
r['module new functions'] = (callable(hmac.new), callable(hashlib.new),
                             hmac.new(b'k', b'm', 'sha256').hexdigest()[:16])
r['class calls through the varargs entry'] = (
    int(*['12']), sorted(dict(*[[('a', 1)]], b=2).items()), str(*[5]), tuple(*[[1, 2]]))


EXPECTED = {
    "'new' in dir(int)": False,
    "'x'.new": ('AttributeError', "'str' object has no attribute 'new'"),
    '(1.5).new': ('AttributeError', "'float' object has no attribute 'new'"),
    '(1234).new': ('AttributeError', "'int' object has no attribute 'new'"),
    '().new': ('AttributeError', "'tuple' object has no attribute 'new'"),
    '[].new': ('AttributeError', "'list' object has no attribute 'new'"),
    '__getattr__ serves new': 'getattr:new',
    'a @classmethod new, off the class and an instance': (('WithClassmethod', (1,)), ('WithClassmethod', (2,))),
    'a @staticmethod new': (('static', 1), ('static', 2)),
    'a class attribute new on a str subclass': (7, 7),
    'a dict subclass def new': 'DictWithDef.new',
    'an int subclass @classmethod new': (5, 'IntWithClassmethod', 4),
    'an int subclass without one': (('AttributeError', "'PlainInt' object has no attribute 'new'"), ('AttributeError', "type object 'PlainInt' has no attribute 'new'")),
    "b'x'.new": ('AttributeError', "'bytes' object has no attribute 'new'"),
    'class calls through the varargs entry': (12, [('a', 1), ('b', 2)], '5', (1, 2)),
    'dict.new': ('AttributeError', "type object 'dict' has no attribute 'new'"),
    'getattr with a default': ('missing', 'missing'),
    'hasattr of int, int, str': (False, False, False),
    'hmac.digest with an int digestmod': ('AttributeError', "'int' object has no attribute 'new'"),
    'int.new': ('AttributeError', "type object 'int' has no attribute 'new'"),
    'module new functions': (True, True, 'b60090e3052297ae'),
    'random.Random.new': ('AttributeError', "type object 'Random' has no attribute 'new'"),
    'type(None).new': ('AttributeError', "type object 'NoneType' has no attribute 'new'"),
    'type.new': ('AttributeError', "type object 'type' has no attribute 'new'"),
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
