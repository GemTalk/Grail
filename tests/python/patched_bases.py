"""A class attribute assigned or deleted at run time is what every class with that
class in its MRO uses, also when they name it as a second base, when the class only
inherited what was replaced, and after an assignment to __bases__.
"""


def patch_over_an_inherited_def():
    """F inherits m, and is the second base of M, which has a copy of H's."""
    class Base:
        pass

    class H:
        def m(self):
            return 'H'

        def __repr__(self):
            return 'H'

        def __len__(self):
            return 1

        def call(self):
            return self.m()

    class K(Base):
        pass

    class F(H):
        pass

    class M(K, F):
        pass

    class Own(K, F):
        def call(self):
            return self.m()

    class Below(M):
        pass

    def seen():
        return [(o.m(), o.call(), repr(o), len(o)) for o in (F(), M(), Own(), Below())]

    def patch(cls, tag, size):
        cls.m = lambda self: tag
        cls.__repr__ = lambda self: tag
        cls.__len__ = lambda self: size
    out = [seen()]
    patch(F, 'F', 2)
    out.append(seen())
    patch(H, 'h', 3)
    out.append(seen())
    del F.m, F.__repr__, F.__len__
    out.append(seen())
    patch(K, 'K', 4)
    out.append(seen())
    return out


SEQUENCES = (
    'LH L= dL H', 'LH L= dL LH L=', 'BL L= dL LH L= dL B', 'HL L= dL LH L= dL', 'H F=', 'BH F= H',
    'H F= L dF H', 'BL L= L= L= HB', 'F= dF HL', 'L L= F= dF B HL', 'L= B LH BL K= LB HB', 'L L= H', 'BL L= LB HB',
    'BL L= L= BH', 'L= BL L= HB', 'L= HL G= BL HB', 'M= BH K= F= L HL', 'HB HL F= M= B K= HB',
    'HL F= H L L= G= BH HL', 'H K= M= BH G= BL', 'B G= HB B M= dG H', 'BH HB G= K= HB dH',
    'LH BH G= HL G= B', 'H LH HL M= HB L= L= G= B', 'L F= dF B H', 'BL H LH L= BL B L=')


def sequence(steps, name, function, hooked, use):
    """Assign F.__bases__ ('BL' is Base, L), X.name ('X=') and delete it ('dX'),
    and after each step what an F, a subclass and a class with F second use."""
    log = []

    class Base:
        pass

    class L:
        pass

    H = hooked(log)

    class F(Base):
        def put(self):
            self.y = 2

    class G(F):
        def put(self):
            self.y = 2

    class K(Base):
        pass

    class M(K, F):
        def put(self):
            self.y = 2
    classes = {'B': Base, 'L': L, 'H': H, 'F': F, 'G': G, 'K': K, 'M': M}
    objects = F(), G(), M()
    out = []
    for count, step in enumerate(steps.split()):
        if step[-1] == '=':
            setattr(classes[step[0]], name, function(log, step[0] + str(count)))
        elif step[0] == 'd':
            delattr(classes[step[1]], name)
        else:
            F.__bases__ = tuple(classes[c] for c in step)
        del log[:]
        for o in objects:
            use(o)
            log.append('/')
        out.append(''.join(log))
    return ' '.join(out)


def sequences(name, function, hooked, use):
    """H has a def, and then a function type() is given; the same is used."""
    def built(log):
        return type('H', (), {name: vars(hooked(log))[name]})
    out = [sequence(steps, name, function, hooked, use) for steps in SEQUENCES]
    return out, out == [sequence(steps, name, function, built, use) for steps in SEQUENCES]


def methods():
    def hooked(log):
        class H:
            def m(self):
                log.append('H')
        return H

    def use(o):
        if hasattr(o, 'm'):
            o.m()
    return sequences('m', lambda log, tag: lambda self: log.append(tag), hooked, use)


def special_methods():
    def hooked(log):
        class H:
            def __repr__(self):
                log.append('H')
                return ''
        return H
    return sequences('__repr__', lambda log, tag: lambda self: log.append(tag) or '', hooked, repr)


def store_hooks():
    def hooked(log):
        class H:
            def __setattr__(self, name, value):
                log.append('H')
        return H

    def use(o):
        o.x = 1
        o.put()
    return sequences('__setattr__', lambda log, tag: lambda self, n, v: log.append(tag), hooked, use)


