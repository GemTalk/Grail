"""A class type() builds reads its own attributes before its base's.

CPython takes the first class in the MRO whose dict holds the name.  Grail
keeps a runtime store on an imported (canonical) class such as
string.Template in a session overlay, and the overlay walk stops at a nearer
class that holds the name itself.  It asked whether that class's metaclass
DEFINED the holder's accessor, and a class type() builds over a Python base
inherits it instead.  So the walk went past the subclass's own value to the
base's store (#3436), and __bases__ lost the tuple subclass type() was given.

Every check stores under its own name and deletes it again.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import string
import sys

_B = string.Template


class _T(tuple):
    pass


class _P:
    pass


def _built(name, bases, ns):
    ns = dict(ns, __module__=__name__)
    return type(bases[0])(name, bases, ns)


def check_own_value_beats_a_base_store():
    _B._grail_t1 = 'base'
    try:
        z = _built('Z', (_B,), {'_grail_t1': 'sub'})
        return [z._grail_t1, z('x')._grail_t1, getattr(z, '_grail_t1'),
                vars(z).get('_grail_t1')]
    finally:
        del _B._grail_t1


def check_subclasses_inherit_the_type_built_value():
    _B._grail_t2 = 'base'
    try:
        z = _built('Z', (_B,), {'_grail_t2': 'sub'})

        class Leaf(z):
            pass
        m = type('M', (z,), {})
        return [Leaf._grail_t2, Leaf('x')._grail_t2, m._grail_t2]
    finally:
        del _B._grail_t2


def check_store_order_does_not_matter():
    z = _built('Z', (_B,), {})

    class Leaf(z):
        pass
    z._grail_t3a = 'sub'
    _B._grail_t3a = 'base'
    _B._grail_t3b = 'base'
    z._grail_t3b = 'sub'
    try:
        return [z._grail_t3a, Leaf._grail_t3a, z._grail_t3b, Leaf._grail_t3b]
    finally:
        del _B._grail_t3a
        del _B._grail_t3b


def check_nearest_of_two_type_built_classes():
    _B._grail_t4 = 'base'
    try:
        z1 = _built('Z1', (_B,), {})
        z2 = _built('Z2', (z1,), {'_grail_t4': 'z2'})
        return [z1._grail_t4, z2._grail_t4, z2('x')._grail_t4]
    finally:
        del _B._grail_t4


def check_base_shows_once_the_subclass_value_goes():
    _B._grail_t5 = 'base'
    try:
        z = _built('Z', (_B,), {'_grail_t5': 'sub'})
        before = z._grail_t5
        del z._grail_t5
        return [before, z._grail_t5, '_grail_t5' in vars(z)]
    finally:
        del _B._grail_t5


def check_class_statement_subclass_unchanged():
    class S(_B):
        pass
    S._grail_t6 = 'sub'
    _B._grail_t6 = 'base'
    try:
        return [S._grail_t6, S('x')._grail_t6]
    finally:
        del _B._grail_t6


def check_bases_object_is_kept():
    out = []
    for base in (object, _P, _B):
        z = type('Z', _T((base,)), {})
        out.append([type(z.__bases__).__name__, z.__bases__ == (base,)])
    return out


def _results():
    checks = {
        'own_value_beats_a_base_store': check_own_value_beats_a_base_store,
        'subclasses_inherit_the_type_built_value': check_subclasses_inherit_the_type_built_value,
        'store_order_does_not_matter': check_store_order_does_not_matter,
        'nearest_of_two_type_built_classes': check_nearest_of_two_type_built_classes,
        'base_shows_once_the_subclass_value_goes': check_base_shows_once_the_subclass_value_goes,
        'class_statement_subclass_unchanged': check_class_statement_subclass_unchanged,
        'bases_object_is_kept': check_bases_object_is_kept,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'own_value_beats_a_base_store': ['sub', 'sub', 'sub', 'sub'],
    'subclasses_inherit_the_type_built_value': ['sub', 'sub', 'sub'],
    'store_order_does_not_matter': ['sub', 'sub', 'sub', 'sub'],
    'nearest_of_two_type_built_classes': ['base', 'z2', 'z2'],
    'base_shows_once_the_subclass_value_goes': ['sub', 'base', False],
    'class_statement_subclass_unchanged': ['sub', 'sub'],
    'bases_object_is_kept': [['_T', True], ['_T', True], ['_T', True]],
}

_OUT = _results()

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _OUT.items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _OUT.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
