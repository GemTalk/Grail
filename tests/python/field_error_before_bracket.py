"""An error in an f-string's field before a bracket left open (issue #4090).

CPython's parser stops in the field, and never asks for the end of the input,
where its lexer reports the bracket.  Only when it stopped on a later line
than the bracket's is the bracket reported.  Grail always reported the bracket.

Run with --emit to print EXPECTED from CPython.
"""
import sys

r = {}


def answer(source):
    try:
        compile(source, '<s>', 'exec')
        return 'compiles'
    except SyntaxError as e:
        return [e.msg, e.lineno, e.offset, e.end_lineno, e.end_offset, e.text]


FIELDS = ['f"{a b}"', 'f"{(a b)}"', 'f"{a!x}"', 'f"{}"', 'f"{a = b}"', 'f"{a:{b c}}"', 'f"{lambda x: 1}"', 'f"{*}"',
          'f"""{a\n b}"""', 't"{a b}"', 'f"{a}"', 'f"{f"{a b}"}"',
          'f"""{a b\n}"""', 'f"""{a b}\n"""', 'f"""\n{a b}"""', 'f"""{(a b\n)}"""', 'f"""{a!x\n}"""']
AROUND = ['x = %s\n(', 'x = (%s\n', 'x = %s + (\n', 'x = %s; f(', 'x = %s\ny = [1,\n 2\n', '(\nx = %s\n', 'f(a,\n%s, [',
          'x = {%s: 1\n', 'def f():\n  return %s\n(']
for around in AROUND:
    for field in FIELDS:
        r[around % field] = answer(around % field)

