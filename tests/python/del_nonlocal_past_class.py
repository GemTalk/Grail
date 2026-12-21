"""``del x`` of a ``nonlocal x`` reached past a class raises when x is unbound.

A method of a class defined in a function can declare one of the function's
locals ``nonlocal`` and delete it.  When the local is already unbound, CPython
raises NameError (DELETE_DEREF: "cannot access free variable ... in enclosing
scope"), as it does for a plain nested function.  Grail wrote nil through the
class's setter cell without looking, so the delete succeeded, and deleting
twice did not raise (#2583).  A class body inside such a method that declares
the function's local ``nonlocal`` takes the same path.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def outcome(fn):
    try:
        return ('ok', fn())
    except (NameError, UnboundLocalError) as e:
        return (type(e).__name__, str(e))


def method_deletes_unbound():
    x = 0
    del x
    class C:
        def m(self):
            nonlocal x
            del x
    return outcome(lambda: C().m())


def method_deletes_twice():
    x = 0
    class C:
        def m(self):
            nonlocal x
            del x
            return 'deleted'
    c = C()
    return outcome(c.m), outcome(c.m)


def enclosing_read_after_delete():
    x = 0
    class C:
        def m(self):
            nonlocal x
            del x
    C().m()
    try:
        return x
    except UnboundLocalError as e:
        return ('UnboundLocalError', str(e))


def reassign_after_delete():
    x = 0
    class C:
        def clear(self):
            nonlocal x
            del x
        def put(self, v):
            nonlocal x
            x = v
        def get(self):
            return x
    c = C()
    c.clear()
    c.put(5)
    first = c.get()
    c.clear()
    return first, outcome(c.get), outcome(c.clear)


def class_body_in_method_deletes_unbound():
    x = 0
    del x
    class C:
        def m(self):
            class D:
                nonlocal x
                del x
            return D
    return outcome(lambda: C().m())


def class_body_in_method_deletes_bound():
    x = 0
    class C:
        def m(self):
            class D:
                nonlocal x
                del x
            return 'deleted'
    first = outcome(lambda: C().m())
    try:
        after = x
    except UnboundLocalError as e:
        after = ('UnboundLocalError', str(e))
    return first, after, outcome(lambda: C().m())


def subclass_inherits_the_delete():
    x = 0
    class C:
        def m(self):
            nonlocal x
            del x
            return 'deleted'
    class D(C):
        pass
    return outcome(D().m), outcome(D().m)


def classmethod_deletes():
    x = 0
    class C:
        @classmethod
        def m(cls):
            nonlocal x
            del x
            return 'deleted'
    return outcome(C.m), outcome(C.m)


def nested_function_deletes_unbound():
    x = 0
    del x
    def m():
        nonlocal x
        del x
    return outcome(m)


def _results():
    return {f.__name__: f() for f in (
        method_deletes_unbound, method_deletes_twice,
        enclosing_read_after_delete, reassign_after_delete,
        class_body_in_method_deletes_unbound,
        class_body_in_method_deletes_bound, subclass_inherits_the_delete,
        classmethod_deletes, nested_function_deletes_unbound)}


EXPECTED = {
    'method_deletes_unbound': ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope"),
    'method_deletes_twice': (('ok', 'deleted'), ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope")),
    'enclosing_read_after_delete': ('UnboundLocalError', "cannot access local variable 'x' where it is not associated with a value"),
    'reassign_after_delete': (5, ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope"), ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope")),
    'class_body_in_method_deletes_unbound': ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope"),
    'class_body_in_method_deletes_bound': (('ok', 'deleted'), ('UnboundLocalError', "cannot access local variable 'x' where it is not associated with a value"), ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope")),
    'subclass_inherits_the_delete': (('ok', 'deleted'), ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope")),
    'classmethod_deletes': (('ok', 'deleted'), ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope")),
    'nested_function_deletes_unbound': ('NameError', "cannot access free variable 'x' where it is not associated with a value in enclosing scope"),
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
