"""type(name, bases, ns) takes a namespace holding a '__dict__' entry (#3045).

A namespace copied from another class, ``dict(A.__dict__)``, always holds one,
and test_unittest's test_result builds a result class that way at module
level.  Grail's type() copied each entry through the attribute store, which
refuses '__dict__' because ``Cls.__dict__ = d`` must raise (#1699), so type()
raised AttributeError: attribute '__dict__' of 'type' objects is not writable.

Every RESULTS check agrees with CPython 3.14.  One difference is deliberate
and listed apart, under GRAIL_ONLY: the copied __dict__ getset is A's, and
CPython's ``B().__dict__`` raises TypeError (the descriptor does not apply to
a B); Grail keeps B's own getset, so B's instances have their dict.
"""


class Source:
    """A class whose namespace is copied."""

    kind = 'source'

    def method(self):
        return 'method'


def outcome(call):
    try:
        return call()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


Copy = type('Copy', (object,), dict(Source.__dict__))
Plain = type('Plain', (object,), {'__dict__': 5, 'x': 1})


def _reassign_dict():
    Plain.__dict__ = {}
    return 'stored'


def _copy_without_dict():
    namespace = dict(Source.__dict__)
    del namespace['__dict__']
    return type('Trimmed', (object,), namespace)().method()


def _results():
    return {
        'a copied namespace builds a class': outcome(lambda: Copy().method()),
        'the copy keeps its class attributes': outcome(lambda: Copy.kind),
        'the copy lists __dict__': outcome(lambda: '__dict__' in Copy.__dict__),
        'the copy keeps its docstring': outcome(lambda: Copy.__doc__),
        'an instance of the copy takes attributes': outcome(
            lambda: (lambda o: (setattr(o, 'y', 2), o.y)[1])(Copy())),
        'a plain __dict__ entry is the class attribute': outcome(
            lambda: Plain.__dict__['__dict__']),
        'an instance reads the plain entry': outcome(lambda: Plain().__dict__),
        'the other entries are kept': outcome(lambda: Plain.x),
        'assigning a class __dict__ still raises': outcome(_reassign_dict),
        'a namespace without __dict__ still builds': outcome(_copy_without_dict),
    }


EXPECTED = {
    'a copied namespace builds a class': 'method',
    'the copy keeps its class attributes': 'source',
    'the copy lists __dict__': True,
    'the copy keeps its docstring': 'A class whose namespace is copied.',
    'an instance of the copy takes attributes': 2,
    'a plain __dict__ entry is the class attribute': 5,
    'an instance reads the plain entry': 5,
    'the other entries are kept': 1,
    'assigning a class __dict__ still raises':
        "AttributeError: attribute '__dict__' of 'type' objects is not writable",
    'a namespace without __dict__ still builds': 'method',
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


def an_instance_of_the_copy_keeps_its_dict():
    """GRAIL-SPECIFIC.  CPython raises TypeError here: the copied getset is
    Source's.  Grail keeps Copy's own, so the instance answers its dict."""
    instance = Copy()
    instance.z = 3
    return outcome(lambda: vars(instance)) == {'z': 3}


GRAIL_ONLY = [an_instance_of_the_copy_keeps_its_dict]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
    print('--- a documented Grail difference: CPython is expected to differ ---')
    for fn in GRAIL_ONLY:
        print('%-5s %s' % ('XPASS' if fn() is True else 'XFAIL', fn.__name__))