EXPECTED = {
    'x = f"{a b}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = f"{a b}"\n'],
    'x = f"{(a b)}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = f"{(a b)}"\n'],
    'x = f"{a!x}"\n(': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 10, 1, 11, 'x = f"{a!x}"\n'],
    'x = f"{}"\n(': ["f-string: valid expression required before '}'", 1, 8, 1, 9, 'x = f"{}"\n'],
    'x = f"{a = b}"\n(': ["f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'x = f"{a = b}"\n'],
    'x = f"{a:{b c}}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{a:{b c}}"\n'],
    'x = f"{lambda x: 1}"\n(': ['f-string: lambda expressions are not allowed without parentheses', 1, 8, 1, 17, 'x = f"{lambda x: 1}"\n'],
    'x = f"{*}"\n(': ["f-string: expecting a valid expression after '{'", 1, 8, 1, 9, 'x = f"{*}"\n'],
    'x = f"""{a\n b}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 2, 3, 'x = f"""{a'],
    'x = t"{a b}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = t"{a b}"\n'],
    'x = f"{a}"\n(': ["'(' was never closed", 2, 1, 2, 0, '(\n'],
    'x = f"{f"{a b}"}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{f"{a b}"}"\n'],
    'x = f"""{a b\n}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b'],
    'x = f"""{a b}\n"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b}\n'],
    'x = f"""\n{a b}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 2, 2, 5, '{a b}"""\n'],
    'x = f"""{(a b\n)}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"""{(a b'],
    'x = f"""{a!x\n}"""\n(': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 12, 1, 13, 'x = f"""{a!x\n'],
    'x = (f"{a b}"\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = (f"{a b}"\n'],
    'x = (f"{(a b)}"\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = (f"{(a b)}"\n'],
    'x = (f"{a!x}"\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 11, 1, 12, 'x = (f"{a!x}"\n'],
    'x = (f"{}"\n': ["f-string: valid expression required before '}'", 1, 9, 1, 10, 'x = (f"{}"\n'],
    'x = (f"{a = b}"\n': ["f-string: expecting '!', or ':', or '}'", 1, 13, 1, 14, 'x = (f"{a = b}"\n'],
    'x = (f"{a:{b c}}"\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15, 'x = (f"{a:{b c}}"\n'],
    'x = (f"{lambda x: 1}"\n': ['f-string: lambda expressions are not allowed without parentheses', 1, 9, 1, 18, 'x = (f"{lambda x: 1}"\n'],
    'x = (f"{*}"\n': ["f-string: expecting a valid expression after '{'", 1, 9, 1, 10, 'x = (f"{*}"\n'],
    'x = (f"""{a\n b}"""\n': ["'(' was never closed", 1, 5, 1, 0, 'x = (f"""{a'],
    'x = (t"{a b}"\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = (t"{a b}"\n'],
    'x = (f"{a}"\n': ["'(' was never closed", 1, 5, 1, 0, 'x = (f"{a}"\n'],
    'x = (f"{f"{a b}"}"\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15, 'x = (f"{f"{a b}"}"\n'],
    'x = (f"""{a b\n}"""\n': ["'(' was never closed", 1, 5, 1, 0, 'x = (f"""{a b'],
    'x = (f"""{a b}\n"""\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = (f"""{a b}\n'],
    'x = (f"""\n{a b}"""\n': ["'(' was never closed", 1, 5, 1, 0, 'x = (f"""'],
    'x = (f"""{(a b\n)}"""\n': ["'(' was never closed", 1, 5, 1, 0, 'x = (f"""{(a b'],
    'x = (f"""{a!x\n}"""\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 13, 1, 14, 'x = (f"""{a!x\n'],
    'x = f"{a b}" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = f"{a b}" + (\n'],
    'x = f"{(a b)}" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = f"{(a b)}" + (\n'],
    'x = f"{a!x}" + (\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 10, 1, 11, 'x = f"{a!x}" + (\n'],
    'x = f"{}" + (\n': ["f-string: valid expression required before '}'", 1, 8, 1, 9, 'x = f"{}" + (\n'],
    'x = f"{a = b}" + (\n': ["f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'x = f"{a = b}" + (\n'],
    'x = f"{a:{b c}}" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{a:{b c}}" + (\n'],
    'x = f"{lambda x: 1}" + (\n': ['f-string: lambda expressions are not allowed without parentheses', 1, 8, 1, 17, 'x = f"{lambda x: 1}" + (\n'],
    'x = f"{*}" + (\n': ["f-string: expecting a valid expression after '{'", 1, 8, 1, 9, 'x = f"{*}" + (\n'],
    'x = f"""{a\n b}""" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 2, 3, 'x = f"""{a'],
    'x = t"{a b}" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = t"{a b}" + (\n'],
    'x = f"{a}" + (\n': ["'(' was never closed", 1, 14, 1, 0, 'x = f"{a}" + (\n'],
    'x = f"{f"{a b}"}" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{f"{a b}"}" + (\n'],
    'x = f"""{a b\n}""" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b'],
    'x = f"""{a b}\n""" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b}\n'],
    'x = f"""\n{a b}""" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 2, 2, 2, 5, '{a b}""" + (\n'],
    'x = f"""{(a b\n)}""" + (\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"""{(a b'],
    'x = f"""{a!x\n}""" + (\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 12, 1, 13, 'x = f"""{a!x\n'],
    'x = f"{a b}"; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = f"{a b}"; f(\n'],
    'x = f"{(a b)}"; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = f"{(a b)}"; f(\n'],
    'x = f"{a!x}"; f(': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 10, 1, 11, 'x = f"{a!x}"; f(\n'],
    'x = f"{}"; f(': ["f-string: valid expression required before '}'", 1, 8, 1, 9, 'x = f"{}"; f(\n'],
    'x = f"{a = b}"; f(': ["f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'x = f"{a = b}"; f(\n'],
    'x = f"{a:{b c}}"; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{a:{b c}}"; f(\n'],
    'x = f"{lambda x: 1}"; f(': ['f-string: lambda expressions are not allowed without parentheses', 1, 8, 1, 17, 'x = f"{lambda x: 1}"; f(\n'],
    'x = f"{*}"; f(': ["f-string: expecting a valid expression after '{'", 1, 8, 1, 9, 'x = f"{*}"; f(\n'],
    'x = f"""{a\n b}"""; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 2, 3, 'x = f"""{a'],
    'x = t"{a b}"; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = t"{a b}"; f(\n'],
    'x = f"{a}"; f(': ["'(' was never closed", 1, 14, 1, 0, 'x = f"{a}"; f(\n'],
    'x = f"{f"{a b}"}"; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{f"{a b}"}"; f(\n'],
    'x = f"""{a b\n}"""; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b'],
    'x = f"""{a b}\n"""; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b}\n'],
    'x = f"""\n{a b}"""; f(': ['invalid syntax. Perhaps you forgot a comma?', 2, 2, 2, 5, '{a b}"""; f(\n'],
    'x = f"""{(a b\n)}"""; f(': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"""{(a b'],
    'x = f"""{a!x\n}"""; f(': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 12, 1, 13, 'x = f"""{a!x\n'],
    'x = f"{a b}"\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = f"{a b}"\n'],
    'x = f"{(a b)}"\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = f"{(a b)}"\n'],
    'x = f"{a!x}"\ny = [1,\n 2\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 10, 1, 11, 'x = f"{a!x}"\n'],
    'x = f"{}"\ny = [1,\n 2\n': ["f-string: valid expression required before '}'", 1, 8, 1, 9, 'x = f"{}"\n'],
    'x = f"{a = b}"\ny = [1,\n 2\n': ["f-string: expecting '!', or ':', or '}'", 1, 12, 1, 13, 'x = f"{a = b}"\n'],
    'x = f"{a:{b c}}"\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{a:{b c}}"\n'],
    'x = f"{lambda x: 1}"\ny = [1,\n 2\n': ['f-string: lambda expressions are not allowed without parentheses', 1, 8, 1, 17, 'x = f"{lambda x: 1}"\n'],
    'x = f"{*}"\ny = [1,\n 2\n': ["f-string: expecting a valid expression after '{'", 1, 8, 1, 9, 'x = f"{*}"\n'],
    'x = f"""{a\n b}"""\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 2, 3, 'x = f"""{a'],
    'x = t"{a b}"\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 8, 1, 11, 'x = t"{a b}"\n'],
    'x = f"{a}"\ny = [1,\n 2\n': ["'[' was never closed", 2, 5, 2, 0, 'y = [1,'],
    'x = f"{f"{a b}"}"\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"{f"{a b}"}"\n'],
    'x = f"""{a b\n}"""\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b'],
    'x = f"""{a b}\n"""\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = f"""{a b}\n'],
    'x = f"""\n{a b}"""\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 2, 2, 2, 5, '{a b}"""\n'],
    'x = f"""{(a b\n)}"""\ny = [1,\n 2\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = f"""{(a b'],
    'x = f"""{a!x\n}"""\ny = [1,\n 2\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 12, 1, 13, 'x = f"""{a!x\n'],
    '(\nx = f"{a b}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{(a b)}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{a!x}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{a = b}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{a:{b c}}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{lambda x: 1}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{*}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"""{a\n b}"""\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = t"{a b}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{a}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"{f"{a b}"}"\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"""{a b\n}"""\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"""{a b}\n"""\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"""\n{a b}"""\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"""{(a b\n)}"""\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    '(\nx = f"""{a!x\n}"""\n': ["'(' was never closed", 1, 1, 1, 0, '('],
    'f(a,\nf"{a b}", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 4, 2, 7, 'f"{a b}", [\n'],
    'f(a,\nf"{(a b)}", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 5, 2, 8, 'f"{(a b)}", [\n'],
    'f(a,\nf"{a!x}", [': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 2, 6, 2, 7, 'f"{a!x}", [\n'],
    'f(a,\nf"{}", [': ["f-string: valid expression required before '}'", 2, 4, 2, 5, 'f"{}", [\n'],
    'f(a,\nf"{a = b}", [': ["f-string: expecting '!', or ':', or '}'", 2, 8, 2, 9, 'f"{a = b}", [\n'],
    'f(a,\nf"{a:{b c}}", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 7, 2, 10, 'f"{a:{b c}}", [\n'],
    'f(a,\nf"{lambda x: 1}", [': ['f-string: lambda expressions are not allowed without parentheses', 2, 4, 2, 13, 'f"{lambda x: 1}", [\n'],
    'f(a,\nf"{*}", [': ["f-string: expecting a valid expression after '{'", 2, 4, 2, 5, 'f"{*}", [\n'],
    'f(a,\nf"""{a\n b}""", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 6, 3, 3, 'f"""{a'],
    'f(a,\nt"{a b}", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 4, 2, 7, 't"{a b}", [\n'],
    'f(a,\nf"{a}", [': ["'[' was never closed", 2, 9, 2, 0, 'f"{a}", [\n'],
    'f(a,\nf"{f"{a b}"}", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 7, 2, 10, 'f"{f"{a b}"}", [\n'],
    'f(a,\nf"""{a b\n}""", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 6, 2, 9, 'f"""{a b'],
    'f(a,\nf"""{a b}\n""", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 6, 2, 9, 'f"""{a b}\n'],
    'f(a,\nf"""\n{a b}""", [': ['invalid syntax. Perhaps you forgot a comma?', 3, 2, 3, 5, '{a b}""", [\n'],
    'f(a,\nf"""{(a b\n)}""", [': ['invalid syntax. Perhaps you forgot a comma?', 2, 7, 2, 10, 'f"""{(a b'],
    'f(a,\nf"""{a!x\n}""", [': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 2, 8, 2, 9, 'f"""{a!x\n'],
    'x = {f"{a b}": 1\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = {f"{a b}": 1\n'],
    'x = {f"{(a b)}": 1\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 10, 1, 13, 'x = {f"{(a b)}": 1\n'],
    'x = {f"{a!x}": 1\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 11, 1, 12, 'x = {f"{a!x}": 1\n'],
    'x = {f"{}": 1\n': ["f-string: valid expression required before '}'", 1, 9, 1, 10, 'x = {f"{}": 1\n'],
    'x = {f"{a = b}": 1\n': ["f-string: expecting '!', or ':', or '}'", 1, 13, 1, 14, 'x = {f"{a = b}": 1\n'],
    'x = {f"{a:{b c}}": 1\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15, 'x = {f"{a:{b c}}": 1\n'],
    'x = {f"{lambda x: 1}": 1\n': ['f-string: lambda expressions are not allowed without parentheses', 1, 9, 1, 18, 'x = {f"{lambda x: 1}": 1\n'],
    'x = {f"{*}": 1\n': ["f-string: expecting a valid expression after '{'", 1, 9, 1, 10, 'x = {f"{*}": 1\n'],
    'x = {f"""{a\n b}""": 1\n': ["'{' was never closed", 1, 5, 1, 0, 'x = {f"""{a'],
    'x = {t"{a b}": 1\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 9, 1, 12, 'x = {t"{a b}": 1\n'],
    'x = {f"{a}": 1\n': ["'{' was never closed", 1, 5, 1, 0, 'x = {f"{a}": 1\n'],
    'x = {f"{f"{a b}"}": 1\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 12, 1, 15, 'x = {f"{f"{a b}"}": 1\n'],
    'x = {f"""{a b\n}""": 1\n': ["'{' was never closed", 1, 5, 1, 0, 'x = {f"""{a b'],
    'x = {f"""{a b}\n""": 1\n': ['invalid syntax. Perhaps you forgot a comma?', 1, 11, 1, 14, 'x = {f"""{a b}\n'],
    'x = {f"""\n{a b}""": 1\n': ["'{' was never closed", 1, 5, 1, 0, 'x = {f"""'],
    'x = {f"""{(a b\n)}""": 1\n': ["'{' was never closed", 1, 5, 1, 0, 'x = {f"""{(a b'],
    'x = {f"""{a!x\n}""": 1\n': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 1, 13, 1, 14, 'x = {f"""{a!x\n'],
    'def f():\n  return f"{a b}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 16, '  return f"{a b}"\n'],
    'def f():\n  return f"{(a b)}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 14, 2, 17, '  return f"{(a b)}"\n'],
    'def f():\n  return f"{a!x}"\n(': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 2, 15, 2, 16, '  return f"{a!x}"\n'],
    'def f():\n  return f"{}"\n(': ["f-string: valid expression required before '}'", 2, 13, 2, 14, '  return f"{}"\n'],
    'def f():\n  return f"{a = b}"\n(': ["f-string: expecting '!', or ':', or '}'", 2, 17, 2, 18, '  return f"{a = b}"\n'],
    'def f():\n  return f"{a:{b c}}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 16, 2, 19, '  return f"{a:{b c}}"\n'],
    'def f():\n  return f"{lambda x: 1}"\n(': ['f-string: lambda expressions are not allowed without parentheses', 2, 13, 2, 22, '  return f"{lambda x: 1}"\n'],
    'def f():\n  return f"{*}"\n(': ["f-string: expecting a valid expression after '{'", 2, 13, 2, 14, '  return f"{*}"\n'],
    'def f():\n  return f"""{a\n b}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 15, 3, 3, '  return f"""{a'],
    'def f():\n  return t"{a b}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 13, 2, 16, '  return t"{a b}"\n'],
    'def f():\n  return f"{a}"\n(': ["'(' was never closed", 3, 1, 3, 0, '(\n'],
    'def f():\n  return f"{f"{a b}"}"\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 16, 2, 19, '  return f"{f"{a b}"}"\n'],
    'def f():\n  return f"""{a b\n}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 15, 2, 18, '  return f"""{a b'],
    'def f():\n  return f"""{a b}\n"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 15, 2, 18, '  return f"""{a b}\n'],
    'def f():\n  return f"""\n{a b}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 3, 2, 3, 5, '{a b}"""\n'],
    'def f():\n  return f"""{(a b\n)}"""\n(': ['invalid syntax. Perhaps you forgot a comma?', 2, 16, 2, 19, '  return f"""{(a b'],
    'def f():\n  return f"""{a!x\n}"""\n(': ["f-string: invalid conversion character 'x': expected 's', 'r', or 'a'", 2, 17, 2, 18, '  return f"""{a!x\n'],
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
