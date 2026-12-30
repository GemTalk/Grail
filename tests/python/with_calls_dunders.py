"""Which __enter__ and __exit__ a ``with`` statement calls, and how (#3377)."""
import _thread
import io
import threading


def use(cm, body=lambda: None):
    """What the statement did: the target, the arguments __exit__ got."""
    try:
        with cm as v:
            body()
    except BaseException as e:
        return type(e).__name__, str(e)
    return v


def boom():
    raise KeyError('boom')


class Log:
    def __init__(self):
        self.log = []


class Plain(Log):
    def __enter__(self):
        self.log.append('enter')
        return self.log

    def __exit__(self, a, b, c):
        self.log.append((a, b, c) if a is None else
                        (a.__name__, str(b), c.tb_frame.f_code.co_name))
        return a is KeyError


class Star(Log):
    def __enter__(self, *args):
        self.log.append(args)
        return self.log

    def __exit__(self, *args):
        self.log.append(len(args))


class OverridesByStar(Plain):
    def __exit__(self, *args):
        self.log.append(('star', len(args)))
        return super().__exit__(*args)


class Defaults(Log):
    def __enter__(self, x=5):
        self.log.append(x)
        return self.log

    def __exit__(self, a=1, b=2, c=3, d=4):
        self.log.append((a, b, c, d))


class Keywords(Log):
    def __enter__(self, *, k=1):
        self.log.append(k)
        return self.log

    def __exit__(self, *args, **kw):
        self.log.append((len(args), kw))


class Assigned(Log):
    __enter__ = lambda self: self.log
    __exit__ = lambda self, a, b, c: self.log.append('assigned')


class Aliased(Plain):
    def opened(self):
        self.log.append('opened')
        return self.log
    __enter__ = opened


class Static(Log):
    @staticmethod
    def __enter__():
        return 'static'

    @classmethod
    def __exit__(cls, a, b, c):
        CLASS_EXITS.append(cls.__name__)


CLASS_EXITS = []


def static():
    CLASS_EXITS.clear()
    return use(Static()), CLASS_EXITS[:]


class Prop(Log):
    @property
    def __enter__(self):
        self.log.append('property')
        return lambda: self.log

    @property
    def __exit__(self):
        return lambda a, b, c: self.log.append('exit')


def noted(f):
    def call(self, *args):
        self.log.append('noted')
        return f(self, *args)
    return call


class Decorated(Plain):
    @noted
    def __enter__(self):
        return self.log

    @noted
    def __exit__(self, a, b, c):
        pass


class Mixin:
    def __exit__(self, *args):
        self.log.append('mixin')
        return super().__exit__(*args)


class Mixed(Mixin, Plain):
    pass


class Slots:
    __slots__ = ('log',)

    def __init__(self):
        self.log = []

    __enter__ = Plain.__enter__
    __exit__ = Plain.__exit__


class Bare:
    pass


class NoExit:
    def __enter__(self):
        return 1


class Blocked(Plain):
    __enter__ = None


class Getattr:
    def __getattr__(self, name):
        return lambda *a: 'from getattr'


class Meta(type):
    def __enter__(cls):
        return 'meta ' + cls.__name__

    def __exit__(cls, a, b, c):
        CLASS_EXITS.append('meta')


class Managed(metaclass=Meta):
    def __enter__(self):
        return 'instance'

    def __exit__(self, a, b, c):
        pass


class Descriptor:
    def __get__(self, obj, owner):
        return lambda *a: ('got', type(obj).__name__, owner.__name__, len(a))


class Described:
    __enter__ = Descriptor()
    __exit__ = Descriptor()


class Listed(list):
    def __enter__(self):
        self.append('in')
        return self

    def __exit__(self, a, b, c):
        self.append('out')


def assigned_later():
    class C(Plain):
        pass
    c = C()
    first = use(c)[:]
    C.__enter__ = lambda self: ['later']
    second = use(c)
    del C.__enter__
    c.log.clear()
    return first, second, use(c)


def replaced():
    class C(Plain):
        def __exit__(self, a, b, c):
            self.log.append('own')
    c = C()
    first = use(c)[:]
    C.__exit__ = lambda self, *a: self.log.append('new')
    c.log.clear()
    return first, use(c)


def leaving(how):
    """return, break and continue leave through a clean __exit__."""
    log = []
    for _ in (1, 2):
        cm = Plain()
        cm.log = log
        if how == 'return':
            def f():
                with cm:
                    return 'value'
            log.append(f())
        with cm:
            if how == 'break':
                break
            if how == 'continue':
                continue
    return log


