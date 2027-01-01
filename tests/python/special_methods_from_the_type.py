"""A special method is looked up on the type: not on the instance, and not
through __getattribute__, also once the class was ASSIGNED one over a def.

The classes are made twice, as the module's own and inside a function, because
Grail keeps what is stored on them in different places.

EXPECTED is CPython 3.14's: run this file under it to check.
"""
r = {}
log = []


def says(call, *args, **kw):
    try:
        return call(*args, **kw)
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


class B:
    def __len__(self): return 1
    def __eq__(self, o): return 'eq'
    def __hash__(self): return 1
    def __call__(self, *a): return 'call'
    def __iter__(self): return iter('d')
    def __getitem__(self, i): return 'getitem'
    def __enter__(self): return 'enter'
    def __exit__(self, *a): return None
    def __str__(self): return 'str'
    def __repr__(self): return 'repr'
    def __bool__(self): return True
    def __getattr__(self, n): return 'getattr ' + n
    def __contains__(self, x): return True
    def __format__(self, s): return 'format'
    def __add__(self, o): return 'add'
    def __lt__(self, o): return 'lt'
    def plain(self): return 'plain'


class C(B):
    pass


class Hooked(B):
    def __getattribute__(self, n):
        return object.__getattribute__(self, n)


def local_classes():
    class C(B):
        pass

    class Hooked(B):
        def __getattribute__(self, n):
            return object.__getattribute__(self, n)
    return C, Hooked


def assign(cls):
    cls.__len__ = lambda s: 2
    cls.__eq__ = lambda s, o: 'class eq'
    cls.__hash__ = lambda s: 2
    cls.__call__ = lambda s, *a: 'class call'
    cls.__iter__ = lambda s: iter('c')
    cls.__getitem__ = lambda s, i: 'class getitem'
    cls.__enter__ = lambda s: 'class enter'
    cls.__exit__ = lambda s, *a: None
    cls.__str__ = lambda s: 'class str'
    cls.__repr__ = lambda s: 'class repr'
    cls.__bool__ = lambda s: False
    cls.__getattr__ = lambda s, n: 'class getattr ' + n
    cls.__contains__ = lambda s, x: False
    cls.__format__ = lambda s, f: 'class format'
    cls.__add__ = lambda s, o: 'class add'
    cls.__lt__ = lambda s, o: 'class lt'
    cls.plain = lambda s: 'class plain'


def give(o):
    o.__len__ = lambda: 9
    o.__eq__ = lambda x: 'own eq'
    o.__hash__ = lambda: 99
    o.__call__ = lambda *a: 'own call'
    o.__iter__ = lambda: iter('o')
    o.__getitem__ = lambda i: 'own getitem'
    o.__enter__ = lambda: 'own enter'
    o.__exit__ = lambda *a: True
    o.__str__ = lambda: 'own str'
    o.__repr__ = lambda: 'own repr'
    o.__bool__ = lambda: 5
    o.__getattr__ = lambda n: 'own getattr'
    o.__contains__ = lambda x: 7
    o.__format__ = lambda f: 'own format'
    o.__add__ = lambda x: 'own add'
    o.__lt__ = lambda x: 'own lt'
    o.plain = lambda: 'own plain'


def entered(o):
    with o as x:
        return x


USES = {
    'len(o)': len, 'o == 1': lambda o: o == 1, 'hash(o)': hash, 'o()': lambda o: o(), 'o(1)': lambda o: o(1),
    'list(o)': lambda o: [x for x in o], 'o[0]': lambda o: o[0], 'with o': entered, 'str(o)': str, 'repr(o)': repr,
    'bool(o)': bool, 'o.nope': lambda o: o.nope, '1 in o': lambda o: 1 in o, 'format(o)': format,
    'o + 1': lambda o: o + 1, 'o < 1': lambda o: o < 1,
}
CALLS = {
    'o.__len__()': lambda o: o.__len__(), 'o.__eq__(1)': lambda o: o.__eq__(1), 'o.__hash__()': lambda o: o.__hash__(),
    'o.__call__()': lambda o: o.__call__(), 'o.__getitem__(0)': lambda o: o.__getitem__(0),
    'o.__str__()': lambda o: o.__str__(), "o.__getattr__('z')": lambda o: o.__getattr__('z'),
    'o.__add__(1)': lambda o: o.__add__(1), 'o.plain()': lambda o: o.plain(),
}


