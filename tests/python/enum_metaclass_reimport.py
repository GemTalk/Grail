"""Fixture (#2322): a class that writes no ``metaclass='' takes its metaclass
from its bases on EVERY import, not from the import before.

enum_metaclass_reimport_body.py defines a metaclass IDM, an enum IDE that
names it, and E2 and E3, which inherit it.  The body is imported three times
in one process, the way ``del sys.modules[name]'' and a fresh import, or
test.support.import_helper.import_fresh_module, re-import a module.

Grail reuses a module-level class's identity across imports (the canonical
class registry), and records a class's metaclass per session, keyed by the
class.  E2's first build left a record of its own, and the second build's
inheriting walk started at E2 and stopped there: E2 dispatched to the FIRST
import's IDM (``metacls is IDM'' False in IDM.__new__), and an attribute of
the metaclass read through E2 came from that IDM too.  Both are checked here
after each import, beside the members.

type(E2) is not checked: it answers EnumType rather than IDM on EVERY import,
the first included -- a separate defect (an enum's metaclass declared in
Smalltalk wins over a more derived recorded one).

Run as ``./grail tests/python/enum_metaclass_reimport.py'' on either arm.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'enum_metaclass_reimport_body'


def load(n):
    sys.modules.pop(BODY, None)
    del sys.__dict__.setdefault('_grail_2322_log', [])[:]
    sys._grail_2322_generation = n
    m = __import__(BODY)
    return m, list(sys._grail_2322_log)


r = {}
E2_OBJECTS = []
for n in (1, 2, 3):
    m, log = load(n)
    E2_OBJECTS.append(m.E2)
    r['dispatch_%d' % n] = log
    r['metaclass_attr_%d' % n] = (m.IDE.GENERATION, m.E2.GENERATION, m.E3.GENERATION)
    r['members_%d' % n] = ([e.name for e in m.E2], m.E2.A == 'a', isinstance(m.E2.B, str),
                           [e.value for e in m.E3])
sys.modules.pop(BODY, None)
del sys._grail_2322_log
del sys._grail_2322_generation

# Not a check: CPython mints a new E2 per import, Grail reuses the first
# (which is what exposed #2322).  EnumMetaclassReimportTestCase asserts it is
# reused, so the fixture is known to exercise the reuse.
E2_REUSED = E2_OBJECTS[0] is E2_OBJECTS[1] is E2_OBJECTS[2]
del E2_OBJECTS

EXPECTED = {}
for n in (1, 2, 3):
    EXPECTED['dispatch_%d' % n] = [('IDE', True), ('E2', True), ('E3', True)]
    EXPECTED['metaclass_attr_%d' % n] = (n, n, n)
    EXPECTED['members_%d' % n] = (['A', 'B'], True, True, ['c'])

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
