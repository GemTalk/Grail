"""An import statement inside a function, of a module already loaded (#3378).

It runs on every call, so Grail answers it from sys.modules without the rest of
the import.  These check what that shortcut must not skip.
"""
import os
import shutil
import sys
import tempfile
import types


def answer(f, *args):
    try:
        return f(*args)
    except BaseException as e:
        return type(e).__name__, str(e)


def plain():
    import json
    return json is sys.modules['json']


def plain_as():
    import json as j
    return j is sys.modules['json']


def dotted():
    import json.decoder
    return json is sys.modules['json']


def dotted_as():
    import json.decoder as d
    return d is sys.modules['json.decoder']


def two():
    import json, os as o
    return json is sys.modules['json'], o is os


def os_path():
    import os.path
    return os is sys.modules['os'], os.path is sys.modules['os.path']


def os_path_as():
    import os.path as p
    from os import path as q
    from os.path import join
    return p is q is os.path, join is os.path.join


def from_module():
    from types import SimpleNamespace as N, ModuleType
    return N is types.SimpleNamespace, ModuleType is type(sys)


def from_package():
    from json import dumps, decoder, JSONDecodeError as E
    return (dumps is sys.modules['json'].dumps,
            decoder is sys.modules['json.decoder'],
            E is decoder.JSONDecodeError)


def missing_name():
    from json import nothing_here


def missing_name_of_module():
    from types import nothing_here


def missing_module():
    import no_such_module_3378


def with_modules(changes, f):
    """f's answer with sys.modules changed, and put back after."""
    old = {k: sys.modules.get(k) for k in changes}
    try:
        for k, v in changes.items():
            sys.modules[k] = v
        return answer(f)
    finally:
        for k, v in old.items():
            if v is None:
                sys.modules.pop(k, None)
            else:
                sys.modules[k] = v


def import_fake():
    import fake_3378
    return fake_3378


def import_fake_sub():
    import fake_3378.sub
    return fake_3378


def import_fake_sub_as():
    import fake_3378.sub as s
    return s


def from_fake():
    from fake_3378 import x
    return x


def replaced():
    a, b = types.ModuleType('fake_3378'), types.ModuleType('fake_3378')
    return (with_modules({'fake_3378': a}, import_fake) is a,
            with_modules({'fake_3378': b}, import_fake) is b,
            answer(import_fake))


def halted():
    import json
    return (with_modules({'fake_3378': None}, import_fake),
            with_modules({'fake_3378': None}, from_fake),
            with_modules({'json': None}, plain),
            plain())


def not_a_module():
    class Fake:
        x = 5
    f = Fake()
    return (with_modules({'fake_3378': f}, import_fake) is f,
            with_modules({'fake_3378': f}, from_fake),
            with_modules({'fake_3378': 7}, import_fake))


def module_getattr():
    m = types.ModuleType('fake_3378')
    m.__getattr__ = lambda name: 'made ' + name
    return with_modules({'fake_3378': m}, from_fake)


def changed_attribute():
    m = types.ModuleType('fake_3378')
    m.x = 1
    first = with_modules({'fake_3378': m}, from_fake)
    m.x = 2
    second = with_modules({'fake_3378': m}, from_fake)
    del m.x
    return first, second, with_modules({'fake_3378': m}, from_fake)


def sub_without_parent():
    s = types.ModuleType('fake_3378.sub')
    s.mark = 1
    top = types.ModuleType('fake_3378')
    top.sub = s
    return (with_modules({'fake_3378.sub': s, 'fake_3378': top},
                         import_fake_sub) is top,
            with_modules({'fake_3378.sub': s, 'fake_3378': top},
                         import_fake_sub_as) is s)


FILES = {
    '__init__.py': 'value = 1\nshadow = "attribute"\n',
    'sub.py': 'name = __name__\n',
    'shadow.py': 'name = __name__\n',
    'user.py': ('def sub():\n'
                '    from . import sub\n'
                '    return sub.name\n'
                'def value():\n'
                '    from . import value\n'
                '    return value\n'
                'def shadow():\n'
                '    from . import shadow\n'
                '    return shadow\n'
                'def name():\n'
                '    from .sub import name\n'
                '    return name\n'),
}