def uses(tag, classes):
    for kind, cls in zip(('plain', 'hooked'), classes):
        for stage in ('a def', 'assigned'):
            if stage == 'assigned':
                assign(cls)
            mine, other = cls(), cls()
            give(mine)
            for who, o in (('own', mine), ('none', other)):
                key = '%s, %s class, %s, own attributes: %s: ' % (tag, kind, stage, who)
                r[key + 'by syntax'] = [says(f, o) for f in USES.values()]
                r[key + 'by name'] = [says(f, o) for f in CALLS.values()]


uses('module', (C, Hooked))
uses('local', local_classes())


# What the syntax asks of a __getattribute__ that is assigned, then deleted.
class Logs:
    def __getattribute__(self, name):
        log.append(name)
        return object.__getattribute__(self, name)

    def __len__(self):
        return 1

    def __eq__(self, o):
        return 'eq'

    def m(self):
        return 'm'


class Under(Logs):
    pass


class Lower(Under):
    pass


def local_logs():
    class Under(Logs):
        pass

    class Lower(Under):
        pass
    return Under, Lower


def seen(call, *args):
    log.clear()
    answer = says(call, *args)
    return answer, list(log)


def hooks(tag, Under, Lower):
    for cls in (Under, Lower):
        o = cls()
        o.x = 1
        key = '%s %s: ' % (tag, cls.__name__)
        everything = lambda: [seen(f, o) for f in (
            lambda o: o.x, lambda o: o.m(), len, lambda o: o == 1, lambda o: o.__len__(),
            lambda o: getattr(o, 'x'), lambda o: o.nope, lambda o: o.__getattribute__('x'))]
        r[key + 'before'] = everything()
        Under.__getattribute__ = lambda self, name: 'assigned ' + name
        r[key + 'assigned'] = everything()
        del Under.__getattribute__
        r[key + 'deleted'] = everything()
        Under.__len__ = lambda self: 2
        r[key + 'an assigned __len__'] = everything()
        del Under.__len__
        r[key + 'and deleted'] = everything()


hooks('module', Under, Lower)
hooks('local', *local_logs())

