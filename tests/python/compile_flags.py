"""compile()'s flags are a C int, checked as CPython checks them.

CPython's argument clinic converts ``flags`` to a C int before
builtin_compile_impl runs (Python/bltinmodule.c), and that function checks
it against a mask before it looks at the mode:

- a flags value that is not an integer, and has no __index__, is the
  TypeError ``'float' object cannot be interpreted as an integer``;
- an integer outside a C int is ``OverflowError: Python int too large to
  convert to C int``;
- a bit outside PyCF_MASK | PyCF_MASK_OBSOLETE | PyCF_COMPILE_MASK is
  ``ValueError: compile(): unrecognised flags``, and that comes before a bad
  mode is reported.

Grail ignored a non-integer altogether (``flags=1.5`` compiled, and so did
True, which is 1), took every integer, and used a mask of its own: every
bit from 0x400 up was accepted and every bit below refused.  So CO_NESTED
0x10, which CPython still accepts as obsolete and which
``__future__.nested_scopes.compiler_flag`` names, was a ValueError
(test_future_stmt's test_future_flags), while 0x800, 0x10000 and every bit
from 0x2000000 up, which CPython refuses, compiled.

Left out: PyCF_DONT_IMPLY_DEDENT 0x200, which CPython accepts and Grail
still refuses, because Grail does not implement it (it makes a block still
open at the end of single input invalid).  And ``flags=None``, which is
CPython's TypeError, while Grail reads None as a flags argument not given.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import __future__
import sys


class Idx:
    def __init__(self, n):
        self.n = n

    def __index__(self):
        return self.n


def outcome(fn):
    try:
        return type(fn()).__name__
    except (TypeError, ValueError, OverflowError) as e:
        return '%s: %s' % (type(e).__name__, e)


def flags(f, src='', mode='exec'):
    return outcome(lambda: compile(src, '<s>', mode, f))


def _results():
    out = {}
    for b in range(34):
        if b != 9:
            out['bit %#x' % (1 << b)] = flags(1 << b)
    for name in __future__.all_feature_names:
        out['__future__.%s' % name] = flags(getattr(__future__, name).compiler_flag)
    every = 0
    for name in __future__.all_feature_names:
        every |= getattr(__future__, name).compiler_flag
    out['every __future__ flag'] = flags(every)
    out['every accepted bit but 0x200'] = flags(0x1FEF410)
    out['every accepted bit but 0x200, and 0x800'] = flags(0x1FEF410 | 0x800)
    for label, f in (('1.5', 1.5), ("'1'", '1'), ("b'1'", b'1'), ('[]', []), ('True', True),
                     ('False', False), ('Idx(0x10)', Idx(0x10)), ('Idx(1)', Idx(1)),
                     ('-1', -1), ('2**31 - 1', 2**31 - 1), ('2**31', 2**31),
                     ('-2**31', -2**31), ('-2**31 - 1', -2**31 - 1), ('2**64', 2**64)):
        out['flags ' + label] = flags(f)
    out['Idx(0x400) asks for an AST'] = flags(Idx(0x400), 'x', 'eval')
    out['flags before mode: 1'] = flags(1, '', 'nomode')
    out['flags before mode: 1.5'] = flags(1.5, '', 'nomode')
    out['flags before mode: 2**31'] = flags(2**31, '', 'nomode')
    out['mode after good flags: 0x10'] = flags(0x10, '', 'nomode')
    out['keyword flags=0x10'] = outcome(lambda: compile('', '<s>', 'exec', flags=0x10))
    out['keyword flags=1'] = outcome(lambda: compile('', '<s>', 'exec', flags=1))
    out['keyword flags=1.5'] = outcome(lambda: compile('', '<s>', 'exec', flags=1.5, dont_inherit=True))
    return out


EXPECTED = {
    'bit 0x1': 'ValueError: compile(): unrecognised flags',
    'bit 0x2': 'ValueError: compile(): unrecognised flags',
    'bit 0x4': 'ValueError: compile(): unrecognised flags',
    'bit 0x8': 'ValueError: compile(): unrecognised flags',
    'bit 0x10': 'code',
    'bit 0x20': 'ValueError: compile(): unrecognised flags',
    'bit 0x40': 'ValueError: compile(): unrecognised flags',
    'bit 0x80': 'ValueError: compile(): unrecognised flags',
    'bit 0x100': 'ValueError: compile(): unrecognised flags',
    'bit 0x400': 'Module',
    'bit 0x800': 'ValueError: compile(): unrecognised flags',
    'bit 0x1000': 'code',
    'bit 0x2000': 'code',
    'bit 0x4000': 'code',
    'bit 0x8000': 'code',
    'bit 0x10000': 'ValueError: compile(): unrecognised flags',
    'bit 0x20000': 'code',
    'bit 0x40000': 'code',
    'bit 0x80000': 'code',
    'bit 0x100000': 'code',
    'bit 0x200000': 'code',
    'bit 0x400000': 'code',
    'bit 0x800000': 'code',
    'bit 0x1000000': 'code',
    'bit 0x2000000': 'ValueError: compile(): unrecognised flags',
    'bit 0x4000000': 'ValueError: compile(): unrecognised flags',
    'bit 0x8000000': 'ValueError: compile(): unrecognised flags',
    'bit 0x10000000': 'ValueError: compile(): unrecognised flags',
    'bit 0x20000000': 'ValueError: compile(): unrecognised flags',
    'bit 0x40000000': 'ValueError: compile(): unrecognised flags',
    'bit 0x80000000': 'OverflowError: Python int too large to convert to C int',
    'bit 0x100000000': 'OverflowError: Python int too large to convert to C int',
    'bit 0x200000000': 'OverflowError: Python int too large to convert to C int',
    '__future__.nested_scopes': 'code',
    '__future__.generators': 'code',
    '__future__.division': 'code',
    '__future__.absolute_import': 'code',
    '__future__.with_statement': 'code',
    '__future__.print_function': 'code',
    '__future__.unicode_literals': 'code',
    '__future__.barry_as_FLUFL': 'code',
    '__future__.generator_stop': 'code',
    '__future__.annotations': 'code',
    'every __future__ flag': 'code',
    'every accepted bit but 0x200': 'Module',
    'every accepted bit but 0x200, and 0x800': 'ValueError: compile(): unrecognised flags',
    'flags 1.5': "TypeError: 'float' object cannot be interpreted as an integer",
    "flags '1'": "TypeError: 'str' object cannot be interpreted as an integer",
    "flags b'1'": "TypeError: 'bytes' object cannot be interpreted as an integer",
    'flags []': "TypeError: 'list' object cannot be interpreted as an integer",
    'flags True': 'ValueError: compile(): unrecognised flags',
    'flags False': 'code',
    'flags Idx(0x10)': 'code',
    'flags Idx(1)': 'ValueError: compile(): unrecognised flags',
    'flags -1': 'ValueError: compile(): unrecognised flags',
    'flags 2**31 - 1': 'ValueError: compile(): unrecognised flags',
    'flags 2**31': 'OverflowError: Python int too large to convert to C int',
    'flags -2**31': 'ValueError: compile(): unrecognised flags',
    'flags -2**31 - 1': 'OverflowError: Python int too large to convert to C int',
    'flags 2**64': 'OverflowError: Python int too large to convert to C int',
    'Idx(0x400) asks for an AST': 'Expression',
    'flags before mode: 1': 'ValueError: compile(): unrecognised flags',
    'flags before mode: 1.5': "TypeError: 'float' object cannot be interpreted as an integer",
    'flags before mode: 2**31': 'OverflowError: Python int too large to convert to C int',
    'mode after good flags: 0x10': "ValueError: compile() mode must be 'exec', 'eval' or 'single'",
    'keyword flags=0x10': 'code',
    'keyword flags=1': 'ValueError: compile(): unrecognised flags',
    'keyword flags=1.5': "TypeError: 'float' object cannot be interpreted as an integer",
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