def defs_after_new_bases():
    """H's are defs here, and m is called by a method."""
    class Base:
        pass

    class L:
        pass

    class H:
        def m(self):
            return 'H'

        def __repr__(self):
            return 'H'

        def call(self):
            return self.m()

    class F(Base):
        pass

    class M(Base):
        pass

    class N(M, F):
        pass
    out = []
    for bases in (L, H), (H,), (Base,), (Base, H), (H, L), (Base, L), (L, H):
        F.__bases__ = bases
        for patched in True, False:
            if patched:
                L.m = lambda self: 'L'
                L.__repr__ = lambda self: 'L'
            else:
                del L.m, L.__repr__
            out.append([(getattr(o, 'm', str)() in ('H', 'L') and o.m(), hasattr(o, 'call') and o.call(),
                         repr(o) if len(repr(o)) == 1 else 'default') for o in (F(), N())])
    return out


def reads_after_new_bases():
    class Base:
        def m(self):
            return 'Base'

    class H:
        def m(self):
            return 'H'

        def __init__(self, x=1):
            pass

        def __repr__(self):
            return 'H'

        def __eq__(self, other):
            return 'eq'

        def __setattr__(self, name, value):
            pass

    class F(Base):
        pass

    class G(F):
        pass
    names = 'm', '__init__', '__repr__', '__eq__', '__setattr__', '__getattribute__'
    out = []
    for bases in (Base,), (H,), (Base,), (Base, H), (H, Base):
        F.__bases__ = bases
        out.append([[getattr(cls, n) is getattr(of, n, None) for n in names]
                    for cls in (F, G) for of in (object, Base, H)])
    return out


def default_arguments_after_new_bases():
    """A default argument, __init__ and a @classmethod, which were read before the
    bases changed."""
    class Base:
        pass

    class H:
        def __init__(self, x=1):
            self.i = x

        def m(self, x=1):
            return 'H', x

        @classmethod
        def c(cls, x=1):
            return 'Hc', x

    class J:
        def __init__(self, a, b=3):
            self.i = a, b

        def m(self):
            return 'J'

        @classmethod
        def c(cls):
            return 'Jc'

    def attempt(f):
        try:
            return f()
        except (TypeError, AttributeError) as e:
            return type(e).__name__
    out = []
    for changes in (((H, Base), (Base, H)), ((H, Base), (Base,)), ((Base, H), (J, Base)), ((J,), (Base, H)),
                    ((Base, J), (Base, H)), ((Base, H), (Base, J))):
        class F(Base):
            pass

        class G(F):
            pass

        class K(Base):
            pass

        class M(K, F):
            pass
        for bases in changes:
            F.__bases__ = bases
            f, g, m = [(attempt(lambda: c(4).m()), attempt(lambda: c(4).m(5)), attempt(lambda: c(4).i),
                        attempt(lambda: c(4, 5).i), attempt(lambda: c.c()), attempt(lambda: c.c(3)),
                        [c.__init__ is of.__init__ for of in (object, H, J)]) for c in (F, G, M)]
            out.append(f if f == g == m else (f, g, m))
    return out


def made_after_the_store():
    """The stores come before, between and after the class statements, which make F
    with H as its second base and then M and N with F or M as theirs (#4149)."""
    def plain():
        class H:
            def m(self, a=4):
                return 'H', a

            def __repr__(self):
                return 'H'

            def call(self):
                return self.m(), self.m(a=1)
        return H, lambda tag: lambda self, a=5: (tag, a)

    def varargs():
        class H:
            def m(self, a=4, *b, k=3):
                return 'H', a, b, k

            def __repr__(self):
                return 'H'

            def call(self):
                return self.m(1), self.m(1, 5, 6, k=7)
        return H, lambda tag: lambda self, *a, **k: (tag, a, k)

    def on_the_class():
        class H:
            @classmethod
            def m(cls, a=1):
                return 'H', cls.__name__, a

            def __repr__(self):
                return 'H'

            def call(self):
                return self.m(2)
        return H, lambda tag: classmethod(lambda cls, a=1: (tag, cls.__name__, a))

    def through_super():
        class P:
            def m(self):
                return 'P'

        class H(P):
            def m(self):
                return 'H' + super().m()

            def __repr__(self):
                return 'H'

            def call(self):
                return self.m()
        return H, lambda tag: lambda self: tag

    def run(kind, steps):
        H, patch = kind()

        class B:
            pass

        class K(B):
            pass

        class J(B):
            pass
        classes = {'H': H, 'K': K}
        out = []
        for count, step in enumerate(steps.split()):
            if step == 'F':
                class F(B, H):
                    pass
                classes['F'] = F
            elif step == 'M':
                class M(K, F):
                    pass
                classes['M'] = M
            elif step == 'O':
                class M(K, F):
                    def call(self):
                        return 'own', self.m()
                classes['M'] = M
            elif step == 'N':
                class N(J, M):
                    pass
                classes['N'] = N
            elif step[0] == '=':
                classes[step[1]].m = patch(step[1] + str(count))
                classes[step[1]].__repr__ = lambda self, tag=step: tag
            else:
                del classes[step[1]].m, classes[step[1]].__repr__
            out.append([(c, classes[c]().m(), classes[c]().call(), repr(classes[c]())[:1])
                        for c in 'FMN' if c in classes and hasattr(classes[c], 'm')])
        return out
    return [run(kind, steps) for kind in (plain, varargs, on_the_class, through_super) for steps in (
        '=H F M N', '=H F O', 'F =H M N', 'F =F M N', '=H F =F M N', '=H F M N =H', '=H F M -H N',
        'F =F -F M N', '=H =H F M =M N', '=K =H F M N')]


