"""Helper for module_try_with_ir.py: a module body whose try and with
statements Grail's statement seam builds through IR (P4.3b, ModuleBodySeam):
try / except / else / finally, named handlers and their PEP 3110 cleanup,
except*, a def inside a try or a with, and with statements with and without
targets.  Each probe records into R what CPython reports; the importing
fixture compares R against CPython 3.14, reading every expected line from a
``# @marker`` comment here.

No statement here reads the module scope through globals(), locals(), vars()
or dir() with no argument, and none holds a lambda or a comprehension: those
keep a module statement on text (P4.3c), and this body is about the IR build.
The module's own namespace is read as ``NS``, its __dict__.

``sys._grail_ir_try_probe`` set before the import makes one statement raise
out of the body -- from a try body with a finally, from a handler, or from a
with body -- so the traceback has to walk from the helper that holds it, past
the dispatcher, to the importer.
"""
import sys
import traceback

R = {}
NS = sys.modules[__name__].__dict__
PROBE = getattr(sys, '_grail_ir_try_probe', None)
LOG = []


def where():
    f = sys._getframe(1)
    return (f.f_code.co_name, f.f_lineno, f.f_code.co_filename == __file__)


def frames(tb):
    return [(f.name, f.lineno) for f in traceback.extract_tb(tb)]


class CM:
    def __init__(self, label, suppress=False, value=None):
        self.label = label
        self.suppress = suppress
        self.value = value

    def __enter__(self):
        LOG.append(('enter', self.label))
        return self if self.value is None else self.value

    def __exit__(self, t, v, tb):
        LOG.append(('exit', self.label, t.__name__ if t else None,
                    frames(tb) if tb is not None else None))
        return self.suppress


# --- the stdlib's commonest shape: an optional import and its fallback ---
try:
    import _grail_no_such_module_p43b as fast
except ImportError:
    fast = None
    FALLBACK = 'pure'
else:
    FALLBACK = 'fast'
R['import_fallback'] = (fast, FALLBACK)

try:
    from os import path as ospath
except ImportError:
    ospath = None
R['import_ok'] = ospath.__name__ in ('posixpath', 'ntpath')

# --- try / except / else / finally, in order ---
order = []
try:
    order.append('body')
except ValueError:
    order.append('handler')
else:
    order.append('else')
finally:
    order.append('finally')
try:
    order.append('body2')
    int('x')
    order.append('not reached')
except ValueError:
    order.append('handler2')
else:
    order.append('else2')
finally:
    order.append('finally2')
R['order'] = order

# --- a named handler: bound in its body, deleted after it (PEP 3110) ---
try:
    raise KeyError('k')
except KeyError as caught:
    inside = (type(caught).__name__, 'caught' in NS, sys.exc_info()[0].__name__)
R['named'] = (inside, 'caught' in NS, sys.exc_info())

# --- the caught exception's traceback holds the <module> frame ---
try:
    {}['missing']  # @raise_caught
except KeyError as e:
    TB = frames(e.__traceback__)
    HANDLER_LINE = where()  # @handler_line
R['caught_tb'] = (TB, HANDLER_LINE)

# --- frame lines in each clause ---
try:
    BODY_LINE = where()  # @body_line
    raise ValueError
except ValueError:
    EXCEPT_LINE = where()  # @except_line
else:
    pass
finally:
    FINALLY_LINE = where()  # @finally_line
R['lines'] = (BODY_LINE, EXCEPT_LINE, FINALLY_LINE)

# --- several clauses: tuple, then the shield, then bare ---
picked = []
for exc in (TypeError, IndexError, OSError, RuntimeError):
    try:
        raise exc('x')
    except (TypeError, IndexError) as e:
        picked.append(('tuple', type(e).__name__))
    except OSError:
        picked.append(('os',))
    except:
        picked.append(('bare', sys.exc_info()[0].__name__))
R['picked'] = picked

shielded = None
try:
    try:
        raise TypeError('first')
    except TypeError:
        raise ValueError('from handler')
    except ValueError:
        shielded = 'wrongly caught by a sibling clause'
except ValueError as e:
    shielded = ('outer', str(e), type(e.__context__).__name__)
R['shield'] = shielded

