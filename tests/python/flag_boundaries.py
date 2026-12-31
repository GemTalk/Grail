"""What a flag class makes of an int that is no member's value, under each
boundary: ``cls(n)'', ``~member'' and an IntFlag's operators.

``~re.I'' lost the bit no RegexFlag member has: ``re.ASCII|...|re.DEBUG|0x1''
in CPython.

Run it:  python tests/python/flag_boundaries.py
"""

import re
from enum import CONFORM, EJECT, KEEP, STRICT, Enum, Flag, IntFlag


def make(base, how):
    class F(base, boundary=how):
        A = 1
        B = 4
        C = 16
    return F


def make_mask(base, how):
    class G(base, boundary=how):
        A = 1
        B = 2
        MASK = 255
    return G


FLAGS = {}
for _base in (Flag, IntFlag):
    for _how in (KEEP, EJECT, CONFORM, STRICT):
        FLAGS['%s %s' % (_base.__name__, _how.name)] = make(_base, _how)
        FLAGS['%s %s mask' % (_base.__name__, _how.name)] = make_mask(_base, _how)

VALUES = (0, 2, 5, 21, 23, 32, 64, 255, 256, -1, -2, -3, -6, -17, -32, -33,
          -256, -257, 2**70, -2**70)


def show(x):
    if type(x) is int:
        return x
    return '%r %s %r' % (x, x, x.name)


