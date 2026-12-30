"""A weak reference calls any callable, and what the callback raises is reported.

A module-level function, a method, a partial or an object with __call__ used
never to be called.  An error goes to sys.unraisablehook, not to the code that
was running when the referent died.
"""
import functools
import gc
import re
import sys
import weakref


class Referent:
    pass


log = []


def note(ref):
    log.append(('function', ref() is None))


def fails(ref):
    raise ValueError('boom')


def takes_nothing():
    log.append('called')


class Watch:
    def method(self, ref):
        log.append(('method', type(self).__name__, ref() is None))

    def __call__(self, ref):
        log.append(('called', ref() is None))

    @classmethod
    def of_class(cls, ref):
        log.append(('classmethod', cls.__name__))

    @staticmethod
    def static(ref):
        log.append(('staticmethod', ref() is None))


def fire(*callbacks):
    """Drop one referent per callback: what was logged, and what reported."""
    reported = []
    hook = sys.unraisablehook
    sys.unraisablehook = lambda u: reported.append(
        (u.exc_type.__name__, str(u.exc_value),
         re.sub('0x[0-9a-f]+', '0x', u.err_msg), u.object))
    del log[:]
    try:
        referents = [Referent() for _ in callbacks]
        refs = [weakref.ref(r, c) for r, c in zip(referents, callbacks)]
        del referents
        gc.collect()
        dead = [r() is None for r in refs]
    finally:
        sys.unraisablehook = hook
    return dead, sorted(log), sorted(reported)


def nested():
    seen = []

    def inner(ref):
        seen.append(ref() is None)
    fire(inner)
    return seen


def appended():
    box = []
    fire(box.append)
    return len(box), box[0]() is None


def once():
    """A callback runs once, however often one collects."""
    referent = Referent()
    del log[:]
    ref = weakref.ref(referent, note)
    del referent
    gc.collect()
    gc.collect()
    return ref() is None, len(log)


def reference_gone_first():
    """The callback of a reference that is itself gone does not run."""
    referent = Referent()
    del log[:]
    ref = weakref.ref(referent, note)
    del ref
    gc.collect()
    del referent
    gc.collect()
    return log[:]


IGNORED = 'Exception ignored while calling weakref callback '
CHECKS = [
    ('function', lambda: fire(note), ([True], [('function', True)], [])),
    ('nested function', nested, [True]),
    ('lambda', lambda: fire(lambda ref: log.append('lambda')),
     ([True], ['lambda'], [])),
    ('bound method', lambda: fire(Watch().method),
     ([True], [('method', 'Watch', True)], [])),
    ('classmethod', lambda: fire(Watch.of_class),
     ([True], [('classmethod', 'Watch')], [])),
    ('staticmethod', lambda: fire(Watch.static),
     ([True], [('staticmethod', True)], [])),
    ('object with __call__', lambda: fire(Watch()),
     ([True], [('called', True)], [])),
    ('partial', lambda: fire(functools.partial(note)),
     ([True], [('function', True)], [])),
    ('method of a list', appended, (1, True)),
    ('once', once, (True, 1)),
    ('a function that raises', lambda: fire(fails),
     ([True], [], [('ValueError', 'boom',
                    IGNORED + '<function fails at 0x>', None)])),
    ('the others still run', lambda: fire(note, fails, note),
     ([True] * 3, [('function', True)] * 2,
      [('ValueError', 'boom', IGNORED + '<function fails at 0x>', None)])),
    ('not callable', lambda: fire(3),
     ([True], [], [('TypeError', "'int' object is not callable",
                    IGNORED + '3', None)])),
    ('wrong number of arguments', lambda: fire(takes_nothing),
     ([True], [], [('TypeError',
                    'takes_nothing() takes 0 positional arguments but 1 was given',
                    IGNORED + '<function takes_nothing at 0x>', None)])),
    ('the reference went first', reference_gone_first, []),
]


def _run(check):
    try:
        return check()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


RESULTS = {}
for _name, _check, _expected in CHECKS:
    _got = _run(_check)
    RESULTS[_name] = _got == _expected or 'got %r, expected %r' % (_got, _expected)


def mismatches():
    return ['%s: %s' % (n, r) for n, r in RESULTS.items() if r is not True]


if __name__ == '__main__':
    for name, result in RESULTS.items():
        if result is True:
            print('OK  ', name)
        else:
            print('FAIL', name, result)
