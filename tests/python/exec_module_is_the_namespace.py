"""A module made by hand is the namespace the code exec() runs in it reads (#3784, #2622).

``spec.loader.exec_module(m)`` runs a module's code with ``exec(code, m.__dict__)``.
Grail compiles the code against a scope of its own and used to copy the module's names
into it when the exec began, and back when it ended.  So the module's functions never
saw a later store: ``m.late = 'later'``, and ``mock.patch.object(m, 'late', ...)``,
changed nothing they read, and nothing said so.  Now the module is a live view of the
scope, for as long as either lasts.
"""
import copy
import importlib.util
import os
import shutil
import sys
import tempfile
import types
from unittest import mock

r = {}
SOURCE = """late = 'late'
def read(): return late
def write(v):
    global late
    late = v
def drop():
    global late
    del late
"""


def attempt(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__, str(e)


def names(d):
    return sorted(k for k in d if not k.startswith('__'))


def made(src=SOURCE, name='made'):
    m = types.ModuleType(name)
    exec(src, m.__dict__)
    return m


def row(f):
    """f's answer, under its name with spaces for underscores."""
    r[f.__name__.replace('_', ' ')] = attempt(f)


@row
def a_store_into_the_module():
    m = made()
    m.late = 'later'
    seen = [m.read()]
    setattr(m, 'late', 'set')
    seen.append(m.read())
    m.__dict__['late'] = 'through the dict'
    seen.append(m.read())
    vars(m).update(late='updated')
    return seen + [m.read(), m.late, m.__dict__['late']]


@row
def a_function_replaced():
    m = made("def g(): return 'old'\ndef h(): return g()\n")
    seen = [m.h()]
    m.__dict__['g'] = lambda: 'new'
    seen.append(m.h())
    m.g = lambda: 'newer'
    return seen + [m.h(), m.g()]


@row
def mock_patch():
    m = made()
    seen = []
    with mock.patch.object(m, 'late', 'patched'):
        seen.append(m.read())
    seen.append(m.read())
    with mock.patch.dict(m.__dict__, {'late': 'in the dict'}):
        seen.append(m.read())
    return seen + [m.read()]


@row
def a_delete():
    m = made()
    del m.late
    seen = [attempt(m.read), hasattr(m, 'late'), 'late' in vars(m), attempt(getattr, m, 'late')]
    m.late = 'back'
    seen.append(m.read())
    del m.__dict__['late']
    seen += [attempt(m.read), attempt(delattr, m, 'late')[0]]
    m.__dict__['late'] = 'again'
    return seen + [m.read(), m.__dict__.pop('late'), hasattr(m, 'late'), names(vars(m))]


@row
def a_global_statement():
    m = made()
    m.write('written')
    seen = [m.late, m.__dict__['late'], getattr(m, 'late'), dict(vars(m))['late'], m.read()]
    m.drop()
    seen += [hasattr(m, 'late'), 'late' in m.__dict__, names(m.__dict__), attempt(m.read)]
    m.write('anew')
    return seen + [m.late, 'late' in dir(m)]


@row
def while_the_exec_runs():
    m = types.ModuleType('m')
    m.me = m
    exec("x = 1\nseen = [me.x, me.__dict__ is globals(), locals() is globals(), 'x' in me.__dict__]\n"
         "me.x = 2\nseen.append(x)\nme.__dict__['x'] = 3\nseen.append(x)\n"
         "del x\nseen += [hasattr(me, 'x'), 'x' in globals()]\n"
         "me.x = 4\nseen.append(x)\nglobals()['x'] = 5\nseen += [x, me.x]\n", m.__dict__)
    return m.seen


@row
def exec_again():
    m = made()
    m.late = 'later'
    exec("again = read()\nlate = 'third'\n", m.__dict__)
    seen = [m.again, m.read(), m.late]
    exec("def read2(): return late, extra\nextra = 1\n", vars(m))
    m.extra = 2
    m.late = 'fourth'
    return seen + [m.read2(), m.read(), names(vars(m))]


@row
def eval_in_it():
    m = made()
    f = eval('lambda: late', m.__dict__)
    seen = [eval('late', m.__dict__), eval('globals()', m.__dict__) is m.__dict__,
            eval('(walrus := 5)', m.__dict__), m.walrus, f()]
    m.late = 'later'
    return seen + [f(), eval('read()', m.__dict__)]


@row
def an_exec_that_raises():
    m = types.ModuleType('m')
    try:
        exec("a = 1\ndef f(): return a\nraise ValueError('q')", m.__dict__)
    except ValueError as e:
        m.a = 2
        return m.f(), e.__traceback__.tb_next.tb_frame.f_globals is m.__dict__
    return None


@row
def every_kind_of_scope():
    m = made("x = 1\ndef f(): return [x for _ in range(2)], (lambda: x)(), [y for y in (x,)]\n"
             "def gen():\n    yield x\n    yield x\n"
             "class K:\n    z = x\n    def m(self): return x\n    @classmethod\n    def c(cls): return x\n")
    it = m.gen()
    first = next(it)
    m.x = 2
    return m.f(), first, next(it), m.K.z, m.K().m(), m.K.c(), m.f.__globals__ is m.__dict__


@row
def the_module_itself():
    m = made()
    d = m.__dict__
    return (type(m) is types.ModuleType, m.__class__ is types.ModuleType, isinstance(m, types.ModuleType),
            repr(m), d is vars(m), type(d).__name__, m.__name__, m.__doc__, m.__spec__, names(d), names(dir(m)),
            m.read.__module__, m.read.__globals__ is d, attempt(getattr, m, 'nothing'))


@row
def dunder_names():
    m = types.ModuleType('m', 'its docstring')
    exec("before = __doc__, __name__\n__doc__ = 'another'\ndef doc(): return __doc__, __name__\n", m.__dict__)
    seen = [m.before, m.__doc__, m.doc()]
    m.__doc__ = 'a third'
    m.__name__ = 'renamed'
    return seen + [m.doc(), m.__doc__, repr(m)]


@row
def a_module_getattr():
    m = made("def __getattr__(name): return 'made up ' + name\nx = 1\ndef f(): return x\n")
    seen = [m.x, m.other]
    del m.x
    return seen + [m.x, attempt(m.f)]


@row
def names_smalltalk_reserves():
    m = made("self = 1\nnil = 2\n_ = 3\ndef f(): return self, nil, _\n")
    seen = [m.self, m.nil, m._, m.f()]
    m.self, m.nil, m._ = 4, 5, 6
    return seen + [m.f(), m.__dict__['self'], m.__dict__['_'], names(vars(m))]


@row
def the_class_changed():
    m = made()

    class Sub(types.ModuleType):
        def loud(self):
            return self.late.upper()
    m.write('written')
    m.__class__ = Sub
    seen = [m.late, m.loud(), names(vars(m)), type(m) is Sub]
    m.__class__ = types.ModuleType
    return seen + [m.late, names(vars(m)), type(m) is types.ModuleType]


@row
def an_instance_of_a_subclass():
    class Sub(types.ModuleType):
        pass
    m = Sub('sub')
    exec(SOURCE, m.__dict__)
    return m.late, m.read(), names(vars(m))


@row
def two_modules_of_one_source():
    code = compile(SOURCE, 'one', 'exec')
    one, two = types.ModuleType('one'), types.ModuleType('two')
    exec(code, one.__dict__)
    exec(code, two.__dict__)
    one.late = 'one'
    return one.read(), two.read(), one.read.__globals__ is two.__dict__


@row
def more_names_than_an_object_holds():
    seen = []
    for before in 0, 200, 247, 248, 249, 250, 251, 252, 253, 254, 255, 300:
        m = types.ModuleType('many')
        for i in range(before):
            setattr(m, 'n%d' % i, i)
        exec("def f(): return n0, last\nn0 = 'zero'\nlast = 'last'\n", m.__dict__)
        for i in range(before, 300):
            setattr(m, 'n%d' % i, i)
        m.last = 'later'
        listed = [n for n in vars(m) if n[0] == 'n' and n != 'n0']
        seen.append((m.f(), [getattr(m, 'n%d' % i) for i in range(1, 300)] == list(range(1, 300)),
                     sorted(listed) == sorted('n%d' % i for i in range(1, 300)),
                     len(names(vars(m))) == 302))
    return len(seen), sorted(set(map(str, seen)))


@row
def from_a_file():
    d = tempfile.mkdtemp()
    try:
        path = os.path.join(d, 'exec_module_live.py')
        with open(path, 'w') as f:
            f.write(SOURCE)
        spec = importlib.util.spec_from_file_location('exec_module_live', path)
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        seen = [m.read()]
        m.late = 'later'
        seen.append(m.read())
        with mock.patch.object(m, 'late', 'patched'):
            seen.append(m.read())
        sys.modules['exec_module_live'] = m
        try:
            with mock.patch('exec_module_live.late', 'patched by name'):
                seen.append(m.read())
            exec('from exec_module_live import *', star := {})
            seen.append((star['late'], star['read']()))
        finally:
            del sys.modules['exec_module_live']
        spec.loader.exec_module(m)
        return seen + [m.read(), m.__file__ == path, m.__spec__ is spec]
    finally:
        shutil.rmtree(d)


@row
def copied_dict():
    m = made()
    d = dict(vars(m))
    e = copy.copy(vars(m))
    d['late'] = e['late'] = 'changed'
    return m.read(), type(d) is dict


EXPECTED = {
    'a store into the module': ['later', 'set', 'through the dict', 'updated', 'updated', 'updated'],
    'a function replaced': ['old', 'new', 'newer', 'newer'],
    'mock patch': ['patched', 'late', 'in the dict', 'late'],
    'a delete': [('NameError', "name 'late' is not defined"), False, False, ('AttributeError', "module 'made' has no attribute 'late'"), 'back', ('NameError', "name 'late' is not defined"), 'AttributeError', 'again', 'again', False, ['drop', 'read', 'write']],
    'a global statement': ['written', 'written', 'written', 'written', 'written', False, False, ['drop', 'read', 'write'], ('NameError', "name 'late' is not defined"), 'anew', True],
    'while the exec runs': [1, True, True, True, 2, 3, False, False, 4, 5, 5],
    'exec again': ['later', 'third', 'third', ('fourth', 2), 'fourth', ['again', 'drop', 'extra', 'late', 'read', 'read2', 'write']],
    'eval in it': ['late', True, 5, 5, 'late', 'later', 'later'],
    'an exec that raises': (2, True),
    'every kind of scope': (([2, 2], 2, [2]), 1, 2, 1, 2, 2, True),
    'the module itself': (True, True, True, "<module 'made'>", True, 'dict', 'made', None, None, ['drop', 'late', 'read', 'write'], ['drop', 'late', 'read', 'write'], 'made', True, ('AttributeError', "module 'made' has no attribute 'nothing'")),
    'dunder names': [('its docstring', 'm'), 'another', ('another', 'm'), ('a third', 'renamed'), 'a third', "<module 'renamed'>"],
    'a module getattr': [1, 'made up other', 'made up x', ('NameError', "name 'x' is not defined")],
    'names smalltalk reserves': [1, 2, 3, (1, 2, 3), (4, 5, 6), 4, 6, ['_', 'f', 'nil', 'self']],
    'the class changed': ['written', 'WRITTEN', ['drop', 'late', 'read', 'write'], True, 'written', ['drop', 'late', 'read', 'write'], True],
    'an instance of a subclass': ('late', 'late', ['drop', 'late', 'read', 'write']),
    'two modules of one source': ('one', 'late', False),
    'more names than an object holds': (12, ["(('zero', 'later'), True, True, True)", "((0, 'later'), True, True, True)"]),
    'from a file': ['late', 'later', 'patched', 'patched by name', ('later', 'later'), 'late', True, True],
    'copied dict': ('late', True),
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %a' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
