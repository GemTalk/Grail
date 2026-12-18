"""Fixture: the first base that has a name wins, whether as a method or a value.

``class C(V, W)'' takes m from V when both have one.  Where V's was a method and
W's a value -- a plain one, a descriptor, a lambda, a decorated def -- or the
other way round, Grail often took W's: it keeps the two kinds in different
places, and copied W's onto C, or ran W's method for ``self.m()'', without
looking for V's in the other place.

Each base here tags what its m answers, so ``the first base wins'' is the check
that every answer carries V's tag.  Under CPython 3.14 all of them do.
"""
import functools

r = {}
EXPECTED = {}


def check(want):
    def run(f):
        EXPECTED[f.__name__] = want
        try:
            r[f.__name__] = f()
        except Exception as e:
            r[f.__name__] = '%s: %s' % (type(e).__name__, e)
        return f
    return run


class Data:
    def __init__(self, tag):
        self.tag = tag

    def __get__(self, obj, owner=None):
        return self if obj is None else lambda *a: self.tag

    def __set__(self, obj, value):
        obj.__dict__['m'] = value


class NonData:
    def __init__(self, tag):
        self.tag = tag

    def __get__(self, obj, owner=None):
        return lambda *a: self.tag


class Callable:
    """No descriptor: what is stored is what is read."""

    def __init__(self, tag):
        self.tag = tag

    def __call__(self, *a):
        return self.tag


def tagged(f):
    @functools.wraps(f)
    def wrapper(*a):
        return f(*a)
    return wrapper


# m as a value, and as a method.  Each is text, so that the tag is a literal.
VALUES = {
    'plain': "m = Callable('{t}')",
    'data': "m = Data('{t}')",
    'nondata': "m = NonData('{t}')",
    'function': "m = lambda self, *a: '{t}'",
    'partial': "m = functools.partialmethod(lambda self, t, *a: t, '{t}')",
}
METHODS = {
    'none': "def m(self): return '{t}'",
    'default': "def m(self, a=1): return '{t}'",
    'star': "def m(self, *a, **k): return '{t}'",
    'static': "@staticmethod\n    def m(*a): return '{t}'",
    'cls': "@classmethod\n    def m(cls): return '{t}'",
    'prop': "@property\n    def m(self): return lambda: '{t}'",
}


# A decorated def is a method whose decorator's result is a value.
DECORATED = {'decorated': "@tagged\n    def m(self): return '{t}'"}

BODIES = VALUES | DECORATED | METHODS
BOTH_WAYS = (VALUES, METHODS), (METHODS, VALUES), (DECORATED, METHODS), (DECORATED, VALUES)


def base(kind, tag, under=object):
    """A class over ``under'' whose m, of that kind, answers tag."""
    space = dict(globals(), under=under)
    exec('class Base(under):\n    ' + BODIES[kind].format(t=tag), space)
    return space['Base']


class Top:
    def top(self):
        pass


class Deep(Top):
    """A base over this one is the superclass Grail gives the class."""

    def deep(self):
        pass


def two(v, w):
    class C(v, w):
        pass
    return C


def third(v, w):
    class Z:
        def z(self):
            pass

    class C(Z, v, w):
        pass
    return C


def grandchild(v, w):
    class V1(v):
        pass

    class W1(w):
        pass

    class C(V1, W1):
        pass
    return C


def called(v, w):
    return type('C', (v, w), {})


class Asks:
    def read(self):
        return self.m

    def call(self):
        return self.m()


# Every kind is paired with each of these.
SOME = 'nondata', 'decorated', 'none', 'static'


def wrong(make, under=object, v_under=object, kinds=SOME):
    """What does not answer with the first base's tag."""
    bad = []
    for both in BOTH_WAYS:
        first, second = [[k for k in some if k in kinds] for some in both]
        ws = [(k, base(k, 'W', under)) for k in second]
        for kv in first:
            v = base(kv, 'V', v_under)
            for kw, w in ws:
                if kv not in SOME and kw not in SOME:
                    continue
                c = make(v, w)

                class Sub(c):
                    read = Asks.read
                    call = Asks.call

                    def up(self):
                        return super().m()

                obj, sub = c(), Sub()
                for how, ask in (('read', lambda: obj.m()), ('self', sub.call),
                                 ('self read', lambda: sub.read()()), ('super', sub.up),
                                 ('vars', lambda: 'm' in vars(c) or 'V')):
                    try:
                        got = ask()
                    except Exception as e:
                        got = type(e).__name__
                    if got != 'V':
                        bad.append((kv, kw, how, str(got)))
    return bad


