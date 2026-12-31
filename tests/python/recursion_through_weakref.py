"""A runaway recursion that makes a weak reference on every level (#3324).

Making one passes handlers that answered a default for whatever was raised, the
stack overflow included.  The recursion then ran on until the session ended, or
the object whose reference was being made was held for good, as in CPython's
test_exceptions test_recursion_error_cleanup.

Each check starts its recursion a few hundred levels short of the limit, where
catching it is cheap, at several depths, so that the stack runs out in different
places.  What it made is looked at back at the top, where gc.collect() has room.
Verified by running this file with CPython.
"""
import gc
import weakref

RESULTS = {}
ALIGNMENTS = 8


class C:
    pass


class Meta(type):
    pass


class WithMeta(metaclass=Meta):
    pass


def the_deepest_object_is_freed(make):
    """CPython's test_recursion_error_cleanup."""
    wr = None

    def inner():
        nonlocal wr
        c = make()
        wr = weakref.ref(c)
        inner()

    try:
        inner()
    except RecursionError:
        had = wr() is not None
    return lambda: (had, wr() is None)


def a_kept_reference(make):
    kept = []

    def inner(n):
        c = make()
        kept.append(weakref.ref(c))
        return inner(n + 1)

    try:
        inner(0)
    except RecursionError:
        pass
    return lambda: (len(kept) > 20, len([r for r in kept if r() is not None]))


def a_callback(make):
    died = []
    kept = []

    def inner(n):
        c = make()
        kept.append(weakref.ref(c, died.append))
        return inner(n + 1)

    try:
        inner(0)
    except RecursionError:
        pass
    return lambda: (len(kept) > 20, len(kept) - len(died))


def deeper(n, f, make):
    return f(make) if n == 0 else deeper(n - 1, f, make)


def count(n, f, make):
    """How deep deeper() can go: the same recursion, with no end."""
    global deepest
    deepest = n
    return f(make) if n < 0 else count(n + 1, f, make)


deepest = 0
try:
    count(0, None, None)
except RecursionError:
    pass
START = max(deepest - 500, 0)


def run(name, f, make, want):
    got = []
    for n in range(ALIGNMENTS):
        gc.collect()
        try:
            check = deeper(START + n, f, make)
            gc.collect()
            answer = check()
        except BaseException as e:
            answer = type(e).__name__ + ': ' + str(e)
        if answer != want:
            got.append((n, ascii(answer)[:120]))
    RESULTS[name] = got == [] or 'want ' + ascii(want) + ', but ' + ascii(got[:4])


run('deepest', the_deepest_object_is_freed, C, (True, True))
run('deepest_metaclass', the_deepest_object_is_freed, WithMeta, (True, True))
run('kept', a_kept_reference, C, (True, 0))
run('callback', a_callback, C, (True, 0))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