def nested():
    a, b = Plain(), Plain()
    b.log = a.log
    with a, b:
        a.log.append('body')
    return a.log


def exit_raises():
    class C:
        def __enter__(self):
            pass

        def __exit__(self, a, b, c):
            raise ValueError('from exit')
    try:
        with C():
            boom()
    except ValueError as e:
        return str(e), repr(e.__context__)


def truth():
    """__exit__'s answer is tested for truth."""
    class No:
        def __bool__(self):
            return False

    out = []
    for answer in (1, 0, [], [0], None, No(), 'x'):
        class C:
            def __enter__(self):
                return 'suppressed'

            def __exit__(self, a, b, c):
                return answer
        out.append(use(C(), boom) == 'suppressed')
    return out


def lock():
    k = threading.Lock()
    with k as got:
        held = k.locked()
    return got, held, k.locked()


def locks():
    """Entering a lock answers what acquire() does."""
    out = []
    for k in (threading.RLock(), threading.Condition(), threading.Semaphore(),
              _thread.RLock()):
        with k as got:
            out.append(got)
    return out


def elsewhere():
    """Another class's assigned __enter__ does not change this one's."""
    class Other:
        pass
    Other.__enter__ = lambda self: 'other'
    Other.__exit__ = lambda self, *a: None
    c = Plain()
    c.__enter__ = lambda: 'instance'
    c.__exit__ = lambda *a: c.log.append('instance')
    return use(Other()), use(c), use(Getattr())[0]


def stream():
    s = io.StringIO('text')
    with s as t:
        same = t is s, t.read()
    return same, s.closed


NONE = (None, None, None)
CHECKS = {
    'plain': (lambda: use(Plain()), ['enter', NONE]),
    'raised': (lambda: use(Plain(), boom), ['enter', ('KeyError', "'boom'", 'use')]),
    'star': (lambda: use(Star()), [(), 3]),
    'overrides by star': (lambda: use(OverridesByStar()), ['enter', ('star', 3), NONE]),
    'defaults': (lambda: use(Defaults()), [5, (None, None, None, 4)]),
    'keywords': (lambda: use(Keywords()), [1, (3, {})]),
    'assigned': (lambda: use(Assigned()), ['assigned']),
    'aliased': (lambda: use(Aliased()), ['opened', NONE]),
    'static': (static, ('static', ['Static'])),
    'property': (lambda: use(Prop()), ['property', 'exit']),
    'decorated': (lambda: use(Decorated()), ['noted', 'noted']),
    'mixin': (lambda: use(Mixed()), ['enter', 'mixin', NONE]),
    'slots': (lambda: use(Slots()), ['enter', NONE]),
    'none at all': (lambda: use(Bare())[0], 'TypeError'),
    'no exit': (lambda: use(NoExit())[0], 'TypeError'),
    'blocked': (lambda: use(Blocked())[0], 'TypeError'),
    'getattr': (lambda: use(Getattr())[0], 'TypeError'),
    'metaclass': (lambda: use(Managed), 'meta Managed'),
    'instance of managed': (lambda: use(Managed()), 'instance'),
    'class without': (lambda: use(Plain)[0], 'TypeError'),
    'descriptor': (lambda: use(Described()), ('got', 'Described', 'Described', 0)),
    'builtin subclass': (lambda: use(Listed()), ['in', 'out']),
    'assigned later': (assigned_later, (['enter', NONE], ['later'], ['enter', NONE])),
    'replaced': (replaced, (['enter', 'own'], ['enter', 'new'])),
    'return': (lambda: leaving('return')[:3], ['enter', NONE, 'value']),
    'break': (lambda: leaving('break'), ['enter', NONE]),
    'continue': (lambda: leaving('continue'), ['enter', NONE] * 2),
    'nested': (nested, ['enter', 'enter', 'body', NONE, NONE]),
    'exit raises': (exit_raises, ('from exit', "KeyError('boom')")),
    'truth': (truth, [True, False, False, True, False, False, True]),
    'lock': (lock, (True, True, False)),
    'locks': (locks, [True] * 4),
    'elsewhere': (elsewhere, ('other', ['enter', NONE], 'TypeError')),
    'stream': (stream, ((True, 'text'), True)),
}


def value(check):
    try:
        return check()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


RESULTS = {}
for _n, (_check, _want) in CHECKS.items():
    _got = value(_check)
    RESULTS[_n] = (_got == _want) or ('got: ' + ascii(_got)[:200] + ' want: ' + ascii(_want))


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        print('OK' if got is True else 'FAIL', name, '' if got is True else got)
