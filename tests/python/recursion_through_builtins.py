"""A runaway recursion that runs out of stack inside a builtin raises
RecursionError (#3834).

hasattr() answers False when the read fails, and float() raises ValueError when
the text does not parse.  Grail's handlers there caught the stack overflow too,
so the recursion got the default or the wrong error instead, or ran on until the
session ended.

Each function below calls one such operation on every level.  It is started a few
hundred levels short of the limit, at several depths, so that the stack runs out
in different places.  Every one has to raise RecursionError.  Which except clause
catches it is not checked: the VM can report one overflow twice, and the second
goes past the first clause (#2480).

Few depths, because an overflow on a stack as deep as SUnit's takes 0.3 s.
Verified by running this file with CPython.
"""
RESULTS = {}
DEPTHS = 4


class Has:
    def __getattr__(self, name):
        if name != 'x':
            raise AttributeError(name)
        return hasattr(self, 'x')


class Plain:
    """Its docstring."""
    y = 1

    def method(self):
        pass


def to_int(o):
    int('12')
    return to_int(o)


def to_float(o):
    float('1.5')
    return to_float(o)


def to_complex(o):
    complex('1')
    return to_complex(o)


def divide(o):
    1 / 2
    return divide(o)


def to_str(o):
    str('a')
    return to_str(o)


def docs(o):
    type(o).__doc__, o.__doc__, len.__doc__
    return docs(o)


def listing(o):
    dir(o)
    return listing(o)


def namespace(o):
    type(o).__dict__
    return namespace(o)


def output(o):
    print(end='')
    return output(o)


def view(o):
    memoryview(b'a')
    return view(o)


def method_repr(o):
    repr(o.method)
    return method_repr(o)


SHAPES = [
    ('hasattr', lambda: hasattr(Has(), 'x')),
    ('int', lambda: to_int(Plain())),
    ('float', lambda: to_float(Plain())),
    ('complex', lambda: to_complex(Plain())),
    ('divide', lambda: divide(Plain())),
    ('str', lambda: to_str(Plain())),
    ('docs', lambda: docs(Plain())),
    ('dir', lambda: listing(Plain())),
    ('class_dict', lambda: namespace(Plain())),
    ('print', lambda: output(Plain())),
    ('memoryview', lambda: view(Plain())),
    ('method_repr', lambda: method_repr(Plain())),
]


def outcome(op):
    try:
        got = op()
    except Exception as e:
        if isinstance(e, RecursionError):
            return 'RecursionError'
        return type(e).__name__ + ': ' + str(e)[:60]
    return 'answered ' + type(got).__name__


def deeper(n, op):
    return op() if n == 0 else deeper(n - 1, op)


def count(n, op):
    """How deep deeper() can go: the same recursion, with no end."""
    global deepest
    deepest = n
    return op() if n < 0 else count(n + 1, op)


deepest = 0
try:
    count(0, None)
except RecursionError:
    pass
START = max(deepest - 500, 0)


def run(shapes):
    """Every shape from each depth: one walk down does for them all."""
    got = {name: {} for name, op in shapes}

    def all_of_them():
        for name, op in shapes:
            try:
                answer = outcome(op)
            except RecursionError:
                answer = 'RecursionError'
            if answer != 'RecursionError':
                got[name][n] = answer

    for n in range(DEPTHS):
        deeper(START + n, all_of_them)
    for name in got:
        RESULTS[name] = got[name] == {} or ascii(got[name])[:200]


if __name__ != '__main__':
    run(SHAPES)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    import sys
    run([s for s in SHAPES if len(sys.argv) < 2 or s[0] in sys.argv[1:]])
    for _name, _got in RESULTS.items():
        print('OK' if _got is True else 'FAIL', _name, '' if _got is True else _got)
