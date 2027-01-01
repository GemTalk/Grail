"""``raise C(...)`` and ``raise C`` call the class, through its metaclass (#4119).

Each check answers what was made and raised, and is compared with CPython 3.14.
Run as a script, prints one OK or FAIL line per check.
"""


class Keeps(type):
    made = []

    def __call__(cls, *args, **kw):
        self = super().__call__(*args, **kw)
        Keeps.made.append(self)
        return self


class E(Exception, metaclass=Keeps):
    pass


class Sub(E):
    def __init__(self, *args, code=0):
        super().__init__(*args)
        self.code = code


def attempt(f):
    Keeps.made.clear()
    try:
        f()
    except Exception as e:
        return (type(e).__name__, str(e), getattr(e, 'code', None),
                [k is e for k in Keeps.made], type(e.__cause__).__name__)


def with_arguments():
    def call():
        raise E(1, 2)

    def sub():
        raise Sub('s', code=3)

    def cause():
        raise E('c') from KeyError('k')
    return [attempt(call), attempt(sub), attempt(cause)]


def bare():
    def call():
        raise E

    def sub():
        raise Sub

    def cause():
        raise E from KeyError

    def handling():
        try:
            raise KeyError('first')
        except KeyError:
            raise E
    return [attempt(call), attempt(sub), attempt(cause), attempt(handling)]


def answers_something_else():
    class Other(type):
        def __call__(cls, *args):
            return args[0] if args else 5

    class O(Exception, metaclass=Other):
        pass

    def with_exception():
        raise O(KeyError('swapped'))

    def with_number():
        raise O(7)

    def bare():
        raise O
    return [attempt(with_exception), attempt(with_number), attempt(bare)[0]]


def call_raises():
    class Refuses(type):
        def __call__(cls, *args):
            raise RuntimeError('no instances')

    class R(Exception, metaclass=Refuses):
        pass

    def call():
        raise R(1)

    def bare():
        raise R
    return [attempt(call), attempt(bare)]


def assigned_later():
    class Meta(type):
        pass

    class L(Exception, metaclass=Meta):
        pass

    def call():
        raise L('x')

    def bare():
        raise L
    out = [attempt(call), attempt(bare)]
    Meta.__call__ = lambda cls, *args: LookupError('from the metaclass')
    out += [attempt(call), attempt(bare)]
    del Meta.__call__
    return out + [attempt(call), attempt(bare)]


def metaclass_without_call():
    class Meta(type):
        pass

    class M(ValueError, metaclass=Meta):
        pass

    def call():
        raise M('m')

    def bare():
        raise M
    return [attempt(call), attempt(bare)]


RESULTS = {
    'with_arguments': [('E', '(1, 2)', None, [True], 'NoneType'), ('Sub', 's', 3, [True], 'NoneType'),
                      ('E', 'c', None, [True], 'KeyError')],
    'bare': [('E', '', None, [True], 'NoneType'), ('Sub', '', 0, [True], 'NoneType'),
            ('E', '', None, [True], 'KeyError'), ('E', '', None, [True], 'NoneType')],
    'answers_something_else': [('KeyError', "'swapped'", None, [], 'NoneType'),
                              ('TypeError', 'exceptions must derive from BaseException', None, [], 'NoneType'),
                              'TypeError'],
    'call_raises': [('RuntimeError', 'no instances', None, [], 'NoneType'),
                   ('RuntimeError', 'no instances', None, [], 'NoneType')],
    'assigned_later': [('L', 'x', None, [], 'NoneType'), ('L', '', None, [], 'NoneType'),
                      ('LookupError', 'from the metaclass', None, [], 'NoneType'),
                      ('LookupError', 'from the metaclass', None, [], 'NoneType'),
                      ('L', 'x', None, [], 'NoneType'), ('L', '', None, [], 'NoneType')],
    'metaclass_without_call': [('M', 'm', None, [], 'NoneType'), ('M', '', None, [], 'NoneType')],
}


def actual():
    return {f.__name__: f() for f in (
        with_arguments, bare, answers_something_else, call_raises,
        assigned_later, metaclass_without_call)}


def mismatches():
    return ['%s: %r is not %r' % (name, got, RESULTS[name])
            for name, got in actual().items() if got != RESULTS[name]]


if __name__ == '__main__':
    for name, got in actual().items():
        print('%s %s' % ('OK' if got == RESULTS[name] else 'FAIL', name))
