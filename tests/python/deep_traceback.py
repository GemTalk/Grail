"""The traceback of an exception raised deep in a recursion (issue #3902).

Each row is the traceback's length and its outermost and innermost names, for a
chain of calls deep enough that Grail's copy of the stack is a large object.
Beyond that point a frame that has a block was dropped or misnamed.

A script run by ./grail cannot recurse this deep through a ``try'': SUnit's
sessions have a larger stack.

Run with --emit to print EXPECTED from CPython.
"""
import sys
import traceback

DEPTH = 900
r = {}


def plain(k):
    if k:
        return plain(k - 1)
    raise ValueError('deep')


def with_try(k):
    try:
        if k:
            return with_try(k - 1)
        raise ValueError('deep')
    except TypeError:
        return None


def with_finally(k):
    if k:
        return with_finally(k - 1)
    try:
        raise ValueError('deep')
    finally:
        k = None


def with_loop(k):
    for i in [k]:
        if i:
            with_loop(i - 1)
        else:
            raise ValueError('deep')


def frames_of(tb):
    out = []
    while tb is not None:
        out.append((tb.tb_frame.f_code.co_name, tb.tb_lineno))
        tb = tb.tb_next
    return out


def shape(frames):
    return [len(frames), frames[:3], frames[-2:]]


def caught_in_a_def(f, n=DEPTH):
    try:
        f(n)
    except ValueError as e:
        return shape(frames_of(e.__traceback__))


def caller_with_a_block(f):
    try:
        f(DEPTH)
    except TypeError:
        pass


def caller_of_a_nested_def():
    def inner():
        try:
            plain(DEPTH)
        except TypeError:
            pass
    inner()


class K:
    def __private(self):
        try:
            plain(DEPTH)
        except TypeError:
            pass

    def method(self):
        self.__private()


def generator():
    try:
        plain(DEPTH)
    except TypeError:
        pass
    yield


def reraiser(k):
    try:
        if k:
            reraiser(k - 1)
        else:
            plain(DEPTH - 200)
    except ValueError:
        raise


def live(k):
    if k:
        return live(k - 1)
    names = []
    f = sys._getframe()
    while f is not None and f.f_code.co_name != 'live_from_a_block':
        names.append(f.f_code.co_name)
        f = f.f_back
    return [len(names), names[0], names[-1], f is not None and f.f_code.co_name]


def live_from_a_block():
    try:
        return live(DEPTH)
    except TypeError:
        pass


for depth in (600, 700, DEPTH):
    for fn in (plain, with_try, with_loop):
        r['%s %d, caught in a def' % (fn.__name__, depth)] = caught_in_a_def(fn, depth)
    try:
        plain(depth)
    except ValueError as e:
        r['plain %d, caught in the module' % depth] = shape(frames_of(e.__traceback__))
r['finally, caught in a def'] = caught_in_a_def(with_finally)

for label, call in (
        ('a caller with a block', lambda: caller_with_a_block(plain)),
        ('a caller of a nested def', caller_of_a_nested_def),
        ('a private method', K().method),
        ('a generator', lambda: next(generator())),
        ('re-raised on the way', lambda: reraiser(50))):
    try:
        call()
    except ValueError as e:
        r[label] = shape(frames_of(e.__traceback__))
        r[label + ', extract_tb'] = len(traceback.extract_tb(e.__traceback__))

try:
    plain(DEPTH)
except ValueError as e:
    lines = traceback.format_exception(e)
    r['printed'] = [line.rpartition(', line ')[2] for line in (lines[1], lines[-2], lines[-1])]

r['the live stack'] = live_from_a_block()

EXPECTED = {
    'plain 600, caught in a def': [602, [('caught_in_a_def', 65), ('plain', 21), ('plain', 21)], [('plain', 21), ('plain', 22)]],
    'with_try 600, caught in a def': [602, [('caught_in_a_def', 65), ('with_try', 28), ('with_try', 28)], [('with_try', 28), ('with_try', 29)]],
    'with_loop 600, caught in a def': [602, [('caught_in_a_def', 65), ('with_loop', 46), ('with_loop', 46)], [('with_loop', 46), ('with_loop', 48)]],
    'plain 600, caught in the module': [602, [('<module>', 137), ('plain', 21), ('plain', 21)], [('plain', 21), ('plain', 22)]],
    'plain 700, caught in a def': [702, [('caught_in_a_def', 65), ('plain', 21), ('plain', 21)], [('plain', 21), ('plain', 22)]],
    'with_try 700, caught in a def': [702, [('caught_in_a_def', 65), ('with_try', 28), ('with_try', 28)], [('with_try', 28), ('with_try', 29)]],
    'with_loop 700, caught in a def': [702, [('caught_in_a_def', 65), ('with_loop', 46), ('with_loop', 46)], [('with_loop', 46), ('with_loop', 48)]],
    'plain 700, caught in the module': [702, [('<module>', 137), ('plain', 21), ('plain', 21)], [('plain', 21), ('plain', 22)]],
    'plain 900, caught in a def': [902, [('caught_in_a_def', 65), ('plain', 21), ('plain', 21)], [('plain', 21), ('plain', 22)]],
    'with_try 900, caught in a def': [902, [('caught_in_a_def', 65), ('with_try', 28), ('with_try', 28)], [('with_try', 28), ('with_try', 29)]],
    'with_loop 900, caught in a def': [902, [('caught_in_a_def', 65), ('with_loop', 46), ('with_loop', 46)], [('with_loop', 46), ('with_loop', 48)]],
    'plain 900, caught in the module': [902, [('<module>', 137), ('plain', 21), ('plain', 21)], [('plain', 21), ('plain', 22)]],
    'finally, caught in a def': [902, [('caught_in_a_def', 65), ('with_finally', 36), ('with_finally', 36)], [('with_finally', 36), ('with_finally', 38)]],
    'a caller with a block': [904, [('<module>', 149), ('<lambda>', 143), ('caller_with_a_block', 72)], [('plain', 21), ('plain', 22)]],
    'a caller with a block, extract_tb': 904,
    'a caller of a nested def': [904, [('<module>', 149), ('caller_of_a_nested_def', 83), ('inner', 80)], [('plain', 21), ('plain', 22)]],
    'a caller of a nested def, extract_tb': 904,
    'a private method': [904, [('<module>', 149), ('method', 94), ('__private', 89)], [('plain', 21), ('plain', 22)]],
    'a private method, extract_tb': 904,
    'a generator': [904, [('<module>', 149), ('<lambda>', 146), ('generator', 99)], [('plain', 21), ('plain', 22)]],
    'a generator, extract_tb': 904,
    're-raised on the way': [754, [('<module>', 149), ('<lambda>', 147), ('reraiser', 108)], [('plain', 21), ('plain', 22)]],
    're-raised on the way, extract_tb': 754,
    'printed': ['155, in <module>\n    plain(DEPTH)\n    ~~~~~^^^^^^^\n', "22, in plain\n    raise ValueError('deep')\n", 'ValueError: deep\n'],
    'the live stack': [901, 'live', 'live', 'live_from_a_block'],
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
        print('%-4s %s: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
