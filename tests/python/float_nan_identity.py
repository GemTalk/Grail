"""A float operation that makes a NaN or an infinity makes a new float (#3302).

float('nan') used to answer the kernel's one shared NaN, the same object as
math.nan.  A NaN is unequal even to itself, so only identity makes two
references to one NaN compare equal, and with every NaN the same object
``[float('nan')] == [float('nan')]'' was True and
``{float('nan'), float('nan')}'' had one element.  float.fromhex, divmod,
math's hypot, dist, nextafter, fma, exp2, expm1, lgamma, log1p and ulp, and
complex abs and division did the same with NaN or infinity results.

math.nan, math.inf, cmath.nan and json's NaN stay single objects, as they are
in CPython.

EXPECTED is CPython 3.14's output, printed by ``--emit''; mismatches() is what
the Smalltalk test case asserts is empty.
"""

import cmath
import json
import math
import sys

r = {}


def err(thunk):
    try:
        return thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def nan():
    return float('nan')


def pair_is(thunk):
    """Whether the two results of thunk() are one object."""
    def run():
        a, b = thunk()
        return a is b
    return err(run)


# ---- float() and float.fromhex make a new object
r["float('nan') is float('nan')"] = err(lambda: float('nan') is float('nan'))
r["float('-nan') is float('-nan')"] = err(lambda: float('-nan') is float('-nan'))
r["float('NaN') is float('nan')"] = err(lambda: float('NaN') is float('nan'))
r["float('inf') is float('inf')"] = err(lambda: float('inf') is float('inf'))
r["float('-inf') is float('-inf')"] = err(lambda: float('-inf') is float('-inf'))
r["float('infinity') is float('inf')"] = err(lambda: float('infinity') is float('inf'))
r["float(' nan ') is float('nan')"] = err(lambda: float(' nan ') is float('nan'))
r["float('1' * 400) is float('1' * 400)"] = err(lambda: float('1' * 400) is float('1' * 400))
r["repr(float('1' * 400))"] = err(lambda: repr(float('1' * 400)))
r["float.fromhex('nan') is float.fromhex('nan')"] = err(
    lambda: float.fromhex('nan') is float.fromhex('nan'))
r["float.fromhex('inf') is float.fromhex('inf')"] = err(
    lambda: float.fromhex('inf') is float.fromhex('inf'))
r["float.fromhex('-inf') is float.fromhex('-inf')"] = err(
    lambda: float.fromhex('-inf') is float.fromhex('-inf'))

# ---- ... and not math's constants
r["float('nan') is math.nan"] = err(lambda: float('nan') is math.nan)
r["float('inf') is math.inf"] = err(lambda: float('inf') is math.inf)
r["float('-inf') is -math.inf"] = err(lambda: float('-inf') is -math.inf)
r["float.fromhex('nan') is math.nan"] = err(lambda: float.fromhex('nan') is math.nan)

# ---- what CPython keeps single
r['math.nan is math.nan'] = err(lambda: math.nan is math.nan)
r['math.inf is math.inf'] = err(lambda: math.inf is math.inf)
r['cmath.nan is cmath.nan'] = err(lambda: cmath.nan is cmath.nan)
r['cmath.inf is cmath.inf'] = err(lambda: cmath.inf is cmath.inf)
r["json.loads('[NaN, NaN]'): one object"] = pair_is(lambda: json.loads('[NaN, NaN]'))
r["json.loads('[Infinity, Infinity]'): one object"] = pair_is(
    lambda: json.loads('[Infinity, Infinity]'))
r['float(math.nan) is math.nan'] = err(lambda: float(math.nan) is math.nan)

# ---- containers: identity first, then ==
r["[float('nan')] == [float('nan')]"] = err(lambda: [float('nan')] == [float('nan')])
r["[float('nan')] != [float('nan')]"] = err(lambda: [float('nan')] != [float('nan')])
r["(float('nan'),) == (float('nan'),)"] = err(lambda: (float('nan'),) == (float('nan'),))
r["float('nan') in [float('nan')]"] = err(lambda: float('nan') in [float('nan')])
r["[float('nan')].count(float('nan'))"] = err(lambda: [float('nan')].count(float('nan')))
r["len({float('nan'), float('nan')})"] = err(lambda: len({float('nan'), float('nan')}))
r["len({float('nan'): 1, float('nan'): 2})"] = err(
    lambda: len({float('nan'): 1, float('nan'): 2}))
r["float('nan') in {float('nan')}"] = err(lambda: float('nan') in {float('nan')})
r["{float('nan'): 1}.get(float('nan'))"] = err(lambda: {float('nan'): 1}.get(float('nan')))
r["len(set(float(s) for s in ['nan'] * 3))"] = err(
    lambda: len(set(float(s) for s in ['nan'] * 3)))
