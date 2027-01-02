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
    names = 'm', '__repr__', '__eq__', '__setattr__', '__getattribute__'
    out = []
    for bases in (Base,), (H,), (Base,), (Base, H), (H, Base):
        F.__bases__ = bases
        out.append([[getattr(cls, n) is getattr(of, n, None) for n in names]
                    for cls in (F, G) for of in (object, Base, H)])
    return out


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
    'reads_after_new_bases': [[[False, True, True, True, True], [True, True, True, True, True],
                              [False, False, False, False, True], [False, True, True, True, True],
                              [True, True, True, True, True], [False, False, False, False, True]],
                             [[False, False, False, False, True], [False, False, False, False, True],
                              [True, True, True, True, True], [False, False, False, False, True],
                              [False, False, False, False, True], [True, True, True, True, True]],
                             [[False, True, True, True, True], [True, True, True, True, True],
                              [False, False, False, False, True], [False, True, True, True, True],
                              [True, True, True, True, True], [False, False, False, False, True]],
                             [[False, False, False, False, True], [True, False, False, False, True],
                              [False, True, True, True, True], [False, False, False, False, True],
                              [True, False, False, False, True], [False, True, True, True, True]],
                             [[False, False, False, False, True], [False, False, False, False, True],
                              [True, True, True, True, True], [False, False, False, False, True],
                              [False, False, False, False, True], [True, True, True, True, True]]],
}


def actual():
    return {f.__name__: f() for f in (
        patch_over_an_inherited_def, methods, special_methods, store_hooks, defs_after_new_bases,
        reads_after_new_bases)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
