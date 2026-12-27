"""sys.intern answers the canonical str for any str, above U+00FF included.

``asSymbol`` of a str with a character above U+00FF answers a
DoubleByteSymbol (a QuadByteSymbol above U+FFFF), which is not a Symbol, and
only Symbol understood the message sys.intern sends next: the program ended
with an uncatchable MessageNotUnderstood (#3389).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys

_TEXTS = ['spam eggs', 'caf\u00e9 au lait', '\u4e2d\u6587 text', '\U0001f600 x',
          'mixed \u00e9 \u4e2d \U0001f600']


def _fresh(text):
    return ''.join(list(text))


def check_answers_an_equal_str():
    out = []
    for t in _TEXTS:
        r = sys.intern(_fresh(t))
        out.append([r == t, type(r) is str, len(r) == len(t)])
    return out


def check_equal_strs_intern_to_one_object():
    return [sys.intern(_fresh(t)) is sys.intern(_fresh(t)) for t in _TEXTS]


def check_the_first_intern_answers_its_argument():
    out = []
    for i, t in enumerate(_TEXTS):
        s = _fresh(t + ' #%d' % i)
        out.append(sys.intern(s) is s)
    return out


def check_refusals_are_unchanged():
    def outcome(f):
        try:
            return f()
        except TypeError as e:
            return 'TypeError: %s' % e

    class S(str):
        pass
    return [outcome(lambda: sys.intern(b'x')), outcome(lambda: sys.intern(S('\u4e2d')))]


def _results():
    checks = {
        'answers_an_equal_str': check_answers_an_equal_str,
        'equal_strs_intern_to_one_object': check_equal_strs_intern_to_one_object,
        'the_first_intern_answers_its_argument': check_the_first_intern_answers_its_argument,
        'refusals_are_unchanged': check_refusals_are_unchanged,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'answers_an_equal_str': [[True, True, True], [True, True, True], [True, True, True], [True, True, True], [True, True, True]],
    'equal_strs_intern_to_one_object': [True, True, True, True, True],
    'the_first_intern_answers_its_argument': [True, True, True, True, True],
    'refusals_are_unchanged': ['TypeError: intern() argument must be str, not bytes', "TypeError: can't intern S"],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