def attempt(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


r = {}

for _name, _cls in FLAGS.items():
    r[_name + ' call'] = {
        v: attempt(lambda: show(_cls(v))) for v in VALUES}
    r[_name + ' invert'] = [
        attempt(lambda: show(f(_cls))) for f in (
            lambda c: ~c.A,
            lambda c: ~(c.A | c.B),
            lambda c: ~~c.A,
            lambda c: ~c(0))]
    r[_name + ' invert twice is itself'] = [
        ~_cls.A is ~_cls.A, ~~_cls.A is _cls.A]
    r[_name + ' len'] = [
        attempt(lambda: len(_cls(v))) for v in (0, 5, 255, -2)]
    r[_name + ' bool'] = [
        attempt(lambda: bool(_cls(v))) for v in (0, 5, 32, -1, -32)]
    r[_name + ' iter'] = attempt(lambda: [m.name for m in _cls(3)])
    r[_name + ' in'] = [v in _cls for v in (1, 5, 2, 32, -2, -257)]

for _name, _cls in FLAGS.items():
    if _name.startswith('Int'):
        r[_name + ' operators'] = {
            v: [attempt(lambda: show(f(_cls.A, v))) for f in (
                    lambda a, b: a | b, lambda a, b: b | a,
                    lambda a, b: a ^ b, lambda a, b: b ^ a,
                    lambda a, b: a & b, lambda a, b: b & a)]
            for v in (0, 2, 64, -2, -65, 2**70, -2**70)}


class Decides(Flag):
    A = 1

    @classmethod
    def _missing_(cls, value):
        return cls.A


class Hex(IntFlag):
    A = 1
    B = 2
    _numeric_repr_ = hex


class Zero(IntFlag):
    Z = 0
    A = 1


r['its own _missing_'] = [show(Decides(8)), show(Decides(-9))]
r['in, with its own _missing_'] = [v in Decides for v in (1, 8, -9, None)]
r['numeric repr'] = [show(x) for x in (~Hex.A, Hex(-9), Hex(256), Hex(257))]
r['a zero member'] = [show(x) for x in (~Zero.A, Zero(0), ~Zero.Z, Zero(6))]
r['re'] = [repr(x) for x in (
    ~re.I, ~~re.I, ~(re.I | re.S | re.X), ~(re.I | re.S | re.X | (1 << 20)),
    re.RegexFlag(0), re.RegexFlag(1), re.RegexFlag(1 << 20), ~re.RegexFlag(0))]
class IntMixedFlag(int, Flag):
    A = 1
    B = 4


class IntMixed(int, Enum):
    A = 1


class StrMixed(str, Enum):
    A = 'a'


r['in, int and str mixed in'] = [
    [attempt(lambda: v in IntMixedFlag) for v in (1, 5, 2, 0, -2, -9, 'a', None)],
    [attempt(lambda: v in IntMixed) for v in (1, 2, 1.0, 'a')],
    [attempt(lambda: v in StrMixed) for v in ('a', 'b', 1)]]
r['in re.RegexFlag'] = [v in re.RegexFlag for v in (2, 1, 1 << 20, -3)]
r['re values'] = [(~re.I).value, (~re.RegexFlag(0)).value, ~re.I is ~re.I]

EXPECTED = {
    'Flag KEEP call':
        {0: '<F: 0> F(0) None', 2: '<F: 2> F(2) None', 5: "<F.A|B: 5> F.A|B 'A|B'", 21: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 23: "<F.A|B|C|2: 23> F.A|B|C|2 'A|B|C|2'", 32: '<F: 32> F(32) None', 64: '<F: 64> F(64) None', 255: "<F.A|B|C|234: 255> F.A|B|C|234 'A|B|C|234'", 256: '<F: 256> F(256) None', -1: "<F.A|B|C|10: 31> F.A|B|C|10 'A|B|C|10'", -2: "<F.B|C|10: 30> F.B|C|10 'B|C|10'", -3: "<F.A|B|C|8: 29> F.A|B|C|8 'A|B|C|8'", -6: "<F.C|10: 26> F.C|10 'C|10'", -17: "<F.A|B|10: 15> F.A|B|10 'A|B|10'", -32: '<F: 0> F(0) None', -33: "<F.A|B|C|10: 31> F.A|B|C|10 'A|B|C|10'", -256: '<F: 256> F(256) None', -257: "<F.A|B|C|234: 255> F.A|B|C|234 'A|B|C|234'", 1180591620717411303424: '<F: 1180591620717411303424> F(1180591620717411303424) None', -1180591620717411303424: '<F: 1180591620717411303424> F(1180591620717411303424) None'},
    'Flag KEEP invert':
        ["<F.B|C|10: 30> F.B|C|10 'B|C|10'", "<F.C|10: 26> F.C|10 'C|10'", "<F.A: 1> F.A 'A'", "<F.A|B|C|10: 31> F.A|B|C|10 'A|B|C|10'"],
    'Flag KEEP invert twice is itself':
        [True, True],
    'Flag KEEP len':
        [0, 2, 8, 4],
    'Flag KEEP bool':
        [False, True, True, True, False],
    'Flag KEEP iter':
        ['A'],
    'Flag KEEP in':
        [True, True, True, True, True, True],
    'Flag KEEP mask call':
        {0: '<G: 0> G(0) None', 2: "<G.B: 2> G.B 'B'", 5: "<G.A|4: 5> G.A|4 'A|4'", 21: "<G.A|20: 21> G.A|20 'A|20'", 23: "<G.A|B|20: 23> G.A|B|20 'A|B|20'", 32: '<G: 32> G(32) None', 64: '<G: 64> G(64) None', 255: "<G.MASK: 255> G.MASK 'MASK'", 256: '<G: 256> G(256) None', -1: "<G.MASK: 255> G.MASK 'MASK'", -2: "<G.B|252: 254> G.B|252 'B|252'", -3: "<G.A|252: 253> G.A|252 'A|252'", -6: "<G.B|248: 250> G.B|248 'B|248'", -17: "<G.A|B|236: 239> G.A|B|236 'A|B|236'", -32: '<G: 224> G(224) None', -33: "<G.A|B|220: 223> G.A|B|220 'A|B|220'", -256: '<G: 0> G(0) None', -257: "<G.MASK: 255> G.MASK 'MASK'", 1180591620717411303424: '<G: 1180591620717411303424> G(1180591620717411303424) None', -1180591620717411303424: '<G: 1180591620717411303424> G(1180591620717411303424) None'},
    'Flag KEEP mask invert':
        ["<G.B|252: 254> G.B|252 'B|252'", '<G: 252> G(252) None', "<G.A: 1> G.A 'A'", "<G.MASK: 255> G.MASK 'MASK'"],
    'Flag KEEP mask invert twice is itself':
        [True, True],
    'Flag KEEP mask len':
        [0, 2, 8, 7],
    'Flag KEEP mask bool':
        [False, True, True, True, True],
    'Flag KEEP mask iter':
        ['A', 'B'],
    'Flag KEEP mask in':
        [True, True, True, True, True, True],
    'Flag EJECT call':
        {0: '<F: 0> F(0) None', 2: 2, 5: "<F.A|B: 5> F.A|B 'A|B'", 21: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 23: 23, 32: 32, 64: 64, 255: 255, 256: 256, -1: -1, -2: -2, -3: -3, -6: -6, -17: -17, -32: '<F: 0> F(0) None', -33: -33, -256: -256, -257: -257, 1180591620717411303424: 1180591620717411303424, -1180591620717411303424: -1180591620717411303424},
    'Flag EJECT invert':
        [-2, -6, 1, -1],
    'Flag EJECT invert twice is itself':
        [True, False],
    'Flag EJECT len':
        [0, 2, "TypeError: object of type 'int' has no len()", "TypeError: object of type 'int' has no len()"],
    'Flag EJECT bool':
        [False, True, True, True, False],
    'Flag EJECT iter':
        "TypeError: 'int' object is not iterable",
    'Flag EJECT in':
        [True, True, False, False, False, False],
    'Flag EJECT mask call':
        {0: '<G: 0> G(0) None', 2: "<G.B: 2> G.B 'B'", 5: "<G.A|4: 5> G.A|4 'A|4'", 21: "<G.A|20: 21> G.A|20 'A|20'", 23: "<G.A|B|20: 23> G.A|B|20 'A|B|20'", 32: '<G: 32> G(32) None', 64: '<G: 64> G(64) None', 255: "<G.MASK: 255> G.MASK 'MASK'", 256: 256, -1: "<G.MASK: 255> G.MASK 'MASK'", -2: "<G.B|252: 254> G.B|252 'B|252'", -3: "<G.A|252: 253> G.A|252 'A|252'", -6: "<G.B|248: 250> G.B|248 'B|248'", -17: "<G.A|B|236: 239> G.A|B|236 'A|B|236'", -32: '<G: 224> G(224) None', -33: "<G.A|B|220: 223> G.A|B|220 'A|B|220'", -256: '<G: 0> G(0) None', -257: -257, 1180591620717411303424: 1180591620717411303424, -1180591620717411303424: -1180591620717411303424},
    'Flag EJECT mask invert':
        ["<G.B|252: 254> G.B|252 'B|252'", '<G: 252> G(252) None', "<G.A: 1> G.A 'A'", "<G.MASK: 255> G.MASK 'MASK'"],
    'Flag EJECT mask invert twice is itself':
        [True, True],
    'Flag EJECT mask len':
        [0, 2, 8, 7],
    'Flag EJECT mask bool':
        [False, True, True, True, True],
    'Flag EJECT mask iter':
        ['A', 'B'],
    'Flag EJECT mask in':
        [True, True, True, True, True, False],
    'Flag CONFORM call':
        {0: '<F: 0> F(0) None', 2: '<F: 0> F(0) None', 5: "<F.A|B: 5> F.A|B 'A|B'", 21: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 23: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 32: '<F: 0> F(0) None', 64: '<F: 0> F(0) None', 255: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 256: '<F: 0> F(0) None', -1: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", -2: "<F.B|C: 20> F.B|C 'B|C'", -3: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", -6: "<F.C: 16> F.C 'C'", -17: "<F.A|B: 5> F.A|B 'A|B'", -32: '<F: 0> F(0) None', -33: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", -256: '<F: 0> F(0) None', -257: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 1180591620717411303424: '<F: 0> F(0) None', -1180591620717411303424: '<F: 0> F(0) None'},
    'Flag CONFORM invert':
        ["<F.B|C: 20> F.B|C 'B|C'", "<F.C: 16> F.C 'C'", "<F.A: 1> F.A 'A'", "<F.A|B|C: 21> F.A|B|C 'A|B|C'"],
    'Flag CONFORM invert twice is itself':
        [True, True],
    'Flag CONFORM len':
        [0, 2, 3, 2],
    'Flag CONFORM bool':
        [False, True, False, True, False],
    'Flag CONFORM iter':
        ['A'],
    'Flag CONFORM in':
        [True, True, True, True, True, True],
    'Flag CONFORM mask call':
        {0: '<G: 0> G(0) None', 2: "<G.B: 2> G.B 'B'", 5: "<G.A|4: 5> G.A|4 'A|4'", 21: "<G.A|20: 21> G.A|20 'A|20'", 23: "<G.A|B|20: 23> G.A|B|20 'A|B|20'", 32: '<G: 32> G(32) None', 64: '<G: 64> G(64) None', 255: "<G.MASK: 255> G.MASK 'MASK'", 256: '<G: 0> G(0) None', -1: "<G.MASK: 255> G.MASK 'MASK'", -2: "<G.B|252: 254> G.B|252 'B|252'", -3: "<G.A|252: 253> G.A|252 'A|252'", -6: "<G.B|248: 250> G.B|248 'B|248'", -17: "<G.A|B|236: 239> G.A|B|236 'A|B|236'", -32: '<G: 224> G(224) None', -33: "<G.A|B|220: 223> G.A|B|220 'A|B|220'", -256: '<G: 0> G(0) None', -257: "<G.MASK: 255> G.MASK 'MASK'", 1180591620717411303424: '<G: 0> G(0) None', -1180591620717411303424: '<G: 0> G(0) None'},
    'Flag CONFORM mask invert':
        ["<G.B: 2> G.B 'B'", '<G: 0> G(0) None', "<G.A: 1> G.A 'A'", "<G.A|B: 3> G.A|B 'A|B'"],
    'Flag CONFORM mask invert twice is itself':
        [True, True],
    'Flag CONFORM mask len':
        [0, 2, 8, 7],
    'Flag CONFORM mask bool':
        [False, True, True, True, True],
    'Flag CONFORM mask iter':
        ['A', 'B'],
    'Flag CONFORM mask in':
        [True, True, True, True, True, True],
    'Flag STRICT call':
        {0: '<F: 0> F(0) None', 2: "ValueError: <flag 'F'> invalid value 2\n    given 0b0 00010\n  allowed 0b0 10101", 5: "<F.A|B: 5> F.A|B 'A|B'", 21: "<F.A|B|C: 21> F.A|B|C 'A|B|C'", 23: "ValueError: <flag 'F'> invalid value 23\n    given 0b0 10111\n  allowed 0b0 10101", 32: "ValueError: <flag 'F'> invalid value 32\n    given 0b0 100000\n  allowed 0b0 010101", 64: "ValueError: <flag 'F'> invalid value 64\n    given 0b0 1000000\n  allowed 0b0 0010101", 255: "ValueError: <flag 'F'> invalid value 255\n    given 0b0 11111111\n  allowed 0b0 00010101", 256: "ValueError: <flag 'F'> invalid value 256\n    given 0b0 100000000\n  allowed 0b0 000010101", -1: "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", -2: "ValueError: <flag 'F'> invalid value -2\n    given 0b1 11110\n  allowed 0b0 10101", -3: "ValueError: <flag 'F'> invalid value -3\n    given 0b1 11101\n  allowed 0b0 10101", -6: "ValueError: <flag 'F'> invalid value -6\n    given 0b1 11010\n  allowed 0b0 10101", -17: "ValueError: <flag 'F'> invalid value -17\n    given 0b1 01111\n  allowed 0b0 10101", -32: '<F: 0> F(0) None', -33: "ValueError: <flag 'F'> invalid value -33\n    given 0b1 011111\n  allowed 0b0 010101", -256: "ValueError: <flag 'F'> invalid value -256\n    given 0b1 100000000\n  allowed 0b0 000010101", -257: "ValueError: <flag 'F'> invalid value -257\n    given 0b1 011111111\n  allowed 0b0 000010101", 1180591620717411303424: "ValueError: <flag 'F'> invalid value 1180591620717411303424\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101", -1180591620717411303424: "ValueError: <flag 'F'> invalid value -1180591620717411303424\n    given 0b1 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101"},
    'Flag STRICT invert':
        ["<F.B|C: 20> F.B|C 'B|C'", "<F.C: 16> F.C 'C'", "<F.A: 1> F.A 'A'", "<F.A|B|C: 21> F.A|B|C 'A|B|C'"],
    'Flag STRICT invert twice is itself':
        [True, True],
    'Flag STRICT len':
        [0, 2, "ValueError: <flag 'F'> invalid value 255\n    given 0b0 11111111\n  allowed 0b0 00010101", "ValueError: <flag 'F'> invalid value -2\n    given 0b1 11110\n  allowed 0b0 10101"],
    'Flag STRICT bool':
        [False, True, "ValueError: <flag 'F'> invalid value 32\n    given 0b0 100000\n  allowed 0b0 010101", "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", False],
    'Flag STRICT iter':
        "ValueError: <flag 'F'> invalid value 3\n    given 0b0 00011\n  allowed 0b0 10101",
    'Flag STRICT in':
        [True, True, False, False, False, False],
    'Flag STRICT mask call':
        {0: '<G: 0> G(0) None', 2: "<G.B: 2> G.B 'B'", 5: "ValueError: <flag 'G'>: no members with value 4", 21: "ValueError: <flag 'G'>: no members with value 20", 23: "ValueError: <flag 'G'>: no members with value 20", 32: '<G: 32> G(32) None', 64: '<G: 64> G(64) None', 255: "<G.MASK: 255> G.MASK 'MASK'", 256: "ValueError: <flag 'G'> invalid value 256\n    given 0b0 100000000\n  allowed 0b0 011111111", -1: "<G.MASK: 255> G.MASK 'MASK'", -2: "ValueError: <flag 'G'>: no members with value 252", -3: "ValueError: <flag 'G'>: no members with value 252", -6: "ValueError: <flag 'G'>: no members with value 248", -17: "ValueError: <flag 'G'>: no members with value 236", -32: '<G: 224> G(224) None', -33: "ValueError: <flag 'G'>: no members with value 220", -256: '<G: 0> G(0) None', -257: "ValueError: <flag 'G'> invalid value -257\n    given 0b1 011111111\n  allowed 0b0 011111111", 1180591620717411303424: "ValueError: <flag 'G'> invalid value 1180591620717411303424\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111", -1180591620717411303424: "ValueError: <flag 'G'> invalid value -1180591620717411303424\n    given 0b1 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111"},
    'Flag STRICT mask invert':
        ["<G.B: 2> G.B 'B'", '<G: 0> G(0) None', "<G.A: 1> G.A 'A'", "<G.A|B: 3> G.A|B 'A|B'"],
    'Flag STRICT mask invert twice is itself':
        [True, True],
    'Flag STRICT mask len':
        [0, "ValueError: <flag 'G'>: no members with value 4", 8, "ValueError: <flag 'G'>: no members with value 252"],
    'Flag STRICT mask bool':
        [False, "ValueError: <flag 'G'>: no members with value 4", True, True, True],
    'Flag STRICT mask iter':
        ['A', 'B'],
    'Flag STRICT mask in':
        [True, False, True, True, False, False],
    'IntFlag KEEP call':
        {0: '<F: 0> 0 None', 2: '<F: 2> 2 None', 5: "<F.A|B: 5> 5 'A|B'", 21: "<F.A|B|C: 21> 21 'A|B|C'", 23: "<F.A|B|C|2: 23> 23 'A|B|C|2'", 32: '<F: 32> 32 None', 64: '<F: 64> 64 None', 255: "<F.A|B|C|234: 255> 255 'A|B|C|234'", 256: '<F: 256> 256 None', -1: "<F.A|B|C|10: 31> 31 'A|B|C|10'", -2: "<F.B|C|10: 30> 30 'B|C|10'", -3: "<F.A|B|C|8: 29> 29 'A|B|C|8'", -6: "<F.C|10: 26> 26 'C|10'", -17: "<F.A|B|10: 15> 15 'A|B|10'", -32: '<F: 0> 0 None', -33: "<F.A|B|C|10: 31> 31 'A|B|C|10'", -256: '<F: 256> 256 None', -257: "<F.A|B|C|234: 255> 255 'A|B|C|234'", 1180591620717411303424: '<F: 1180591620717411303424> 1180591620717411303424 None', -1180591620717411303424: '<F: 1180591620717411303424> 1180591620717411303424 None'},
    'IntFlag KEEP invert':
        ["<F.B|C|10: 30> 30 'B|C|10'", "<F.C|10: 26> 26 'C|10'", "<F.A: 1> 1 'A'", "<F.A|B|C|10: 31> 31 'A|B|C|10'"],
    'IntFlag KEEP invert twice is itself':
        [True, True],
    'IntFlag KEEP len':
        [0, 2, 8, 4],
    'IntFlag KEEP bool':
        [False, True, True, True, False],
    'IntFlag KEEP iter':
        ['A'],
    'IntFlag KEEP in':
        [True, True, True, True, True, True],
    'IntFlag KEEP mask call':
        {0: '<G: 0> 0 None', 2: "<G.B: 2> 2 'B'", 5: "<G.A|4: 5> 5 'A|4'", 21: "<G.A|20: 21> 21 'A|20'", 23: "<G.A|B|20: 23> 23 'A|B|20'", 32: '<G: 32> 32 None', 64: '<G: 64> 64 None', 255: "<G.MASK: 255> 255 'MASK'", 256: '<G: 256> 256 None', -1: "<G.MASK: 255> 255 'MASK'", -2: "<G.B|252: 254> 254 'B|252'", -3: "<G.A|252: 253> 253 'A|252'", -6: "<G.B|248: 250> 250 'B|248'", -17: "<G.A|B|236: 239> 239 'A|B|236'", -32: '<G: 224> 224 None', -33: "<G.A|B|220: 223> 223 'A|B|220'", -256: '<G: 0> 0 None', -257: "<G.MASK: 255> 255 'MASK'", 1180591620717411303424: '<G: 1180591620717411303424> 1180591620717411303424 None', -1180591620717411303424: '<G: 1180591620717411303424> 1180591620717411303424 None'},
    'IntFlag KEEP mask invert':
        ["<G.B|252: 254> 254 'B|252'", '<G: 252> 252 None', "<G.A: 1> 1 'A'", "<G.MASK: 255> 255 'MASK'"],
    'IntFlag KEEP mask invert twice is itself':
        [True, True],
    'IntFlag KEEP mask len':
        [0, 2, 8, 7],
    'IntFlag KEEP mask bool':
        [False, True, True, True, True],
    'IntFlag KEEP mask iter':
        ['A', 'B'],
    'IntFlag KEEP mask in':
        [True, True, True, True, True, True],
    'IntFlag EJECT call':
        {0: '<F: 0> 0 None', 2: 2, 5: "<F.A|B: 5> 5 'A|B'", 21: "<F.A|B|C: 21> 21 'A|B|C'", 23: 23, 32: 32, 64: 64, 255: 255, 256: 256, -1: -1, -2: -2, -3: -3, -6: -6, -17: -17, -32: '<F: 0> 0 None', -33: -33, -256: -256, -257: -257, 1180591620717411303424: 1180591620717411303424, -1180591620717411303424: -1180591620717411303424},
    'IntFlag EJECT invert':
        [-2, -6, 1, -1],
    'IntFlag EJECT invert twice is itself':
        [True, False],
    'IntFlag EJECT len':
        [0, 2, "TypeError: object of type 'int' has no len()", "TypeError: object of type 'int' has no len()"],
    'IntFlag EJECT bool':
        [False, True, True, True, False],
    'IntFlag EJECT iter':
        "TypeError: 'int' object is not iterable",
    'IntFlag EJECT in':
        [True, True, False, False, False, False],
    'IntFlag EJECT mask call':
        {0: '<G: 0> 0 None', 2: "<G.B: 2> 2 'B'", 5: "<G.A|4: 5> 5 'A|4'", 21: "<G.A|20: 21> 21 'A|20'", 23: "<G.A|B|20: 23> 23 'A|B|20'", 32: '<G: 32> 32 None', 64: '<G: 64> 64 None', 255: "<G.MASK: 255> 255 'MASK'", 256: 256, -1: "<G.MASK: 255> 255 'MASK'", -2: "<G.B|252: 254> 254 'B|252'", -3: "<G.A|252: 253> 253 'A|252'", -6: "<G.B|248: 250> 250 'B|248'", -17: "<G.A|B|236: 239> 239 'A|B|236'", -32: '<G: 224> 224 None', -33: "<G.A|B|220: 223> 223 'A|B|220'", -256: '<G: 0> 0 None', -257: -257, 1180591620717411303424: 1180591620717411303424, -1180591620717411303424: -1180591620717411303424},
    'IntFlag EJECT mask invert':
        ["<G.B|252: 254> 254 'B|252'", '<G: 252> 252 None', "<G.A: 1> 1 'A'", "<G.MASK: 255> 255 'MASK'"],
    'IntFlag EJECT mask invert twice is itself':
        [True, True],
    'IntFlag EJECT mask len':
        [0, 2, 8, 7],
    'IntFlag EJECT mask bool':
        [False, True, True, True, True],
    'IntFlag EJECT mask iter':
        ['A', 'B'],
    'IntFlag EJECT mask in':
        [True, True, True, True, True, False],
    'IntFlag CONFORM call':
        {0: '<F: 0> 0 None', 2: '<F: 0> 0 None', 5: "<F.A|B: 5> 5 'A|B'", 21: "<F.A|B|C: 21> 21 'A|B|C'", 23: "<F.A|B|C: 21> 21 'A|B|C'", 32: '<F: 0> 0 None', 64: '<F: 0> 0 None', 255: "<F.A|B|C: 21> 21 'A|B|C'", 256: '<F: 0> 0 None', -1: "<F.A|B|C: 21> 21 'A|B|C'", -2: "<F.B|C: 20> 20 'B|C'", -3: "<F.A|B|C: 21> 21 'A|B|C'", -6: "<F.C: 16> 16 'C'", -17: "<F.A|B: 5> 5 'A|B'", -32: '<F: 0> 0 None', -33: "<F.A|B|C: 21> 21 'A|B|C'", -256: '<F: 0> 0 None', -257: "<F.A|B|C: 21> 21 'A|B|C'", 1180591620717411303424: '<F: 0> 0 None', -1180591620717411303424: '<F: 0> 0 None'},
    'IntFlag CONFORM invert':
        ["<F.B|C: 20> 20 'B|C'", "<F.C: 16> 16 'C'", "<F.A: 1> 1 'A'", "<F.A|B|C: 21> 21 'A|B|C'"],
    'IntFlag CONFORM invert twice is itself':
        [True, True],
    'IntFlag CONFORM len':
        [0, 2, 3, 2],
    'IntFlag CONFORM bool':
        [False, True, False, True, False],
    'IntFlag CONFORM iter':
        ['A'],
    'IntFlag CONFORM in':
        [True, True, True, True, True, True],
    'IntFlag CONFORM mask call':
        {0: '<G: 0> 0 None', 2: "<G.B: 2> 2 'B'", 5: "<G.A|4: 5> 5 'A|4'", 21: "<G.A|20: 21> 21 'A|20'", 23: "<G.A|B|20: 23> 23 'A|B|20'", 32: '<G: 32> 32 None', 64: '<G: 64> 64 None', 255: "<G.MASK: 255> 255 'MASK'", 256: '<G: 0> 0 None', -1: "<G.MASK: 255> 255 'MASK'", -2: "<G.B|252: 254> 254 'B|252'", -3: "<G.A|252: 253> 253 'A|252'", -6: "<G.B|248: 250> 250 'B|248'", -17: "<G.A|B|236: 239> 239 'A|B|236'", -32: '<G: 224> 224 None', -33: "<G.A|B|220: 223> 223 'A|B|220'", -256: '<G: 0> 0 None', -257: "<G.MASK: 255> 255 'MASK'", 1180591620717411303424: '<G: 0> 0 None', -1180591620717411303424: '<G: 0> 0 None'},
    'IntFlag CONFORM mask invert':
        ["<G.B: 2> 2 'B'", '<G: 0> 0 None', "<G.A: 1> 1 'A'", "<G.A|B: 3> 3 'A|B'"],
    'IntFlag CONFORM mask invert twice is itself':
        [True, True],
    'IntFlag CONFORM mask len':
        [0, 2, 8, 7],
    'IntFlag CONFORM mask bool':
        [False, True, True, True, True],
    'IntFlag CONFORM mask iter':
        ['A', 'B'],
    'IntFlag CONFORM mask in':
        [True, True, True, True, True, True],
    'IntFlag STRICT call':
        {0: '<F: 0> 0 None', 2: "ValueError: <flag 'F'> invalid value 2\n    given 0b0 00010\n  allowed 0b0 10101", 5: "<F.A|B: 5> 5 'A|B'", 21: "<F.A|B|C: 21> 21 'A|B|C'", 23: "ValueError: <flag 'F'> invalid value 23\n    given 0b0 10111\n  allowed 0b0 10101", 32: "ValueError: <flag 'F'> invalid value 32\n    given 0b0 100000\n  allowed 0b0 010101", 64: "ValueError: <flag 'F'> invalid value 64\n    given 0b0 1000000\n  allowed 0b0 0010101", 255: "ValueError: <flag 'F'> invalid value 255\n    given 0b0 11111111\n  allowed 0b0 00010101", 256: "ValueError: <flag 'F'> invalid value 256\n    given 0b0 100000000\n  allowed 0b0 000010101", -1: "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", -2: "ValueError: <flag 'F'> invalid value -2\n    given 0b1 11110\n  allowed 0b0 10101", -3: "ValueError: <flag 'F'> invalid value -3\n    given 0b1 11101\n  allowed 0b0 10101", -6: "ValueError: <flag 'F'> invalid value -6\n    given 0b1 11010\n  allowed 0b0 10101", -17: "ValueError: <flag 'F'> invalid value -17\n    given 0b1 01111\n  allowed 0b0 10101", -32: '<F: 0> 0 None', -33: "ValueError: <flag 'F'> invalid value -33\n    given 0b1 011111\n  allowed 0b0 010101", -256: "ValueError: <flag 'F'> invalid value -256\n    given 0b1 100000000\n  allowed 0b0 000010101", -257: "ValueError: <flag 'F'> invalid value -257\n    given 0b1 011111111\n  allowed 0b0 000010101", 1180591620717411303424: "ValueError: <flag 'F'> invalid value 1180591620717411303424\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101", -1180591620717411303424: "ValueError: <flag 'F'> invalid value -1180591620717411303424\n    given 0b1 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101"},
    'IntFlag STRICT invert':
        ["<F.B|C: 20> 20 'B|C'", "<F.C: 16> 16 'C'", "<F.A: 1> 1 'A'", "<F.A|B|C: 21> 21 'A|B|C'"],
    'IntFlag STRICT invert twice is itself':
        [True, True],
    'IntFlag STRICT len':
        [0, 2, "ValueError: <flag 'F'> invalid value 255\n    given 0b0 11111111\n  allowed 0b0 00010101", "ValueError: <flag 'F'> invalid value -2\n    given 0b1 11110\n  allowed 0b0 10101"],
    'IntFlag STRICT bool':
        [False, True, "ValueError: <flag 'F'> invalid value 32\n    given 0b0 100000\n  allowed 0b0 010101", "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", False],
    'IntFlag STRICT iter':
        "ValueError: <flag 'F'> invalid value 3\n    given 0b0 00011\n  allowed 0b0 10101",
    'IntFlag STRICT in':
        [True, True, False, False, False, False],
    'IntFlag STRICT mask call':
        {0: '<G: 0> 0 None', 2: "<G.B: 2> 2 'B'", 5: "ValueError: <flag 'G'>: no members with value 4", 21: "ValueError: <flag 'G'>: no members with value 20", 23: "ValueError: <flag 'G'>: no members with value 20", 32: '<G: 32> 32 None', 64: '<G: 64> 64 None', 255: "<G.MASK: 255> 255 'MASK'", 256: "ValueError: <flag 'G'> invalid value 256\n    given 0b0 100000000\n  allowed 0b0 011111111", -1: "<G.MASK: 255> 255 'MASK'", -2: "ValueError: <flag 'G'>: no members with value 252", -3: "ValueError: <flag 'G'>: no members with value 252", -6: "ValueError: <flag 'G'>: no members with value 248", -17: "ValueError: <flag 'G'>: no members with value 236", -32: '<G: 224> 224 None', -33: "ValueError: <flag 'G'>: no members with value 220", -256: '<G: 0> 0 None', -257: "ValueError: <flag 'G'> invalid value -257\n    given 0b1 011111111\n  allowed 0b0 011111111", 1180591620717411303424: "ValueError: <flag 'G'> invalid value 1180591620717411303424\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111", -1180591620717411303424: "ValueError: <flag 'G'> invalid value -1180591620717411303424\n    given 0b1 10000000000000000000000000000000000000000000000000000000000000000000000\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111"},
    'IntFlag STRICT mask invert':
        ["<G.B: 2> 2 'B'", '<G: 0> 0 None', "<G.A: 1> 1 'A'", "<G.A|B: 3> 3 'A|B'"],
    'IntFlag STRICT mask invert twice is itself':
        [True, True],
    'IntFlag STRICT mask len':
        [0, "ValueError: <flag 'G'>: no members with value 4", 8, "ValueError: <flag 'G'>: no members with value 252"],
    'IntFlag STRICT mask bool':
        [False, "ValueError: <flag 'G'>: no members with value 4", True, True, True],
    'IntFlag STRICT mask iter':
        ['A', 'B'],
    'IntFlag STRICT mask in':
        [True, False, True, True, False, False],
    'IntFlag KEEP operators':
        {0: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], 2: ["<F.A|2: 3> 3 'A|2'", "<F.A|2: 3> 3 'A|2'", "<F.A|2: 3> 3 'A|2'", "<F.A|2: 3> 3 'A|2'", '<F: 0> 0 None', '<F: 0> 0 None'], 64: ["<F.A|64: 65> 65 'A|64'", "<F.A|64: 65> 65 'A|64'", "<F.A|64: 65> 65 'A|64'", "<F.A|64: 65> 65 'A|64'", '<F: 0> 0 None', '<F: 0> 0 None'], -2: ["<F.A|B|C|10: 31> 31 'A|B|C|10'", "<F.A|B|C|10: 31> 31 'A|B|C|10'", "<F.A|B|C|10: 31> 31 'A|B|C|10'", "<F.A|B|C|10: 31> 31 'A|B|C|10'", '<F: 0> 0 None', '<F: 0> 0 None'], -65: ["<F.A|B|C|42: 63> 63 'A|B|C|42'", "<F.A|B|C|42: 63> 63 'A|B|C|42'", "<F.B|C|42: 62> 62 'B|C|42'", "<F.B|C|42: 62> 62 'B|C|42'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'"], 1180591620717411303424: ["<F.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", "<F.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", "<F.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", "<F.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", '<F: 0> 0 None', '<F: 0> 0 None'], -1180591620717411303424: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None']},
    'IntFlag KEEP mask operators':
        {0: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None'], 2: ["<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", '<G: 0> 0 None', '<G: 0> 0 None'], 64: ["<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", '<G: 0> 0 None', '<G: 0> 0 None'], -2: ["<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", '<G: 0> 0 None', '<G: 0> 0 None'], -65: ["<G.A|B|188: 191> 191 'A|B|188'", "<G.A|B|188: 191> 191 'A|B|188'", "<G.B|188: 190> 190 'B|188'", "<G.B|188: 190> 190 'B|188'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'"], 1180591620717411303424: ["<G.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", "<G.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", "<G.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", "<G.A|1180591620717411303424: 1180591620717411303425> 1180591620717411303425 'A|1180591620717411303424'", '<G: 0> 0 None', '<G: 0> 0 None'], -1180591620717411303424: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None']},
    'IntFlag EJECT operators':
        {0: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], 2: [3, 3, 3, 3, '<F: 0> 0 None', '<F: 0> 0 None'], 64: [65, 65, 65, 65, '<F: 0> 0 None', '<F: 0> 0 None'], -2: [-1, -1, -1, -1, '<F: 0> 0 None', '<F: 0> 0 None'], -65: [-65, -65, -66, -66, "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'"], 1180591620717411303424: [1180591620717411303425, 1180591620717411303425, 1180591620717411303425, 1180591620717411303425, '<F: 0> 0 None', '<F: 0> 0 None'], -1180591620717411303424: [-1180591620717411303423, -1180591620717411303423, -1180591620717411303423, -1180591620717411303423, '<F: 0> 0 None', '<F: 0> 0 None']},
    'IntFlag EJECT mask operators':
        {0: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None'], 2: ["<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", '<G: 0> 0 None', '<G: 0> 0 None'], 64: ["<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", '<G: 0> 0 None', '<G: 0> 0 None'], -2: ["<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", '<G: 0> 0 None', '<G: 0> 0 None'], -65: ["<G.A|B|188: 191> 191 'A|B|188'", "<G.A|B|188: 191> 191 'A|B|188'", "<G.B|188: 190> 190 'B|188'", "<G.B|188: 190> 190 'B|188'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'"], 1180591620717411303424: [1180591620717411303425, 1180591620717411303425, 1180591620717411303425, 1180591620717411303425, '<G: 0> 0 None', '<G: 0> 0 None'], -1180591620717411303424: [-1180591620717411303423, -1180591620717411303423, -1180591620717411303423, -1180591620717411303423, '<G: 0> 0 None', '<G: 0> 0 None']},
    'IntFlag CONFORM operators':
        {0: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], 2: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], 64: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], -2: ["<F.A|B|C: 21> 21 'A|B|C'", "<F.A|B|C: 21> 21 'A|B|C'", "<F.A|B|C: 21> 21 'A|B|C'", "<F.A|B|C: 21> 21 'A|B|C'", '<F: 0> 0 None', '<F: 0> 0 None'], -65: ["<F.A|B|C: 21> 21 'A|B|C'", "<F.A|B|C: 21> 21 'A|B|C'", "<F.B|C: 20> 20 'B|C'", "<F.B|C: 20> 20 'B|C'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'"], 1180591620717411303424: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], -1180591620717411303424: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None']},
    'IntFlag CONFORM mask operators':
        {0: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None'], 2: ["<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", '<G: 0> 0 None', '<G: 0> 0 None'], 64: ["<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", "<G.A|64: 65> 65 'A|64'", '<G: 0> 0 None', '<G: 0> 0 None'], -2: ["<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", '<G: 0> 0 None', '<G: 0> 0 None'], -65: ["<G.A|B|188: 191> 191 'A|B|188'", "<G.A|B|188: 191> 191 'A|B|188'", "<G.B|188: 190> 190 'B|188'", "<G.B|188: 190> 190 'B|188'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'"], 1180591620717411303424: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None'], -1180591620717411303424: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None']},
    'IntFlag STRICT operators':
        {0: ["<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'", '<F: 0> 0 None', '<F: 0> 0 None'], 2: ["ValueError: <flag 'F'> invalid value 3\n    given 0b0 00011\n  allowed 0b0 10101", "ValueError: <flag 'F'> invalid value 3\n    given 0b0 00011\n  allowed 0b0 10101", "ValueError: <flag 'F'> invalid value 3\n    given 0b0 00011\n  allowed 0b0 10101", "ValueError: <flag 'F'> invalid value 3\n    given 0b0 00011\n  allowed 0b0 10101", '<F: 0> 0 None', '<F: 0> 0 None'], 64: ["ValueError: <flag 'F'> invalid value 65\n    given 0b0 1000001\n  allowed 0b0 0010101", "ValueError: <flag 'F'> invalid value 65\n    given 0b0 1000001\n  allowed 0b0 0010101", "ValueError: <flag 'F'> invalid value 65\n    given 0b0 1000001\n  allowed 0b0 0010101", "ValueError: <flag 'F'> invalid value 65\n    given 0b0 1000001\n  allowed 0b0 0010101", '<F: 0> 0 None', '<F: 0> 0 None'], -2: ["ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", "ValueError: <flag 'F'> invalid value -1\n    given 0b1 11111\n  allowed 0b0 10101", '<F: 0> 0 None', '<F: 0> 0 None'], -65: ["ValueError: <flag 'F'> invalid value -65\n    given 0b1 0111111\n  allowed 0b0 0010101", "ValueError: <flag 'F'> invalid value -65\n    given 0b1 0111111\n  allowed 0b0 0010101", "ValueError: <flag 'F'> invalid value -66\n    given 0b1 0111110\n  allowed 0b0 0010101", "ValueError: <flag 'F'> invalid value -66\n    given 0b1 0111110\n  allowed 0b0 0010101", "<F.A: 1> 1 'A'", "<F.A: 1> 1 'A'"], 1180591620717411303424: ["ValueError: <flag 'F'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101", "ValueError: <flag 'F'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101", "ValueError: <flag 'F'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101", "ValueError: <flag 'F'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000000010101", '<F: 0> 0 None', '<F: 0> 0 None'], -1180591620717411303424: ["ValueError: <flag 'F'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000000010101", "ValueError: <flag 'F'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000000010101", "ValueError: <flag 'F'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000000010101", "ValueError: <flag 'F'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000000010101", '<F: 0> 0 None', '<F: 0> 0 None']},
    'IntFlag STRICT mask operators':
        {0: ["<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'", '<G: 0> 0 None', '<G: 0> 0 None'], 2: ["<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", "<G.A|B: 3> 3 'A|B'", '<G: 0> 0 None', '<G: 0> 0 None'], 64: ["ValueError: <flag 'G'>: no members with value 64", "ValueError: <flag 'G'>: no members with value 64", "ValueError: <flag 'G'>: no members with value 64", "ValueError: <flag 'G'>: no members with value 64", '<G: 0> 0 None', '<G: 0> 0 None'], -2: ["<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", "<G.MASK: 255> 255 'MASK'", '<G: 0> 0 None', '<G: 0> 0 None'], -65: ["ValueError: <flag 'G'>: no members with value 188", "ValueError: <flag 'G'>: no members with value 188", "ValueError: <flag 'G'>: no members with value 188", "ValueError: <flag 'G'>: no members with value 188", "<G.A: 1> 1 'A'", "<G.A: 1> 1 'A'"], 1180591620717411303424: ["ValueError: <flag 'G'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111", "ValueError: <flag 'G'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111", "ValueError: <flag 'G'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111", "ValueError: <flag 'G'> invalid value 1180591620717411303425\n    given 0b0 10000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 00000000000000000000000000000000000000000000000000000000000000011111111", '<G: 0> 0 None', '<G: 0> 0 None'], -1180591620717411303424: ["ValueError: <flag 'G'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000011111111", "ValueError: <flag 'G'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000011111111", "ValueError: <flag 'G'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000011111111", "ValueError: <flag 'G'> invalid value -1180591620717411303423\n    given 0b1 0000000000000000000000000000000000000000000000000000000000000000000001\n  allowed 0b0 0000000000000000000000000000000000000000000000000000000000000011111111", '<G: 0> 0 None', '<G: 0> 0 None']},
    'its own _missing_':
        ["<Decides.A: 1> Decides.A 'A'", "<Decides.A: 1> Decides.A 'A'"],
    'in, with its own _missing_':
        [True, True, True, True],
    'numeric repr':
        ["<Hex.B: 2> 2 'B'", "<Hex.A|B|0x4: 7> 7 'A|B|0x4'", '<Hex: 256> 256 None', "<Hex.A|0x100: 257> 257 'A|0x100'"],
    'a zero member':
        ["<Zero.Z: 0> 0 'Z'", "<Zero.Z: 0> 0 'Z'", "<Zero.A: 1> 1 'A'", '<Zero: 6> 6 None'],
    're':
        ['re.ASCII|re.LOCALE|re.UNICODE|re.MULTILINE|re.DOTALL|re.VERBOSE|re.DEBUG|0x1', 're.IGNORECASE', 're.ASCII|re.LOCALE|re.UNICODE|re.MULTILINE|re.DEBUG|0x1', 're.ASCII|re.LOCALE|re.UNICODE|re.MULTILINE|re.DEBUG|0xffe01', 're.NOFLAG', 're.RegexFlag(1)', 're.RegexFlag(1048576)', 're.ASCII|re.IGNORECASE|re.LOCALE|re.UNICODE|re.MULTILINE|re.DOTALL|re.VERBOSE|re.DEBUG|0x1'],
    'in, int and str mixed in':
        [[True, True, False, True, False, False, False, False], [True, False, True, False], [True, False, False]],
    'in re.RegexFlag':
        [True, True, True, True],
    're values':
        [509, 511, True],
}


def mismatches():
    return ['%s: got %r, not %r' % (k, r.get(k), EXPECTED.get(k))
            for k in sorted(set(r) | set(EXPECTED)) if r.get(k) != EXPECTED.get(k)]


RESULTS = r

if __name__ == '__main__':
    for k in EXPECTED:
        print('OK  ' if r.get(k) == EXPECTED[k] else 'FAIL', k, '' if r.get(k) == EXPECTED[k] else r.get(k))
    print(len(EXPECTED), 'checks,', len(mismatches()), 'disagreeing')
