"""A class body that declares ``__qualname__`` or ``__module__`` global or nonlocal.

CPython's class body opens with ``__module__ = __name__`` and
``__qualname__ = '<dotted path>'`` as ordinary name stores, like
``__firstlineno__`` (#3162).  A ``global`` or ``nonlocal`` declaration of
either sends that store to the module or the enclosing function, and the
class gets what ``type.__new__`` supplies when the namespace lacks the name:
the bare class name for ``__qualname__``, the caller's ``__name__`` for
``__module__``.  A read of the name in the body is the declared binding's.
Grail stored both on the class and left the declared binding alone (#3333).

Method and nested-class qualnames are the compiler's, so they keep the
dotted path.  Module-name answers are compared with ``__name__``, so the
file gives the same results imported and run as a script.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def nonlocal_qualname():
    __qualname__ = 'x'

    class C:
        nonlocal __qualname__
        read = __qualname__

        def m(self):
            pass

        class D:
            pass
    return (C.__qualname__, '__qualname__' in C.__dict__, __qualname__, C.read,
            C.m.__qualname__, C.D.__qualname__, repr(C).endswith(".C'>"))


def nonlocal_module():
    __module__ = 'x'

    class C:
        nonlocal __module__
        read = __module__
    return (C.__module__ == __name__, '__module__' in C.__dict__,
            __module__ == __name__, C.read == __name__)


def global_qualname():
    class G:
        global __qualname__
        read = __qualname__
    return G.__qualname__, globals()['__qualname__'], G.read


def global_module():
    class H:
        global __module__
        read = __module__
    return (H.__module__ == __name__, globals()['__module__'] == __name__,
            H.read == __name__)


def both_declared_and_assigned():
    __qualname__ = 'x'
    __module__ = 'y'

    class K:
        nonlocal __qualname__, __module__
        first = (__qualname__, __module__ == __name__)
        __qualname__ = 'assigned'
        __module__ = 'massigned'
    return (K.__qualname__, K.__module__ == __name__, __qualname__, __module__,
            K.first)


def an_instance_and_a_subclass():
    __qualname__ = 'x'

    class C:
        nonlocal __qualname__

    class S(C):
        pass
    return type(C()).__qualname__, S.__qualname__, S.__mro__[1].__qualname__


def undeclared_is_unchanged():
    class P:
        read = __qualname__
        mod = __module__ == __name__
    return P.__qualname__, P.read, P.mod, P.__module__ == __name__


__qualname__ = 'gq'


class ModuleLevel:
    global __qualname__
    read = __qualname__


_AFTER_MODULE_LEVEL = __qualname__


def module_level_class():
    return ModuleLevel.__qualname__, _AFTER_MODULE_LEVEL, ModuleLevel.read


RESULTS = {}
for _f in (nonlocal_qualname, nonlocal_module, global_qualname, global_module,
           both_declared_and_assigned, an_instance_and_a_subclass,
           undeclared_is_unchanged, module_level_class):
    try:
        RESULTS[_f.__name__] = _f()
    except Exception as _e:
        RESULTS[_f.__name__] = 'raised %s: %s' % (type(_e).__name__, _e)


EXPECTED = {
    'nonlocal_qualname': ('C', False, 'nonlocal_qualname.<locals>.C', 'nonlocal_qualname.<locals>.C', 'nonlocal_qualname.<locals>.C.m', 'nonlocal_qualname.<locals>.C.D', True),
    'nonlocal_module': (True, True, True, True),
    'global_qualname': ('G', 'global_qualname.<locals>.G', 'global_qualname.<locals>.G'),
    'global_module': (True, True, True),
    'both_declared_and_assigned': ('K', True, 'assigned', 'massigned', ('both_declared_and_assigned.<locals>.K', True)),
    'an_instance_and_a_subclass': ('C', 'an_instance_and_a_subclass.<locals>.S', 'C'),
    'undeclared_is_unchanged': ('undeclared_is_unchanged.<locals>.P', 'undeclared_is_unchanged.<locals>.P', True, True),
    'module_level_class': ('ModuleLevel', 'ModuleLevel', 'ModuleLevel'),
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
