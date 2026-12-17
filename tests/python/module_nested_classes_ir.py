"""Fixture: class statements NESTED in a module-level compound statement --
an if or elif, a try (body, handler, else, finally, except*), a with, a for
or while loop (body and else) and a match case -- on the IR arm (plan step
P4.4c).

module_nested_classes_ir_body.py records them; module_nested_classes_ir_raise.py
raises out of such a class body at import, four ways.  Every check is
CPython 3.14's answer:

  * the class body is a frame of its own, named for the class, whose f_back
    is ``<module>'' at the ``class'' line, in every kind of compound
    statement (#2348);
  * an error out of its body, caught at module scope, has an entry for the
    class's frame, through a function it calls and through a finally; a
    ``with'' sees it in __exit__ with that traceback;
  * in a loop every iteration builds a new class with a fresh namespace, and
    break, continue and the loop's else behave;
  * each match case builds its own class;
  * the header is evaluated in __build_class__ order, and the decorators are
    applied from the module frame at their own lines, once per iteration in
    a loop; a raising decorator leaves the name unbound;
  * a try, a comprehension and a nested class in such a body run in its frame;
  * an uncaught error from such a body, walked to the importer.

KNOWN holds CPython's answer where Grail does not give it yet, kept out of
DISAGREEMENTS.  It is empty: its one entry, ``except_star_frame'' -- a frame
that called out of an ``except*'' handler read the line of the raise in its
``try'' -- is an ordinary check since #2419 was fixed.

Checked on the IR arm (ModuleClassesIRTestCase).  The text arm keeps a class
body in the module frame and evaluates the header as it did (decision D3 of
the P4.4 design); the test lists what it answers there.
"""
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_nested_classes_ir_body'
RAISE = 'module_nested_classes_ir_raise'


def marker_line(name, module):
    with open(os.path.join(HERE, module + '.py')) as f:
        for n, text in enumerate(f, 1):
            if text.rstrip().endswith('# @' + name):
                return n
    raise LookupError(name)


def load(name):
    sys.modules.pop(name, None)
    return __import__(name)


def raise_frames(what):
    os.environ['GRAIL_NESTED_CLASSES_FIXTURE_RAISE'] = what
    try:
        load(RAISE)
    except Exception as e:
        frames = traceback.extract_tb(e.__traceback__)
        return (type(e).__name__, [(fs.name, fs.lineno) for fs in frames
                                   if os.path.basename(fs.filename) == RAISE + '.py'],
                os.environ.get('GRAIL_NESTED_CLASSES_FIXTURE_SEEN', '').split())
    finally:
        os.environ.pop('GRAIL_NESTED_CLASSES_FIXTURE_RAISE', None)
        os.environ.pop('GRAIL_NESTED_CLASSES_FIXTURE_SEEN', None)
        sys.modules.pop(RAISE, None)
    return None


def bl(name):
    return marker_line(name, BODY)


def rl(name):
    return marker_line(name, RAISE)


def framed(name):
    """A class body's where(): its frame at the marked line, called from
    ``<module>'' at the class line."""
    return (name, bl(name_marker[name] + '_body'), '<module>', bl(name_marker[name]))


name_marker = {
    'InIf': 'in_if', 'InElif': 'in_elif', 'InTry': 'in_try', 'InExcept': 'in_except',
    'InFinally': 'in_finally', 'InTryElse': 'in_try_else', 'InExceptStar': 'in_except_star',
    'InWith': 'in_with', 'InFor': 'in_for', 'ForElse': 'for_else', 'InWhile': 'in_while',
    'MatchFrame': 'match_frame', 'Deep': 'deep',
}

m = load(BODY)
r = dict(m.R)
r['raise_if'] = raise_frames('if')
r['raise_loop'] = raise_frames('loop')
r['raise_with'] = raise_frames('with')
r['raise_try'] = raise_frames('try')

EXPECTED = {
    'if': (framed('InIf'), framed('InElif'), 'InIf', True),
    'module_line_after': bl('module_line_after'),
    'try': (framed('InTry'), framed('InExcept'), framed('InFinally'), framed('InTryElse')),
    'body_raises': ([('<module>', bl('body_raises')), ('BodyRaises', bl('body_raises_raise'))],
                    False),
    'body_calls': [('<module>', bl('calls_helper')), ('CallsHelper', bl('calls_helper_call')),
                   ('body_helper', bl('helper_raise'))],
    'finally_raise': ['finally', [('<module>', bl('fin_raises')), ('FinRaises', bl('fin_raise'))]],
    'with': (framed('InWith'),
             [(None, None), ('RuntimeError', [('<module>', bl('with_raises')),
                                              ('WithRaises', bl('with_raise'))]),
              (None, None)],
             False, True),
    'handler_name': ('named', False),
    'for': ([0, 1, 2], [[0], [1], [2]], 3, True, framed('InFor'), ['InFor', 'InFor', 'InFor']),
    'for_break': ([0, 2, 3], 3, False, framed('ForElse')),
    'while': ([0, 1, 2], 3, framed('InWhile'), 3),
    'match': ([('one', 'Matched'), ('two', 'Matched'), (3, 'Matched'), ('default', 'Matched')],
              'default'),
    'match_frame': framed('MatchFrame'),
    'header_order': ['d1', 'd2', 'b1', 'k1', 'body', ('meta', 'Ordered'),
                     ('apply', 'd2', 'Ordered', '<module>', bl('deco_d2')),
                     ('apply', 'd1', 'Ordered', '<module>', bl('deco_d1'))],
    'decorated_in_loop': ['Stamped', 1, 'Stamped', 3],
    'decorator_raises': ([('<module>', bl('deco_boom')), ('boom', bl('boom_raise'))], False),
    'body_frame_holds': (['Catches'], ['Comprehends'], ('Inner', 'Outer'), 'Outer.Inner'),
    'deep': [(1, framed('Deep')), 'done'],
    'raise_if': ('KeyError', [('<module>', rl('raise_if_class')), ('InIf', rl('raise_if'))], []),
    'raise_loop': ('IndexError', [('<module>', rl('raise_loop_class')),
                                  ('InLoop', rl('raise_loop'))], []),
    'raise_with': ('RuntimeError', [('<module>', rl('raise_with_class')),
                                    ('InWith', rl('raise_with'))], ['exit:RuntimeError']),
    'raise_try': ('LookupError', [('<module>', rl('raise_try_class')),
                                  ('InTry', rl('raise_try'))], ['exit:None', 'finally']),
    'except_star_frame': framed('InExceptStar'),
}

KNOWN = {}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if r.get(k, '<missing>') != KNOWN[k])

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(list(EXPECTED) + list(KNOWN)))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-24s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        actual = r.get(key, '<missing>')
        print('%-5s %-24s -> %r' % ('OK' if actual == KNOWN[key] else 'KNOWN', key, actual))
    print(SUMMARY)