r['n = a nan; [n] == [n]'] = err(lambda: (lambda n: [n] == [n])(nan()))
r['n = a nan; n in {n}'] = err(lambda: (lambda n: n in {n})(nan()))
r['n = a nan; {n: 1}[n]'] = err(lambda: (lambda n: {n: 1}[n])(nan()))
r['[math.nan] == [math.nan]'] = err(lambda: [math.nan] == [math.nan])
r['len({math.nan, math.nan})'] = err(lambda: len({math.nan, math.nan}))
r["[float('inf')] == [float('inf')]"] = err(lambda: [float('inf')] == [float('inf')])
r["len({float('inf'), float('inf')})"] = err(lambda: len({float('inf'), float('inf')}))

# ---- the copy keeps the value and its sign
r["math.isnan(float('nan'))"] = err(lambda: math.isnan(float('nan')))
r["math.copysign(1.0, float('nan'))"] = err(lambda: math.copysign(1.0, float('nan')))
r["math.copysign(1.0, float('-nan'))"] = err(lambda: math.copysign(1.0, float('-nan')))
r["math.copysign(1.0, float.fromhex('nan'))"] = err(
    lambda: math.copysign(1.0, float.fromhex('nan')))
r["repr(float('-nan'))"] = err(lambda: repr(float('-nan')))
r["repr(float('-inf'))"] = err(lambda: repr(float('-inf')))
r["float('inf') == math.inf"] = err(lambda: float('inf') == math.inf)
r["float('-inf') < 0"] = err(lambda: float('-inf') < 0)
r["float('nan') == float('nan')"] = err(lambda: float('nan') == float('nan'))
r["hash(float('inf'))"] = err(lambda: hash(float('inf')))
r["type(float('nan'))"] = err(lambda: type(float('nan')).__name__)

# ---- computed results are new floats too
r['math.hypot(math.nan, 1.0) is math.nan'] = err(lambda: math.hypot(math.nan, 1.0) is math.nan)
r['math.isnan(math.hypot(math.nan, 1.0))'] = err(lambda: math.isnan(math.hypot(math.nan, 1.0)))
r['math.hypot(math.inf, math.nan) is math.inf'] = err(
    lambda: math.hypot(math.inf, math.nan) is math.inf)
r['repr(math.hypot(math.inf, math.nan))'] = err(lambda: repr(math.hypot(math.inf, math.nan)))
r['math.dist([math.nan], [0.0]) is math.nan'] = err(
    lambda: math.dist([math.nan], [0.0]) is math.nan)
r['math.dist([math.inf], [0.0]) is math.inf'] = err(
    lambda: math.dist([math.inf], [0.0]) is math.inf)
r['math.nextafter(math.nan, 1.0) is math.nan'] = err(
    lambda: math.nextafter(math.nan, 1.0) is math.nan)
r['math.fma(math.nan, 1.0, 1.0) is math.nan'] = err(
    lambda: math.fma(math.nan, 1.0, 1.0) is math.nan)
r['math.fma(math.inf, 2.0, 1.0) is math.inf'] = err(
    lambda: math.fma(math.inf, 2.0, 1.0) is math.inf)
r['repr(math.fma(math.inf, 2.0, 1.0))'] = err(lambda: repr(math.fma(math.inf, 2.0, 1.0)))
r['math.exp2(math.inf) is math.inf'] = err(lambda: math.exp2(math.inf) is math.inf)
r['math.expm1(math.inf) is math.inf'] = err(lambda: math.expm1(math.inf) is math.inf)
r['math.lgamma(math.inf) is math.inf'] = err(lambda: math.lgamma(math.inf) is math.inf)
r['math.log1p(math.inf) is math.inf'] = err(lambda: math.log1p(math.inf) is math.inf)
r['math.ulp(math.inf) is math.inf'] = err(lambda: math.ulp(math.inf) is math.inf)
r['repr(math.ulp(math.inf))'] = err(lambda: repr(math.ulp(math.inf)))
r['divmod(math.nan, 1.0): one object'] = pair_is(lambda: divmod(math.nan, 1.0))
r['divmod(math.nan, 1.0)[0] is math.nan'] = err(lambda: divmod(math.nan, 1.0)[0] is math.nan)
r['repr(divmod(math.inf, 1.0))'] = err(lambda: repr(divmod(math.inf, 1.0)))
r['abs(complex(math.nan, 1.0)) is math.nan'] = err(
    lambda: abs(complex(math.nan, 1.0)) is math.nan)
r['abs(complex(1.0, math.nan)) is math.nan'] = err(
    lambda: abs(complex(1.0, math.nan)) is math.nan)
r['(1+1j) / complex(nan, nan): parts one object'] = pair_is(
    lambda: (lambda z: (z.real, z.imag))((1 + 1j) / complex(math.nan, math.nan)))
