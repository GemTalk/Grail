"""A store on enum.EnumType no longer ends the script, and errors name it.

Grail's EnumType is ``Enum class``, a Smalltalk metaclass, and a metaclass
does not reach the class-side methods every other class answers.  The class
attribute store sent it one of those, so ``enum.EnumType.x = 1`` was an
uncatchable MessageNotUnderstood (#3442), and the messages that name a class
read 'Enum class'.

CPython accepts the store.  Grail still refuses it, as an immutable type, and
#3441 is the issue for that.  So the store checks pass when the store either
works or raises TypeError, and the script carries on: which is what an
uncatchable error never let it do.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import enum
import sys


class Color(enum.Enum):
    RED = 1


def _store(target, name, value):
    try:
        setattr(target, name, value)
    except TypeError:
        return 'continued'
    delattr(target, name)
    return 'continued'


def check_a_store_does_not_end_the_script():
    return [_store(enum.EnumType, '_grail_m1', 1),
            _store(enum.EnumType, '_grail_m1', None),
            _store(enum.EnumType, '_grail_m1', 'text')]


def check_a_callable_store_does_not_end_the_script():
    return [_store(enum.EnumType, '_grail_m2', len),
            _store(enum.EnumType, '_grail_m2', lambda cls: cls.__name__)]


def check_the_alias_store_does_not_end_the_script():
    return _store(enum.EnumMeta, '_grail_m3', 1)


def check_a_statement_store_does_not_end_the_script():
    try:
        enum.EnumType._grail_m4 = 1
    except TypeError:
        return 'continued'
    del enum.EnumType._grail_m4
    return 'continued'


def check_a_missing_read_names_enumtype():
    try:
        enum.EnumType._grail_nope
    except AttributeError as e:
        return str(e)
    return 'no error'


def check_missing_reads_still_miss():
    return [hasattr(enum.EnumType, '_grail_nope'),
            getattr(enum.EnumType, '_grail_nope', 'default'),
            hasattr(Color, '_grail_nope'),
            hasattr(Color.RED, '_grail_nope')]


def check_a_delete_does_not_end_the_script():
    try:
        del enum.EnumType._grail_nope
    except (AttributeError, TypeError):
        return 'continued'
    return 'deleted'


def _results():
    checks = {
        'a_store_does_not_end_the_script': check_a_store_does_not_end_the_script,
        'a_callable_store_does_not_end_the_script': check_a_callable_store_does_not_end_the_script,
        'the_alias_store_does_not_end_the_script': check_the_alias_store_does_not_end_the_script,
        'a_statement_store_does_not_end_the_script': check_a_statement_store_does_not_end_the_script,
        'a_missing_read_names_enumtype': check_a_missing_read_names_enumtype,
        'missing_reads_still_miss': check_missing_reads_still_miss,
        'a_delete_does_not_end_the_script': check_a_delete_does_not_end_the_script,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'a_store_does_not_end_the_script': ['continued', 'continued', 'continued'],
    'a_callable_store_does_not_end_the_script': ['continued', 'continued'],
    'the_alias_store_does_not_end_the_script': 'continued',
    'a_statement_store_does_not_end_the_script': 'continued',
    'a_missing_read_names_enumtype': "type object 'EnumType' has no attribute '_grail_nope'",
    'missing_reads_still_miss': [False, 'default', False, False],
    'a_delete_does_not_end_the_script': 'continued',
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
