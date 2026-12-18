"""Fixture: the line a frame reports while it runs code nested in a compound
statement, read by a callee through sys._getframe and through a traceback.

  * #2420: a class statement inside a compound statement of a FUNCTION --
    an if, for, while, try, except, with or match case -- runs its body in
    a frame of its own, called from the function at the ``class'' line, not
    the compound statement's first line.  On the IR arm only: the text arm
    keeps a method-local class body in the function's frame (decision D3 of
    the P4.4 design), and its test lists the checks that read that frame.
  * #2419: a frame that calls out of an ``except*'' handler reports the
    handler's line, not the line of the ``raise'' in its ``try'' -- at module
    level, in a function, in a method, in either of two clauses, in an
    except* around a try/finally, and through a traceback.  On both arms.

Lines are found by their ``# @name'' markers, so the file can be edited
without renumbering.  Every check is CPython 3.14's answer.
"""
import os
import sys
import traceback

R = {}


def marker(name):
    with open(os.path.abspath(__file__)) as f:
        for n, text in enumerate(f, 1):
            if text.rstrip().endswith('# @' + name):
                return n
    raise LookupError(name)


def where():
    f = sys._getframe(1)
    return (f.f_code.co_name, f.f_lineno, f.f_back.f_code.co_name, f.f_back.f_lineno)


def here():
    f = sys._getframe(1)
    return (f.f_code.co_name, f.f_lineno)


class CM:
    def __enter__(self):
        return self

    def __exit__(self, *exc):
        return False


# --- #2420: a method-local class in a compound statement -----------------

def class_in_if(flag):
    if flag:
        class InIf:  # @in_if
            frame = where()  # @in_if_body
    return InIf.frame


def class_in_for():
    for _ in range(1):
        class InFor:  # @in_for
            frame = where()  # @in_for_body
    return InFor.frame


def class_in_while():
    n = 0
    while n < 1:
        n += 1
        class InWhile:  # @in_while
            frame = where()  # @in_while_body
    return InWhile.frame


def class_in_try():
    try:
        class InTry:  # @in_try
            frame = where()  # @in_try_body
    finally:
        pass
    return InTry.frame


def class_in_except():
    try:
        raise KeyError('k')
    except KeyError:
        class InExcept:  # @in_except
            frame = where()  # @in_except_body
    return InExcept.frame


def class_in_with():
    with CM():
        class InWith:  # @in_with
            frame = where()  # @in_with_body
    return InWith.frame


def class_in_match(v):
    match v:
        case 1:
            class InMatch:  # @in_match
                frame = where()  # @in_match_body
    return InMatch.frame


def class_at_top():
    x = 1
    class AtTop:  # @at_top
        frame = where()  # @at_top_body
    return AtTop.frame


def raising_class_in_if():
    if True:
        class Boom:  # @boom
            1 / 0  # @boom_body


def class_traceback():
    try:
        raising_class_in_if()
    except ZeroDivisionError as e:
        return [(fs.name, fs.lineno) for fs in traceback.extract_tb(e.__traceback__)[1:]]


R['class_in_if'] = class_in_if(True)
R['class_in_for'] = class_in_for()
R['class_in_while'] = class_in_while()
R['class_in_try'] = class_in_try()
R['class_in_except'] = class_in_except()
R['class_in_with'] = class_in_with()
R['class_in_match'] = class_in_match(1)
R['class_at_top'] = class_at_top()
R['class_traceback'] = class_traceback()


# --- #2419: a frame calling out of an except* handler ---------------------

try:
    raise ExceptionGroup('g', [ValueError(1)])
except* ValueError:
    star_module = here()  # @star_module
R['except_star_module'] = star_module


def star_in_def():
    try:
        raise ExceptionGroup('g', [ValueError(1)])
    except* ValueError:
        got = here()  # @star_def
    return got


def star_two_clauses():
    got = []
    try:
        raise ExceptionGroup('g', [ValueError(1), TypeError(2)])
    except* ValueError:
        got.append(here())  # @star_first
    except* TypeError as e:
        got.append(here())  # @star_second
    return got


def star_around_finally():
    got = []
    try:
        try:
            raise ExceptionGroup('g', [ValueError(1)])
        finally:
            got.append(here())  # @star_finally
    except* ValueError:
        got.append(here())  # @star_outer
    return got


class StarMethod:
    def run(self):
        try:
            raise ExceptionGroup('g', [ValueError(1)])
        except* ValueError:
            got = here()  # @star_method
        return got


def thrower():
    raise KeyError('k')  # @thrower


def star_traceback():
    try:
        try:
            raise ExceptionGroup('g', [ValueError(1)])
        except* ValueError:
            x = 1
            thrower()  # @star_tb_call
        except* TypeError:
            pass
    except* KeyError as e:
        got = [(fs.name, fs.lineno) for fs in traceback.extract_tb(e.exceptions[0].__traceback__)]
    return got


R['except_star_def'] = star_in_def()
R['except_star_two_clauses'] = star_two_clauses()
R['except_star_around_finally'] = star_around_finally()
R['except_star_method'] = StarMethod().run()
R['except_star_traceback'] = star_traceback()


def framed(name, fn):
    return (name, marker(fn + "_body"), fn_names[fn], marker(fn))


fn_names = {'in_if': 'class_in_if', 'in_for': 'class_in_for', 'in_while': 'class_in_while',
            'in_try': 'class_in_try', 'in_except': 'class_in_except', 'in_with': 'class_in_with',
            'in_match': 'class_in_match', 'at_top': 'class_at_top'}

EXPECTED = {
    'class_in_if': framed('InIf', 'in_if'),
    'class_in_for': framed('InFor', 'in_for'),
    'class_in_while': framed('InWhile', 'in_while'),
    'class_in_try': framed('InTry', 'in_try'),
    'class_in_except': framed('InExcept', 'in_except'),
    'class_in_with': framed('InWith', 'in_with'),
    'class_in_match': framed('InMatch', 'in_match'),
    'class_at_top': framed('AtTop', 'at_top'),
    'class_traceback': [('raising_class_in_if', marker('boom')), ('Boom', marker('boom_body'))],
    'except_star_module': ('<module>', marker('star_module')),
    'except_star_def': ('star_in_def', marker('star_def')),
    'except_star_two_clauses': [('star_two_clauses', marker('star_first')),
                                ('star_two_clauses', marker('star_second'))],
    'except_star_around_finally': [('star_around_finally', marker('star_finally')),
                                   ('star_around_finally', marker('star_outer'))],
    'except_star_method': ('run', marker('star_method')),
    'except_star_traceback': [('star_traceback', marker('star_tb_call')),
                              ('thrower', marker('thrower'))],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if R.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(R) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = R.get(key, '<missing>')
        print('%-5s %-28s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
