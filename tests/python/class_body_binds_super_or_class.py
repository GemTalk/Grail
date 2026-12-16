"""Fixture: ``super'' and ``__class__'' read in a class body (#2375, #2376).

CPython reads every name in a class body with LOAD_NAME: the class namespace,
then the globals and builtins.  So a body that binds ``super'' or ``__class__''
reads ITS binding, like any other name -- by assignment, def, import, loop
target, walrus -- and before the binding runs it reads the builtin ``super''
(or, for ``__class__'', raises NameError, even inside a method whose own
``__class__'' cell is in reach: a name the body binds is a local of the body).
Grail gave both spellings branches of their own that answered the builtin and
the enclosing class's cell whatever the body bound.

A zero-argument ``super()'' whose frame is a class body has no argument 0, so
it raises ``RuntimeError: super(): no arguments'' wherever the class sits; a
module-level class read itself by name before it was bound (TypeError) and a
class in a method bound a proxy over the method's receiver.

The HEADER of a def a class body builds as a value -- one in an ``if'' or a
``try'', whose decorators and defaults the body evaluates -- reads ``__class__''
as the body does: NameError with no enclosing class, the enclosing method's
class inside one, the body's own binding when it makes one.  A lambda there
closes over the class's own cell, and so does a class annotation's
``__annotate__'' (``x: __class__'' is the class).

The module-wide binding of ``super'' is super_bound_later_in_module.py: it
shadows the name for the whole module, so it cannot share a file.
"""


def keep(v):
    def deco(f):
        f.kept = v
        return f
    return deco


def attempt(fn):
    try:
        return repr(fn())
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


import os.path

r = {}


# ---- #2375: a class body that binds ``super'' reads its binding
class SuperAssign:
    super = 1
    x = super + 1


class SuperDef:
    def super(self):
        pass
    x = super.__name__


class SuperImport:
    from os import path as super
    x = super is os.path


class SuperLoop:
    for super in (5,):
        pass
    x = super


class SuperIf:
    if True:
        super = 11
    x = super


class SuperWalrus:
    y = (super := 7) + 1
    x = super


class SuperBeforeAfter:
    a = super.__name__
    super = 3
    b = super


class SuperDefault:
    super = 21

    def m(self, s=super):
        return s


class SuperDecorator:
    super = 22

    @keep(super)
    def m(self):
        pass


class SuperOuter:
    class Inner:
        super = 4
        x = super + 1


class SuperBoundOutside:
    super = 9

    class Inner:
        x = super.__name__        # the outer class body is not on the chain


class Base:
    def hi(self):
        return 'Base'


class SuperMethodUnaffected(Base):
    super = 5                     # the method's super() is the builtin

    def hi(self):
        return super().hi()


def local_super():
    class C:
        super = 2
        x = super + 1

    class D:
        a = super.__name__
        super = 3
        b = super

    class E(Base):
        super = 6

        def hi(self):
            return super().hi()
    return (C.x, D.a, D.b, E().hi())


r['super_bound'] = repr((SuperAssign.x, SuperDef.x, SuperImport.x, SuperLoop.x,
                         SuperIf.x, SuperWalrus.x, SuperWalrus.y))
r['super_before_after'] = repr((SuperBeforeAfter.a, SuperBeforeAfter.b))
r['super_header'] = repr((SuperDefault().m(), SuperDecorator.m.kept))
r['super_nested'] = repr((SuperOuter.Inner.x, SuperBoundOutside.Inner.x))
r['super_method_unaffected'] = SuperMethodUnaffected().hi()
r['super_method_local'] = attempt(local_super)


# ---- #2375: a class body that binds ``__class__'' reads its binding
class ClassAssign:
    __class__ = 5
    x = __class__


class ClassDefault:
    __class__ = 6

    def m(self, c=__class__):
        return c


class ClassDecorator:
    __class__ = 5

    @keep(__class__)
    def m(self):
        pass


class ClassDef:
    def __class__(self):
        pass
    x = __class__.__name__


class ClassImport:
    from os import sep as __class__
    x = __class__ == os.sep


class ClassMethodUnaffected:
    __class__ = 13

    def m(self):
        return __class__


class ClassHost:
    def run(self):
        class X:
            try:
                a = __class__     # a local of the body: not Host's cell
            except NameError as e:
                a = 'NameError'
            __class__ = 12
            b = __class__
        return (X.a, X.b)


def local_class():
    class C:
        __class__ = 5
        x = __class__

        def m(self, c=__class__):
            return c
    return (C.x, C().m())


r['class_bound'] = repr((ClassAssign.x, ClassDefault().m(), ClassDecorator.m.kept,
                         ClassDef.x, ClassImport.x))
r['class_method_unaffected'] = repr(ClassMethodUnaffected().m() is ClassMethodUnaffected)
r['class_before_binding_in_method'] = attempt(lambda: ClassHost().run())
r['class_method_local'] = attempt(local_class)