@check([])
def two_plain_bases():
    return wrong(two)


@check([])
def the_second_base_has_the_longer_chain():
    return wrong(two, Deep, kinds=BODIES)


@check([])
def the_second_base_is_a_list():
    return wrong(two, list)


@check([])
def the_first_base_is_a_list():
    return wrong(two, v_under=list)


@check([])
def the_second_base_is_an_exception():
    return wrong(two, Exception)


@check([])
def after_a_base_without_the_name():
    return wrong(third, Deep)


@check([])
def inherited_by_both_bases():
    return wrong(grandchild, Deep)


@check([])
def a_class_type_makes():
    return wrong(called, Deep)


@check([])
def in_a_diamond():
    """The nearer class wins over the base both sides share."""
    bad = []
    for first, second in BOTH_WAYS:
        for kw in second:
            if kw not in SOME:
                continue
            shared = base(kw, 'W')

            class Other(shared):
                pass

            for kv in first:
                class C(Other, base(kv, 'V', shared)):
                    def call(self):
                        return self.m()

                got = [C().m(), C().call()]
                if got != ['V', 'V']:
                    bad.append((kv, kw, [str(g) if isinstance(g, str) else type(g).__name__ for g in got]))
    return bad


@check([('V', 'V', 'V')] * 4)
def a_bases_own_methods_call_it():
    """``self.m()'' compiled in either base, and below."""
    rows = []
    for v in base('function', 'V'), base('nondata', 'V'):
        for under in object, Deep:
            class First(v):
                def from_first(self):
                    return self.m()

            class Second(under):
                def m(self):
                    return 'W'

                def from_second(self):
                    return self.m()

            class C(First, Second):
                def own(self):
                    return self.m()
            o = C()
            rows.append((o.from_first(), o.from_second(), o.own()))
    return rows


@check((None, 5, False, "'NoneType' object is not callable"))
def none_and_a_number_hide_a_method():
    class V:
        m = None
        n = 5

    class W(Deep):
        def m(self):
            return 'W'

        def n(self):
            return 'W'

    class C(V, W):
        pass
    o = C()
    try:
        o.m()
    except TypeError as e:
        return o.m, o.n, hasattr(o.n, '__call__'), str(e)


@check([('rV', 5, 'aV', 'gV', 'cV', True, 'sV')] * 4)
def special_methods():
    def first(under):
        class V(under):
            __repr__ = lambda self: 'rV'
            __len__ = lambda self: 5
            __add__ = lambda self, o: 'aV'
            __getitem__ = lambda self, i: 'gV'
            __call__ = lambda self: 'cV'
            __contains__ = lambda self, x: True
            __str__ = lambda self: 'sV'
        return V

    def second(under):
        class W(under):
            def __repr__(self): return 'rW'
            def __len__(self): return 6
            def __add__(self, o): return 'aW'
            def __getitem__(self, i): return 'gW'
            def __call__(self): return 'cW'
            def __contains__(self, x): return False
            def __str__(self): return 'sW'
        return W
    rows = []
    for under in object, Deep, list, Exception:
        class C(first(object), second(under)):
            pass
        o = C()
        rows.append((repr(o), len(o), o + 1, o[0], o(), 3 in o, str(o)))
    return rows


@check(('property V', 'method V', 'static V', 'class V C'))
def super_reaches_the_first_base():
    class V:
        @property
        def p(self):
            return 'property V'

        def m(self):
            return 'method V'

        @staticmethod
        def s():
            return 'static V'

        @classmethod
        def c(cls):
            return 'class V ' + cls.__name__

    class W(Deep):
        p = 'W'
        m = s = c = NonData('W')

    class C(V, W):
        @property
        def p(self):
            return super().p

        def m(self):
            return super().m()

        def s(self):
            return super().s()

        @classmethod
        def c(cls):
            return super().c()
    o = C()
    return o.p, o.m(), o.s(), o.c()