RESULTS = {
    'patch_over_an_inherited_def': [[('H', 'H', 'H', 1), ('H', 'H', 'H', 1), ('H', 'H', 'H', 1), ('H', 'H', 'H', 1)],
                                   [('F', 'F', 'F', 2), ('F', 'F', 'F', 2), ('F', 'F', 'F', 2), ('F', 'F', 'F', 2)],
                                   [('F', 'F', 'F', 2), ('F', 'F', 'F', 2), ('F', 'F', 'F', 2), ('F', 'F', 'F', 2)],
                                   [('h', 'h', 'h', 3), ('h', 'h', 'h', 3), ('h', 'h', 'h', 3), ('h', 'h', 'h', 3)],
                                   [('h', 'h', 'h', 3), ('K', 'K', 'K', 4), ('K', 'K', 'K', 4), ('K', 'K', 'K', 4)]],
    'methods': (['H/H/H/ L1/L1/L1/ H/H/H/ H/H/H/', 'H/H/H/ L1/L1/L1/ H/H/H/ H/H/H/ L4/L4/L4/',
                '/// L1/L1/L1/ /// H/H/H/ L4/L4/L4/ H/H/H/ ///',
                'H/H/H/ H/H/H/ H/H/H/ H/H/H/ L4/L4/L4/ H/H/H/', 'H/H/H/ F1/F1/F1/',
                'H/H/H/ F1/F1/F1/ F1/F1/F1/', 'H/H/H/ F1/F1/F1/ F1/F1/F1/ /// H/H/H/',
                '/// L1/L1/L1/ L2/L2/L2/ L3/L3/L3/ H/H/H/', 'F0/F0/F0/ /// H/H/H/',
                '/// L1/L1/L1/ F2/F2/F2/ L1/L1/L1/ /// H/H/H/',
                '/// /// L0/L0/L0/ L0/L0/L0/ L0/L0/K4/ L0/L0/K4/ H/H/K4/', '/// L1/L1/L1/ H/H/H/',
                '/// L1/L1/L1/ L1/L1/L1/ H/H/H/', '/// L1/L1/L1/ L2/L2/L2/ H/H/H/',
                '/// L0/L0/L0/ L2/L2/L2/ H/H/H/', '/// H/H/H/ H/G2/H/ L0/G2/L0/ H/G2/H/',
                '//M0/ H/H/M0/ H/H/M0/ F3/F3/M0/ F3/F3/M0/ F3/F3/M0/',
                'H/H/H/ H/H/H/ F2/F2/F2/ F2/F2/M3/ F2/F2/M3/ F2/F2/M3/ F2/F2/M3/',
                'H/H/H/ F1/F1/F1/ F1/F1/F1/ F1/F1/F1/ F1/F1/F1/ F1/G5/F1/ F1/G5/F1/ F1/G5/F1/',
                'H/H/H/ H/H/K1/ H/H/M2/ H/H/M2/ H/G4/M2/ /G4/M2/',
                '/// /G1// H/G1/H/ /G1// /G1/M4/ //M4/ H/H/M4/',
                'H/H/H/ H/H/H/ H/G2/H/ H/G2/K3/ H/G2/K3/ /G2/K3/',
                'H/H/H/ H/H/H/ H/G2/H/ H/G2/H/ H/G4/H/ /G4//',
                'H/H/H/ H/H/H/ H/H/H/ H/H/M3/ H/H/M3/ H/H/M3/ H/H/M3/ H/G7/M3/ /G7/M3/',
                '/// F1/F1/F1/ /// /// H/H/H/', '/// H/H/H/ H/H/H/ L3/L3/L3/ L3/L3/L3/ /// ///'],
               True),
    'special_methods': (['H/H/H/ L1/L1/L1/ H/H/H/ H/H/H/', 'H/H/H/ L1/L1/L1/ H/H/H/ H/H/H/ L4/L4/L4/',
                        '/// L1/L1/L1/ /// H/H/H/ L4/L4/L4/ H/H/H/ ///',
                        'H/H/H/ H/H/H/ H/H/H/ H/H/H/ L4/L4/L4/ H/H/H/', 'H/H/H/ F1/F1/F1/',
                        'H/H/H/ F1/F1/F1/ F1/F1/F1/', 'H/H/H/ F1/F1/F1/ F1/F1/F1/ /// H/H/H/',
                        '/// L1/L1/L1/ L2/L2/L2/ L3/L3/L3/ H/H/H/', 'F0/F0/F0/ /// H/H/H/',
                        '/// L1/L1/L1/ F2/F2/F2/ L1/L1/L1/ /// H/H/H/',
                        '/// /// L0/L0/L0/ L0/L0/L0/ L0/L0/K4/ L0/L0/K4/ H/H/K4/', '/// L1/L1/L1/ H/H/H/',
                        '/// L1/L1/L1/ L1/L1/L1/ H/H/H/', '/// L1/L1/L1/ L2/L2/L2/ H/H/H/',
                        '/// L0/L0/L0/ L2/L2/L2/ H/H/H/', '/// H/H/H/ H/G2/H/ L0/G2/L0/ H/G2/H/',
                        '//M0/ H/H/M0/ H/H/M0/ F3/F3/M0/ F3/F3/M0/ F3/F3/M0/',
                        'H/H/H/ H/H/H/ F2/F2/F2/ F2/F2/M3/ F2/F2/M3/ F2/F2/M3/ F2/F2/M3/',
                        'H/H/H/ F1/F1/F1/ F1/F1/F1/ F1/F1/F1/ F1/F1/F1/ F1/G5/F1/ F1/G5/F1/ F1/G5/F1/',
                        'H/H/H/ H/H/K1/ H/H/M2/ H/H/M2/ H/G4/M2/ /G4/M2/',
                        '/// /G1// H/G1/H/ /G1// /G1/M4/ //M4/ H/H/M4/',
                        'H/H/H/ H/H/H/ H/G2/H/ H/G2/K3/ H/G2/K3/ /G2/K3/',
                        'H/H/H/ H/H/H/ H/G2/H/ H/G2/H/ H/G4/H/ /G4//',
                        'H/H/H/ H/H/H/ H/H/H/ H/H/M3/ H/H/M3/ H/H/M3/ H/H/M3/ H/G7/M3/ /G7/M3/',
                        '/// F1/F1/F1/ /// /// H/H/H/', '/// H/H/H/ H/H/H/ L3/L3/L3/ L3/L3/L3/ /// ///'],
                       True),
    'store_hooks': (['HH/HH/HH/ L1L1/L1L1/L1L1/ HH/HH/HH/ HH/HH/HH/',
                    'HH/HH/HH/ L1L1/L1L1/L1L1/ HH/HH/HH/ HH/HH/HH/ L4L4/L4L4/L4L4/',
                    '/// L1L1/L1L1/L1L1/ /// HH/HH/HH/ L4L4/L4L4/L4L4/ HH/HH/HH/ ///',
                    'HH/HH/HH/ HH/HH/HH/ HH/HH/HH/ HH/HH/HH/ L4L4/L4L4/L4L4/ HH/HH/HH/',
                    'HH/HH/HH/ F1F1/F1F1/F1F1/', 'HH/HH/HH/ F1F1/F1F1/F1F1/ F1F1/F1F1/F1F1/',
                    'HH/HH/HH/ F1F1/F1F1/F1F1/ F1F1/F1F1/F1F1/ /// HH/HH/HH/',
                    '/// L1L1/L1L1/L1L1/ L2L2/L2L2/L2L2/ L3L3/L3L3/L3L3/ HH/HH/HH/',
                    'F0F0/F0F0/F0F0/ /// HH/HH/HH/',
                    '/// L1L1/L1L1/L1L1/ F2F2/F2F2/F2F2/ L1L1/L1L1/L1L1/ /// HH/HH/HH/',
                    '/// /// L0L0/L0L0/L0L0/ L0L0/L0L0/L0L0/ L0L0/L0L0/K4K4/ L0L0/L0L0/K4K4/ HH/HH/K4K4/',
                    '/// L1L1/L1L1/L1L1/ HH/HH/HH/', '/// L1L1/L1L1/L1L1/ L1L1/L1L1/L1L1/ HH/HH/HH/',
                    '/// L1L1/L1L1/L1L1/ L2L2/L2L2/L2L2/ HH/HH/HH/',
                    '/// L0L0/L0L0/L0L0/ L2L2/L2L2/L2L2/ HH/HH/HH/',
                    '/// HH/HH/HH/ HH/G2G2/HH/ L0L0/G2G2/L0L0/ HH/G2G2/HH/',
                    '//M0M0/ HH/HH/M0M0/ HH/HH/M0M0/ F3F3/F3F3/M0M0/ F3F3/F3F3/M0M0/ F3F3/F3F3/M0M0/',
                    'HH/HH/HH/ HH/HH/HH/ F2F2/F2F2/F2F2/ F2F2/F2F2/M3M3/ F2F2/F2F2/M3M3/ F2F2/F2F2/M3M3/ '
                    'F2F2/F2F2/M3M3/',
                    'HH/HH/HH/ F1F1/F1F1/F1F1/ F1F1/F1F1/F1F1/ F1F1/F1F1/F1F1/ F1F1/F1F1/F1F1/ '
                    'F1F1/G5G5/F1F1/ F1F1/G5G5/F1F1/ F1F1/G5G5/F1F1/',
                    'HH/HH/HH/ HH/HH/K1K1/ HH/HH/M2M2/ HH/HH/M2M2/ HH/G4G4/M2M2/ /G4G4/M2M2/',
                    '/// /G1G1// HH/G1G1/HH/ /G1G1// /G1G1/M4M4/ //M4M4/ HH/HH/M4M4/',
                    'HH/HH/HH/ HH/HH/HH/ HH/G2G2/HH/ HH/G2G2/K3K3/ HH/G2G2/K3K3/ /G2G2/K3K3/',
                    'HH/HH/HH/ HH/HH/HH/ HH/G2G2/HH/ HH/G2G2/HH/ HH/G4G4/HH/ /G4G4//',
                    'HH/HH/HH/ HH/HH/HH/ HH/HH/HH/ HH/HH/M3M3/ HH/HH/M3M3/ HH/HH/M3M3/ HH/HH/M3M3/ '
                    'HH/G7G7/M3M3/ /G7G7/M3M3/',
                    '/// F1F1/F1F1/F1F1/ /// /// HH/HH/HH/',
                    '/// HH/HH/HH/ HH/HH/HH/ L3L3/L3L3/L3L3/ L3L3/L3L3/L3L3/ /// ///'],
                   True),
    'defs_after_new_bases': [[('L', 'L', 'L'), ('L', 'L', 'L')], [('H', 'H', 'H'), ('H', 'H', 'H')],
                            [('H', 'H', 'H'), ('H', 'H', 'H')], [('H', 'H', 'H'), ('H', 'H', 'H')],
                            [(False, False, 'default'), (False, False, 'default')],
                            [(False, False, 'default'), (False, False, 'default')],
                            [('H', 'H', 'H'), ('H', 'H', 'H')], [('H', 'H', 'H'), ('H', 'H', 'H')],
                            [('H', 'H', 'H'), ('H', 'H', 'H')], [('H', 'H', 'H'), ('H', 'H', 'H')],
                            [('L', False, 'L'), ('L', False, 'L')],
                            [(False, False, 'default'), (False, False, 'default')],
                            [('L', 'L', 'L'), ('L', 'L', 'L')], [('H', 'H', 'H'), ('H', 'H', 'H')]],
    'reads_after_new_bases': [[[False, True, True, True, True, True], [True, True, True, True, True, True],
                              [False, False, False, False, False, True], [False, True, True, True, True, True],
                              [True, True, True, True, True, True], [False, False, False, False, False, True]],
                             [[False, False, False, False, False, True], [False, False, False, False, False, True],
                              [True, True, True, True, True, True], [False, False, False, False, False, True],
                              [False, False, False, False, False, True], [True, True, True, True, True, True]],
                             [[False, True, True, True, True, True], [True, True, True, True, True, True],
                              [False, False, False, False, False, True], [False, True, True, True, True, True],
                              [True, True, True, True, True, True], [False, False, False, False, False, True]],
                             [[False, False, False, False, False, True], [True, False, False, False, False, True],
                              [False, True, True, True, True, True], [False, False, False, False, False, True],
                              [True, False, False, False, False, True], [False, True, True, True, True, True]],
                             [[False, False, False, False, False, True], [False, False, False, False, False, True],
                              [True, True, True, True, True, True], [False, False, False, False, False, True],
                              [False, False, False, False, False, True], [True, True, True, True, True, True]]],
    'default_arguments_after_new_bases': [(('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         (('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         (('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         ('TypeError', 'TypeError', 'TypeError', 'TypeError', 'AttributeError',
                                          'AttributeError', [True, False, False]),
                                         (('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         ('J', 'TypeError', (4, 3), (4, 5), 'Jc', 'TypeError', [False, False, True]),
                                         ('J', 'TypeError', (4, 3), (4, 5), 'Jc', 'TypeError', [False, False, True]),
                                         (('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         ('J', 'TypeError', (4, 3), (4, 5), 'Jc', 'TypeError', [False, False, True]),
                                         (('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         (('H', 1), ('H', 5), 4, 'TypeError', ('Hc', 1), ('Hc', 3), [False, True, False]),
                                         ('J', 'TypeError', (4, 3), (4, 5), 'Jc', 'TypeError', [False, False, True])],
    'made_after_the_store': [[[], [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('M', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('M', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('N', ('H0', 5), (('H0', 5), ('H0', 1)), '=')]],
                            [[], [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('M', ('H0', 5), ('own', ('H0', 5)), '=')]],
                            [[('F', ('H', 4), (('H', 4), ('H', 1)), 'H')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('H1', 5), (('H1', 5), ('H1', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('N', ('H1', 5), (('H1', 5), ('H1', 1)), '=')]],
                            [[('F', ('H', 4), (('H', 4), ('H', 1)), 'H')],
                             [('F', ('F1', 5), (('F1', 5), ('F1', 1)), '=')],
                             [('F', ('F1', 5), (('F1', 5), ('F1', 1)), '='),
                              ('M', ('F1', 5), (('F1', 5), ('F1', 1)), '=')],
                             [('F', ('F1', 5), (('F1', 5), ('F1', 1)), '='),
                              ('M', ('F1', 5), (('F1', 5), ('F1', 1)), '='),
                              ('N', ('F1', 5), (('F1', 5), ('F1', 1)), '=')]],
                            [[], [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('F2', 5), (('F2', 5), ('F2', 1)), '=')],
                             [('F', ('F2', 5), (('F2', 5), ('F2', 1)), '='),
                              ('M', ('F2', 5), (('F2', 5), ('F2', 1)), '=')],
                             [('F', ('F2', 5), (('F2', 5), ('F2', 1)), '='),
                              ('M', ('F2', 5), (('F2', 5), ('F2', 1)), '='),
                              ('N', ('F2', 5), (('F2', 5), ('F2', 1)), '=')]],
                            [[], [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('M', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('M', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('N', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H4', 5), (('H4', 5), ('H4', 1)), '='),
                              ('M', ('H4', 5), (('H4', 5), ('H4', 1)), '='),
                              ('N', ('H4', 5), (('H4', 5), ('H4', 1)), '=')]],
                            [[], [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [('F', ('H0', 5), (('H0', 5), ('H0', 1)), '='),
                              ('M', ('H0', 5), (('H0', 5), ('H0', 1)), '=')],
                             [], []],
                            [[('F', ('H', 4), (('H', 4), ('H', 1)), 'H')],
                             [('F', ('F1', 5), (('F1', 5), ('F1', 1)), '=')],
                             [('F', ('H', 4), (('H', 4), ('H', 1)), 'H')],
                             [('F', ('H', 4), (('H', 4), ('H', 1)), 'H'),
                              ('M', ('H', 4), (('H', 4), ('H', 1)), 'H')],
                             [('F', ('H', 4), (('H', 4), ('H', 1)), 'H'),
                              ('M', ('H', 4), (('H', 4), ('H', 1)), 'H'),
                              ('N', ('H', 4), (('H', 4), ('H', 1)), 'H')]],
                            [[], [], [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('H1', 5), (('H1', 5), ('H1', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('M4', 5), (('M4', 5), ('M4', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('M4', 5), (('M4', 5), ('M4', 1)), '='),
                              ('N', ('M4', 5), (('M4', 5), ('M4', 1)), '=')]],
                            [[], [], [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('K0', 5), (('K0', 5), ('K0', 1)), '=')],
                             [('F', ('H1', 5), (('H1', 5), ('H1', 1)), '='),
                              ('M', ('K0', 5), (('K0', 5), ('K0', 1)), '='),
                              ('N', ('K0', 5), (('K0', 5), ('K0', 1)), '=')]],
                            [[], [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')]],
                            [[], [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H0', (), {}), ('own', ('H0', (), {})), '=')]],
                            [[('F', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '=')]],
                            [[('F', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H')],
                             [('F', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '=')]],
                            [[], [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('F2', (), {}), (('F2', (1,), {}), ('F2', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('F2', (), {}), (('F2', (1,), {}), ('F2', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('F2', (), {}), (('F2', (1,), {}), ('F2', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('F2', (), {}), (('F2', (1,), {}), ('F2', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('F2', (), {}), (('F2', (1,), {}), ('F2', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('F2', (), {}), (('F2', (1,), {}), ('F2', (1, 5, 6), {'k': 7})), '=')]],
                            [[], [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H4', (), {}), (('H4', (1,), {}), ('H4', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H4', (), {}), (('H4', (1,), {}), ('H4', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('H4', (), {}), (('H4', (1,), {}), ('H4', (1, 5, 6), {'k': 7})), '=')]],
                            [[], [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H0', (), {}), (('H0', (1,), {}), ('H0', (1, 5, 6), {'k': 7})), '=')],
                             [], []],
                            [[('F', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H')],
                             [('F', ('F1', (), {}), (('F1', (1,), {}), ('F1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H')],
                             [('F', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H'),
                              ('M', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H')],
                             [('F', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H'),
                              ('M', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H'),
                              ('N', ('H', 4, (), 3), (('H', 1, (), 3), ('H', 1, (5, 6), 7)), 'H')]],
                            [[], [], [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('M4', (), {}), (('M4', (1,), {}), ('M4', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('M4', (), {}), (('M4', (1,), {}), ('M4', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('M4', (), {}), (('M4', (1,), {}), ('M4', (1, 5, 6), {'k': 7})), '=')]],
                            [[], [], [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('K0', (), {}), (('K0', (1,), {}), ('K0', (1, 5, 6), {'k': 7})), '=')],
                             [('F', ('H1', (), {}), (('H1', (1,), {}), ('H1', (1, 5, 6), {'k': 7})), '='),
                              ('M', ('K0', (), {}), (('K0', (1,), {}), ('K0', (1, 5, 6), {'k': 7})), '='),
                              ('N', ('K0', (), {}), (('K0', (1,), {}), ('K0', (1, 5, 6), {'k': 7})), '=')]],
                            [[], [('F', ('H0', 'F', 1), ('H0', 'F', 2), '=')],
                             [('F', ('H0', 'F', 1), ('H0', 'F', 2), '='),
                              ('M', ('H0', 'M', 1), ('H0', 'M', 2), '=')],
                             [('F', ('H0', 'F', 1), ('H0', 'F', 2), '='),
                              ('M', ('H0', 'M', 1), ('H0', 'M', 2), '='),
                              ('N', ('H0', 'N', 1), ('H0', 'N', 2), '=')]],
                            [[], [('F', ('H0', 'F', 1), ('H0', 'F', 2), '=')],
                             [('F', ('H0', 'F', 1), ('H0', 'F', 2), '='),
                              ('M', ('H0', 'M', 1), ('own', ('H0', 'M', 1)), '=')]],
                            [[('F', ('H', 'F', 1), ('H', 'F', 2), 'H')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('H1', 'M', 1), ('H1', 'M', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('H1', 'M', 1), ('H1', 'M', 2), '='),
                              ('N', ('H1', 'N', 1), ('H1', 'N', 2), '=')]],
                            [[('F', ('H', 'F', 1), ('H', 'F', 2), 'H')],
                             [('F', ('F1', 'F', 1), ('F1', 'F', 2), '=')],
                             [('F', ('F1', 'F', 1), ('F1', 'F', 2), '='),
                              ('M', ('F1', 'M', 1), ('F1', 'M', 2), '=')],
                             [('F', ('F1', 'F', 1), ('F1', 'F', 2), '='),
                              ('M', ('F1', 'M', 1), ('F1', 'M', 2), '='),
                              ('N', ('F1', 'N', 1), ('F1', 'N', 2), '=')]],
                            [[], [('F', ('H0', 'F', 1), ('H0', 'F', 2), '=')],
                             [('F', ('F2', 'F', 1), ('F2', 'F', 2), '=')],
                             [('F', ('F2', 'F', 1), ('F2', 'F', 2), '='),
                              ('M', ('F2', 'M', 1), ('F2', 'M', 2), '=')],
                             [('F', ('F2', 'F', 1), ('F2', 'F', 2), '='),
                              ('M', ('F2', 'M', 1), ('F2', 'M', 2), '='),
                              ('N', ('F2', 'N', 1), ('F2', 'N', 2), '=')]],
                            [[], [('F', ('H0', 'F', 1), ('H0', 'F', 2), '=')],
                             [('F', ('H0', 'F', 1), ('H0', 'F', 2), '='),
                              ('M', ('H0', 'M', 1), ('H0', 'M', 2), '=')],
                             [('F', ('H0', 'F', 1), ('H0', 'F', 2), '='),
                              ('M', ('H0', 'M', 1), ('H0', 'M', 2), '='),
                              ('N', ('H0', 'N', 1), ('H0', 'N', 2), '=')],
                             [('F', ('H4', 'F', 1), ('H4', 'F', 2), '='),
                              ('M', ('H4', 'M', 1), ('H4', 'M', 2), '='),
                              ('N', ('H4', 'N', 1), ('H4', 'N', 2), '=')]],
                            [[], [('F', ('H0', 'F', 1), ('H0', 'F', 2), '=')],
                             [('F', ('H0', 'F', 1), ('H0', 'F', 2), '='),
                              ('M', ('H0', 'M', 1), ('H0', 'M', 2), '=')],
                             [], []],
                            [[('F', ('H', 'F', 1), ('H', 'F', 2), 'H')],
                             [('F', ('F1', 'F', 1), ('F1', 'F', 2), '=')],
                             [('F', ('H', 'F', 1), ('H', 'F', 2), 'H')],
                             [('F', ('H', 'F', 1), ('H', 'F', 2), 'H'), ('M', ('H', 'M', 1), ('H', 'M', 2), 'H')],
                             [('F', ('H', 'F', 1), ('H', 'F', 2), 'H'), ('M', ('H', 'M', 1), ('H', 'M', 2), 'H'),
                              ('N', ('H', 'N', 1), ('H', 'N', 2), 'H')]],
                            [[], [], [('F', ('H1', 'F', 1), ('H1', 'F', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('H1', 'M', 1), ('H1', 'M', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('M4', 'M', 1), ('M4', 'M', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('M4', 'M', 1), ('M4', 'M', 2), '='),
                              ('N', ('M4', 'N', 1), ('M4', 'N', 2), '=')]],
                            [[], [], [('F', ('H1', 'F', 1), ('H1', 'F', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('K0', 'M', 1), ('K0', 'M', 2), '=')],
                             [('F', ('H1', 'F', 1), ('H1', 'F', 2), '='),
                              ('M', ('K0', 'M', 1), ('K0', 'M', 2), '='),
                              ('N', ('K0', 'N', 1), ('K0', 'N', 2), '=')]],
                            [[], [('F', 'H0', 'H0', '=')], [('F', 'H0', 'H0', '='), ('M', 'H0', 'H0', '=')],
                             [('F', 'H0', 'H0', '='), ('M', 'H0', 'H0', '='), ('N', 'H0', 'H0', '=')]],
                            [[], [('F', 'H0', 'H0', '=')],
                             [('F', 'H0', 'H0', '='), ('M', 'H0', ('own', 'H0'), '=')]],
                            [[('F', 'HP', 'HP', 'H')], [('F', 'H1', 'H1', '=')],
                             [('F', 'H1', 'H1', '='), ('M', 'H1', 'H1', '=')],
                             [('F', 'H1', 'H1', '='), ('M', 'H1', 'H1', '='), ('N', 'H1', 'H1', '=')]],
                            [[('F', 'HP', 'HP', 'H')], [('F', 'F1', 'F1', '=')],
                             [('F', 'F1', 'F1', '='), ('M', 'F1', 'F1', '=')],
                             [('F', 'F1', 'F1', '='), ('M', 'F1', 'F1', '='), ('N', 'F1', 'F1', '=')]],
                            [[], [('F', 'H0', 'H0', '=')], [('F', 'F2', 'F2', '=')],
                             [('F', 'F2', 'F2', '='), ('M', 'F2', 'F2', '=')],
                             [('F', 'F2', 'F2', '='), ('M', 'F2', 'F2', '='), ('N', 'F2', 'F2', '=')]],
                            [[], [('F', 'H0', 'H0', '=')], [('F', 'H0', 'H0', '='), ('M', 'H0', 'H0', '=')],
                             [('F', 'H0', 'H0', '='), ('M', 'H0', 'H0', '='), ('N', 'H0', 'H0', '=')],
                             [('F', 'H4', 'H4', '='), ('M', 'H4', 'H4', '='), ('N', 'H4', 'H4', '=')]],
                            [[], [('F', 'H0', 'H0', '=')], [('F', 'H0', 'H0', '='), ('M', 'H0', 'H0', '=')],
                             [('F', 'P', 'P', '<'), ('M', 'P', 'P', '<')],
                             [('F', 'P', 'P', '<'), ('M', 'P', 'P', '<'), ('N', 'P', 'P', '<')]],
                            [[('F', 'HP', 'HP', 'H')], [('F', 'F1', 'F1', '=')], [('F', 'HP', 'HP', 'H')],
                             [('F', 'HP', 'HP', 'H'), ('M', 'HP', 'HP', 'H')],
                             [('F', 'HP', 'HP', 'H'), ('M', 'HP', 'HP', 'H'), ('N', 'HP', 'HP', 'H')]],
                            [[], [], [('F', 'H1', 'H1', '=')], [('F', 'H1', 'H1', '='), ('M', 'H1', 'H1', '=')],
                             [('F', 'H1', 'H1', '='), ('M', 'M4', 'M4', '=')],
                             [('F', 'H1', 'H1', '='), ('M', 'M4', 'M4', '='), ('N', 'M4', 'M4', '=')]],
                            [[], [], [('F', 'H1', 'H1', '=')], [('F', 'H1', 'H1', '='), ('M', 'K0', 'K0', '=')],
                             [('F', 'H1', 'H1', '='), ('M', 'K0', 'K0', '='), ('N', 'K0', 'K0', '=')]]],
}


def actual():
    return {f.__name__: f() for f in (
        patch_over_an_inherited_def, methods, special_methods, store_hooks, defs_after_new_bases,
        reads_after_new_bases, default_arguments_after_new_bases, made_after_the_store)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
