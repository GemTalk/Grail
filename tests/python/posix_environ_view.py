"""importlib._bootstrap_external._os.environ is posix.environ, as in CPython.

CPython's ``_os`` there is the posix module, and its ``environ`` is a dict
with bytes keys and bytes values that os.environ stores into, so a change to
os.environ shows in it.  Grail has no posix module and bound ``_os`` to os,
so ``_os.environ`` was os.environ itself, which refuses a bytes key (#3375):
test_importlib's CASEOKTestBase.caseok_env_changed asks it for both
b'PYTHONCASEOK' and 'PYTHONCASEOK' and raised TypeError.  ``_os`` is now a
stand-in whose environ reads through to os.environ with bytes keys, and
whose other names are os's.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import os
import sys
from importlib import _bootstrap_external

_KEY = 'GRAIL_POSIX_ENVIRON_PROBE'
_BKEY = _KEY.encode()


def _outcome(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__


def _without_key(f):
    saved = os.environ.pop(_KEY, None)
    try:
        return f()
    finally:
        os.environ.pop(_KEY, None)
        if saved is not None:
            os.environ[_KEY] = saved


def check_a_bytes_key_that_is_unset():
    env = _bootstrap_external._os.environ
    return _without_key(lambda: [_BKEY in env, env.get(_BKEY),
                                 _outcome(lambda: env[_BKEY])])


def check_a_change_to_os_environ_shows():
    env = _bootstrap_external._os.environ

    def run():
        os.environ[_KEY] = '1'
        seen = [_BKEY in env, env.get(_BKEY), env[_BKEY]]
        del os.environ[_KEY]
        return seen + [_BKEY in env]
    return _without_key(run)


def check_a_str_key_is_not_in_it():
    env = _bootstrap_external._os.environ

    def run():
        os.environ[_KEY] = '1'
        return [_KEY in env, env.get(_KEY), _outcome(lambda: env[_KEY])]
    return _without_key(run)


def check_the_caseok_test_s_question():
    # test_importlib's CASEOKTestBase.caseok_env_changed, both ways.
    env = _bootstrap_external._os.environ
    possibilities = b'PYTHONCASEOK', 'PYTHONCASEOK'
    saved = os.environ.pop('PYTHONCASEOK', None)
    try:
        unset = any(x in env for x in possibilities)
        os.environ['PYTHONCASEOK'] = '1'
        set_ = any(x in env for x in possibilities)
        return [unset, set_]
    finally:
        os.environ.pop('PYTHONCASEOK', None)
        if saved is not None:
            os.environ['PYTHONCASEOK'] = saved


def check_a_non_ascii_value_is_encoded():
    env = _bootstrap_external._os.environ

    def run():
        os.environ[_KEY] = 'caf\u00e9'
        return [env[_BKEY], env[_BKEY] == os.fsencode('caf\u00e9')]
    return _without_key(run)


def check_it_holds_what_os_environ_holds():
    env = _bootstrap_external._os.environ

    def run():
        os.environ[_KEY] = 'v'
        keys = list(env)
        return [len(env) == len(os.environ),
                all(type(k) is bytes for k in keys),
                sorted(os.fsdecode(k) for k in keys) == sorted(os.environ),
                (_BKEY, b'v') in list(env.items())]
    return _without_key(run)


def check_the_other_names_are_os_s():
    posix = _bootstrap_external._os
    return [posix.O_CREAT == os.O_CREAT, posix.O_EXCL == os.O_EXCL,
            callable(posix.open), callable(posix.replace),
            callable(posix.unlink)]


def _results():
    checks = {
        'a_bytes_key_that_is_unset': check_a_bytes_key_that_is_unset,
        'a_change_to_os_environ_shows': check_a_change_to_os_environ_shows,
        'a_str_key_is_not_in_it': check_a_str_key_is_not_in_it,
        'the_caseok_test_s_question': check_the_caseok_test_s_question,
        'a_non_ascii_value_is_encoded': check_a_non_ascii_value_is_encoded,
        'it_holds_what_os_environ_holds': check_it_holds_what_os_environ_holds,
        'the_other_names_are_os_s': check_the_other_names_are_os_s,
    }
    out = {}
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'a_bytes_key_that_is_unset': [False, None, 'KeyError'],
    'a_change_to_os_environ_shows': [True, b'1', b'1', False],
    'a_str_key_is_not_in_it': [False, None, 'KeyError'],
    'the_caseok_test_s_question': [False, True],
    'a_non_ascii_value_is_encoded': [b'caf\xc3\xa9', True],
    'it_holds_what_os_environ_holds': [True, True, True, True],
    'the_other_names_are_os_s': [True, True, True, True, True],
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