@check(('static V', 'class V C', 'static V', 'class V C'))
def super_finds_a_static_or_class_method_over_a_value():
    """With one base too."""
    class W:
        s = c = NonData('W')

    class V(W):
        @staticmethod
        def s():
            return 'static V'

        @classmethod
        def c(cls):
            return 'class V ' + cls.__name__

    class C(V):
        def s(self):
            return super().s()

        def c(self):
            return super().c()

        def both(self):
            return super().s(), super().c()
    o = C()
    return (o.s(), o.c()) + o.both()


@check([('V', 'later', 'W', 'W', 'again')] * 8)
def changed_after_the_class_statement():
    """``V.m = x'' shows through C, and ``del V.m'' uncovers W's."""
    rows = []
    for under in object, Deep:
        for kv, kw in (('function', 'none'), ('nondata', 'star'),
                       ('none', 'function'), ('default', 'nondata')):
            v = base(kv, 'V')

            class C(v, base(kw, 'W', under)):
                def call(self):
                    return self.m()
            o = C()
            row = [o.call()]
            v.m = lambda self: 'later'
            row.append(o.call())
            del v.m
            row.append(o.call())
            row.append(o.m())
            v.m = lambda self: 'again'
            row.append(o.call())
            rows.append(tuple(row))
    return rows


@check([('W', 'W', 'V', 'V', 'W', 'W', 'again', 'again')] * 4)
def given_to_the_first_base_later():
    """V has no m when the class is made."""
    rows = []
    for under in object, Deep:
        for kind in 'function', 'nondata':
            class V:
                pass

            class C(V, base('none', 'W', under)):
                def call(self):
                    return self.m()
            o = C()
            row = [o.call(), o.m()]
            V.m = vars(base(kind, 'V'))['m']
            row += [o.call(), o.m()]
            del V.m
            row += [o.call(), o.m()]
            V.m = vars(base(kind, 'again'))['m']
            row += [o.call(), o.m()]
            rows.append(tuple(row))
    return rows


@check([['m', 'via'], ['m', 'via'], []])
def class_dicts():
    """C is given nothing: the name stays its bases'."""
    class V:
        m = lambda self: 'V'

    class W(Deep):
        def m(self):
            return 'W'

        def via(self):
            return self.m()

    class V2(V):
        via = NonData('V')

    class C(V2, W):
        pass
    C().via()
    return [sorted(n for n in names if not n.startswith('__'))
            for names in (set(vars(V)) | set(vars(V2)), vars(W), vars(C))]


@check((('V', 'V'), ('V', 'V'), 'stored'))
def a_store_on_the_object_or_the_class():
    class V:
        m = lambda self: 'V'

    class W(Deep):
        def m(self):
            return 'W'

        def via(self):
            return self.m()

    class C(V, W):
        pass
    a, b = C(), C()
    before = a.via(), b.via()
    a.m = lambda: 'a'
    del a.m
    after = a.via(), b.via()
    C.m = lambda self: 'stored'
    return before, after, b.via()


def ask(*calls):
    """What each call answers, or the name of what it raises."""
    answers = []
    for call in calls:
        try:
            answers.append(call())
        except Exception as e:
            answers.append(type(e).__name__)
    return answers


def own_method(shape):
    """C has an m of its own, over one base, over two, or over none that has one."""
    class V:
        if shape != 'none':
            def m(self):
                return 'V'

    class Plain(V):
        pass

    class W:
        m = NonData('W')

    class Other:
        pass

    class C(*{'one': (Plain,), 'two': (V, W), 'none': (V, Other)}[shape]):
        def m(self):
            return 'C'

        def go(self):
            return self.m()

    class Sub(C):
        def up(self):
            return super().m()
    return C, Sub


@check({'one': ['C'] * 4 + ['V'] * 4 + ['o'] * 2 + ['V'] * 4 + ['C', 'C'] + ['late'] * 3,
        'two': ['C'] * 4 + ['V'] * 4 + ['o'] * 2 + ['V'] * 4 + ['C', 'C'] + ['late'] * 3,
        'none': (['C'] * 4 + ['AttributeError'] * 4 + ['o'] * 2 + ['AttributeError'] * 4
                 + ['C', 'C'] + ['late'] * 3)})
