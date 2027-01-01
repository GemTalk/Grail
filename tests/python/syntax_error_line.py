"""The source line and the columns of a syntax error that spans lines.

CPython's parser makes an error's text and both its columns from one line, the
line the error starts on (issue #3175):

- once the tokenizer has read past that line, the text is without its newline:
  ``f(a b`` for ``f(a b\n)``;
- the column where the error ends is turned into characters by the text of that
  first line, even when the end is on a later line, so it stops one past the
  first line's end: ``f(a`` and ten spaces before ``yy)`` ends at column 4;
- when compile() is given the name of a file that exists, and for a module that
  is imported, the line is read back from the file, with its newline.

Grail always gave the line with its newline, and the column on the end's own
line.  The compiler's errors and the lexer's have rules of their own, and stay
as they were.

Run with --emit to print EXPECTED from CPython.
"""
import importlib
import os
import shutil
import sys
import tempfile
import warnings

r = {}


def where(run):
    with warnings.catch_warnings():
        warnings.simplefilter('ignore')
        try:
            run()
        except SyntaxError as e:
            return (e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset, e.text)
    return None


SPREAD = [
    'f(a{n}yy)', 'f(a +{n}1 yy)', 'f(\u00e9\u00e9\u00e9 +{n}1 yy)', 'f(a +{n}1 \u00e9\u00e9)', 'f(a b{n})',
    '({n}a +{n}bbbbbbbbb) = 1', 'f({n}a +{n}bbbbbbbbb = 1)', 'del ({n}a +{n}bbbbbbbbb)',
    'for ({n}a +{n}bbbbbbbbb) in c: pass', '({n}a if b{n}else cccccccc) = 1',
    'x = ({n}a{n}) if bbbbbbbbb', 'x = ({n}\u00e9{n}) if bbbbbb', 'f(**k,{n}*b, not c{n})', 'f(**k,{n}*b, \u00e9 \u00e9)',
    'f(a for b in c,{n}d)', 'f(a=1,{n}b)', 'f(True{n}=1)', 'x = """a{n}b""" c', 'f(a """x{n}y""")',
    'def f(a=1,{n}b): pass', 'from a import (b,{n}c d)', 'with (a as{n}b.c d): pass',
    '{{1:{n}}}', '{{1:2,{n}3}}', '{{1:{n}*a}}', '{{1: *a{n}}}', '(a{n}).b + 1 = 2', '[a,{n}b]: int = 1',
    'x = [a b,{n}c d]', 'x = (a b){n}', '(1 if 2{n})', 'f(a.b = 1{n})', 'f(a.b = 1, {n}c)', '(print a{n})',
    'f"""{{a{n}b}}"""', '(a = 1{n})', 'if (a = 1{n}): pass', '(a{n}]', "(a 'b{n})",
]
for s in SPREAD:
    for n in ('\n', '\n          ', '\n# a comment\n '):
        src = s.format(n=n) + '\n'
        r[src] = where(lambda: compile(src, '<no such file>', 'exec'))

ONCE = ['f(a\n          yy)\n', 'f(a b\n)', 'f(a b)', 'x = (\n a\n) if b']
for s in ONCE:
    r['eval', s] = where(lambda: compile(s, '<no such file>', 'eval'))
    r['single', s] = where(lambda: compile(s, '<no such file>', 'single'))
    r['exec()', s] = where(lambda: exec(s, {}))
    r['after a line', s] = where(lambda: compile('x = (1,\n2)\n' + s, '<no such file>', 'exec'))

