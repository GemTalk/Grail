"""Fixture: module-level class statements behave as CPython's do.

Plan step P4.4 moves a module-level class statement from a text helper of
the statement seam (ModuleBodySeam, P4.1) to the P3 class-build emitter's IR
helper.  module_classes_ir_body.py is a body of such statements, and every
check here holds on main on both arms BEFORE that move, so it pins what the
move must keep:

  * the name is unbound above the statement, and bound by it; a second
    class statement of one name rebinds it, and ``class B(B)'' reads the old;
  * a plain class's namespace: __name__, __qualname__, __module__, __doc__,
    attributes reading earlier ones, staticmethod and classmethod;
  * a class body's control flow, comprehension, walrus (bound in the class),
    locals() and module-global reads;
  * nested classes' qualnames;
  * classes in an if, a try (body, handler, finally), a for (a new class per
    iteration) and a with;
  * class decorators applied bottom-up, from the module's frame at their own
    lines, a raising one's traceback, and one that replaces the class;
  * a metaclass's __prepare__, __new__ and __init__ with class keywords, and
    the metaclass inherited by a subclass;
  * __init_subclass__ with a class keyword, and __set_name__;
  * zero-argument super() and __class__ where the module name holds the
    defining class;
  * Enum and IntFlag, a dataclass, NamedTuple and TypedDict, __slots__,
    annotations, PEP 695 generic classes (one decorated);
  * an error in a class body leaves the name as it was.

What P4.4 is expected to CHANGE is left out; module_classes_ir_body.py's
docstring lists it.  The text arm (GRAIL_IR_CODEGEN=0) must give the same
answers.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_classes_ir_body'
BODY_FILE = os.path.join(HERE, BODY + '.py')


def marker_line(name, path=BODY_FILE):
    with open(path) as f:
        for n, text in enumerate(f, 1):
            if text.rstrip().endswith('# @' + name):
                return n
    raise LookupError(name)


def load():
    sys.modules.pop(BODY, None)
    return __import__(BODY)


ml = marker_line
m = load()
r = dict(m.R)

EXPECTED = {
    'unbound_before': 'NameError',
    'plain': ('Plain', 'Plain', True, "Plain's docstring.", 1, 2, 'm', 's', 'Plain',
              'Plain.m', True),
    'body': (1, 'if', 'caught', [0, 1, 4], False,
             [('body', 'start'), ('body', 0), ('body', 1), ('body', 2)]),
    'walrus': (6, 5, False),
    'reads_globals': ('g', ['v']),
    'nested': ('Outer.Inner', 'Outer.Inner.Deepest', 'Outer.Inner.im', 'im'),
    'rebinding': ('first', 'second', 'Derived', 'again', 'Derived>Base'),
    'compound': ('if', 'try', 'except', 'finally', [0, 1], True, 1, 'with'),
    'decorators': (('inner', 'outer'),
                   [('apply', 'inner', 'Decorated'), ('apply', 'outer', 'Decorated')],
                   ('replaced', 'Replaced')),
    'decorator_lines': [ml('deco_inner'), ml('deco_outer')],
    'decorator_callers': ['<module>', '<module>'],
    'decorator_raises': [('<module>', ml('deco_boom')), ('boom', ml('boom_raise'))],
    'metaclass': (True, True, 'mint', True,
                  [('prepare', 'WithMeta', ['flavour']), ('body', 'WithMeta'),
                   ('new', 'WithMeta', True), ('init', 'WithMeta'),
                   ('prepare', 'InheritsMeta', []), ('new', 'InheritsMeta', True),
                   ('init', 'InheritsMeta')]),
    'init_subclass': ([('Registered', 'r1'), ('Unkeyed', None)], ('Registered', 'f')),
    'super': ('grand>child>base', 'child make SuperChild', 'child make SuperGrandchild',
              'SuperChild'),
    'enum': (['RED', 'GREEN'], 2, 'RED=1', 6, True),
    'dataclass': (m.Point(1, 2), True, ['x', 'y']),
    'namedtuple': (m.NT(1, 'b'), ('a', 'b'), True),
    'typeddict': ({'k': 1}, ['k']),
    'slots': ('AttributeError', 1, ('a', 'b')),
    'annotations': (['a', 'b'], None),
    'generic': (['T'], 3, ['K', 'V'], ('generic',)),
    'body_error': ('before', 'ZeroDivisionError'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-40s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
