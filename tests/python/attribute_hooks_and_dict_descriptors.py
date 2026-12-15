"""Fixture: attribute hooks and the descriptors behind __dict__, __doc__ and
__setattr__ behave as CPython's.

Grail ignored a class-body ``__getattribute__ = descr'' that is not a def;
never compared a non-string key in an instance __dict__ against the name
being read, so that key's __eq__ never ran; let object.__setattr__ write to a
class from a metaclass's __setattr__; listed type's docstring, a str, as
type.__dict__['__doc__']; and refused ``del obj.__dict__'', ignored an
exception's assigned __dict__, and let a module's __dict__ be assigned and
deleted.  These are test_descr's test_getattr_hooks,
test_vicious_descriptor_nonsense, test_carloverre_multi_inherit_invalid,
test_set_doc and test_set_dict.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import types

r = {}


def outcome(call):
    try:
        result = call()
        return 'ok' if result is None else result
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


# --- __getattribute__ / __getattr__ assigned in a class body ---------------

class CountingDescriptor:
    def __init__(self):
        self.counter = 0

    def __get__(self, obj, objtype=None):
        def getter(name):
            self.counter += 1
            raise AttributeError(name)
        return getter


top_descr = CountingDescriptor()


class TopLevelHooked:
    __getattribute__ = top_descr


def assigned_hooks():
    descr = CountingDescriptor()

    class A:
        __getattribute__ = descr

    class B:
        __getattr__ = descr

    class C:
        __getattribute__ = descr
        __getattr__ = descr

    counts = []
    for cls in (A, B, C):
        counts.append(outcome(lambda: getattr(cls(), 'attr')))
        counts.append(descr.counter)
    return counts


r['a_class_body_getattribute_descriptor_runs'] = assigned_hooks()
r['a_module_level_one_runs_too'] = [
    outcome(lambda: TopLevelHooked().attr), top_descr.counter]


def plain_hooks():
    class Lam:
        __getattribute__ = lambda self, name: 'lambda:' + name

    class Sub(Lam):
        pass

    class Defined:
        def __getattribute__(self, name):
            return 'def:' + name

    return [Lam().foo, Sub().bar, Defined().baz]


r['a_lambda_getattribute_is_inherited'] = plain_hooks()


# --- a non-string key in an instance __dict__ ------------------------------

def vicious():
    class Evil:
        def __hash__(self):
            return hash('attr')

        def __eq__(self, other):
            try:
                del C.attr
            except AttributeError:
                pass
            return 0

    class Descr:
        def __get__(self, ob, type=None):
            return 1

    class C:
        attr = Descr()

    c = C()
    c.__dict__[Evil()] = 0
    first = c.attr
    return [first, hasattr(c, 'attr'), 'attr' in C.__dict__]


r['a_colliding_key_is_compared_on_the_read'] = vicious()


def foreign_keys():
    class StrLike:
        def __hash__(self):
            return hash('y')

        def __eq__(self, other):
            return other == 'y'

    class P:
        cls_attr = 'class-level'

        def meth(self):
            return 'm'

    p = P()
    p.__dict__[1] = 'one'
    p.x = 'xx'
    plain = [p.x, p.cls_attr, p.meth(), p.__dict__[1]]
    p.__dict__[StrLike()] = 'via-eq'

    class Prop:
        @property
        def y(self):
            return 'prop'

    pp = Prop()
    pp.__dict__[StrLike()] = 'via-eq'
    return [plain, p.y, hasattr(p, 'nope'), pp.y]


r['other_reads_are_unchanged_and_a_property_wins'] = foreign_keys()


# --- object.__setattr__ on a class (Carlo Verre's hack) --------------------

def carloverre():
    class Invalid(type):
        def __setattr__(cls, key, value):
            object.__setattr__(cls, key, value)

    class Valid(type):
        def __setattr__(cls, key, value):
            type.__setattr__(cls, key, value)

    class SuperMeta(type):
        def __setattr__(cls, key, value):
            super().__setattr__(key, value)

    class Base:
        pass

    class CI(Base, Invalid):
        pass

    class CV(Base, Valid):
        pass

    class S(metaclass=SuperMeta):
        pass

    class Plain:
        pass

    class Meta(type):
        pass

    def store(obj):
        obj.test = True
        return obj.test

    def via_super():
        S.z = 9
        return S.z

    class Inst:
        def __setattr__(self, key, value):
            object.__setattr__(self, key, value)

    def instance():
        i = Inst()
        i.a = 1
        return i.a

    return [
        outcome(lambda: store(CI('D', (object,), {}))),
        outcome(lambda: store(CV('D', (object,), {}))),
        outcome(via_super),
        outcome(instance),
        outcome(lambda: object.__setattr__(Plain, 'x', 1)),
        outcome(lambda: Plain.__setattr__(Base, 'x', 1)),
        outcome(lambda: (Meta.__setattr__(Plain, 'q', 3), Plain.q)[1]),
        outcome(lambda: object.__setattr__(str, 'foo', 42)),
    ]


r['object_setattr_refuses_a_class'] = carloverre()


# --- type.__dict__['__doc__'] ----------------------------------------------

def doc_descriptor():
    class X:
        "elephant"

    X.__doc__ = "banana"
    doc = type.__dict__['__doc__']

    def delete_x():
        del X.__doc__

    def delete_list():
        del list.__doc__

    return [
        X.__doc__,
        type(doc).__name__,
        repr(doc),
        outcome(lambda: doc.__set__(list, 'blah')),
        outcome(lambda: doc.__delete__(X)),
        X.__doc__,
        outcome(lambda: doc.__set__(X, 'giraffe')),
        X.__doc__,
        outcome(delete_x),
        outcome(delete_list),
        outcome(lambda: doc.__set__(1, 'x')),
        doc.__get__(list)[:23],
        type.__doc__[:20],
    ]


r['type_doc_is_a_getset_descriptor'] = doc_descriptor()


# --- __dict__ assignment and deletion --------------------------------------

def instance_dict():
    class C:
        pass

    a = C()
    a.__dict__ = {'b': 1}
    first = a.b
    refused = []
    for bad in (None, [], 1):
        def assign():
            a.__dict__ = bad
        refused.append(outcome(assign))

    def delete():
        del a.__dict__

    deleted = outcome(delete)
    after = dict(a.__dict__)
    a.c = 2
    return [first, refused, deleted, after, dict(a.__dict__), hasattr(a, 'b')]


r['an_instance_dict_is_replaced_and_deleted'] = instance_dict()


class DictBase:
    pass


def module_dict():
    class Module1(types.ModuleType, DictBase):
        pass

    class Module2(DictBase, types.ModuleType):
        pass

    out = []
    for cls in (types.ModuleType, Module1, Module2):
        mod = cls('spam')

        def assign():
            mod.__dict__ = {}

        def delete():
            del mod.__dict__

        def through_the_base():
            DictBase.__dict__['__dict__'].__set__(mod, {})

        def write_through():
            mod.__dict__['spam'] = 'eggs'
            return mod.spam

        out.append([outcome(assign), outcome(delete),
                    outcome(through_the_base) if cls is not types.ModuleType else '-',
                    outcome(write_through)])
    return out


r['a_module_dict_is_read_only'] = module_dict()


def exception_dict():
    class Exception1(Exception, DictBase):
        pass

    class Exception2(DictBase, Exception):
        pass

    out = []
    for cls in (Exception, ValueError, Exception1, Exception2):
        e = cls('m')
        e.x = 2
        e.__dict__ = {'a': 1}

        def delete():
            del e.__dict__

        out.append([e.a, hasattr(e, 'x'), e.args, outcome(delete)])
    return out


r['an_exception_dict_is_replaced_not_deleted'] = exception_dict()


EXPECTED = {
    'a_class_body_getattribute_descriptor_runs':
        ['AttributeError: attr',
         1,
         'AttributeError: attr',
         2,
         'AttributeError: attr',
         4],
    'a_module_level_one_runs_too':
        ['AttributeError: attr', 1],
    'a_lambda_getattribute_is_inherited':
        ['lambda:foo', 'lambda:bar', 'def:baz'],
    'a_colliding_key_is_compared_on_the_read':
        [1, False, False],
    'other_reads_are_unchanged_and_a_property_wins':
        [['xx', 'class-level', 'm', 'one'], 'via-eq', False, 'prop'],
    'object_setattr_refuses_a_class':
        ["TypeError: can't apply this __setattr__ to CI object",
         True,
         9,
         1,
         "TypeError: can't apply this __setattr__ to type object",
         "TypeError: can't apply this __setattr__ to type object",
         3,
         "TypeError: can't apply this __setattr__ to type object"],
    'type_doc_is_a_getset_descriptor':
        ['banana',
         'getset_descriptor',
         "<attribute '__doc__' of 'type' objects>",
         "TypeError: cannot set '__doc__' attribute of immutable type 'list'",
         "TypeError: cannot delete '__doc__' attribute of immutable type 'X'",
         'banana',
         'ok',
         'giraffe',
         "TypeError: cannot delete '__doc__' attribute of immutable type 'X'",
         "TypeError: cannot set '__doc__' attribute of immutable type 'list'",
         "TypeError: descriptor '__doc__' for 'type' objects doesn't apply to "
         "a 'int' object",
         'Built-in mutable sequen',
         'type(object) -> the '],
    'an_instance_dict_is_replaced_and_deleted':
        [1,
         ["TypeError: __dict__ must be set to a dictionary, not a 'NoneType'",
          "TypeError: __dict__ must be set to a dictionary, not a 'list'",
          "TypeError: __dict__ must be set to a dictionary, not a 'int'"],
         'ok',
         {},
         {'c': 2},
         False],
    'a_module_dict_is_read_only':
        [['AttributeError: readonly attribute',
          'AttributeError: readonly attribute',
          '-',
          'eggs'],
         ['AttributeError: readonly attribute',
          'AttributeError: readonly attribute',
          'AttributeError: readonly attribute',
          'eggs'],
         ['AttributeError: readonly attribute',
          'AttributeError: readonly attribute',
          'AttributeError: readonly attribute',
          'eggs']],
    'an_exception_dict_is_replaced_not_deleted':
        [[1, False, ('m',), 'TypeError: cannot delete __dict__'],
         [1, False, ('m',), 'TypeError: cannot delete __dict__'],
         [1, False, ('m',), 'TypeError: cannot delete __dict__'],
         [1, False, ('m',), 'TypeError: cannot delete __dict__']],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-52s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
