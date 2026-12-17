"""Fixture: the frames and evaluation order of a MODULE-LEVEL class statement
on the IR arm (plan step P4.4b).

module_class_frames_ir_body.py records them; module_class_frames_ir_raise.py
raises out of a class statement at import, three ways.  Every check is
CPython 3.14's answer:

  * a class body is a frame of its own, named for the class, whose f_back
    is ``<module>'' at the ``class'' line, and which reads the line it is at,
    in a try, an if and a for too (#2348);
  * a class in a class body is a frame of its own, whose f_back is the outer
    class's;
  * a try or a with in a class body catches in the class's frame;
  * a comprehension in a class body runs in the class's frame (PEP 709);
  * the header is evaluated in __build_class__ order: decorators, bases,
    keywords, then the body and the metaclass (#2257);
  * an uncaught error from a class body, from a function it calls, and from
    its metaclass, walked to the importer.

  * a class body's code starts at the ``class'' line, or at its first
    decorator's when it has one, module-level and method-local (#2412);
  * the class-body frame's f_locals is the class namespace, live, and so is
    what builtins.locals(), vars() and dir() called as values read there,
    module-level and method-local, also after a body of the same name raised
    and while one of the same name is running further out; a write through
    locals() binds the class (#2410).

KNOWN holds CPython's answer where Grail's IR arm does not give it yet, kept
out of DISAGREEMENTS.  It is empty now.

Checked on the IR arm (ModuleClassesIRTestCase).  The text arm keeps a class
body in the module frame and evaluates the header as it did, decision D3 of
the P4.4 design; the test lists what it answers there.
"""
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_class_frames_ir_body'
RAISE = 'module_class_frames_ir_raise'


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
    os.environ['GRAIL_FRAMES_FIXTURE_RAISE'] = what
    try:
        load(RAISE)
    except Exception as e:
        frames = traceback.extract_tb(e.__traceback__)
        return (type(e).__name__, [(fs.name, fs.lineno) for fs in frames
                                   if os.path.basename(fs.filename) == RAISE + '.py'])
    finally:
        os.environ.pop('GRAIL_FRAMES_FIXTURE_RAISE', None)
        sys.modules.pop(RAISE, None)
    return None


def bl(name):
    return marker_line(name, BODY)


def rl(name):
    return marker_line(name, RAISE)


m = load(BODY)
r = dict(m.R)
r['raise_body'] = raise_frames('body')
r['raise_call'] = raise_frames('call')
r['raise_meta'] = raise_frames('meta')

framed = bl('framed')
EXPECTED = {
    'body_frame': (('Framed', bl('framed_first'), '<module>', framed),
                   ('Framed', bl('framed_second'), '<module>', framed),
                   ('Framed', bl('framed_after_try'), '<module>', framed),
                   ('Framed', bl('framed_in_if'), '<module>', framed),
                   ('Framed', bl('framed_in_for'), '<module>', framed)),
    'module_line_after': bl('module_line_after'),
    'header_order': ['d1', 'd2', 'b1', 'k1', 'body', ('meta', 'Ordered')],
    'body_caught': (['Catches'], ['Catches']),
    'comprehension_frame': ['Comprehends'],
    'nested_frame': ('Inner', 'Outer'),
    'raise_body': ('KeyError', [('<module>', rl('class_body_raises')), ('BodyRaises', rl('raise_body'))]),
    'raise_call': ('TypeError', [('<module>', rl('class_calls')), ('CallsAMethod', rl('call_method')),
                                 ('method_raises', rl('raise_method'))]),
    'raise_meta': ('ValueError', [('<module>', rl('class_built')), ('__new__', rl('raise_meta'))]),
    'decorated_first_line': bl('deco_first'),
    'plain_first_line': bl('plain_first'),
    'local_first_lines': (bl('local_deco_first'), bl('local_plain_first'), 'A'),
    'class_body_locals': (['a', 'm'], ['a', 'by_locals', 'm'], ['a', 'by_locals', 'by_vars', 'm'],
                          ['a', 'by_dir', 'by_locals', 'by_vars', 'frame', 'm'], (1, ['a', 'm']),
                          ['a', 'b', 'by_dir', 'by_frame', 'by_locals', 'by_vars', 'frame', 'm', 'values']),
    'local_class_body_locals': (['b', 'm'], ['b', 'by_locals', 'm'], ['b', 'by_locals', 'by_vars', 'm'],
                                ['b', 'by_dir', 'by_locals', 'by_vars', 'm']),
    'class_body_locals_write': 3,
    'recursive_class_body_locals': (['c', 'inner'], 2),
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
