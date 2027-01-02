"""The line of a frame at the top level of exec'd code, inside an ``except``,
``finally`` or ``with`` block (#3876).

A frame taken there, by the code itself or by a function it calls, is at the
line that is running. Grail answered the line of the statement that raised.
"""
import inspect
import sys

r = {}


def lines(source):
    """The lines exec'd source calls ``at()`` from, and those it asks for itself."""
    out = []

    def at():
        out.append(sys._getframe(1).f_lineno)

    exec(compile(source, 'x.py', 'exec'), {'sys': sys, 'r': out, 'L': at})
    return out


r['handler'] = lines(
    'try:\n'
    '  1/0\n'
    'except ZeroDivisionError as e:\n'
    '  L()\n'
    '  L()\n'
    '  r.append((sys._getframe().f_lineno, e.__traceback__.tb_frame.f_lineno, e.__traceback__.tb_lineno))\n'
    'L()\n')
r['finally_after_handler'] = lines(
    'try:\n'
    '  1/0\n'
    'except ZeroDivisionError:\n'
    '  L()\n'
    'finally:\n'
    '  L()\n'
    '  L()\n'
    'L()')
r['finally_alone'] = lines(
    'try:\n'
    '  L()\n'
    'finally:\n'
    '  L()\n'
    'L()')
r['else_clause'] = lines(
    'try:\n'
    '  L()\n'
    'except E: pass\n'
    'else:\n'
    '  L()\n'
    'L()')
r['with_body'] = lines(
    'with open("/dev/null") as f:\n'
    '  L()\n'
    '  L()\n'
    'L()')
r['handler_in_a_loop'] = lines(
    'for i in range(2):\n'
    '  try:\n'
    '    L()\n'
    '    1/0\n'
    '  except ZeroDivisionError:\n'
    '    L()\n'
    '    continue\n'
    'L()')
r['nested_handlers'] = lines(
    'try:\n'
    '  try:\n'
    '    1/0\n'
    '  except ZeroDivisionError:\n'
    '    L()\n'
    '    [][1]\n'
    'except IndexError:\n'
    '  L()\n'
    '  x = [L() for i in (1,)]\n'
    '  L()')
r['finally_in_a_loop'] = lines(
    'while True:\n'
    '  L()\n'
    '  try:\n'
    '    L()\n'
    '    break\n'
    '  finally:\n'
    '    L()\n'
    'L()')
r['except_star'] = lines(
    'try:\n'
    '  raise ExceptionGroup("g", [ValueError()])\n'
    'except* ValueError:\n'
    '  L()\n'
    'L()')


def positions():
    frame = inspect.stack()[1]
    seen.append((frame.lineno, frame.positions.lineno, frame.positions.col_offset,
                 frame.positions.end_col_offset))


seen = []
exec(compile('try:\n    1 / 0\nexcept ZeroDivisionError:\n    x = 1, positions()\npositions()\n',
             'x.py', 'exec'), {'positions': positions})
r['positions_in_a_handler'] = seen

EXPECTED = {
    'handler': [4, 5, (6, 6, 2), 7],
    'finally_after_handler': [4, 6, 7, 8],
    'finally_alone': [2, 4, 5],
    'else_clause': [2, 5, 6],
    'with_body': [2, 3, 4],
    'handler_in_a_loop': [3, 6, 3, 6, 8],
    'nested_handlers': [5, 8, 9, 10],
    'finally_in_a_loop': [2, 4, 7, 8],
    'except_star': [4, 5],
    'positions_in_a_handler': [(4, 4, 11, 22), (5, 5, 0, 11)],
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
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