def a_deleted_method_stays_deleted():
    """``del C.m'' uncovers the bases' m, for every object, whatever is stored
    afterwards; what was read off the class before keeps the method it read."""
    rows = {}
    for shape in 'one', 'two', 'none':
        C, Sub = own_method(shape)
        o, p, s = C(), C(), Sub()
        bound, plain = o.m, C.m
        row = ask(o.m, o.go, s.go, s.up)
        del C.m
        row += ask(lambda: o.m(), o.go, s.go, s.up)
        o.m = lambda: 'o'
        row += ask(lambda: o.m(), o.go)
        row += ask(lambda: p.m(), p.go, s.go, s.up)
        row += ask(bound, lambda: plain(o))
        C.m = lambda self: 'late'
        row += ask(lambda: p.m(), p.go, s.up)
        rows[shape] = row
    return rows


@check([('C', 1, 0), ('C', 1, 2), ('C', 0, 2), ('C', 1, 2), ('V', 1, 3), 'TypeError'])
def a_saved_method_keeps_its_keywords():
    class V:
        def m(self, a=0, *, k=0):
            return 'V', a, k

    class C(V, NonData):
        def m(self, a=0, b=0):
            return 'C', a, b
    o = C('tag')
    bound, plain = o.m, C.m
    del C.m
    return ask(lambda: bound(a=1), lambda: bound(1, b=2), lambda: plain(o, b=2),
               lambda: plain(o, 1, 2), lambda: o.m(1, k=3), lambda: bound(k=1))


@check(['C', 'C', 'AttributeError', 'AttributeError', 'AttributeError'])
def a_deleted_method_with_a_default_called_from_another():
    """The call compiles to the keyword form's own send."""
    class C:
        def m(self, a=1):
            return 'C'

        def go(self):
            return self.m()
    o, p = C(), C()
    row = ask(o.go, p.go)
    del C.m
    row += ask(o.go, p.go)
    o.m = lambda: 'o'
    return row + ask(p.go)


@check([(kind, ['B'] * 4, ['B'] * 4, ['late'] * 3, ['B'] * 4)
        for kind in BODIES if kind != 'prop'])
def a_patch_changes_what_it_was_made_on():
    """One base.  Patching an object, or a class and undoing it, as
    unittest.mock does, leaves what every other object runs: B's m, not the one
    B's hides."""
    rows = []
    for kind in BODIES:
        if kind == 'prop':
            continue

        class A:
            def m(self):
                return 'A'

        class C(base(kind, 'B', A)):
            def go(self):
                return self.m()

        class Sub(C):
            def up(self):
                return super().m()
        o, p, s = C(), C(), Sub()
        row = [ask(p.go, s.go, lambda: s.m(), s.up)]
        o.m = lambda: 'o'
        row.append(ask(p.go, s.go, lambda: s.m(), s.up))
        C.m = lambda self: 'late'
        row.append(ask(p.go, s.go, s.up))
        del C.m
        row.append(ask(p.go, s.go, lambda: s.m(), s.up))
        rows.append((kind, *row))
    return rows


@check((['go', 'own'], ['go', 'own'], ['go'], ['go', 'own']))
def the_class_dict_after_a_delete():
    def names(cls):
        return sorted(n for n in vars(cls) if not n.startswith('__'))

    class V:
        def own(self):
            return 'V'

    class W(Deep):
        own = NonData('W')

    class C(V, W):
        def own(self):
            return 'C'

        def go(self):
            return self.own()
    o = C()
    row = [names(C)]
    o.own = lambda: 'o'
    row.append(names(C))
    del C.own
    row.append(names(C))
    C.own = lambda self: 'late'
    return (*row, names(C))


class Shared:
    def m(self):
        return 'shared'

    def n(self):
        return 'shared'

    def k(self, x):
        return 'shared'


class Between(Shared):
    pass


class Wants(Shared):
    def m(self, a, *rest):
        return 'V', a


class Wide(Between, Wants):
    pass


class Unbound(Wide):
    def m(self):
        return Wide.m(self)


class Super(Wide):
    def m(self):
        return super().m()


