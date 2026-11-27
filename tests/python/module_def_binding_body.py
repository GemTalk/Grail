"""Body for module_def_binding.py: top-level defs bind when their statement
runs (#2166).  Each check stores what it saw in R; the driver compares."""
import builtins
import sys

R = {}
mod = sys.modules[__name__]


def outcome(thunk):
    try:
        return ('value', thunk())
    except Exception as e:
        return (e.__class__.__name__, str(e))


# --- a name used above its def -------------------------------------------

R['early_call'] = outcome(lambda: later())
R['early_load'] = outcome(lambda: later)
R['early_namespace'] = ('later' in globals(), hasattr(mod, 'later'),
                        'later' in dir(), 'later' in vars(mod),
                        'later' in mod.__dict__, 'later' in dir(mod),
                        'later' in list(globals()), 'later' in dict(globals().items()),
                        'later' in list(reversed(globals())), 'later' in globals().copy(),
                        globals().get('later', 'absent'), globals().pop('later', 'absent'))
R['early_eval'] = outcome(lambda: eval('later', globals()))
R['early_getattr'] = outcome(lambda: getattr(mod, 'later'))[0]


def calls_later():
    return later()


def reads_later():
    return later


R['early_from_function'] = (outcome(calls_later), outcome(reads_later))


class EarlyClass:
    try:
        seen = later
    except NameError as e:
        seen = 'NameError ' + str(e)


R['early_class_body'] = EarlyClass.seen
R['early_del'] = outcome(lambda: exec('del later', globals()))
try:
    del gone_later
    R['early_del_statement'] = 'deleted'
except NameError as e:
    R['early_del_statement'] = str(e)
try:
    gone_later += 1
    R['early_augassign'] = 'augmented'
except NameError as e:
    R['early_augassign'] = str(e)


def gone_later():
    return 'gone_later'


R['gone_later_after'] = gone_later()


def later():
    return 'later'


R['after_def'] = (later(), reads_later()(), calls_later(), 'later' in globals(),
                  hasattr(mod, 'later'), 'later' in dir(mod))

# --- a later def that shadows a builtin ----------------------------------

R['builtin_above'] = (len([1, 2]), len.__name__, type(1).__name__,
                      outcome(lambda: id.__name__))


def len(x):
    return 'shadow'


def type(x):
    return 'shadow type'


R['builtin_below'] = (len([1, 2]), type(1))

# --- a name bound before its def by an assignment or a global store ------

early_assigned = 'assigned'
R['assigned_above'] = early_assigned


def early_assigned():
    return 'def'


R['assigned_below'] = early_assigned()


def set_global():
    global stored_by_function
    stored_by_function = 'stored'


set_global()
R['global_store_above'] = stored_by_function


def stored_by_function():
    return 'def'


R['global_store_below'] = stored_by_function()

# --- two defs of one name ------------------------------------------------


def dup():
    return 'first'


first = dup
R['dup_between'] = (dup(), first(), first is dup, dup.__name__, dup.__qualname__)


def dup():
    return 'second'


R['dup_after'] = (dup(), first(), first is dup, dup.__name__, dup.__qualname__)


def arity(x):
    return 'one'


def arity(x, y):
    return 'two'


R['dup_arity'] = (arity(1, 2), outcome(lambda: arity(1))[0])

SEEN = []


def record(fn):
    SEEN.append(fn())
    return fn


@record
def decorated():
    return 'stub'


def decorated():
    return 'real'


R['dup_decorated'] = (SEEN, decorated())

# --- @overload gets its stubs --------------------------------------------
from typing import overload, get_overloads


@overload  # @area_int
def area(x: int) -> int: ...


@overload  # @area_str
def area(x: str) -> str: ...


def area(x):
    return x


OVERLOADS = get_overloads(area)
R['overload'] = (area(3), area('s'), builtins.len(OVERLOADS),
                 [o is area for o in OVERLOADS],
                 [o.__code__.co_firstlineno for o in OVERLOADS])

# --- a circular import that reads this module mid-body -------------------

import module_def_binding_cycle  # noqa: E402
R['cycle'] = module_def_binding_cycle.SEEN


def after_cycle():
    return 'after'


R['cycle_after'] = (module_def_binding_cycle.late_read(), after_cycle())

# --- async def -------------------------------------------------------------
R['early_async'] = outcome(lambda: coro_later)


async def coro_later():
    return 1


R['async_after'] = coro_later.__name__