EXPECTED = {
    'module, plain class, a def, own attributes: own: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'module, plain class, a def, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'module, plain class, a def, own attributes: none: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'module, plain class, a def, own attributes: none: by name':
        [1, 'eq', 1, 'call', 'getitem', 'str', 'getattr z', 'add', 'plain'],
    'module, plain class, assigned, own attributes: own: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'module, plain class, assigned, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'module, plain class, assigned, own attributes: none: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'module, plain class, assigned, own attributes: none: by name':
        [2, 'class eq', 2, 'class call', 'class getitem', 'class str', 'class getattr z', 'class add', 'class plain'],
    'module, hooked class, a def, own attributes: own: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'module, hooked class, a def, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'module, hooked class, a def, own attributes: none: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'module, hooked class, a def, own attributes: none: by name':
        [1, 'eq', 1, 'call', 'getitem', 'str', 'getattr z', 'add', 'plain'],
    'module, hooked class, assigned, own attributes: own: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'module, hooked class, assigned, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'module, hooked class, assigned, own attributes: none: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'module, hooked class, assigned, own attributes: none: by name':
        [2, 'class eq', 2, 'class call', 'class getitem', 'class str', 'class getattr z', 'class add', 'class plain'],
    'local, plain class, a def, own attributes: own: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'local, plain class, a def, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'local, plain class, a def, own attributes: none: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'local, plain class, a def, own attributes: none: by name':
        [1, 'eq', 1, 'call', 'getitem', 'str', 'getattr z', 'add', 'plain'],
    'local, plain class, assigned, own attributes: own: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'local, plain class, assigned, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'local, plain class, assigned, own attributes: none: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'local, plain class, assigned, own attributes: none: by name':
        [2, 'class eq', 2, 'class call', 'class getitem', 'class str', 'class getattr z', 'class add', 'class plain'],
    'local, hooked class, a def, own attributes: own: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'local, hooked class, a def, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'local, hooked class, a def, own attributes: none: by syntax':
        [1, 'eq', 1, 'call', 'call', ['d'], 'getitem', 'enter', 'str', 'repr', True, 'getattr nope', True, 'format', 'add', 'lt'],
    'local, hooked class, a def, own attributes: none: by name':
        [1, 'eq', 1, 'call', 'getitem', 'str', 'getattr z', 'add', 'plain'],
    'local, hooked class, assigned, own attributes: own: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'local, hooked class, assigned, own attributes: own: by name':
        [9, 'own eq', 99, 'own call', 'own getitem', 'own str', 'own getattr', 'own add', 'own plain'],
    'local, hooked class, assigned, own attributes: none: by syntax':
        [2, 'class eq', 2, 'class call', 'class call', ['c'], 'class getitem', 'class enter', 'class str', 'class repr', False, 'class getattr nope', False, 'class format', 'class add', 'class lt'],
    'local, hooked class, assigned, own attributes: none: by name':
        [2, 'class eq', 2, 'class call', 'class getitem', 'class str', 'class getattr z', 'class add', 'class plain'],
    'module Under: before':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Under: assigned':
        [('assigned x', []), ("TypeError: 'str' object is not callable", []), (1, []), ('eq', []), ("TypeError: 'str' object is not callable", []), ('assigned x', []), ('assigned nope', []), ("TypeError: 'str' object is not callable", [])],
    'module Under: deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Under: an assigned __len__':
        [(1, ['x']), ('m', ['m']), (2, []), ('eq', []), (2, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Under: and deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Lower: before':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Lower: assigned':
        [('assigned x', []), ("TypeError: 'str' object is not callable", []), (1, []), ('eq', []), ("TypeError: 'str' object is not callable", []), ('assigned x', []), ('assigned nope', []), ("TypeError: 'str' object is not callable", [])],
    'module Lower: deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Lower: an assigned __len__':
        [(1, ['x']), ('m', ['m']), (2, []), ('eq', []), (2, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'module Lower: and deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Under: before':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Under: assigned':
        [('assigned x', []), ("TypeError: 'str' object is not callable", []), (1, []), ('eq', []), ("TypeError: 'str' object is not callable", []), ('assigned x', []), ('assigned nope', []), ("TypeError: 'str' object is not callable", [])],
    'local Under: deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Under: an assigned __len__':
        [(1, ['x']), ('m', ['m']), (2, []), ('eq', []), (2, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Under: and deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Under' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Lower: before':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Lower: assigned':
        [('assigned x', []), ("TypeError: 'str' object is not callable", []), (1, []), ('eq', []), ("TypeError: 'str' object is not callable", []), ('assigned x', []), ('assigned nope', []), ("TypeError: 'str' object is not callable", [])],
    'local Lower: deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Lower: an assigned __len__':
        [(1, ['x']), ('m', ['m']), (2, []), ('eq', []), (2, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
    'local Lower: and deleted':
        [(1, ['x']), ('m', ['m']), (1, []), ('eq', []), (1, ['__len__']), (1, ['x']), ("AttributeError: 'Lower' object has no attribute 'nope'", ['nope']), (1, ['__getattribute__', 'x'])],
}


def mismatches():
    return [(k, r.get(k, 'missing'), EXPECTED.get(k, 'unexpected'))
            for k in {**EXPECTED, **r} if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]]


if __name__ == '__main__':
    bad = {k: (got, want) for k, got, want in mismatches()}
    for name in EXPECTED:
        if name in bad:
            print('FAIL', name, 'got %r, want %r' % bad[name])
        else:
            print('OK  ', name)
