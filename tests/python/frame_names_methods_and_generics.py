"""Fixture: a method's frame is named as its code object is, and carries its
receiver (#2618); a PEP 695 generic function's frame is named for the function
(#2850).

Three faults, each seen through ``sys._getframe``, ``traceback.extract_tb``
and ``inspect.stack``:

* a @classmethod's frame had no ``cls`` in ``f_locals``;
* a private method's frame was named by its mangled selector -- ``_C__p``
  where the code object, and CPython, say ``__p`` -- for instance methods,
  class methods, static methods and property accessors alike;
* on the IR arm, the frame of ``def gen[T]`` or ``def meth[T]`` was named
  ``<nested>``, while ``gen.__code__`` was right.

Checked in module-level and method-local classes, and for a def nested in a
generic function.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""
import inspect
import sys
import traceback

r = {}


def here(depth=1):
    """(co_name, co_qualname) of the caller's frame."""
    code = sys._getframe(depth).f_code
    return (code.co_name, code.co_qualname)


def tb_names(fn, *args):
    """The traceback's function names below this helper's own frame."""
    try:
        fn(*args)
    except KeyError as e:
        return [fs.name for fs in traceback.extract_tb(e.__traceback__)][1:]
    return None


def stack_name():
    """inspect.stack()'s name for the caller's frame."""
    return inspect.stack()[1].function


class C:
    @classmethod
    def k(cls):
        return sorted(sys._getframe().f_locals)

    @staticmethod
    def st(a):
        return sorted(sys._getframe().f_locals)

    def i(self, a, b=2):
        return sorted(sys._getframe().f_locals)

    @classmethod
    def k_names(cls):
        return here()

    @staticmethod
    def st_names():
        return here()

    def __p(self):
        return here()

    @classmethod
    def __c(cls):
        return here()

    @staticmethod
    def __s():
        return here()

    @classmethod
    def __c_locals(cls, a):
        return sorted(sys._getframe().f_locals)

    @property
    def __v(self):
        return here()

    @__v.setter
    def __v(self, value):
        self.seen = here()

    def __raise(self):
        raise KeyError('private')

    def __stack(self):
        return stack_name()

    def _C__plain(self):
        # A name that merely LOOKS mangled is its own name in CPython.
        return here()

    def run(self):
        out = {
            'private_instance': self.__p(),
            'private_class': self.__c(),
            'private_static': self.__s(),
            'private_class_locals': self.__c_locals(1),
            'private_getter': self.__v,
            'private_traceback': tb_names(self.__raise),
            'private_inspect': self.__stack(),
            'looks_mangled': self._C__plain(),
        }
        self.__v = 1
        out['private_setter'] = self.seen
        return out


r['classmethod_locals'] = C.k()
r['staticmethod_locals'] = C.st(1)
r['instance_locals'] = C().i(1)
r['classmethod_names'] = C.k_names()
r['staticmethod_names'] = C.st_names()
r.update(C().run())
r['private_code'] = (C._C__p.__code__.co_name, C._C__p.__code__.co_qualname)


class _Under:
    """A leading underscore is dropped from the class name when mangling."""

    def __m(self):
        return here()

    def run(self):
        return self.__m()


r['underscore_class'] = _Under().run()


def gen[T](x):
    return here()


def gen_locals[T](x):
    return sorted(sys._getframe().f_locals)


def boom[T]():
    raise KeyError('generic')


def gen_stack[T]():
    return stack_name()


def outer[T]():
    def inner():
        return here()
    return inner()


def outer_raise[T]():
    def inner():
        raise KeyError('nested')
    inner()


class K:
    def meth[T](self):
        return here()

    @classmethod
    def cmeth[T](cls):
        return here()

    @staticmethod
    def smeth[T]():
        return here()

    def __gp[T](self):
        return here()

    def boom[T](self):
        raise KeyError('generic method')

    def stack[T](self):
        return stack_name()

    def run(self):
        return self.__gp()


class Last:
    """A generic method LAST in a class body, and a generic class last in a
    class body: the body's own span used to end at its keyword."""

    def a[T](self):
        return here()

    def b[T](self):
        return (here(), sys._getframe(0).f_code.co_name)


class Holder:
    class Inner[T]:
        def m(self):
            return here()


def keep(fn):
    return fn


@keep
def decorated[T]():
    return here()


async def agen[T]():
    return here()


def ggen[T]():
    yield here()


def run_coroutine(coro):
    try:
        coro.send(None)
    except StopIteration as stop:
        return stop.value