r['(1+1j) / complex(nan, nan) parts are nan'] = err(
    lambda: (lambda z: (math.isnan(z.real), math.isnan(z.imag)))(
        (1 + 1j) / complex(math.nan, math.nan)))
r['1 / complex(nan, nan): parts one object'] = pair_is(
    lambda: (lambda z: (z.real, z.imag))(1 / complex(math.nan, math.nan)))

EXPECTED = {
    "float('nan') is float('nan')": False,
    "float('-nan') is float('-nan')": False,
    "float('NaN') is float('nan')": False,
    "float('inf') is float('inf')": False,
    "float('-inf') is float('-inf')": False,
    "float('infinity') is float('inf')": False,
    "float(' nan ') is float('nan')": False,
    "float('1' * 400) is float('1' * 400)": False,
    "repr(float('1' * 400))": 'inf',
    "float.fromhex('nan') is float.fromhex('nan')": False,
    "float.fromhex('inf') is float.fromhex('inf')": False,
    "float.fromhex('-inf') is float.fromhex('-inf')": False,
    "float('nan') is math.nan": False,
    "float('inf') is math.inf": False,
    "float('-inf') is -math.inf": False,
    "float.fromhex('nan') is math.nan": False,
    'math.nan is math.nan': True,
    'math.inf is math.inf': True,
    'cmath.nan is cmath.nan': True,
    'cmath.inf is cmath.inf': True,
    "json.loads('[NaN, NaN]'): one object": True,
    "json.loads('[Infinity, Infinity]'): one object": True,
    'float(math.nan) is math.nan': True,
    "[float('nan')] == [float('nan')]": False,
    "[float('nan')] != [float('nan')]": True,
    "(float('nan'),) == (float('nan'),)": False,
    "float('nan') in [float('nan')]": False,
    "[float('nan')].count(float('nan'))": 0,
    "len({float('nan'), float('nan')})": 2,
    "len({float('nan'): 1, float('nan'): 2})": 2,
    "float('nan') in {float('nan')}": False,
    "{float('nan'): 1}.get(float('nan'))": None,
    "len(set(float(s) for s in ['nan'] * 3))": 3,
    'n = a nan; [n] == [n]': True,
    'n = a nan; n in {n}': True,
    'n = a nan; {n: 1}[n]': 1,
    '[math.nan] == [math.nan]': True,
    'len({math.nan, math.nan})': 1,
    "[float('inf')] == [float('inf')]": True,
    "len({float('inf'), float('inf')})": 1,
    "math.isnan(float('nan'))": True,
    "math.copysign(1.0, float('nan'))": 1.0,
    "math.copysign(1.0, float('-nan'))": -1.0,
    "math.copysign(1.0, float.fromhex('nan'))": 1.0,
    "repr(float('-nan'))": 'nan',
    "repr(float('-inf'))": '-inf',
    "float('inf') == math.inf": True,
    "float('-inf') < 0": True,
    "float('nan') == float('nan')": False,
    "hash(float('inf'))": 314159,
    "type(float('nan'))": 'float',
    'math.hypot(math.nan, 1.0) is math.nan': False,
    'math.isnan(math.hypot(math.nan, 1.0))': True,
    'math.hypot(math.inf, math.nan) is math.inf': False,
    'repr(math.hypot(math.inf, math.nan))': 'inf',
    'math.dist([math.nan], [0.0]) is math.nan': False,
    'math.dist([math.inf], [0.0]) is math.inf': False,
    'math.nextafter(math.nan, 1.0) is math.nan': False,
    'math.fma(math.nan, 1.0, 1.0) is math.nan': False,
    'math.fma(math.inf, 2.0, 1.0) is math.inf': False,
    'repr(math.fma(math.inf, 2.0, 1.0))': 'inf',
    'math.exp2(math.inf) is math.inf': False,
    'math.expm1(math.inf) is math.inf': False,
    'math.lgamma(math.inf) is math.inf': False,
    'math.log1p(math.inf) is math.inf': False,
    'math.ulp(math.inf) is math.inf': False,
    'repr(math.ulp(math.inf))': 'inf',
    'divmod(math.nan, 1.0): one object': False,
    'divmod(math.nan, 1.0)[0] is math.nan': False,
    'repr(divmod(math.inf, 1.0))': '(nan, nan)',
    'abs(complex(math.nan, 1.0)) is math.nan': False,
    'abs(complex(1.0, math.nan)) is math.nan': False,
    '(1+1j) / complex(nan, nan): parts one object': False,
    '(1+1j) / complex(nan, nan) parts are nan': (True, True),
    '1 / complex(nan, nan): parts one object': False,
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in r.items()}


def mismatches():
    return {k: v for k, v in RESULTS.items() if v is not True}


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k, v in RESULTS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