@check(['TypeError', 'TypeError', 'TypeError', ('V', 1), ('V', 2), 'TypeError', 'TypeError'])
def a_call_with_the_wrong_number_of_arguments():
    """In a diamond whose shared base's m takes fewer: the call reaches V's m
    and is refused there.  It called itself until the stack ran out."""
    return ask(Unbound().m, Super().m, lambda: Wide.m(Wide()), lambda: Wide.m(Wide(), 1),
               lambda: Wide().m(2), lambda: Wide.m(1), lambda: Wide.m('s'))


class Options(Shared):
    """Takes more than the shared base's m and n do, all of it optional."""

    def m(self, a=2):
        return 'V', a

    def n(self, *a, **k):
        return 'V', a, k

    def k(self, x, y=3):
        return 'V', x, y


class Both(Between, Options):
    pass


class BothUnbound(Both):
    def m(self):
        return Both.m(self)

    def n(self):
        return Both.n(self)

    def k(self, x):
        return Both.k(self, x)


class BothSuper(Both):
    def m(self):
        return super().m()

    def n(self):
        return super().n()

    def k(self, x):
        return super().k(x)


class BothSuperBelow(BothSuper):
    def m(self, a=5):
        return super().m()


@check([('V', 2), ('V', (), {}), ('V', 1, 3)] * 4)
def optional_arguments_left_to_their_defaults():
    """From an override, by name and by super(): each called itself."""
    return [got for cls in (Both, BothUnbound, BothSuper, BothSuperBelow)
            for got in ask(cls().m, cls().n, lambda: cls().k(1))]


@check([['V', 'V'], ['late', 'late'], ['V', 'V'], ['first', 'first'], ['W', 'W']])
def classes_that_type_makes_changed_later():
    """With no method of their own."""
    v = type('V', (), {'m': lambda self: 'V'})
    w = type('W', (Deep,), {'m': lambda self: 'W'})
    c = type('C', (v, w), {})
    o, s = c(), type('S', (c,), {})()

    def both():
        return ask(lambda: o.m(), lambda: s.m())
    rows = [both()]
    c.m = lambda self: 'late'
    rows.append(both())
    del c.m
    rows.append(both())
    v.m = lambda self: 'first'
    rows.append(both())
    del v.m
    return [*rows, both()]


# Classes of the module itself.  Imported, as the SUnit test has them, they keep
# what is stored on them later apart from what their bodies gave them.
class First:
    def m(self):
        return 'V'


class Second(Deep):
    def m(self):
        return 'W'

    def second(self):
        return self.m()


class Joined(First, Second):
    def joined(self):
        return self.m()


class Own(Joined):
    def m(self):
        return 'own'

    def own(self):
        return self.m()


class OwnBelow(Own):
    def up(self):
        return super().m()


class JoinedBelow(Joined):
    def up(self):
        return super().m()


def through_the_module():
    o, s, b = Own(), JoinedBelow(), OwnBelow()
    return ask(lambda: o.m(), o.own, b.up, lambda: s.m(), s.joined, s.second, s.up)


@check([['own'] * 3 + ['V'] * 4,
        ['own'] * 3 + ['W'] * 4,
        ['own'] * 3 + ['first'] * 4,
        ['own'] * 3 + ['joined'] * 4,
        ['joined'] * 7,
        ['first'] * 7,
        ['W'] * 7,
        ['second'] * 7])
def classes_of_an_imported_module():
    """Stored on and deleted from, one after another.

    Never a store and then a delete of a name the class body defines: in an
    imported class Grail's delete undoes the store (D3 in
    docs/Persistent_Modules_and_Classes.md)."""
    rows = [through_the_module()]
    del First.m
    rows.append(through_the_module())
    First.m = lambda self: 'first'
    rows.append(through_the_module())
    Joined.m = NonData('joined')
    rows.append(through_the_module())
    del Own.m
    rows.append(through_the_module())
    del Joined.m
    rows.append(through_the_module())
    del First.m
    rows.append(through_the_module())
    Second.m = lambda self: 'second'
    rows.append(through_the_module())
    return rows


DISAGREEMENTS = sorted(k for k in EXPECTED if r[k] != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r' % (len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS)

if __name__ == '__main__':
    for key in EXPECTED:
        ok = r[key] == EXPECTED[key]
        print('%-50s %s' % (key, 'OK' if ok else 'FAIL'))
        if not ok:
            print('    got  %r' % (r[key],))
            print('    want %r' % (EXPECTED[key],))
    print(SUMMARY)
