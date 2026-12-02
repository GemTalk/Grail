"""Fixture: a ``del`` in ``exec()``'d source takes the name out of the locals
mapping (#2367).

CPython's ``exec(src, g, l)`` runs ``del a`` as DELETE_NAME on ``l``, so the
key leaves the mapping.  Grail runs the source in a scope seeded from ``g``
and then ``l``, and writes the scope's bindings back into ``l`` afterwards.
The write-back told a deleted name from one the source never bound by whether
it had been seeded -- but only what ``g`` seeded was recorded, so a name that
came from ``l`` and was deleted looked never bound, and stayed in ``l``.  In a
class body the locals mapping is the class namespace (a ``ClassBodyLocals``),
which was read live rather than seeded, so the ``del`` found nothing to delete
and raised NameError.

Every expectation is CPython 3.14's, verified by running this file directly.

* ``issue_2367``: the issue's repro -- a dict, a function's ``locals()``, a
  module-level class and a class in a function.
* ``dict``: a delete after a binding in the same source, a delete and a new
  binding, a delete and a rebinding, a delete before a raise (the write-back
  runs on the way out), the two-argument form, and a delete of a name only the
  globals hold, which leaves the locals alone.
* ``class_bare``: a bare ``exec('del a, b')`` in a class body, in a class in a
  function, and with a binding in the same source.
* ``class_locals``: ``exec(src, globals(), locals())`` -- a delete then a
  rebinding, a second delete of the name (NameError, the attribute gone), and
  a delete of a name the class never bound (NameError).
"""

r = {}


def own(d):
    return {k: v for k, v in d.items() if k != '__builtins__'}


# -- issue_2367 ---------------------------------------------------------------

d = {'a': 1}
exec('del a', {}, d)


def f():
    a = 1
    l = locals()
    exec('del a', globals(), l)
    return l


class IssueC:
    a = 1
    exec('del a', globals(), locals())


def make_local_class():
    class C:
        a = 1
        exec('del a', globals(), locals())
    return hasattr(C, 'a')


r['issue_2367'] = (d, f(), hasattr(IssueC, 'a'), make_local_class())

# -- dict ---------------------------------------------------------------------

results = []
d = {'a': 1}
exec('a = 2\ndel a', {}, d)
results.append(d)
d = {'a': 1, 'b': 2}
exec('del a\nc = b', {}, d)
results.append(d)
d = {'a': 1}
exec('del a\na = 5', {}, d)
results.append(d)
d = {'a': 1}
try:
    exec('del a\nraise ValueError', {}, d)
except ValueError:
    results.append(d)
g = {'a': 1}
exec('del a', g)
results.append(own(g))
d = {'b': 2}
g = {'a': 1, 'b': 'g'}
exec('del b', g, d)
results.append((d, own(g)))
r['dict'] = results

# -- class_bare ---------------------------------------------------------------


class Bare:
    a = 1
    b = 2
    exec('del a, b')
    c = 3


def make_bare_local():
    class C:
        a = 1
        exec('del a')
    return hasattr(C, 'a')


class BindDel:
    a = 1
    exec('b = a + 1\ndel a')


r['class_bare'] = ((hasattr(Bare, 'a'), hasattr(Bare, 'b'), Bare.c),
                   make_bare_local(),
                   (hasattr(BindDel, 'a'), BindDel.b))

# -- class_locals -------------------------------------------------------------


class Rebind:
    a = 1
    exec('del a\na = 9', globals(), locals())


class Twice:
    a = 1
    try:
        exec('del a\ndel a', globals(), locals())
    except NameError as e:
        msg = str(e)


class Missing:
    try:
        exec('del zz', globals(), locals())
    except NameError as e:
        msg = str(e)


r['class_locals'] = (Rebind.a, (hasattr(Twice, 'a'), Twice.msg), Missing.msg)


EXPECTED = {
    'issue_2367': ({}, {}, False, False),
    'dict': [{}, {'b': 2, 'c': 2}, {'a': 5}, {}, {}, ({}, {'a': 1, 'b': 'g'})],
    'class_bare': ((False, False, 3), False, (False, 2)),
    'class_locals': (9, (False, "name 'a' is not defined"), "name 'zz' is not defined"),
}

KEYS = sorted(EXPECTED)


if __name__ == '__main__':
    for key in KEYS:
        print('%-5s %-12s -> %r' % ('OK' if r[key] == EXPECTED[key] else 'FAIL', key, r[key]))