# ---- #2375: a zero-argument super() in a class body raises RuntimeError
def body_super_local():
    try:
        class D:
            s = super()
        return 'no error'
    except RuntimeError as e:
        return 'RuntimeError: %s' % e


try:
    class ModuleBodySuper:
        s = super()
    r['body_super_module'] = 'no error'
except RuntimeError as e:
    r['body_super_module'] = 'RuntimeError: %s' % e

try:
    class NestedBodySuperOuter:
        class Inner:
            s = super()
    r['body_super_nested'] = 'no error'
except RuntimeError as e:
    r['body_super_nested'] = 'RuntimeError: %s' % e

r['body_super_local'] = body_super_local()


class BodySuperHost:
    def run(self):
        try:
            class X:
                s = super()
            return 'no error'
        except RuntimeError as e:
            return 'RuntimeError: %s' % e


r['body_super_in_method'] = BodySuperHost().run()


# ---- #2376: the header of a def built as a value reads ``__class__'' as the body
try:
    class TryDefault:
        try:
            def m(self, c=__class__):
                return c
        except NameError:
            m = 'NameError'
    r['header_try_default'] = TryDefault.m if isinstance(TryDefault.m, str) else 'bound'
except Exception as e:
    r['header_try_default'] = '%s: %s' % (type(e).__name__, e)

try:
    class IfDefault:
        if True:
            def m(self, *, c=__class__):
                return c
    r['header_if_default'] = 'bound'
except NameError:
    r['header_if_default'] = 'NameError'

try:
    class IfDecorator:
        if True:
            @keep(__class__)
            def m(self):
                pass
    r['header_if_decorator'] = 'bound'
except NameError:
    r['header_if_decorator'] = 'NameError'


class IfLambdaDefault:
    if True:
        def m(self, f=lambda: __class__):
            return f()


class IfBody:
    if True:
        def m(self):
            return __class__


class IfBound:
    __class__ = 6
    if True:
        def m(self, c=__class__):
            return c


r['header_if_lambda_and_body'] = repr((IfLambdaDefault().m() is IfLambdaDefault,
                                       IfBody().m() is IfBody, IfBound().m()))


def local_headers():
    out = []
    try:
        class C:
            if True:
                def m(self, c=__class__):
                    return c
        out.append('bound')
    except NameError:
        out.append('NameError')
    try:
        class D:
            if True:
                @keep(__class__)
                def m(self):
                    pass
        out.append('bound')
    except NameError:
        out.append('NameError')

    class E:
        if True:
            def m(self, f=lambda: __class__):
                return f()

    class F:
        __class__ = 6
        if True:
            def m(self, c=__class__):
                return c
    out.append(E().m() is E)
    out.append(F().m())
    return tuple(out)


class HeaderHost:
    def run(self):
        class C:
            if True:
                def m(self, c=__class__):
                    return c
        return C().m() is HeaderHost


r['header_method_local'] = attempt(local_headers)
r['header_in_method'] = attempt(lambda: HeaderHost().run())


# ---- #2376's related shape: a PEP 649 class annotation's ``__class__'' is the class
class Annotated:
    x: __class__ = 1


def local_annotation():
    class C:
        x: __class__ = 1
    return C.__annotations__['x'] is C


r['annotation'] = repr((Annotated.__annotations__['x'] is Annotated,
                        attempt(local_annotation)))


# ---- LAST, because it binds the module's ``__class__'': a body's ``global __class__''
def global_class():
    class C:
        global __class__
        __class__ = 7
        x = __class__
    return C.x


r['global_class'] = attempt(global_class)


EXPECTED = {
    'super_bound': "(2, 'super', True, 5, 11, 7, 8)",
    'super_before_after': "('super', 3)",
    'super_header': '(21, 22)',
    'super_nested': "(5, 'super')",
    'super_method_unaffected': 'Base',
    'super_method_local': "(3, 'super', 3, 'Base')",
    'class_bound': "(5, 6, 5, '__class__', True)",
    'class_method_unaffected': 'True',
    'class_before_binding_in_method': "('NameError', 12)",
    'class_method_local': '(5, 5)',
    'body_super_module': 'RuntimeError: super(): no arguments',
    'body_super_nested': 'RuntimeError: super(): no arguments',
    'body_super_local': 'RuntimeError: super(): no arguments',
    'body_super_in_method': 'RuntimeError: super(): no arguments',
    'header_try_default': 'NameError',
    'header_if_default': 'NameError',
    'header_if_decorator': 'NameError',
    'header_if_lambda_and_body': '(True, True, 6)',
    'header_method_local': "('NameError', 'NameError', True, 6)",
    'header_in_method': 'True',
    'annotation': "(True, 'True')",
    'global_class': '7',
}

CHECKS = sorted(EXPECTED)


if __name__ == '__main__':
    for k in CHECKS:
        actual = r[k]
        print('%-32s %s %s' % (k, 'OK ' if actual == EXPECTED[k] else 'DIFF', actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-32s %s is not in EXPECTED' % (extra, 'DIFF'))