r['generic_def'] = gen(1)
r['generic_method_last'] = Last().b()
r['generic_method_before_last'] = Last().a()
r['generic_class_last_in_body'] = Holder.Inner().m()
r['generic_decorated'] = decorated()
r['generic_coroutine'] = run_coroutine(agen())
r['generic_generator'] = next(ggen())
r['generic_def_locals'] = gen_locals(1)
r['generic_def_code'] = (gen.__code__.co_name, gen.__code__.co_qualname)
r['generic_def_traceback'] = tb_names(boom)
r['generic_def_inspect'] = gen_stack()
r['generic_nested_def'] = outer()
r['generic_nested_traceback'] = tb_names(outer_raise)
r['generic_method'] = K().meth()
r['generic_classmethod'] = K.cmeth()
r['generic_staticmethod'] = K.smeth()
r['generic_private_method'] = K().run()
r['generic_method_traceback'] = tb_names(K().boom)
r['generic_method_inspect'] = K().stack()


def local_classes():
    class L:
        def __p(self):
            return here()

        @classmethod
        def k(cls):
            return (here(), sorted(sys._getframe().f_locals))

        @staticmethod
        def __s():
            return here()

        def g[T](self):
            return here()

        def run(self):
            return (self.__p(), self.__s())

    return {
        'local_private': L().run(),
        'local_classmethod': L.k(),
        'local_generic_method': L().g(),
    }


r.update(local_classes())


def last_in_function(out):
    """A generic def LAST in a function: the function's span used to end at
    its keyword."""
    out.append(lambda: g())

    def g[T]():
        def inner():
            return here()
        return (here(), inner())


def local_class_last_generic():
    class Loc:
        def a(self):
            return here()

        def b[T](self):
            return here()
    return (Loc().a(), Loc().b())


calls = []
last_in_function(calls)
r['generic_def_last_in_function'] = calls[0]()
r['local_class_last_generic_method'] = local_class_last_generic()


EXPECTED = {
    'classmethod_locals': ['cls'],
    'staticmethod_locals': ['a'],
    'instance_locals': ['a', 'b', 'self'],
    'classmethod_names': ('k_names', 'C.k_names'),
    'staticmethod_names': ('st_names', 'C.st_names'),
    'private_instance': ('__p', 'C.__p'),
    'private_class': ('__c', 'C.__c'),
    'private_static': ('__s', 'C.__s'),
    'private_class_locals': ['a', 'cls'],
    'private_getter': ('__v', 'C.__v'),
    'private_setter': ('__v', 'C.__v'),
    'private_traceback': ['__raise'],
    'private_inspect': '__stack',
    'looks_mangled': ('_C__plain', 'C._C__plain'),
    'private_code': ('__p', 'C.__p'),
    'underscore_class': ('__m', '_Under.__m'),
    'generic_def': ('gen', 'gen'),
    'generic_def_locals': ['x'],
    'generic_def_code': ('gen', 'gen'),
    'generic_def_traceback': ['boom'],
    'generic_def_inspect': 'gen_stack',
    'generic_nested_def': ('inner', 'outer.<locals>.inner'),
    'generic_nested_traceback': ['outer_raise', 'inner'],
    'generic_method': ('meth', 'K.meth'),
    'generic_method_last': (('b', 'Last.b'), 'b'),
    'generic_method_before_last': ('a', 'Last.a'),
    'generic_class_last_in_body': ('m', 'Holder.Inner.m'),
    'generic_decorated': ('decorated', 'decorated'),
    'generic_coroutine': ('agen', 'agen'),
    'generic_generator': ('ggen', 'ggen'),
    'generic_classmethod': ('cmeth', 'K.cmeth'),
    'generic_staticmethod': ('smeth', 'K.smeth'),
    'generic_private_method': ('__gp', 'K.__gp'),
    'generic_method_traceback': ['boom'],
    'generic_method_inspect': 'stack',
    'local_private': (('__p', 'local_classes.<locals>.L.__p'),
                      ('__s', 'local_classes.<locals>.L.__s')),
    'local_classmethod': (('k', 'local_classes.<locals>.L.k'), ['cls']),
    'local_generic_method': ('g', 'local_classes.<locals>.L.g'),
    'generic_def_last_in_function': (('g', 'last_in_function.<locals>.g'),
                                     ('inner', 'last_in_function.<locals>.g.<locals>.inner')),
    'local_class_last_generic_method': (('a', 'local_class_last_generic.<locals>.Loc.a'),
                                        ('b', 'local_class_last_generic.<locals>.Loc.b')),
}

RESULTS = {k: (r.get(k, '<missing>') == v) or 'got: %r' % (r.get(k, '<missing>'),)
           for k, v in EXPECTED.items()}
if sorted(r) != sorted(EXPECTED):
    RESULTS['keys match'] = 'got: %r' % (sorted(set(r) ^ set(EXPECTED)),)


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        if v is True:
            print('OK', k)
        else:
            print('FAIL', k, v)
