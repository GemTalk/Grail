"""A nested scope's ``nonlocal self`` (or ``cls``) rebinds the method's receiver.

A method's first parameter is an ordinary local in CPython: a scope nested in
the method -- a method of a class defined in the method, a nested def, a class
body -- can declare it ``nonlocal`` and assign to it, and the method then reads
the new value.  Grail carries the receiver as Smalltalk ``self``, which cannot
be assigned; it switches to a temp only when the method's OWN body rebinds the
name, so a nested store wrote to ``self`` and the enclosing method did not
compile on either codegen arm (#2790).  A class body's own ``nonlocal self;
self = v`` then compiled but did nothing: the write was judged unassignable
because the receiver's temp is spelled ``___self___``, not ``self``.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def outcome(fn):
    try:
        return ('ok', fn())
    except Exception as e:
        return (type(e).__name__, str(e))


class Other:
    tag = 'other'

    def who(self):
        return 'Other.who'


class H:
    tag = 'h'

    @classmethod
    def classmethod_rebinds_cls(cls):
        class L:
            def set(self):
                nonlocal cls
                cls = 'reset'
        L().set()
        return cls

    def method_rebinds_self(self):
        class L:
            def set(s):
                nonlocal self
                self = 'reset'
        L().set()
        return self

    def reads_before_and_after(self):
        before = self.tag

        class L:
            def peek(s):
                return self.tag

            def set(s, v):
                nonlocal self
                self = v
        seen = L().peek()
        L().set(Other())
        return before, seen, self.tag, L().peek()

    def self_send_after_rebind(self):
        class L:
            def set(s):
                nonlocal self
                self = Other()
        first = self.who()
        L().set()
        return first, self.who(), type(self).__name__

    def who(self):
        return 'H.who'

    @classmethod
    def classmethod_constructs_rebound(cls):
        class L:
            def set(self):
                nonlocal cls
                cls = Other
        name = cls.__name__
        L().set()
        return name, cls.__name__, cls().tag

    def nested_def_rebinds_self(self):
        def inner():
            nonlocal self
            self = 'inner'
        before = self.tag
        inner()
        return before, self

    def class_body_rebinds_self(self):
        class L:
            nonlocal self
            self = 'class body'
        return self

    def class_body_reads_then_rebinds(self):
        class L:
            nonlocal self
            seen = type(self).__name__
            self = 'class body'
        return L.seen, self, 'self' in L.__dict__

    def two_levels_down(self):
        class L:
            def set(s):
                def deeper():
                    nonlocal self
                    self = 'deeper'
                deeper()
        L().set()
        return self

    def declared_but_only_read(self):
        class L:
            def get(s):
                nonlocal self
                return self.tag
        return L().get(), self.tag, self is not None

    def middle_def_binds_its_own(self):
        def g(self):
            def h():
                nonlocal self
                self = 'g rebound'
            h()
            return self
        return g('arg'), self.tag

    def rebinds_repeatedly(self):
        seen = []

        class L:
            def set(s, v):
                nonlocal self
                self = v

            def get(s):
                return self
        lo = L()
        for v in (1, 'two', None):
            lo.set(v)
            seen.append(lo.get())
            seen.append(self)
        return seen

    def closure_outlives_call(self):
        class L:
            def set(s, v):
                nonlocal self
                self = v

            def get(s):
                return self
        return L()


def _closure_outlives_call():
    lo = H().closure_outlives_call()
    first = type(lo.get()).__name__
    lo.set(42)
    return first, lo.get()


def _results():
    h = H()
    out = {}
    for name in ('classmethod_rebinds_cls', 'classmethod_constructs_rebound'):
        out[name] = outcome(getattr(H, name))
    for name in ('method_rebinds_self', 'reads_before_and_after',
                 'self_send_after_rebind', 'nested_def_rebinds_self',
                 'class_body_rebinds_self', 'class_body_reads_then_rebinds',
                 'two_levels_down',
                 'declared_but_only_read', 'middle_def_binds_its_own',
                 'rebinds_repeatedly'):
        out[name] = outcome(getattr(h, name))
    out['closure_outlives_call'] = outcome(_closure_outlives_call)
    return out


EXPECTED = {
    'classmethod_rebinds_cls': ('ok', 'reset'),
    'classmethod_constructs_rebound': ('ok', ('H', 'Other', 'other')),
    'method_rebinds_self': ('ok', 'reset'),
    'reads_before_and_after': ('ok', ('h', 'h', 'other', 'other')),
    'self_send_after_rebind': ('ok', ('H.who', 'Other.who', 'Other')),
    'nested_def_rebinds_self': ('ok', ('h', 'inner')),
    'class_body_rebinds_self': ('ok', 'class body'),
    'class_body_reads_then_rebinds': ('ok', ('H', 'class body', False)),
    'two_levels_down': ('ok', 'deeper'),
    'declared_but_only_read': ('ok', ('h', 'h', True)),
    'middle_def_binds_its_own': ('ok', ('g rebound', 'h')),
    'rebinds_repeatedly': ('ok', [1, 1, 'two', 'two', None, None]),
    'closure_outlives_call': ('ok', ('H', 42)),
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