def package():
    """Submodules a package has not loaded are loaded; its attributes win."""
    where = tempfile.mkdtemp()
    try:
        os.mkdir(os.path.join(where, 'pkg_3378'))
        for file, text in FILES.items():
            with open(os.path.join(where, 'pkg_3378', file), 'w') as out:
                out.write(text)
        sys.path.insert(0, where)

        def user():
            import pkg_3378.user as u
            return u

        def sub():
            from pkg_3378 import sub
            return sub.name

        u = user()
        out = [u is user(), 'pkg_3378.sub' in sys.modules, u.sub(), sub(),
               u.sub(), u.value(), u.shadow(), u.name(),
               'pkg_3378.shadow' in sys.modules]
        del sys.modules['pkg_3378.sub']
        out.append(sub())
        import pkg_3378
        pkg_3378.value = 9
        out.append(u.value())
        del pkg_3378.value
        out.append(answer(u.value)[0])
        return out
    finally:
        if where in sys.path:
            sys.path.remove(where)
        for k in [k for k in sys.modules if k.startswith('pkg_3378')]:
            del sys.modules[k]
        shutil.rmtree(where)


def by_call():
    return (__import__('json') is sys.modules['json'],
            __import__('json.decoder') is sys.modules['json'],
            __import__('json.decoder', None, None, ['x'], 0)
            is sys.modules['json.decoder'],
            answer(__import__, ''),
            answer(__import__, 'json', None, None, (), -1),
            answer(__import__, 5)[0])


def local_only():
    import json
    return 'json' in locals(), 'json' in globals()


CHECKS = [
    ('plain', plain, True),
    ('plain as', plain_as, True),
    ('dotted', dotted, True),
    ('dotted as', dotted_as, True),
    ('two', two, (True, True)),
    ('os.path', os_path, (True, True)),
    ('os.path as', os_path_as, (True, True)),
    ('from module', from_module, (True, True)),
    ('from package', from_package, (True, True, True)),
    ('missing name', lambda: answer(missing_name)[0], 'ImportError'),
    ('missing name of module',
     lambda: answer(missing_name_of_module)[0], 'ImportError'),
    ('missing module', missing_module,
     ('ModuleNotFoundError', "No module named 'no_such_module_3378'")),
    ('replaced', replaced, (True, True, (
        'ModuleNotFoundError', "No module named 'fake_3378'"))),
    ('halted', halted, (
        ('ModuleNotFoundError',
         'import of fake_3378 halted; None in sys.modules'),
        ('ModuleNotFoundError',
         'import of fake_3378 halted; None in sys.modules'),
        ('ModuleNotFoundError', 'import of json halted; None in sys.modules'),
        True)),
    ('not a module', not_a_module, (True, 5, 7)),
    ('module __getattr__', module_getattr, 'made x'),
    ('changed attribute', lambda: changed_attribute()[:2], (1, 2)),
    ('deleted attribute', lambda: changed_attribute()[2][0], 'ImportError'),
    ('submodule by hand', sub_without_parent, (True, True)),
    ('package', package, [
        True, False, 'pkg_3378.sub', 'pkg_3378.sub', 'pkg_3378.sub', 1,
        'attribute', 'pkg_3378.sub', False, 'pkg_3378.sub', 9, 'ImportError']),
    ('__import__', by_call, (
        True, True, True, ('ValueError', 'Empty module name'),
        ('ValueError', 'level must be >= 0'), 'TypeError')),
    ('local only', local_only, (True, False)),
]


RESULTS = {}
for _label, _f, _want in CHECKS:
    _got = answer(_f)
    RESULTS[_label] = _got == _want or 'got: %s want: %r' % (repr(_got)[:300], _want)


def mismatches():
    return [label + ' ' + got for label, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for label, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', label, '' if got is True else got)
