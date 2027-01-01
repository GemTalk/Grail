"""round() of an instance of an int or float subclass rounds its number.

It takes halves to even and answers a plain int or float, as round() of the
number itself does.  Grail gave round(F(2.5)) as 3 and round(F(2.675), 2) as a
fraction (#3849).

Each check is compared with CPython 3.14's answer.
"""

import enum

r = {}


def attempt(f, *args):
    try:
        v = f(*args)
        return type(v).__name__, v
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class F(float):
    pass


class I(int):
    pass


for v in (0.5, 1.5, 2.5, -2.5, 3.5, 2.4, 1e300 * 1.0, 0.0):
    r['round(F(%r))' % v] = attempt(round, F(v)) == attempt(round, v), attempt(round, F(v))
for v, n in ((2.675, 2), (2.5, 0), (1234.5, -2), (0.125, 2), (-1.005, 2), (2.5, None)):
    r['round(F(%r), %r)' % (v, n)] = attempt(round, F(v), n)
for v in ('nan', 'inf', '-inf'):
    r['round(F(%r))' % v] = attempt(round, F(v))
for v, n in ((5, 0), (15, -1), (25, -1), (-15, -1), (10 ** 30 + 5, -1), (7, 2), (7, None)):
    r['round(I(%r), %r)' % (v, n)] = attempt(round, I(v), n)
r['round(I(7))'] = attempt(round, I(7))
r['a bad ndigits'] = attempt(round, F(2.5), 'a'), attempt(round, I(2), 1.5)
r['by keyword'] = round(number=F(2.675), ndigits=2), round(F(2.5), ndigits=None), round(number=F(2.5))


class G(F):
    pass


class Own(float):
    def __round__(self, ndigits='none'):
        return 'own', ndigits


class Inherits(Own):
    pass


class Assigned(float):
    pass


Assigned.__round__ = lambda self, *a: ('assigned', a)


class Level(float, enum.Enum):
    LOW = 2.5


class Color(enum.IntEnum):
    RED = 25


r['a subclass of a subclass'] = round(G(2.5)), round(G(2.675), 2)
r['a __round__ of its own'] = round(Own(2.5)), round(Own(2.5), 1), round(Inherits(2.5), 1)
r['one assigned later'] = round(Assigned(2.5)), round(Assigned(2.5), 1)
r['enum members'] = round(Level.LOW), round(Color.RED, -1), round(Color.RED)
r['bool'] = attempt(round, True), attempt(round, True, 1)

EXPECTED = {
    'round(F(0.5))':
        (True, ('int', 0)),
    'round(F(1.5))':
        (True, ('int', 2)),
    'round(F(2.5))':
        (True, ('int', 2)),
    'round(F(-2.5))':
        (True, ('int', -2)),
    'round(F(3.5))':
        (True, ('int', 4)),
    'round(F(2.4))':
        (True, ('int', 2)),
    'round(F(1e+300))':
        (True, ('int', 1000000000000000052504760255204420248704468581108159154915854115511802457988908195786371375080447864043704443832883878176942523235360430575644792184786706982848387200926575803737830233794788090059368953234970799945081119038967640880074652742780142494579258788820056842838115669472196386865459400540160)),
    'round(F(0.0))':
        (True, ('int', 0)),
    'round(F(2.675), 2)':
        ('float', 2.67),
    'round(F(2.5), 0)':
        ('float', 2.0),
    'round(F(1234.5), -2)':
        ('float', 1200.0),
    'round(F(0.125), 2)':
        ('float', 0.12),
    'round(F(-1.005), 2)':
        ('float', -1.0),
    'round(F(2.5), None)':
        ('int', 2),
    "round(F('nan'))":
        'ValueError: cannot convert float NaN to integer',
    "round(F('inf'))":
        'OverflowError: cannot convert float infinity to integer',
    "round(F('-inf'))":
        'OverflowError: cannot convert float infinity to integer',
    'round(I(5), 0)':
        ('int', 5),
    'round(I(15), -1)':
        ('int', 20),
    'round(I(25), -1)':
        ('int', 20),
    'round(I(-15), -1)':
        ('int', -20),
    'round(I(1000000000000000000000000000005), -1)':
        ('int', 1000000000000000000000000000000),
    'round(I(7), 2)':
        ('int', 7),
    'round(I(7), None)':
        ('int', 7),
    'round(I(7))':
        ('int', 7),
    'a bad ndigits':
        ("TypeError: 'str' object cannot be interpreted as an integer", "TypeError: 'float' object cannot be interpreted as an integer"),
    'by keyword':
        (2.67, 2, 2),
    'a subclass of a subclass':
        (2, 2.67),
    'a __round__ of its own':
        (('own', 'none'), ('own', 1), ('own', 1)),
    'one assigned later':
        (('assigned', ()), ('assigned', (1,))),
    'enum members':
        (2, 20, 25),
    'bool':
        (('int', 1), ('int', 1)),
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')