# --- finally runs on break and continue; a try inside a loop ---
looped = []
for i in range(4):
    try:
        if i == 1:
            continue
        if i == 3:
            break
        looped.append(i)
    finally:
        looped.append(('f', i))
else:
    looped.append('else')
R['loop'] = looped

n = 0
while True:
    try:
        n += 1
        if n > 2:
            break
    except Exception:
        pass
R['while'] = n

# --- a bare raise re-raises the handled exception ---
try:
    try:
        raise LookupError('again')
    except LookupError:
        raise
except LookupError as e:
    R['reraise'] = str(e)

# --- raise ... from ... inside a handler ---
try:
    try:
        1 / 0
    except ZeroDivisionError as e:
        raise RuntimeError('wrapped') from e
except RuntimeError as e:
    R['raise_from'] = (type(e.__cause__).__name__, e.__suppress_context__)

# --- except* ---
try:
    raise ExceptionGroup('eg', [ValueError(1), TypeError(2), ValueError(3)])
except* ValueError as group:
    R['star_value'] = [group.exceptions[0].args[0], group.exceptions[1].args[0]]
    STAR_INSIDE = 'group' in NS
except* TypeError:
    R['star_type'] = True
R['star_cleanup'] = (STAR_INSIDE, 'group' in NS)

# --- a def inside a try binds when its statement runs ---
try:
    early = fallback_impl()
except NameError:
    early = 'NameError'
R['def_early'] = early
try:
    from _grail_no_such_module_p43b import fallback_impl
except ImportError:
    def fallback_impl(x=1):  # @def_in_except
        return ('fallback', x, where())
R['def_in_except'] = (fallback_impl(), fallback_impl.__name__, fallback_impl.__defaults__)

try:
    def in_try_body():
        return 'body'
    TRY_DEF = in_try_body()
finally:
    def in_finally():
        return 'finally'
R['def_in_try'] = (TRY_DEF, in_finally(), in_try_body.__code__.co_name)

# --- a builtin shadowed by a later def in a try still answers the builtin ---
R['builtin_above'] = len([1, 2])
try:
    def len(x):
        return 'shadow'
except Exception:
    pass
R['builtin_below'] = len([1, 2])
del len

# --- a def in a try, then a top-level def of the same name ---
try:
    def twice():
        return 'in try'
except Exception:
    pass
R['twice_try'] = twice()


def twice():
    return 'top level'


R['twice_top'] = twice()

# --- with: enter, body, exit in order; the target is a module global ---
LOG.clear()
with CM('a') as target:
    LOG.append(('body', target.label, 'target' in NS))
R['with_plain'] = (list(LOG), 'target' in NS)

LOG.clear()
with CM('outer'), CM('inner', value=(1, 2)) as (first, second):
    LOG.append(('pair', first, second))
R['with_multi'] = list(LOG)

LOG.clear()
with CM('sup', suppress=True):
    raise ValueError('suppressed')  # @with_raise
R['with_suppress'] = list(LOG)

LOG.clear()
try:
    with CM('nosup'):
        WITH_LINE = where()  # @with_line
        raise KeyError('through')
except KeyError:
    LOG.append('caught')
R['with_propagate'] = (list(LOG), WITH_LINE)

LOG.clear()
for k in range(3):
    with CM(k):
        if k == 1:
            continue
        if k == 2:
            break
R['with_loop'] = list(LOG)

with CM('def'):
    def in_with():
        return 'with'
R['def_in_with'] = in_with()

# --- a with inside a try inside a with ---
LOG.clear()
with CM('w1'):
    try:
        with CM('w2'):
            raise OSError('deep')  # @raise_deep
    except OSError as e:
        LOG.append(('deep', str(e)))
R['nested'] = list(LOG)

# --- the probes: an error that leaves the body ---
if PROBE == 'try_finally':
    try:
        raise IndexError('from try')  # @raise_try_finally
    finally:
        LOG.append('finally ran')
if PROBE == 'handler':
    try:
        raise KeyError('first')
    except KeyError:
        raise ValueError('from handler')  # @raise_handler
if PROBE == 'with':
    with CM('probe'):
        raise TypeError('from with')  # @raise_with
