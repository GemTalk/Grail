"""os.sched_param and the functions that take and answer one, with
os.sched_setaffinity (#3615).  Linux only, as in CPython: macOS has none of
them.  Each call that would change something sets what is already so.

EXPECTED is CPython 3.14's answers.  Run this file to compare.
"""

import copy
import errno
import os
import pickle
import sys

LINUX = sys.platform == 'linux'
NAMES = ('sched_getparam', 'sched_param', 'sched_setaffinity', 'sched_setparam',
         'sched_setscheduler')
r = {'names': sorted(n for n in NAMES if hasattr(os, n))}


def attempt(f, *args, **kwargs):
    try:
        return f(*args, **kwargs)
    except OSError as e:
        return type(e).__name__, errno.errorcode[e.errno]
    except (TypeError, ValueError, OverflowError) as e:
        return type(e).__name__, str(e)


class Index:
    def __init__(self, n):
        self.n = n

    def __index__(self):
        return self.n


def the_type():
    import posix
    T = os.sched_param
    one = T(1)
    r['type'] = [T is posix.sched_param, T.__name__, T.__module__, isinstance(one, tuple),
                 T.n_fields, T.n_sequence_fields, T.n_unnamed_fields, T.__match_args__]
    r['value'] = [repr(one), one.sched_priority, one[0], len(one), one == (1,), tuple(one),
                  repr(T(sched_priority='x')), T(None).sched_priority, T([1, 2])[0], T((5,))[0]]
    r['constructor refuses'] = [attempt(T), attempt(T, 1, 2), attempt(T, priority=1)[0]]
    r['reduce'] = [one.__reduce__() == (T, (1,))]
    r['copies'] = [
        [pickle.loads(pickle.dumps(one, p)) == one for p in range(pickle.HIGHEST_PROTOCOL + 1)],
        type(pickle.loads(pickle.dumps(one))) is T, type(copy.copy(one)) is T,
        copy.copy(one) is one, copy.deepcopy(one) == one, copy.deepcopy(one) is one,
        copy.replace(one) == one, copy.replace(one) is one,
        copy.replace(one, sched_priority=7).sched_priority]


def parameters():
    param = os.sched_getparam(0)
    policy = os.sched_getscheduler(0)
    r['sched_getparam'] = [
        type(param) is os.sched_param, type(param.sched_priority).__name__,
        os.sched_getparam(os.getpid()) == param, attempt(os.sched_getparam, -1),
        attempt(os.sched_getparam, 'x')]
    T = os.sched_param
    large = 214748364700
    r['sched_setparam'] = [
        os.sched_setparam(0, param), os.sched_getparam(0) == param,
        os.sched_setparam(os.getpid(), T(Index(param.sched_priority))),
        attempt(os.sched_setparam, -1, param), attempt(os.sched_setparam, 0, 43),
        attempt(os.sched_setparam, 0, (0,)), attempt(os.sched_setparam, 0, T(None)),
        attempt(os.sched_setparam, 0, T(1.0)), attempt(os.sched_setparam, 0, T(large)),
        attempt(os.sched_setparam, 0, T(-large)), attempt(os.sched_setparam, 0, T(1 << 70)),
        attempt(os.sched_setparam, 'x', 43)]
    r['sched_setscheduler'] = [
        os.sched_setscheduler(0, policy, param), os.sched_getscheduler(0) == policy,
        attempt(os.sched_setscheduler, -1, policy, param),
        attempt(os.sched_setscheduler, 0, 12345, param),
        attempt(os.sched_setscheduler, 0, policy, None),
        attempt(os.sched_setscheduler, 0, 'x', None),
        attempt(os.sched_setscheduler, 0, policy, T(large))]


def affinity():
    cpus = os.sched_getaffinity(0)
    def set_to(mask):
        return attempt(os.sched_setaffinity, 0, mask)
    r['sched_setaffinity'] = [
        set_to(cpus), set_to(list(cpus)), set_to(iter(cpus)), set_to(map(Index, cpus)),
        os.sched_getaffinity(0) == cpus,
        attempt(os.sched_setaffinity, -1, cpus)]
    r['sched_setaffinity refuses'] = [
        set_to([-10]), set_to(map(int, '0X')), set_to([1 << 128]), set_to([(1 << 31) - 1]),
        set_to(['1']), set_to([None]), set_to([1.0]), set_to(5),
        attempt(os.sched_setaffinity, 'x', 5), os.sched_getaffinity(0) == cpus]


if LINUX:
    the_type()
    parameters()
    affinity()

NO_INT = "' object cannot be interpreted as an integer"
TOO_LARGE = ('OverflowError', 'Python int too large to convert to C long')
OUT_OF_RANGE = ('OverflowError', 'sched_priority out of range')
NO_PARAM = ('TypeError', 'must have a sched_param object')
NO_INTS = 'expected an iterator of ints, but iterator yielded '
EXPECTED = {
    'names': list(NAMES),
    'type': [True, 'sched_param', 'posix', True, 1, 1, 0, ('sched_priority',)],
    'value': ['posix.sched_param(sched_priority=1)', 1, 1, 1, True, (1,),
              "posix.sched_param(sched_priority='x')", None, [1, 2], (5,)],
    'constructor refuses': [
        ('TypeError', "sched_param() missing required argument 'sched_priority' (pos 1)"),
        ('TypeError', 'sched_param() takes at most 1 argument (2 given)'), 'TypeError'],
    'reduce': [True],
    'copies': [[True] * 6, True, True, False, True, False, True, False, 7],
    'sched_getparam': [True, 'int', True, ('OSError', 'EINVAL'), ('TypeError', "'str" + NO_INT)],
    'sched_setparam': [
        None, True, None, ('OSError', 'EINVAL'), NO_PARAM, NO_PARAM,
        ('TypeError', "'NoneType" + NO_INT), ('TypeError', "'float" + NO_INT),
        OUT_OF_RANGE, OUT_OF_RANGE, TOO_LARGE, ('TypeError', "'str" + NO_INT)],
    'sched_setscheduler': [
        None, True, ('OSError', 'EINVAL'), ('OSError', 'EINVAL'), NO_PARAM,
        ('TypeError', "'str" + NO_INT), OUT_OF_RANGE],
    'sched_setaffinity': [None, None, None, None, True, ('ProcessLookupError', 'ESRCH')],
    'sched_setaffinity refuses': [
        ('ValueError', 'negative CPU number'),
        ('ValueError', "invalid literal for int() with base 10: 'X'"), TOO_LARGE,
        ('OverflowError', 'CPU number too large'), ('TypeError', NO_INTS + "<class 'str'>"),
        ('TypeError', NO_INTS + "<class 'NoneType'>"), ('TypeError', NO_INTS + "<class 'float'>"),
        ('TypeError', "'int' object is not iterable"), ('TypeError', "'str" + NO_INT), True],
}
# A row that cannot run here says why, so that every system has as many.
if not LINUX:
    for key in EXPECTED:
        if key != 'names':
            EXPECTED[key] = r[key] = 'Linux only'
    EXPECTED['names'] = []

RESULTS = {name: r.get(name) == EXPECTED[name] for name in EXPECTED}


def mismatches():
    return ['%s: got %r, not %r' % (name, r.get(name), EXPECTED.get(name))
            for name, passed in RESULTS.items() if not passed]


if __name__ == '__main__':
    for name, passed in RESULTS.items():
        print(('OK   ' if passed else 'FAIL ') + name
              + ('' if passed else '\n     got      %r\n     expected %r'
                 % (r.get(name), EXPECTED.get(name))))
