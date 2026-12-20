"""A module's copyreg registrations hold in every session that imports it (#2765).

``re`` registers ``Pattern`` with copyreg, and ``typing`` registers
``ParamSpecArgs`` and ``ParamSpecKwargs``, in their module bodies.  Grail's
copyreg dispatch table is session-local, and a deployed module is BOUND by a
later session rather than re-run, so those registrations happened only in the
session that built the module.  Every other session could not pickle a
compiled pattern: protocols 0 and 1 raised TypeError, and 2 and up gave a
Pattern whose use stopped the program.  test_argparse pickles one.

Both modules now repeat their registrations in ``__session_init__``, which
Grail runs once per session whenever the session acquires a module.  CPython
has no such hook and one session, so there the hook checks are trivially
true; under Grail they remove a registration and ask the hook to restore it,
which is what a warm bind relies on.

A round trip is only attempted once the registration is known to be there,
because without it protocol 2 and up stop the program rather than raise.
"""

import copyreg
import pickle
import re
import typing

RESULTS = {}


def check(name, fn, expected):
    try:
        got = fn()
    except BaseException as exc:
        RESULTS[name] = 'raised %s: %s' % (type(exc).__name__, exc)
        return
    RESULTS[name] = True if got == expected else 'expected %r, got %r' % (
        expected, got)


P = typing.ParamSpec('P')


# ------------------------------------------------- the registrations are there

check('re_pattern_is_registered',
      lambda: re.Pattern in copyreg.dispatch_table, True)
check('paramspec_args_is_registered',
      lambda: typing.ParamSpecArgs in copyreg.dispatch_table, True)
check('paramspec_kwargs_is_registered',
      lambda: typing.ParamSpecKwargs in copyreg.dispatch_table, True)


# ------------------------------------------------- and they work

def _patterns_round_trip():
    if re.Pattern not in copyreg.dispatch_table:
        return 'not registered'
    original = re.compile(r'a+(?P<tail>b)?', re.IGNORECASE)
    out = []
    for proto in range(pickle.HIGHEST_PROTOCOL + 1):
        copy = pickle.loads(pickle.dumps(original, proto))
        out.append((copy.pattern, copy.flags == original.flags,
                    copy.match('AAb').group('tail')))
    return out


check('a_pattern_round_trips_on_every_protocol', _patterns_round_trip,
      [('a+(?P<tail>b)?', True, 'b')] * (pickle.HIGHEST_PROTOCOL + 1))


def _paramspec_components_round_trip():
    if (typing.ParamSpecArgs not in copyreg.dispatch_table
            or typing.ParamSpecKwargs not in copyreg.dispatch_table):
        return 'not registered'
    out = []
    for proto in range(pickle.HIGHEST_PROTOCOL + 1):
        args = pickle.loads(pickle.dumps(P.args, proto))
        kwargs = pickle.loads(pickle.dumps(P.kwargs, proto))
        out.append((args.__origin__ is P, kwargs.__origin__ is P))
    return out


check('paramspec_args_and_kwargs_round_trip',
      _paramspec_components_round_trip,
      [(True, True)] * (pickle.HIGHEST_PROTOCOL + 1))


# ------------------------------------------------- the session hook restores them

def _hook_restores(module, types, round_trips):
    """Remove the registrations, run the hook, and check that they are back
    and work.  round_trips runs only once they are back (see above)."""
    init = getattr(module, '__session_init__', None)
    if init is None:
        # CPython: one session, nothing to restore.
        return True
    saved = {t: copyreg.dispatch_table.pop(t) for t in types}
    try:
        init()
        if not all(t in copyreg.dispatch_table for t in types):
            return 'not restored'
        return round_trips()
    finally:
        for t in types:
            copyreg.dispatch_table[t] = saved[t]


def _a_pattern_survives_protocol_2():
    original = re.compile('x+y', re.MULTILINE)
    copy = pickle.loads(pickle.dumps(original, 2))
    return copy.pattern == original.pattern and copy.flags == original.flags


def _paramspec_components_survive_protocol_2():
    return (pickle.loads(pickle.dumps(P.args, 2)).__origin__ is P
            and pickle.loads(pickle.dumps(P.kwargs, 2)).__origin__ is P)


check('re_session_init_restores_the_pattern_registration',
      lambda: _hook_restores(re, [re.Pattern],
                             _a_pattern_survives_protocol_2), True)
check('typing_session_init_restores_both_registrations',
      lambda: _hook_restores(typing, [typing.ParamSpecArgs,
                                      typing.ParamSpecKwargs],
                             _paramspec_components_survive_protocol_2), True)


if __name__ == '__main__':
    for _name in sorted(RESULTS):
        _v = RESULTS[_name]
        print('%-6s %s' % ('OK' if _v is True else 'FAIL', _name),
              '' if _v is True else _v)