folder = tempfile.mkdtemp()
keep = sys.dont_write_bytecode
sys.dont_write_bytecode = True
sys.path.insert(0, folder)
try:
    for k, s in enumerate(['f(a\n          yy)\n', 'f(a +\n      1 yy)\n', 'f(\u00e9\u00e9\u00e9 +\n 1 yy)\n',
                           'f(a b\n)', 'f(a b)', 'x = (\n a\n) if b', 'def f(a, a): pass\n', '(a\n$)\n']):
        name = 'grail_error_line_%d' % k
        path = os.path.join(folder, name + '.py')
        with open(path, 'w', encoding='utf-8') as f:
            f.write(s)
        importlib.invalidate_caches()
        r['a file', s] = where(lambda: compile(s, path, 'exec'))
        r['a file, eval', s] = where(lambda: compile(s, path, 'eval'))
        r['another source', s] = where(lambda: compile('\n' + s, path, 'exec'))
        r['imported', s] = where(lambda: __import__(name))
finally:
    sys.path.remove(folder)
    sys.dont_write_bytecode = keep
    shutil.rmtree(folder)

EXPECTED = {
    'f(a\nyy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 3, 'f(a'),
    'f(a\n          yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(a'),
    'f(a\n# a comment\n yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 3, 4, 'f(a'),
    'f(a +\n1 yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 5, 'f(a +'),
    'f(a +\n          1 yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 6, 'f(a +'),
    'f(a +\n# a comment\n 1 yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 3, 6, 'f(a +'),
    'f(ééé +\n1 yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(ééé +'),
    'f(ééé +\n          1 yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 8, 'f(ééé +'),
    'f(ééé +\n# a comment\n 1 yy)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 3, 4, 'f(ééé +'),
    'f(a +\n1 éé)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 6, 'f(a +'),
    'f(a +\n          1 éé)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 6, 'f(a +'),
    'f(a +\n# a comment\n 1 éé)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 3, 6, 'f(a +'),
    'f(a b\n)\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    'f(a b\n          )\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    'f(a b\n# a comment\n )\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    '(\na +\nbbbbbbbbb) = 1\n': ("cannot assign to expression here. Maybe you meant '==' instead of '='?", 2, 1, 3, 4, 'a +'),
    '(\n          a +\n          bbbbbbbbb) = 1\n': ("cannot assign to expression here. Maybe you meant '==' instead of '='?", 2, 11, 3, 14, '          a +'),
    '(\n# a comment\n a +\n# a comment\n bbbbbbbbb) = 1\n': ("cannot assign to expression here. Maybe you meant '==' instead of '='?", 3, 2, 5, 5, ' a +'),
    'f(\na +\nbbbbbbbbb = 1)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 2, 1, 3, 4, 'a +'),
    'f(\n          a +\n          bbbbbbbbb = 1)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 2, 11, 3, 14, '          a +'),
    'f(\n# a comment\n a +\n# a comment\n bbbbbbbbb = 1)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 3, 2, 5, 5, ' a +'),
    'del (\na +\nbbbbbbbbb)\n': ('cannot delete expression', 2, 1, 3, 4, 'a +'),
    'del (\n          a +\n          bbbbbbbbb)\n': ('cannot delete expression', 2, 11, 3, 14, '          a +'),
    'del (\n# a comment\n a +\n# a comment\n bbbbbbbbb)\n': ('cannot delete expression', 3, 2, 5, 5, ' a +'),
    'for (\na +\nbbbbbbbbb) in c: pass\n': ('cannot assign to expression', 2, 1, 3, 4, 'a +'),
    'for (\n          a +\n          bbbbbbbbb) in c: pass\n': ('cannot assign to expression', 2, 11, 3, 14, '          a +'),
    'for (\n# a comment\n a +\n# a comment\n bbbbbbbbb) in c: pass\n': ('cannot assign to expression', 3, 2, 5, 5, ' a +'),
    '(\na if b\nelse cccccccc) = 1\n': ("cannot assign to conditional expression here. Maybe you meant '==' instead of '='?", 2, 1, 3, 7, 'a if b'),
    '(\n          a if b\n          else cccccccc) = 1\n': ("cannot assign to conditional expression here. Maybe you meant '==' instead of '='?", 2, 11, 3, 17, '          a if b'),
    '(\n# a comment\n a if b\n# a comment\n else cccccccc) = 1\n': ("cannot assign to conditional expression here. Maybe you meant '==' instead of '='?", 3, 2, 5, 8, ' a if b'),
    'x = (\na\n) if bbbbbbbbb\n': ("expected 'else' after 'if' expression", 2, 1, 3, 2, 'a'),
    'x = (\n          a\n          ) if bbbbbbbbb\n': ("expected 'else' after 'if' expression", 2, 11, 3, 12, '          a'),
    'x = (\n# a comment\n a\n# a comment\n ) if bbbbbbbbb\n': ("expected 'else' after 'if' expression", 3, 2, 5, 3, ' a'),
    'x = (\né\n) if bbbbbb\n': ("expected 'else' after 'if' expression", 2, 1, 3, 2, 'é'),
    'x = (\n          é\n          ) if bbbbbb\n': ("expected 'else' after 'if' expression", 2, 11, 3, 12, '          é'),
    'x = (\n# a comment\n é\n# a comment\n ) if bbbbbb\n': ("expected 'else' after 'if' expression", 3, 2, 5, 3, ' é'),
    'f(**k,\n*b, not c\n)\n': ('iterable argument unpacking follows keyword argument unpacking', 1, 6, 2, 7, 'f(**k,'),
    'f(**k,\n          *b, not c\n          )\n': ('iterable argument unpacking follows keyword argument unpacking', 1, 6, 2, 7, 'f(**k,'),
    'f(**k,\n# a comment\n *b, not c\n# a comment\n )\n': ('iterable argument unpacking follows keyword argument unpacking', 1, 6, 3, 7, 'f(**k,'),
    'f(**k,\n*b, é é)\n': ('iterable argument unpacking follows keyword argument unpacking', 1, 6, 2, 6, 'f(**k,'),
    'f(**k,\n          *b, é é)\n': ('iterable argument unpacking follows keyword argument unpacking', 1, 6, 2, 7, 'f(**k,'),
    'f(**k,\n# a comment\n *b, é é)\n': ('iterable argument unpacking follows keyword argument unpacking', 1, 6, 3, 7, 'f(**k,'),
    'f(a for b in c,\nd)\n': ('Generator expression must be parenthesized', 1, 3, 1, 15, 'f(a for b in c,'),
    'f(a for b in c,\n          d)\n': ('Generator expression must be parenthesized', 1, 3, 1, 15, 'f(a for b in c,'),
    'f(a for b in c,\n# a comment\n d)\n': ('Generator expression must be parenthesized', 1, 3, 1, 15, 'f(a for b in c,'),
    'f(a=1,\nb)\n': ('positional argument follows keyword argument', 2, 2, 2, 3, 'b)\n'),
    'f(a=1,\n          b)\n': ('positional argument follows keyword argument', 2, 12, 2, 13, '          b)\n'),
    'f(a=1,\n# a comment\n b)\n': ('positional argument follows keyword argument', 3, 3, 3, 4, ' b)\n'),
    'f(True\n=1)\n': ('cannot assign to True', 1, 3, 2, 2, 'f(True'),
    'f(True\n          =1)\n': ('cannot assign to True', 1, 3, 2, 7, 'f(True'),
    'f(True\n# a comment\n =1)\n': ('cannot assign to True', 1, 3, 3, 3, 'f(True'),
    'x = """a\nb""" c\n': ('invalid syntax', 2, 6, 2, 7, 'b""" c\n'),
    'x = """a\n          b""" c\n': ('invalid syntax', 2, 16, 2, 17, '          b""" c\n'),
    'x = """a\n# a comment\n b""" c\n': ('invalid syntax', 3, 7, 3, 8, ' b""" c\n'),
    'f(a """x\ny""")\n': ('invalid syntax', 1, 5, 2, 5, 'f(a """x'),
    'f(a """x\n          y""")\n': ('invalid syntax', 1, 5, 2, 9, 'f(a """x'),
    'f(a """x\n# a comment\n y""")\n': ('invalid syntax', 1, 5, 3, 6, 'f(a """x'),
    'def f(a=1,\nb): pass\n': ('parameter without a default follows parameter with a default', 2, 1, 2, 2, 'b): pass\n'),
    'def f(a=1,\n          b): pass\n': ('parameter without a default follows parameter with a default', 2, 11, 2, 12, '          b): pass\n'),
    'def f(a=1,\n# a comment\n b): pass\n': ('parameter without a default follows parameter with a default', 3, 2, 3, 3, ' b): pass\n'),
    'from a import (b,\nc d)\n': ('invalid syntax', 2, 3, 2, 4, 'c d)\n'),
    'from a import (b,\n          c d)\n': ('invalid syntax', 2, 13, 2, 14, '          c d)\n'),
    'from a import (b,\n# a comment\n c d)\n': ('invalid syntax', 3, 4, 3, 5, ' c d)\n'),
    'with (a as\nb.c d): pass\n': ('invalid syntax. Perhaps you forgot a comma?', 2, 1, 2, 6, 'b.c d): pass\n'),
    'with (a as\n          b.c d): pass\n': ('invalid syntax. Perhaps you forgot a comma?', 2, 11, 2, 16, '          b.c d): pass\n'),
    'with (a as\n# a comment\n b.c d): pass\n': ('invalid syntax. Perhaps you forgot a comma?', 3, 2, 3, 7, ' b.c d): pass\n'),
    '{1:\n}\n': ("expression expected after dictionary key and ':'", 1, 3, 1, 4, '{1:'),
    '{1:\n          }\n': ("expression expected after dictionary key and ':'", 1, 3, 1, 4, '{1:'),
    '{1:\n# a comment\n }\n': ("expression expected after dictionary key and ':'", 1, 3, 1, 4, '{1:'),
    '{1:2,\n3}\n': ("':' expected after dictionary key", 2, 1, 2, 0, '3}\n'),
    '{1:2,\n          3}\n': ("':' expected after dictionary key", 2, 11, 2, 0, '          3}\n'),
    '{1:2,\n# a comment\n 3}\n': ("':' expected after dictionary key", 3, 2, 3, 0, ' 3}\n'),
    '{1:\n*a}\n': ('cannot use a starred expression in a dictionary value', 2, 1, 2, 3, '*a}\n'),
    '{1:\n          *a}\n': ('cannot use a starred expression in a dictionary value', 2, 11, 2, 13, '          *a}\n'),
    '{1:\n# a comment\n *a}\n': ('cannot use a starred expression in a dictionary value', 3, 2, 3, 4, ' *a}\n'),
    '{1: *a\n}\n': ('cannot use a starred expression in a dictionary value', 1, 5, 2, 1, '{1: *a'),
    '{1: *a\n          }\n': ('cannot use a starred expression in a dictionary value', 1, 5, 2, 7, '{1: *a'),
    '{1: *a\n# a comment\n }\n': ('cannot use a starred expression in a dictionary value', 1, 5, 3, 2, '{1: *a'),
    '(a\n).b + 1 = 2\n': ("cannot assign to expression here. Maybe you meant '==' instead of '='?", 1, 1, 2, 3, '(a'),
    '(a\n          ).b + 1 = 2\n': ("cannot assign to expression here. Maybe you meant '==' instead of '='?", 1, 1, 2, 3, '(a'),
    '(a\n# a comment\n ).b + 1 = 2\n': ("cannot assign to expression here. Maybe you meant '==' instead of '='?", 1, 1, 3, 3, '(a'),
    '[a,\nb]: int = 1\n': ('only single target (not list) can be annotated', 1, 1, 2, 3, '[a,'),
    '[a,\n          b]: int = 1\n': ('only single target (not list) can be annotated', 1, 1, 2, 4, '[a,'),
    '[a,\n# a comment\n b]: int = 1\n': ('only single target (not list) can be annotated', 1, 1, 3, 4, '[a,'),
    'x = [a b,\nc d]\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9, 'x = [a b,\n'),
    'x = [a b,\n          c d]\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9, 'x = [a b,\n'),
    'x = [a b,\n# a comment\n c d]\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9, 'x = [a b,\n'),
    'x = (a b)\n\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9, 'x = (a b)\n'),
    'x = (a b)\n          \n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9, 'x = (a b)\n'),
    'x = (a b)\n# a comment\n \n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 1, 9, 'x = (a b)\n'),
    '(1 if 2\n)\n': ("expected 'else' after 'if' expression", 1, 2, 1, 8, '(1 if 2'),
    '(1 if 2\n          )\n': ("expected 'else' after 'if' expression", 1, 2, 1, 8, '(1 if 2'),
    '(1 if 2\n# a comment\n )\n': ("expected 'else' after 'if' expression", 1, 2, 1, 8, '(1 if 2'),
    'f(a.b = 1\n)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 8, 'f(a.b = 1\n'),
    'f(a.b = 1\n          )\n': ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 8, 'f(a.b = 1\n'),
    'f(a.b = 1\n# a comment\n )\n': ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 8, 'f(a.b = 1\n'),
    'f(a.b = 1, \nc)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 8, 'f(a.b = 1, \n'),
    'f(a.b = 1, \n          c)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 8, 'f(a.b = 1, \n'),
    'f(a.b = 1, \n# a comment\n c)\n': ('expression cannot contain assignment, perhaps you meant "=="?', 1, 3, 1, 8, 'f(a.b = 1, \n'),
    '(print a\n)\n': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9, '(print a'),
    '(print a\n          )\n': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9, '(print a'),
    '(print a\n# a comment\n )\n': ("Missing parentheses in call to 'print'. Did you mean print(...)?", 1, 2, 1, 9, '(print a'),
    'f"""{a\nb}"""\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 2, 'f"""{a'),
    'f"""{a\n          b}"""\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 2, 7, 'f"""{a'),
    'f"""{a\n# a comment\n b}"""\n': ('invalid syntax. Perhaps you forgot a comma?', 1, 6, 3, 3, 'f"""{a'),
    '(a = 1\n)\n': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 2, 1, 7, '(a = 1'),
    '(a = 1\n          )\n': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 2, 1, 7, '(a = 1'),
    '(a = 1\n# a comment\n )\n': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 2, 1, 7, '(a = 1'),
    'if (a = 1\n): pass\n': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 5, 1, 10, 'if (a = 1'),
    'if (a = 1\n          ): pass\n': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 5, 1, 10, 'if (a = 1'),
    'if (a = 1\n# a comment\n ): pass\n': ("invalid syntax. Maybe you meant '==' or ':=' instead of '='?", 1, 5, 1, 10, 'if (a = 1'),
    '(a\n]\n': ("closing parenthesis ']' does not match opening parenthesis '(' on line 1", 2, 1, 2, 1, ']'),
    '(a\n          ]\n': ("closing parenthesis ']' does not match opening parenthesis '(' on line 1", 2, 11, 2, 11, '          ]'),
    '(a\n# a comment\n ]\n': ("closing parenthesis ']' does not match opening parenthesis '(' on line 1", 3, 2, 3, 2, ' ]'),
    "(a 'b\n)\n": ('unterminated string literal (detected at line 1)', 1, 4, 1, 4, "(a 'b"),
    "(a 'b\n          )\n": ('unterminated string literal (detected at line 1)', 1, 4, 1, 4, "(a 'b"),
    "(a 'b\n# a comment\n )\n": ('unterminated string literal (detected at line 1)', 1, 4, 1, 4, "(a 'b"),
    ('eval', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(a'),
    ('single', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(a'),
    ('exec()', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(a'),
    ('after a line', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 3, 3, 4, 4, 'f(a'),
    ('eval', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    ('single', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    ('exec()', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    ('after a line', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 3, 3, 3, 6, 'f(a b'),
    ('eval', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b)'),
    ('single', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b)'),
    ('exec()', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b)\n'),
    ('after a line', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 3, 3, 3, 6, 'f(a b)\n'),
    ('eval', 'x = (\n a\n) if b'): ('invalid syntax', 1, 3, 1, 4, 'x = (\n'),
    ('single', 'x = (\n a\n) if b'): ("expected 'else' after 'if' expression", 2, 2, 3, 3, ' a'),
    ('exec()', 'x = (\n a\n) if b'): ("expected 'else' after 'if' expression", 2, 2, 3, 3, ' a'),
    ('after a line', 'x = (\n a\n) if b'): ("expected 'else' after 'if' expression", 4, 2, 5, 3, ' a'),
    ('a file', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 5, 'f(a\n'),
    ('a file, eval', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(a'),
    ('another source', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 3, 13, '          yy)\n'),
    ('imported', 'f(a\n          yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 5, 'f(a\n'),
    ('a file', 'f(a +\n      1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 7, 'f(a +\n'),
    ('a file, eval', 'f(a +\n      1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 6, 'f(a +'),
    ('another source', 'f(a +\n      1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 3, 11, '      1 yy)\n'),
    ('imported', 'f(a +\n      1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 7, 'f(a +\n'),
    ('a file', 'f(ééé +\n 1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(ééé +\n'),
    ('a file, eval', 'f(ééé +\n 1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(ééé +'),
    ('another source', 'f(ééé +\n 1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 3, 6, ' 1 yy)\n'),
    ('imported', 'f(ééé +\n 1 yy)\n'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 2, 4, 'f(ééé +\n'),
    ('a file', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b\n'),
    ('a file, eval', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b'),
    ('another source', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 2, 2, 2, 2, ')'),
    ('imported', 'f(a b\n)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b\n'),
    ('a file', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b)'),
    ('a file, eval', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b)'),
    ('another source', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 2, 3, 2, 6, 'f(a b)\n'),
    ('imported', 'f(a b)'): ('invalid syntax. Perhaps you forgot a comma?', 1, 3, 1, 6, 'f(a b)'),
    ('a file', 'x = (\n a\n) if b'): ("expected 'else' after 'if' expression", 2, 2, 3, 4, ' a\n'),
    ('a file, eval', 'x = (\n a\n) if b'): ('invalid syntax', 1, 3, 1, 4, 'x = (\n'),
    ('another source', 'x = (\n a\n) if b'): ("expected 'else' after 'if' expression", 3, 2, 4, 7, ') if b'),
    ('imported', 'x = (\n a\n) if b'): ("expected 'else' after 'if' expression", 2, 2, 3, 4, ' a\n'),
    ('a file', 'def f(a, a): pass\n'): ("duplicate argument 'a' in function definition", 1, 10, 1, 11, 'def f(a, a): pass\n'),
    ('a file, eval', 'def f(a, a): pass\n'): ('invalid syntax', 1, 1, 1, 4, 'def f(a, a): pass\n'),
    ('another source', 'def f(a, a): pass\n'): ("duplicate argument 'a' in function definition", 2, 10, 2, 11, None),
    ('imported', 'def f(a, a): pass\n'): ("duplicate argument 'a' in function definition", 1, 10, 1, 11, 'def f(a, a): pass\n'),
    ('a file', '(a\n$)\n'): ('invalid syntax', 2, 1, 2, 2, '$)\n'),
    ('a file, eval', '(a\n$)\n'): ('invalid syntax', 2, 1, 2, 2, '$)\n'),
    ('another source', '(a\n$)\n'): ('invalid syntax', 3, 1, 3, 2, '$)\n'),
    ('imported', '(a\n$)\n'): ('invalid syntax', 2, 1, 2, 2, '$)\n'),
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
