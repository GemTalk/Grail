# A class body's ``global x'' / ``nonlocal x'' must route EVERY store of x,
# not just a plain assignment (#2353).
#
# CPython: a name a class body declares global or nonlocal is not a class
# attribute -- each binder of it (for / except-as / import / unpack / walrus /
# with-as / match capture / del / a store in an if, try or loop body ...) binds
# the module global or the enclosing function's variable, and the class body's
# own later read of it reads that binding.  Grail honoured the declaration for
# the plain assignment only; every other form bound the CLASS (or dropped the
# value), at module level and in a method-local class, on both codegen arms.
#
# Each context below is ONE class body that stores every form, each under its
# own name, and reads it right back -- directly, in the class body: a lambda
# there would skip the class scope and read the enclosing function instead.  Per form the result records
#   outer -- the binding the declaration names, after the class statement
#   incls -- whether the class got the name (it must not, when declared)
#   read  -- the class body's own read right after the store
# Mnone is the control: no declaration, so every name IS a class attribute.
# Fmn is the two-hop case (#2434): the class body sits in a method of a
# function-local class and declares the FUNCTION's names nonlocal.  The Aug and
# Read rows have no declaration at all (#2431): a name the class body binds is
# read with LOAD_NAME -- the class namespace, the globals, the builtins -- so
# ``x += v'' with no class binding yet reads the global, and an enclosing
# function's local of the same name is never seen.  The Exec rows are the same
# reads in a class body compiled by exec().
#
# Self-running: ``python3 class_body_global_nonlocal_stores.py'' prints one
# OK / DIFF line per check; ``--emit'' regenerates EXPECTED under CPython.
# The module's DIFFS lists the disagreeing checks, for the SUnit side.

r = {}
_yes = True


class _CM:
    def __init__(self, v): self.v = v
    def __enter__(self): return self.v
    def __exit__(self, *a): return False


class _E(Exception):
    pass


def _show(v):
    import types
    if isinstance(v, types.ModuleType): return 'mod:' + v.__name__
    if hasattr(v, '__value__'): return 'alias:' + v.__value__.__name__
    if isinstance(v, BaseException): return 'exc:' + str(v.args[0])
    return repr(v)


def _read(thunk):
    try:
        return _show(thunk())
    except NameError:
        return 'NameError'


def _record(ctx, names, outer, cls):
    for form, n in names:
        r['%s.%s' % (ctx, form)] = 'outer=%s incls=%s read=%s' % (
            outer(n), n in vars(cls), getattr(cls, '_r_' + form))


def _global(n):
    return _show(globals()[n]) if n in globals() else '<unbound>'


# ---- M
_names_M = [('assign', 'assign_M'), ('augassign', 'augassign_M'), ('chain', 'chain_M'), ('tuple_unpack', 'tuple_unpack_M'), ('star_unpack', 'star_unpack_M'), ('for', 'for_M'), ('for_unpack', 'for_unpack_M'), ('if_body', 'if_body_M'), ('try_body', 'try_body_M'), ('while_body', 'while_body_M'), ('with_as', 'with_as_M'), ('except_as', 'except_as_M'), ('except_body', 'except_body_M'), ('import_as', 'import_as_M'), ('from_as', 'from_as_M'), ('from_plain', 'sep'), ('walrus', 'walrus_M'), ('del', 'del_M'), ('match_capture', 'match_capture_M'), ('match_star', 'match_star_M'), ('match_map', 'match_map_M'), ('type_alias', 'type_alias_M')]
augassign_M = 'o'
del_M = 'o'


class C_M:
    global assign_M
    assign_M = 'v'
    try:
        _r_assign = _show(assign_M)
    except NameError:
        _r_assign = 'NameError'
    global augassign_M
    augassign_M += 'v'
    try:
        _r_augassign = _show(augassign_M)
    except NameError:
        _r_augassign = 'NameError'
    global chain_M
    chain_M = _z = 'v'
    try:
        _r_chain = _show(chain_M)
    except NameError:
        _r_chain = 'NameError'
    global tuple_unpack_M
    tuple_unpack_M, _z = 'v', 0
    try:
        _r_tuple_unpack = _show(tuple_unpack_M)
    except NameError:
        _r_tuple_unpack = 'NameError'
    global star_unpack_M
    *star_unpack_M, _z = ['v', 0]
    try:
        _r_star_unpack = _show(star_unpack_M)
    except NameError:
        _r_star_unpack = 'NameError'
    global for_M
    for for_M in ['v']:
        pass
    try:
        _r_for = _show(for_M)
    except NameError:
        _r_for = 'NameError'
    global for_unpack_M
    for for_unpack_M, _z in [('v', 0)]:
        pass
    try:
        _r_for_unpack = _show(for_unpack_M)
    except NameError:
        _r_for_unpack = 'NameError'
    global if_body_M
    if _yes:
        if_body_M = 'v'
    try:
        _r_if_body = _show(if_body_M)
    except NameError:
        _r_if_body = 'NameError'
    global try_body_M
    try:
        try_body_M = 'v'
    finally:
        pass
    try:
        _r_try_body = _show(try_body_M)
    except NameError:
        _r_try_body = 'NameError'
    global while_body_M
    _k = True
    while _k:
        while_body_M = 'v'
        _k = False
    try:
        _r_while_body = _show(while_body_M)
    except NameError:
        _r_while_body = 'NameError'
    global with_as_M
    with _CM('v') as with_as_M:
        pass
    try:
        _r_with_as = _show(with_as_M)
    except NameError:
        _r_with_as = 'NameError'
    global except_as_M
    try:
        raise _E('v')
    except _E as except_as_M:
        _in_except_as_M = except_as_M.args[0]
    try:
        _r_except_as = _show(except_as_M)
    except NameError:
        _r_except_as = 'NameError'
    global except_body_M
    try:
        raise _E('v')
    except _E:
        except_body_M = 'v'
    try:
        _r_except_body = _show(except_body_M)
    except NameError:
        _r_except_body = 'NameError'
    global import_as_M
    import string as import_as_M
    try:
        _r_import_as = _show(import_as_M)
    except NameError:
        _r_import_as = 'NameError'
    global from_as_M
    from os import sep as from_as_M
    try:
        _r_from_as = _show(from_as_M)
    except NameError:
        _r_from_as = 'NameError'
    global sep
    from os import sep
    try:
        _r_from_plain = _show(sep)
    except NameError:
        _r_from_plain = 'NameError'
    global walrus_M
    _w = (walrus_M := 'v')
    try:
        _r_walrus = _show(walrus_M)
    except NameError:
        _r_walrus = 'NameError'
    global del_M
    del del_M
    try:
        _r_del = _show(del_M)
    except NameError:
        _r_del = 'NameError'
    global match_capture_M
    match 'v':
        case match_capture_M:
            pass
    try:
        _r_match_capture = _show(match_capture_M)
    except NameError:
        _r_match_capture = 'NameError'
    global match_star_M
    match ['v', 1]:
        case [*match_star_M, 1]:
            pass
    try:
        _r_match_star = _show(match_star_M)
    except NameError:
        _r_match_star = 'NameError'
    global match_map_M
    match {'k': 'v'}:
        case {**match_map_M}:
            pass
    try:
        _r_match_map = _show(match_map_M)
    except NameError:
        _r_match_map = 'NameError'
    global type_alias_M
    type type_alias_M = int
    try:
        _r_type_alias = _show(type_alias_M)
    except NameError:
        _r_type_alias = 'NameError'


_record('M', _names_M, _global, C_M)

# ---- Ng
_names_Ng = [('assign', 'assign_Ng'), ('augassign', 'augassign_Ng'), ('chain', 'chain_Ng'), ('tuple_unpack', 'tuple_unpack_Ng'), ('star_unpack', 'star_unpack_Ng'), ('for', 'for_Ng'), ('for_unpack', 'for_unpack_Ng'), ('if_body', 'if_body_Ng'), ('try_body', 'try_body_Ng'), ('while_body', 'while_body_Ng'), ('with_as', 'with_as_Ng'), ('except_as', 'except_as_Ng'), ('except_body', 'except_body_Ng'), ('import_as', 'import_as_Ng'), ('from_as', 'from_as_Ng'), ('from_plain', 'curdir'), ('walrus', 'walrus_Ng'), ('del', 'del_Ng'), ('match_capture', 'match_capture_Ng'), ('match_star', 'match_star_Ng'), ('match_map', 'match_map_Ng'), ('type_alias', 'type_alias_Ng')]
augassign_Ng = 'o'
del_Ng = 'o'


class O_Ng:
    class C:
        global assign_Ng
        assign_Ng = 'v'
        try:
            _r_assign = _show(assign_Ng)
        except NameError:
            _r_assign = 'NameError'
        global augassign_Ng
        augassign_Ng += 'v'
        try:
            _r_augassign = _show(augassign_Ng)
        except NameError:
            _r_augassign = 'NameError'
        global chain_Ng
        chain_Ng = _z = 'v'
        try:
            _r_chain = _show(chain_Ng)
        except NameError:
            _r_chain = 'NameError'
        global tuple_unpack_Ng
        tuple_unpack_Ng, _z = 'v', 0
        try:
            _r_tuple_unpack = _show(tuple_unpack_Ng)
        except NameError:
            _r_tuple_unpack = 'NameError'
        global star_unpack_Ng
        *star_unpack_Ng, _z = ['v', 0]
        try:
            _r_star_unpack = _show(star_unpack_Ng)
        except NameError:
            _r_star_unpack = 'NameError'
        global for_Ng
        for for_Ng in ['v']:
            pass
        try:
            _r_for = _show(for_Ng)
        except NameError:
            _r_for = 'NameError'
        global for_unpack_Ng
        for for_unpack_Ng, _z in [('v', 0)]:
            pass
        try:
            _r_for_unpack = _show(for_unpack_Ng)
        except NameError:
            _r_for_unpack = 'NameError'
        global if_body_Ng
        if _yes:
            if_body_Ng = 'v'
        try:
            _r_if_body = _show(if_body_Ng)
        except NameError:
            _r_if_body = 'NameError'
        global try_body_Ng
        try:
            try_body_Ng = 'v'
        finally:
            pass
        try:
            _r_try_body = _show(try_body_Ng)
        except NameError:
            _r_try_body = 'NameError'
        global while_body_Ng
        _k = True
        while _k:
            while_body_Ng = 'v'
            _k = False
        try:
            _r_while_body = _show(while_body_Ng)
        except NameError:
            _r_while_body = 'NameError'
        global with_as_Ng
        with _CM('v') as with_as_Ng:
            pass
        try:
            _r_with_as = _show(with_as_Ng)
        except NameError:
            _r_with_as = 'NameError'
        global except_as_Ng
        try:
            raise _E('v')
        except _E as except_as_Ng:
            _in_except_as_Ng = except_as_Ng.args[0]
        try:
            _r_except_as = _show(except_as_Ng)
        except NameError:
            _r_except_as = 'NameError'
        global except_body_Ng
        try:
            raise _E('v')
        except _E:
            except_body_Ng = 'v'
        try:
            _r_except_body = _show(except_body_Ng)
        except NameError:
            _r_except_body = 'NameError'
        global import_as_Ng
        import string as import_as_Ng
        try:
            _r_import_as = _show(import_as_Ng)
        except NameError:
            _r_import_as = 'NameError'
        global from_as_Ng
        from os import sep as from_as_Ng
        try:
            _r_from_as = _show(from_as_Ng)
        except NameError:
            _r_from_as = 'NameError'
        global curdir
        from os import curdir
        try:
            _r_from_plain = _show(curdir)
        except NameError:
            _r_from_plain = 'NameError'
        global walrus_Ng
        _w = (walrus_Ng := 'v')
        try:
            _r_walrus = _show(walrus_Ng)
        except NameError:
            _r_walrus = 'NameError'
        global del_Ng
        del del_Ng
        try:
            _r_del = _show(del_Ng)
        except NameError:
            _r_del = 'NameError'
        global match_capture_Ng
        match 'v':
            case match_capture_Ng:
                pass
        try:
            _r_match_capture = _show(match_capture_Ng)
        except NameError:
            _r_match_capture = 'NameError'
        global match_star_Ng
        match ['v', 1]:
            case [*match_star_Ng, 1]:
                pass
        try:
            _r_match_star = _show(match_star_Ng)
        except NameError:
            _r_match_star = 'NameError'
        global match_map_Ng
        match {'k': 'v'}:
            case {**match_map_Ng}:
                pass
        try:
            _r_match_map = _show(match_map_Ng)
        except NameError:
            _r_match_map = 'NameError'
        global type_alias_Ng
        type type_alias_Ng = int
        try:
            _r_type_alias = _show(type_alias_Ng)
        except NameError:
            _r_type_alias = 'NameError'


_record('Ng', _names_Ng, _global, O_Ng.C)

# ---- Fg
_names_Fg = [('assign', 'assign_Fg'), ('augassign', 'augassign_Fg'), ('chain', 'chain_Fg'), ('tuple_unpack', 'tuple_unpack_Fg'), ('star_unpack', 'star_unpack_Fg'), ('for', 'for_Fg'), ('for_unpack', 'for_unpack_Fg'), ('if_body', 'if_body_Fg'), ('try_body', 'try_body_Fg'), ('while_body', 'while_body_Fg'), ('with_as', 'with_as_Fg'), ('except_as', 'except_as_Fg'), ('except_body', 'except_body_Fg'), ('import_as', 'import_as_Fg'), ('from_as', 'from_as_Fg'), ('from_plain', 'altsep'), ('walrus', 'walrus_Fg'), ('del', 'del_Fg'), ('match_capture', 'match_capture_Fg'), ('match_star', 'match_star_Fg'), ('match_map', 'match_map_Fg'), ('type_alias', 'type_alias_Fg')]
augassign_Fg = 'o'
del_Fg = 'o'


def f_Fg():
    class C:
        global assign_Fg
        assign_Fg = 'v'
        try:
            _r_assign = _show(assign_Fg)
        except NameError:
            _r_assign = 'NameError'
        global augassign_Fg
        augassign_Fg += 'v'
        try:
            _r_augassign = _show(augassign_Fg)
        except NameError:
            _r_augassign = 'NameError'
        global chain_Fg
        chain_Fg = _z = 'v'
        try:
            _r_chain = _show(chain_Fg)
        except NameError:
            _r_chain = 'NameError'
        global tuple_unpack_Fg
        tuple_unpack_Fg, _z = 'v', 0
        try:
            _r_tuple_unpack = _show(tuple_unpack_Fg)
        except NameError:
            _r_tuple_unpack = 'NameError'
        global star_unpack_Fg
        *star_unpack_Fg, _z = ['v', 0]
        try:
            _r_star_unpack = _show(star_unpack_Fg)
        except NameError:
            _r_star_unpack = 'NameError'
        global for_Fg
        for for_Fg in ['v']:
            pass
        try:
            _r_for = _show(for_Fg)
        except NameError:
            _r_for = 'NameError'
        global for_unpack_Fg
        for for_unpack_Fg, _z in [('v', 0)]:
            pass
        try:
            _r_for_unpack = _show(for_unpack_Fg)
        except NameError:
            _r_for_unpack = 'NameError'
        global if_body_Fg
        if _yes:
            if_body_Fg = 'v'
        try:
            _r_if_body = _show(if_body_Fg)
        except NameError:
            _r_if_body = 'NameError'
        global try_body_Fg
        try:
            try_body_Fg = 'v'
        finally:
            pass
        try:
            _r_try_body = _show(try_body_Fg)
        except NameError:
            _r_try_body = 'NameError'
        global while_body_Fg
        _k = True
        while _k:
            while_body_Fg = 'v'
            _k = False
        try:
            _r_while_body = _show(while_body_Fg)
        except NameError:
            _r_while_body = 'NameError'
        global with_as_Fg
        with _CM('v') as with_as_Fg:
            pass
        try:
            _r_with_as = _show(with_as_Fg)
        except NameError:
            _r_with_as = 'NameError'
        global except_as_Fg
        try:
            raise _E('v')
        except _E as except_as_Fg:
            _in_except_as_Fg = except_as_Fg.args[0]
        try:
            _r_except_as = _show(except_as_Fg)
        except NameError:
            _r_except_as = 'NameError'
        global except_body_Fg
        try:
            raise _E('v')
        except _E:
            except_body_Fg = 'v'
        try:
            _r_except_body = _show(except_body_Fg)
        except NameError:
            _r_except_body = 'NameError'
        global import_as_Fg
        import string as import_as_Fg
        try:
            _r_import_as = _show(import_as_Fg)
        except NameError:
            _r_import_as = 'NameError'
        global from_as_Fg
        from os import sep as from_as_Fg
        try:
            _r_from_as = _show(from_as_Fg)
        except NameError:
            _r_from_as = 'NameError'
        global altsep
        from os import altsep
        try:
            _r_from_plain = _show(altsep)
        except NameError:
            _r_from_plain = 'NameError'
        global walrus_Fg
        _w = (walrus_Fg := 'v')
        try:
            _r_walrus = _show(walrus_Fg)
        except NameError:
            _r_walrus = 'NameError'
        global del_Fg
        del del_Fg
        try:
            _r_del = _show(del_Fg)
        except NameError:
            _r_del = 'NameError'
        global match_capture_Fg
        match 'v':
            case match_capture_Fg:
                pass
        try:
            _r_match_capture = _show(match_capture_Fg)
        except NameError:
            _r_match_capture = 'NameError'
        global match_star_Fg
        match ['v', 1]:
            case [*match_star_Fg, 1]:
                pass
        try:
            _r_match_star = _show(match_star_Fg)
        except NameError:
            _r_match_star = 'NameError'
        global match_map_Fg
        match {'k': 'v'}:
            case {**match_map_Fg}:
                pass
        try:
            _r_match_map = _show(match_map_Fg)
        except NameError:
            _r_match_map = 'NameError'
        global type_alias_Fg
        type type_alias_Fg = int
        try:
            _r_type_alias = _show(type_alias_Fg)
        except NameError:
            _r_type_alias = 'NameError'
    return C


_record('Fg', _names_Fg, _global, f_Fg())

# ---- Fgs
_names_Fgs = [('assign', 'assign_Fgs'), ('augassign', 'augassign_Fgs'), ('chain', 'chain_Fgs'), ('tuple_unpack', 'tuple_unpack_Fgs'), ('star_unpack', 'star_unpack_Fgs'), ('for', 'for_Fgs'), ('for_unpack', 'for_unpack_Fgs'), ('if_body', 'if_body_Fgs'), ('try_body', 'try_body_Fgs'), ('while_body', 'while_body_Fgs'), ('with_as', 'with_as_Fgs'), ('except_as', 'except_as_Fgs'), ('except_body', 'except_body_Fgs'), ('import_as', 'import_as_Fgs'), ('from_as', 'from_as_Fgs'), ('from_plain', 'extsep'), ('walrus', 'walrus_Fgs'), ('del', 'del_Fgs'), ('match_capture', 'match_capture_Fgs'), ('match_star', 'match_star_Fgs'), ('match_map', 'match_map_Fgs'), ('type_alias', 'type_alias_Fgs')]
augassign_Fgs = 'o'
del_Fgs = 'o'


def f_Fgs():
    assign_Fgs = 'local'
    augassign_Fgs = 'local'
    chain_Fgs = 'local'
    tuple_unpack_Fgs = 'local'
    star_unpack_Fgs = 'local'
    for_Fgs = 'local'
    for_unpack_Fgs = 'local'
    if_body_Fgs = 'local'
    try_body_Fgs = 'local'
    while_body_Fgs = 'local'
    with_as_Fgs = 'local'
    except_as_Fgs = 'local'
    except_body_Fgs = 'local'
    import_as_Fgs = 'local'
    from_as_Fgs = 'local'
    extsep = 'local'
    walrus_Fgs = 'local'
    del_Fgs = 'local'
    match_capture_Fgs = 'local'
    match_star_Fgs = 'local'
    match_map_Fgs = 'local'
    type_alias_Fgs = 'local'
    class C:
        global assign_Fgs
        assign_Fgs = 'v'
        try:
            _r_assign = _show(assign_Fgs)
        except NameError:
            _r_assign = 'NameError'
        global augassign_Fgs
        augassign_Fgs += 'v'
        try:
            _r_augassign = _show(augassign_Fgs)
        except NameError:
            _r_augassign = 'NameError'
        global chain_Fgs
        chain_Fgs = _z = 'v'
        try:
            _r_chain = _show(chain_Fgs)
        except NameError:
            _r_chain = 'NameError'
        global tuple_unpack_Fgs
        tuple_unpack_Fgs, _z = 'v', 0
        try:
            _r_tuple_unpack = _show(tuple_unpack_Fgs)
        except NameError:
            _r_tuple_unpack = 'NameError'
        global star_unpack_Fgs
        *star_unpack_Fgs, _z = ['v', 0]
        try:
            _r_star_unpack = _show(star_unpack_Fgs)
        except NameError:
            _r_star_unpack = 'NameError'
        global for_Fgs
        for for_Fgs in ['v']:
            pass
        try:
            _r_for = _show(for_Fgs)
        except NameError:
            _r_for = 'NameError'
        global for_unpack_Fgs
        for for_unpack_Fgs, _z in [('v', 0)]:
            pass
        try:
            _r_for_unpack = _show(for_unpack_Fgs)
        except NameError:
            _r_for_unpack = 'NameError'
        global if_body_Fgs
        if _yes:
            if_body_Fgs = 'v'
        try:
            _r_if_body = _show(if_body_Fgs)
        except NameError:
            _r_if_body = 'NameError'
        global try_body_Fgs
        try:
            try_body_Fgs = 'v'
        finally:
            pass
        try:
            _r_try_body = _show(try_body_Fgs)
        except NameError:
            _r_try_body = 'NameError'
        global while_body_Fgs
        _k = True
        while _k:
            while_body_Fgs = 'v'
            _k = False
        try:
            _r_while_body = _show(while_body_Fgs)
        except NameError:
            _r_while_body = 'NameError'
        global with_as_Fgs
        with _CM('v') as with_as_Fgs:
            pass
        try:
            _r_with_as = _show(with_as_Fgs)
        except NameError:
            _r_with_as = 'NameError'
        global except_as_Fgs
        try:
            raise _E('v')
        except _E as except_as_Fgs:
            _in_except_as_Fgs = except_as_Fgs.args[0]
        try:
            _r_except_as = _show(except_as_Fgs)
        except NameError:
            _r_except_as = 'NameError'
        global except_body_Fgs
        try:
            raise _E('v')
        except _E:
            except_body_Fgs = 'v'
        try:
            _r_except_body = _show(except_body_Fgs)
        except NameError:
            _r_except_body = 'NameError'
        global import_as_Fgs
        import string as import_as_Fgs
        try:
            _r_import_as = _show(import_as_Fgs)
        except NameError:
            _r_import_as = 'NameError'
        global from_as_Fgs
        from os import sep as from_as_Fgs
        try:
            _r_from_as = _show(from_as_Fgs)
        except NameError:
            _r_from_as = 'NameError'
        global extsep
        from os import extsep
        try:
            _r_from_plain = _show(extsep)
        except NameError:
            _r_from_plain = 'NameError'
        global walrus_Fgs
        _w = (walrus_Fgs := 'v')
        try:
            _r_walrus = _show(walrus_Fgs)
        except NameError:
            _r_walrus = 'NameError'
        global del_Fgs
        del del_Fgs
        try:
            _r_del = _show(del_Fgs)
        except NameError:
            _r_del = 'NameError'
        global match_capture_Fgs
        match 'v':
            case match_capture_Fgs:
                pass
        try:
            _r_match_capture = _show(match_capture_Fgs)
        except NameError:
            _r_match_capture = 'NameError'
        global match_star_Fgs
        match ['v', 1]:
            case [*match_star_Fgs, 1]:
                pass
        try:
            _r_match_star = _show(match_star_Fgs)
        except NameError:
            _r_match_star = 'NameError'
        global match_map_Fgs
        match {'k': 'v'}:
            case {**match_map_Fgs}:
                pass
        try:
            _r_match_map = _show(match_map_Fgs)
        except NameError:
            _r_match_map = 'NameError'
        global type_alias_Fgs
        type type_alias_Fgs = int
        try:
            _r_type_alias = _show(type_alias_Fgs)
        except NameError:
            _r_type_alias = 'NameError'
    return C


_record('Fgs', _names_Fgs, _global, f_Fgs())

# ---- Fn
_names_Fn = [('assign', 'assign_Fn'), ('augassign', 'augassign_Fn'), ('chain', 'chain_Fn'), ('tuple_unpack', 'tuple_unpack_Fn'), ('star_unpack', 'star_unpack_Fn'), ('for', 'for_Fn'), ('for_unpack', 'for_unpack_Fn'), ('if_body', 'if_body_Fn'), ('try_body', 'try_body_Fn'), ('while_body', 'while_body_Fn'), ('with_as', 'with_as_Fn'), ('except_as', 'except_as_Fn'), ('except_body', 'except_body_Fn'), ('import_as', 'import_as_Fn'), ('from_as', 'from_as_Fn'), ('from_plain', 'linesep'), ('walrus', 'walrus_Fn'), ('del', 'del_Fn'), ('match_capture', 'match_capture_Fn'), ('match_star', 'match_star_Fn'), ('match_map', 'match_map_Fn'), ('type_alias', 'type_alias_Fn')]


def f_Fn():
    assign_Fn = 'o'
    augassign_Fn = 'o'
    chain_Fn = 'o'
    tuple_unpack_Fn = 'o'
    star_unpack_Fn = 'o'
    for_Fn = 'o'
    for_unpack_Fn = 'o'
    if_body_Fn = 'o'
    try_body_Fn = 'o'
    while_body_Fn = 'o'
    with_as_Fn = 'o'
    except_as_Fn = 'o'
    except_body_Fn = 'o'
    import_as_Fn = 'o'
    from_as_Fn = 'o'
    linesep = 'o'
    walrus_Fn = 'o'
    del_Fn = 'o'
    match_capture_Fn = 'o'
    match_star_Fn = 'o'
    match_map_Fn = 'o'
    type_alias_Fn = 'o'
    class C:
        nonlocal assign_Fn
        assign_Fn = 'v'
        try:
            _r_assign = _show(assign_Fn)
        except NameError:
            _r_assign = 'NameError'
        nonlocal augassign_Fn
        augassign_Fn += 'v'
        try:
            _r_augassign = _show(augassign_Fn)
        except NameError:
            _r_augassign = 'NameError'
        nonlocal chain_Fn
        chain_Fn = _z = 'v'
        try:
            _r_chain = _show(chain_Fn)
        except NameError:
            _r_chain = 'NameError'
        nonlocal tuple_unpack_Fn
        tuple_unpack_Fn, _z = 'v', 0
        try:
            _r_tuple_unpack = _show(tuple_unpack_Fn)
        except NameError:
            _r_tuple_unpack = 'NameError'
        nonlocal star_unpack_Fn
        *star_unpack_Fn, _z = ['v', 0]
        try:
            _r_star_unpack = _show(star_unpack_Fn)
        except NameError:
            _r_star_unpack = 'NameError'
        nonlocal for_Fn
        for for_Fn in ['v']:
            pass
        try:
            _r_for = _show(for_Fn)
        except NameError:
            _r_for = 'NameError'
        nonlocal for_unpack_Fn
        for for_unpack_Fn, _z in [('v', 0)]:
            pass
        try:
            _r_for_unpack = _show(for_unpack_Fn)
        except NameError:
            _r_for_unpack = 'NameError'
        nonlocal if_body_Fn
        if _yes:
            if_body_Fn = 'v'
        try:
            _r_if_body = _show(if_body_Fn)
        except NameError:
            _r_if_body = 'NameError'
        nonlocal try_body_Fn
        try:
            try_body_Fn = 'v'
        finally:
            pass
        try:
            _r_try_body = _show(try_body_Fn)
        except NameError:
            _r_try_body = 'NameError'
        nonlocal while_body_Fn
        _k = True
        while _k:
            while_body_Fn = 'v'
            _k = False
        try:
            _r_while_body = _show(while_body_Fn)
        except NameError:
            _r_while_body = 'NameError'
        nonlocal with_as_Fn
        with _CM('v') as with_as_Fn:
            pass
        try:
            _r_with_as = _show(with_as_Fn)
        except NameError:
            _r_with_as = 'NameError'
        nonlocal except_as_Fn
        try:
            raise _E('v')
        except _E as except_as_Fn:
            _in_except_as_Fn = except_as_Fn.args[0]
        try:
            _r_except_as = _show(except_as_Fn)
        except NameError:
            _r_except_as = 'NameError'
        nonlocal except_body_Fn
        try:
            raise _E('v')
        except _E:
            except_body_Fn = 'v'
        try:
            _r_except_body = _show(except_body_Fn)
        except NameError:
            _r_except_body = 'NameError'
        nonlocal import_as_Fn
        import string as import_as_Fn
        try:
            _r_import_as = _show(import_as_Fn)
        except NameError:
            _r_import_as = 'NameError'
        nonlocal from_as_Fn
        from os import sep as from_as_Fn
        try:
            _r_from_as = _show(from_as_Fn)
        except NameError:
            _r_from_as = 'NameError'
        nonlocal linesep
        from os import linesep
        try:
            _r_from_plain = _show(linesep)
        except NameError:
            _r_from_plain = 'NameError'
        nonlocal walrus_Fn
        _w = (walrus_Fn := 'v')
        try:
            _r_walrus = _show(walrus_Fn)
        except NameError:
            _r_walrus = 'NameError'
        nonlocal del_Fn
        del del_Fn
        try:
            _r_del = _show(del_Fn)
        except NameError:
            _r_del = 'NameError'
        nonlocal match_capture_Fn
        match 'v':
            case match_capture_Fn:
                pass
        try:
            _r_match_capture = _show(match_capture_Fn)
        except NameError:
            _r_match_capture = 'NameError'
        nonlocal match_star_Fn
        match ['v', 1]:
            case [*match_star_Fn, 1]:
                pass
        try:
            _r_match_star = _show(match_star_Fn)
        except NameError:
            _r_match_star = 'NameError'
        nonlocal match_map_Fn
        match {'k': 'v'}:
            case {**match_map_Fn}:
                pass
        try:
            _r_match_map = _show(match_map_Fn)
        except NameError:
            _r_match_map = 'NameError'
        nonlocal type_alias_Fn
        type type_alias_Fn = int
        try:
            _r_type_alias = _show(type_alias_Fn)
        except NameError:
            _r_type_alias = 'NameError'
    return C, {
        'assign_Fn': _read(lambda: assign_Fn),
        'augassign_Fn': _read(lambda: augassign_Fn),
        'chain_Fn': _read(lambda: chain_Fn),
        'tuple_unpack_Fn': _read(lambda: tuple_unpack_Fn),
        'star_unpack_Fn': _read(lambda: star_unpack_Fn),
        'for_Fn': _read(lambda: for_Fn),
        'for_unpack_Fn': _read(lambda: for_unpack_Fn),
        'if_body_Fn': _read(lambda: if_body_Fn),
        'try_body_Fn': _read(lambda: try_body_Fn),
        'while_body_Fn': _read(lambda: while_body_Fn),
        'with_as_Fn': _read(lambda: with_as_Fn),
        'except_as_Fn': _read(lambda: except_as_Fn),
        'except_body_Fn': _read(lambda: except_body_Fn),
        'import_as_Fn': _read(lambda: import_as_Fn),
        'from_as_Fn': _read(lambda: from_as_Fn),
        'linesep': _read(lambda: linesep),
        'walrus_Fn': _read(lambda: walrus_Fn),
        'del_Fn': _read(lambda: del_Fn),
        'match_capture_Fn': _read(lambda: match_capture_Fn),
        'match_star_Fn': _read(lambda: match_star_Fn),
        'match_map_Fn': _read(lambda: match_map_Fn),
        'type_alias_Fn': _read(lambda: type_alias_Fn),
    }


_cls_Fn, _outer_Fn = f_Fn()
_record('Fn', _names_Fn, lambda n: _outer_Fn[n].replace('NameError', '<unbound>'), _cls_Fn)

# ---- FNn
_names_FNn = [('assign', 'assign_FNn'), ('augassign', 'augassign_FNn'), ('chain', 'chain_FNn'), ('tuple_unpack', 'tuple_unpack_FNn'), ('star_unpack', 'star_unpack_FNn'), ('for', 'for_FNn'), ('for_unpack', 'for_unpack_FNn'), ('if_body', 'if_body_FNn'), ('try_body', 'try_body_FNn'), ('while_body', 'while_body_FNn'), ('with_as', 'with_as_FNn'), ('except_as', 'except_as_FNn'), ('except_body', 'except_body_FNn'), ('import_as', 'import_as_FNn'), ('from_as', 'from_as_FNn'), ('from_plain', 'pathsep'), ('walrus', 'walrus_FNn'), ('del', 'del_FNn'), ('match_capture', 'match_capture_FNn'), ('match_star', 'match_star_FNn'), ('match_map', 'match_map_FNn'), ('type_alias', 'type_alias_FNn')]


def f_FNn():
    assign_FNn = 'o'
    augassign_FNn = 'o'
    chain_FNn = 'o'
    tuple_unpack_FNn = 'o'
    star_unpack_FNn = 'o'
    for_FNn = 'o'
    for_unpack_FNn = 'o'
    if_body_FNn = 'o'
    try_body_FNn = 'o'
    while_body_FNn = 'o'
    with_as_FNn = 'o'
    except_as_FNn = 'o'
    except_body_FNn = 'o'
    import_as_FNn = 'o'
    from_as_FNn = 'o'
    pathsep = 'o'
    walrus_FNn = 'o'
    del_FNn = 'o'
    match_capture_FNn = 'o'
    match_star_FNn = 'o'
    match_map_FNn = 'o'
    type_alias_FNn = 'o'
    class O:
        class C:
            nonlocal assign_FNn
            assign_FNn = 'v'
            try:
                _r_assign = _show(assign_FNn)
            except NameError:
                _r_assign = 'NameError'
            nonlocal augassign_FNn
            augassign_FNn += 'v'
            try:
                _r_augassign = _show(augassign_FNn)
            except NameError:
                _r_augassign = 'NameError'
            nonlocal chain_FNn
            chain_FNn = _z = 'v'
            try:
                _r_chain = _show(chain_FNn)
            except NameError:
                _r_chain = 'NameError'
            nonlocal tuple_unpack_FNn
            tuple_unpack_FNn, _z = 'v', 0
            try:
                _r_tuple_unpack = _show(tuple_unpack_FNn)
            except NameError:
                _r_tuple_unpack = 'NameError'
            nonlocal star_unpack_FNn
            *star_unpack_FNn, _z = ['v', 0]
            try:
                _r_star_unpack = _show(star_unpack_FNn)
            except NameError:
                _r_star_unpack = 'NameError'
            nonlocal for_FNn
            for for_FNn in ['v']:
                pass
            try:
                _r_for = _show(for_FNn)
            except NameError:
                _r_for = 'NameError'
            nonlocal for_unpack_FNn
            for for_unpack_FNn, _z in [('v', 0)]:
                pass
            try:
                _r_for_unpack = _show(for_unpack_FNn)
            except NameError:
                _r_for_unpack = 'NameError'
            nonlocal if_body_FNn
            if _yes:
                if_body_FNn = 'v'
            try:
                _r_if_body = _show(if_body_FNn)
            except NameError:
                _r_if_body = 'NameError'
            nonlocal try_body_FNn
            try:
                try_body_FNn = 'v'
            finally:
                pass
            try:
                _r_try_body = _show(try_body_FNn)
            except NameError:
                _r_try_body = 'NameError'
            nonlocal while_body_FNn
            _k = True
            while _k:
                while_body_FNn = 'v'
                _k = False
            try:
                _r_while_body = _show(while_body_FNn)
            except NameError:
                _r_while_body = 'NameError'
            nonlocal with_as_FNn
            with _CM('v') as with_as_FNn:
                pass
            try:
                _r_with_as = _show(with_as_FNn)
            except NameError:
                _r_with_as = 'NameError'
            nonlocal except_as_FNn
            try:
                raise _E('v')
            except _E as except_as_FNn:
                _in_except_as_FNn = except_as_FNn.args[0]
            try:
                _r_except_as = _show(except_as_FNn)
            except NameError:
                _r_except_as = 'NameError'
            nonlocal except_body_FNn
            try:
                raise _E('v')
            except _E:
                except_body_FNn = 'v'
            try:
                _r_except_body = _show(except_body_FNn)
            except NameError:
                _r_except_body = 'NameError'
            nonlocal import_as_FNn
            import string as import_as_FNn
            try:
                _r_import_as = _show(import_as_FNn)
            except NameError:
                _r_import_as = 'NameError'
            nonlocal from_as_FNn
            from os import sep as from_as_FNn
            try:
                _r_from_as = _show(from_as_FNn)
            except NameError:
                _r_from_as = 'NameError'
            nonlocal pathsep
            from os import pathsep
            try:
                _r_from_plain = _show(pathsep)
            except NameError:
                _r_from_plain = 'NameError'
            nonlocal walrus_FNn
            _w = (walrus_FNn := 'v')
            try:
                _r_walrus = _show(walrus_FNn)
            except NameError:
                _r_walrus = 'NameError'
            nonlocal del_FNn
            del del_FNn
            try:
                _r_del = _show(del_FNn)
            except NameError:
                _r_del = 'NameError'
            nonlocal match_capture_FNn
            match 'v':
                case match_capture_FNn:
                    pass
            try:
                _r_match_capture = _show(match_capture_FNn)
            except NameError:
                _r_match_capture = 'NameError'
            nonlocal match_star_FNn
            match ['v', 1]:
                case [*match_star_FNn, 1]:
                    pass
            try:
                _r_match_star = _show(match_star_FNn)
            except NameError:
                _r_match_star = 'NameError'
            nonlocal match_map_FNn
            match {'k': 'v'}:
                case {**match_map_FNn}:
                    pass
            try:
                _r_match_map = _show(match_map_FNn)
            except NameError:
                _r_match_map = 'NameError'
            nonlocal type_alias_FNn
            type type_alias_FNn = int
            try:
                _r_type_alias = _show(type_alias_FNn)
            except NameError:
                _r_type_alias = 'NameError'
    return O.C, {
        'assign_FNn': _read(lambda: assign_FNn),
        'augassign_FNn': _read(lambda: augassign_FNn),
        'chain_FNn': _read(lambda: chain_FNn),
        'tuple_unpack_FNn': _read(lambda: tuple_unpack_FNn),
        'star_unpack_FNn': _read(lambda: star_unpack_FNn),
        'for_FNn': _read(lambda: for_FNn),
        'for_unpack_FNn': _read(lambda: for_unpack_FNn),
        'if_body_FNn': _read(lambda: if_body_FNn),
        'try_body_FNn': _read(lambda: try_body_FNn),
        'while_body_FNn': _read(lambda: while_body_FNn),
        'with_as_FNn': _read(lambda: with_as_FNn),
        'except_as_FNn': _read(lambda: except_as_FNn),
        'except_body_FNn': _read(lambda: except_body_FNn),
        'import_as_FNn': _read(lambda: import_as_FNn),
        'from_as_FNn': _read(lambda: from_as_FNn),
        'pathsep': _read(lambda: pathsep),
        'walrus_FNn': _read(lambda: walrus_FNn),
        'del_FNn': _read(lambda: del_FNn),
        'match_capture_FNn': _read(lambda: match_capture_FNn),
        'match_star_FNn': _read(lambda: match_star_FNn),
        'match_map_FNn': _read(lambda: match_map_FNn),
        'type_alias_FNn': _read(lambda: type_alias_FNn),
    }


_cls_FNn, _outer_FNn = f_FNn()
_record('FNn', _names_FNn, lambda n: _outer_FNn[n].replace('NameError', '<unbound>'), _cls_FNn)

# ---- Men
_names_Men = [('assign', 'assign_Men'), ('augassign', 'augassign_Men'), ('chain', 'chain_Men'), ('tuple_unpack', 'tuple_unpack_Men'), ('star_unpack', 'star_unpack_Men'), ('for', 'for_Men'), ('for_unpack', 'for_unpack_Men'), ('if_body', 'if_body_Men'), ('try_body', 'try_body_Men'), ('while_body', 'while_body_Men'), ('with_as', 'with_as_Men'), ('except_as', 'except_as_Men'), ('except_body', 'except_body_Men'), ('import_as', 'import_as_Men'), ('from_as', 'from_as_Men'), ('from_plain', 'devnull'), ('walrus', 'walrus_Men'), ('del', 'del_Men'), ('match_capture', 'match_capture_Men'), ('match_star', 'match_star_Men'), ('match_map', 'match_map_Men'), ('type_alias', 'type_alias_Men')]


class H_Men:
    def m(self):
        assign_Men = 'o'
        augassign_Men = 'o'
        chain_Men = 'o'
        tuple_unpack_Men = 'o'
        star_unpack_Men = 'o'
        for_Men = 'o'
        for_unpack_Men = 'o'
        if_body_Men = 'o'
        try_body_Men = 'o'
        while_body_Men = 'o'
        with_as_Men = 'o'
        except_as_Men = 'o'
        except_body_Men = 'o'
        import_as_Men = 'o'
        from_as_Men = 'o'
        devnull = 'o'
        walrus_Men = 'o'
        del_Men = 'o'
        match_capture_Men = 'o'
        match_star_Men = 'o'
        match_map_Men = 'o'
        type_alias_Men = 'o'
        class C:
            nonlocal assign_Men
            assign_Men = 'v'
            try:
                _r_assign = _show(assign_Men)
            except NameError:
                _r_assign = 'NameError'
            nonlocal augassign_Men
            augassign_Men += 'v'
            try:
                _r_augassign = _show(augassign_Men)
            except NameError:
                _r_augassign = 'NameError'
            nonlocal chain_Men
            chain_Men = _z = 'v'
            try:
                _r_chain = _show(chain_Men)
            except NameError:
                _r_chain = 'NameError'
            nonlocal tuple_unpack_Men
            tuple_unpack_Men, _z = 'v', 0
            try:
                _r_tuple_unpack = _show(tuple_unpack_Men)
            except NameError:
                _r_tuple_unpack = 'NameError'
            nonlocal star_unpack_Men
            *star_unpack_Men, _z = ['v', 0]
            try:
                _r_star_unpack = _show(star_unpack_Men)
            except NameError:
                _r_star_unpack = 'NameError'
            nonlocal for_Men
            for for_Men in ['v']:
                pass
            try:
                _r_for = _show(for_Men)
            except NameError:
                _r_for = 'NameError'
            nonlocal for_unpack_Men
            for for_unpack_Men, _z in [('v', 0)]:
                pass
            try:
                _r_for_unpack = _show(for_unpack_Men)
            except NameError:
                _r_for_unpack = 'NameError'
            nonlocal if_body_Men
            if _yes:
                if_body_Men = 'v'
            try:
                _r_if_body = _show(if_body_Men)
            except NameError:
                _r_if_body = 'NameError'
            nonlocal try_body_Men
            try:
                try_body_Men = 'v'
            finally:
                pass
            try:
                _r_try_body = _show(try_body_Men)
            except NameError:
                _r_try_body = 'NameError'
            nonlocal while_body_Men
            _k = True
            while _k:
                while_body_Men = 'v'
                _k = False
            try:
                _r_while_body = _show(while_body_Men)
            except NameError:
                _r_while_body = 'NameError'
            nonlocal with_as_Men
            with _CM('v') as with_as_Men:
                pass
            try:
                _r_with_as = _show(with_as_Men)
            except NameError:
                _r_with_as = 'NameError'
            nonlocal except_as_Men
            try:
                raise _E('v')
            except _E as except_as_Men:
                _in_except_as_Men = except_as_Men.args[0]
            try:
                _r_except_as = _show(except_as_Men)
            except NameError:
                _r_except_as = 'NameError'
            nonlocal except_body_Men
            try:
                raise _E('v')
            except _E:
                except_body_Men = 'v'
            try:
                _r_except_body = _show(except_body_Men)
            except NameError:
                _r_except_body = 'NameError'
            nonlocal import_as_Men
            import string as import_as_Men
            try:
                _r_import_as = _show(import_as_Men)
            except NameError:
                _r_import_as = 'NameError'
            nonlocal from_as_Men
            from os import sep as from_as_Men
            try:
                _r_from_as = _show(from_as_Men)
            except NameError:
                _r_from_as = 'NameError'
            nonlocal devnull
            from os import devnull
            try:
                _r_from_plain = _show(devnull)
            except NameError:
                _r_from_plain = 'NameError'
            nonlocal walrus_Men
            _w = (walrus_Men := 'v')
            try:
                _r_walrus = _show(walrus_Men)
            except NameError:
                _r_walrus = 'NameError'
            nonlocal del_Men
            del del_Men
            try:
                _r_del = _show(del_Men)
            except NameError:
                _r_del = 'NameError'
            nonlocal match_capture_Men
            match 'v':
                case match_capture_Men:
                    pass
            try:
                _r_match_capture = _show(match_capture_Men)
            except NameError:
                _r_match_capture = 'NameError'
            nonlocal match_star_Men
            match ['v', 1]:
                case [*match_star_Men, 1]:
                    pass
            try:
                _r_match_star = _show(match_star_Men)
            except NameError:
                _r_match_star = 'NameError'
            nonlocal match_map_Men
            match {'k': 'v'}:
                case {**match_map_Men}:
                    pass
            try:
                _r_match_map = _show(match_map_Men)
            except NameError:
                _r_match_map = 'NameError'
            nonlocal type_alias_Men
            type type_alias_Men = int
            try:
                _r_type_alias = _show(type_alias_Men)
            except NameError:
                _r_type_alias = 'NameError'
        return C, {
            'assign_Men': _read(lambda: assign_Men),
            'augassign_Men': _read(lambda: augassign_Men),
            'chain_Men': _read(lambda: chain_Men),
            'tuple_unpack_Men': _read(lambda: tuple_unpack_Men),
            'star_unpack_Men': _read(lambda: star_unpack_Men),
            'for_Men': _read(lambda: for_Men),
            'for_unpack_Men': _read(lambda: for_unpack_Men),
            'if_body_Men': _read(lambda: if_body_Men),
            'try_body_Men': _read(lambda: try_body_Men),
            'while_body_Men': _read(lambda: while_body_Men),
            'with_as_Men': _read(lambda: with_as_Men),
            'except_as_Men': _read(lambda: except_as_Men),
            'except_body_Men': _read(lambda: except_body_Men),
            'import_as_Men': _read(lambda: import_as_Men),
            'from_as_Men': _read(lambda: from_as_Men),
            'devnull': _read(lambda: devnull),
            'walrus_Men': _read(lambda: walrus_Men),
            'del_Men': _read(lambda: del_Men),
            'match_capture_Men': _read(lambda: match_capture_Men),
            'match_star_Men': _read(lambda: match_star_Men),
            'match_map_Men': _read(lambda: match_map_Men),
            'type_alias_Men': _read(lambda: type_alias_Men),
        }


_cls_Men, _outer_Men = H_Men().m()
_record('Men', _names_Men, lambda n: _outer_Men[n].replace('NameError', '<unbound>'), _cls_Men)

# ---- Fmn: two hops (#2434) -- the class body is built in a METHOD of a
# function-local class and declares the FUNCTION's names nonlocal.  The
# method is compiled apart from the function, so the names are neither its
# temps nor captures its class helper carries.
_names_Fmn = [('assign', 'assign_Fmn'), ('augassign', 'augassign_Fmn'), ('chain', 'chain_Fmn'), ('tuple_unpack', 'tuple_unpack_Fmn'), ('star_unpack', 'star_unpack_Fmn'), ('for', 'for_Fmn'), ('for_unpack', 'for_unpack_Fmn'), ('if_body', 'if_body_Fmn'), ('try_body', 'try_body_Fmn'), ('while_body', 'while_body_Fmn'), ('with_as', 'with_as_Fmn'), ('except_as', 'except_as_Fmn'), ('except_body', 'except_body_Fmn'), ('import_as', 'import_as_Fmn'), ('from_as', 'from_as_Fmn'), ('from_plain', 'defpath'), ('walrus', 'walrus_Fmn'), ('del', 'del_Fmn'), ('match_capture', 'match_capture_Fmn'), ('match_star', 'match_star_Fmn'), ('match_map', 'match_map_Fmn'), ('type_alias', 'type_alias_Fmn')]


def f_Fmn():
    assign_Fmn = 'o'
    augassign_Fmn = 'o'
    chain_Fmn = 'o'
    tuple_unpack_Fmn = 'o'
    star_unpack_Fmn = 'o'
    for_Fmn = 'o'
    for_unpack_Fmn = 'o'
    if_body_Fmn = 'o'
    try_body_Fmn = 'o'
    while_body_Fmn = 'o'
    with_as_Fmn = 'o'
    except_as_Fmn = 'o'
    except_body_Fmn = 'o'
    import_as_Fmn = 'o'
    from_as_Fmn = 'o'
    defpath = 'o'
    walrus_Fmn = 'o'
    del_Fmn = 'o'
    match_capture_Fmn = 'o'
    match_star_Fmn = 'o'
    match_map_Fmn = 'o'
    type_alias_Fmn = 'o'
    class H:
        def m(self):
            class C:
                nonlocal assign_Fmn
                assign_Fmn = 'v'
                try:
                    _r_assign = _show(assign_Fmn)
                except NameError:
                    _r_assign = 'NameError'
                nonlocal augassign_Fmn
                augassign_Fmn += 'v'
                try:
                    _r_augassign = _show(augassign_Fmn)
                except NameError:
                    _r_augassign = 'NameError'
                nonlocal chain_Fmn
                chain_Fmn = _z = 'v'
                try:
                    _r_chain = _show(chain_Fmn)
                except NameError:
                    _r_chain = 'NameError'
                nonlocal tuple_unpack_Fmn
                tuple_unpack_Fmn, _z = 'v', 0
                try:
                    _r_tuple_unpack = _show(tuple_unpack_Fmn)
                except NameError:
                    _r_tuple_unpack = 'NameError'
                nonlocal star_unpack_Fmn
                *star_unpack_Fmn, _z = ['v', 0]
                try:
                    _r_star_unpack = _show(star_unpack_Fmn)
                except NameError:
                    _r_star_unpack = 'NameError'
                nonlocal for_Fmn
                for for_Fmn in ['v']:
                    pass
                try:
                    _r_for = _show(for_Fmn)
                except NameError:
                    _r_for = 'NameError'
                nonlocal for_unpack_Fmn
                for for_unpack_Fmn, _z in [('v', 0)]:
                    pass
                try:
                    _r_for_unpack = _show(for_unpack_Fmn)
                except NameError:
                    _r_for_unpack = 'NameError'
                nonlocal if_body_Fmn
                if _yes:
                    if_body_Fmn = 'v'
                try:
                    _r_if_body = _show(if_body_Fmn)
                except NameError:
                    _r_if_body = 'NameError'
                nonlocal try_body_Fmn
                try:
                    try_body_Fmn = 'v'
                finally:
                    pass
                try:
                    _r_try_body = _show(try_body_Fmn)
                except NameError:
                    _r_try_body = 'NameError'
                nonlocal while_body_Fmn
                _k = True
                while _k:
                    while_body_Fmn = 'v'
                    _k = False
                try:
                    _r_while_body = _show(while_body_Fmn)
                except NameError:
                    _r_while_body = 'NameError'
                nonlocal with_as_Fmn
                with _CM('v') as with_as_Fmn:
                    pass
                try:
                    _r_with_as = _show(with_as_Fmn)
                except NameError:
                    _r_with_as = 'NameError'
                nonlocal except_as_Fmn
                try:
                    raise _E('v')
                except _E as except_as_Fmn:
                    _in_except_as_Fmn = except_as_Fmn.args[0]
                try:
                    _r_except_as = _show(except_as_Fmn)
                except NameError:
                    _r_except_as = 'NameError'
                nonlocal except_body_Fmn
                try:
                    raise _E('v')
                except _E:
                    except_body_Fmn = 'v'
                try:
                    _r_except_body = _show(except_body_Fmn)
                except NameError:
                    _r_except_body = 'NameError'
                nonlocal import_as_Fmn
                import string as import_as_Fmn
                try:
                    _r_import_as = _show(import_as_Fmn)
                except NameError:
                    _r_import_as = 'NameError'
                nonlocal from_as_Fmn
                from os import sep as from_as_Fmn
                try:
                    _r_from_as = _show(from_as_Fmn)
                except NameError:
                    _r_from_as = 'NameError'
                nonlocal defpath
                from os import defpath
                try:
                    _r_from_plain = _show(defpath)
                except NameError:
                    _r_from_plain = 'NameError'
                nonlocal walrus_Fmn
                _w = (walrus_Fmn := 'v')
                try:
                    _r_walrus = _show(walrus_Fmn)
                except NameError:
                    _r_walrus = 'NameError'
                nonlocal del_Fmn
                del del_Fmn
                try:
                    _r_del = _show(del_Fmn)
                except NameError:
                    _r_del = 'NameError'
                nonlocal match_capture_Fmn
                match 'v':
                    case match_capture_Fmn:
                        pass
                try:
                    _r_match_capture = _show(match_capture_Fmn)
                except NameError:
                    _r_match_capture = 'NameError'
                nonlocal match_star_Fmn
                match ['v', 1]:
                    case [*match_star_Fmn, 1]:
                        pass
                try:
                    _r_match_star = _show(match_star_Fmn)
                except NameError:
                    _r_match_star = 'NameError'
                nonlocal match_map_Fmn
                match {'k': 'v'}:
                    case {**match_map_Fmn}:
                        pass
                try:
                    _r_match_map = _show(match_map_Fmn)
                except NameError:
                    _r_match_map = 'NameError'
                nonlocal type_alias_Fmn
                type type_alias_Fmn = int
                try:
                    _r_type_alias = _show(type_alias_Fmn)
                except NameError:
                    _r_type_alias = 'NameError'
            return C
    return H().m(), {
        'assign_Fmn': _read(lambda: assign_Fmn),
        'augassign_Fmn': _read(lambda: augassign_Fmn),
        'chain_Fmn': _read(lambda: chain_Fmn),
        'tuple_unpack_Fmn': _read(lambda: tuple_unpack_Fmn),
        'star_unpack_Fmn': _read(lambda: star_unpack_Fmn),
        'for_Fmn': _read(lambda: for_Fmn),
        'for_unpack_Fmn': _read(lambda: for_unpack_Fmn),
        'if_body_Fmn': _read(lambda: if_body_Fmn),
        'try_body_Fmn': _read(lambda: try_body_Fmn),
        'while_body_Fmn': _read(lambda: while_body_Fmn),
        'with_as_Fmn': _read(lambda: with_as_Fmn),
        'except_as_Fmn': _read(lambda: except_as_Fmn),
        'except_body_Fmn': _read(lambda: except_body_Fmn),
        'import_as_Fmn': _read(lambda: import_as_Fmn),
        'from_as_Fmn': _read(lambda: from_as_Fmn),
        'defpath': _read(lambda: defpath),
        'walrus_Fmn': _read(lambda: walrus_Fmn),
        'del_Fmn': _read(lambda: del_Fmn),
        'match_capture_Fmn': _read(lambda: match_capture_Fmn),
        'match_star_Fmn': _read(lambda: match_star_Fmn),
        'match_map_Fmn': _read(lambda: match_map_Fmn),
        'type_alias_Fmn': _read(lambda: type_alias_Fmn),
    }


_cls_Fmn, _outer_Fmn = f_Fmn()
_record('Fmn', _names_Fmn, lambda n: _outer_Fmn[n].replace('NameError', '<unbound>'), _cls_Fmn)

# ---- Mnone
_names_Mnone = [('assign', 'assign_Mnone'), ('chain', 'chain_Mnone'), ('tuple_unpack', 'tuple_unpack_Mnone'), ('star_unpack', 'star_unpack_Mnone'), ('for', 'for_Mnone'), ('for_unpack', 'for_unpack_Mnone'), ('if_body', 'if_body_Mnone'), ('try_body', 'try_body_Mnone'), ('while_body', 'while_body_Mnone'), ('with_as', 'with_as_Mnone'), ('except_as', 'except_as_Mnone'), ('except_body', 'except_body_Mnone'), ('import_as', 'import_as_Mnone'), ('from_as', 'from_as_Mnone'), ('from_plain', 'pardir'), ('walrus', 'walrus_Mnone'), ('match_capture', 'match_capture_Mnone'), ('match_star', 'match_star_Mnone'), ('match_map', 'match_map_Mnone'), ('type_alias', 'type_alias_Mnone')]


class C_Mnone:
    assign_Mnone = 'v'
    try:
        _r_assign = _show(assign_Mnone)
    except NameError:
        _r_assign = 'NameError'
    chain_Mnone = _z = 'v'
    try:
        _r_chain = _show(chain_Mnone)
    except NameError:
        _r_chain = 'NameError'
    tuple_unpack_Mnone, _z = 'v', 0
    try:
        _r_tuple_unpack = _show(tuple_unpack_Mnone)
    except NameError:
        _r_tuple_unpack = 'NameError'
    *star_unpack_Mnone, _z = ['v', 0]
    try:
        _r_star_unpack = _show(star_unpack_Mnone)
    except NameError:
        _r_star_unpack = 'NameError'
    for for_Mnone in ['v']:
        pass
    try:
        _r_for = _show(for_Mnone)
    except NameError:
        _r_for = 'NameError'
    for for_unpack_Mnone, _z in [('v', 0)]:
        pass
    try:
        _r_for_unpack = _show(for_unpack_Mnone)
    except NameError:
        _r_for_unpack = 'NameError'
    if _yes:
        if_body_Mnone = 'v'
    try:
        _r_if_body = _show(if_body_Mnone)
    except NameError:
        _r_if_body = 'NameError'
    try:
        try_body_Mnone = 'v'
    finally:
        pass
    try:
        _r_try_body = _show(try_body_Mnone)
    except NameError:
        _r_try_body = 'NameError'
    _k = True
    while _k:
        while_body_Mnone = 'v'
        _k = False
    try:
        _r_while_body = _show(while_body_Mnone)
    except NameError:
        _r_while_body = 'NameError'
    with _CM('v') as with_as_Mnone:
        pass
    try:
        _r_with_as = _show(with_as_Mnone)
    except NameError:
        _r_with_as = 'NameError'
    try:
        raise _E('v')
    except _E as except_as_Mnone:
        _in_except_as_Mnone = except_as_Mnone.args[0]
    try:
        _r_except_as = _show(except_as_Mnone)
    except NameError:
        _r_except_as = 'NameError'
    try:
        raise _E('v')
    except _E:
        except_body_Mnone = 'v'
    try:
        _r_except_body = _show(except_body_Mnone)
    except NameError:
        _r_except_body = 'NameError'
    import string as import_as_Mnone
    try:
        _r_import_as = _show(import_as_Mnone)
    except NameError:
        _r_import_as = 'NameError'
    from os import sep as from_as_Mnone
    try:
        _r_from_as = _show(from_as_Mnone)
    except NameError:
        _r_from_as = 'NameError'
    from os import pardir
    try:
        _r_from_plain = _show(pardir)
    except NameError:
        _r_from_plain = 'NameError'
    _w = (walrus_Mnone := 'v')
    try:
        _r_walrus = _show(walrus_Mnone)
    except NameError:
        _r_walrus = 'NameError'
    match 'v':
        case match_capture_Mnone:
            pass
    try:
        _r_match_capture = _show(match_capture_Mnone)
    except NameError:
        _r_match_capture = 'NameError'
    match ['v', 1]:
        case [*match_star_Mnone, 1]:
            pass
    try:
        _r_match_star = _show(match_star_Mnone)
    except NameError:
        _r_match_star = 'NameError'
    match {'k': 'v'}:
        case {**match_map_Mnone}:
            pass
    try:
        _r_match_map = _show(match_map_Mnone)
    except NameError:
        _r_match_map = 'NameError'
    type type_alias_Mnone = int
    try:
        _r_type_alias = _show(type_alias_Mnone)
    except NameError:
        _r_type_alias = 'NameError'


_record('Mnone', _names_Mnone, _global, C_Mnone)


# ---- Aug / Read: NO declaration (#2431).  A name the class body binds is a
# local of the body, read with LOAD_NAME: the class namespace, then the
# globals, then the builtins -- never an enclosing function's local, and
# never an attribute the class only inherits.  So ``x += v'' with no class
# binding yet reads the global (or raises NameError) and binds the class.

def _cls_attr(cls, n):
    return _show(vars(cls)[n]) if n in vars(cls) else '<none>'


def _try(thunk):
    try:
        return thunk()
    except NameError as e:
        return 'NameError: %s' % e
    except TypeError:
        return 'TypeError'


aug_Ma = 'o'


class C_Ma:
    aug_Ma += 'v'


r['Aug.module'] = 'outer=%s cls=%s' % (_show(aug_Ma), _cls_attr(C_Ma, 'aug_Ma'))

aug_Fg = 'o'


def f_aug_Fg():
    global aug_Fg

    class C:
        aug_Fg += 'v'
    return C


r['Aug.fn_global'] = _try(lambda: 'outer=%s cls=%s' % (
    _show(aug_Fg), _cls_attr(f_aug_Fg(), 'aug_Fg')))

aug_Fs = 'g'


def f_aug_Fs():
    aug_Fs = 'o'

    class C:
        aug_Fs += 'v'
    return 'outer=%s cls=%s' % (_show(aug_Fs), _cls_attr(C, 'aug_Fs'))


r['Aug.fn_shadow'] = _try(f_aug_Fs)


def f_aug_Fl():
    aug_Fl = 'o'

    class C:
        aug_Fl += 'v'
    return 'outer=%s cls=%s' % (_show(aug_Fl), _cls_attr(C, 'aug_Fl'))


r['Aug.fn_local'] = _try(f_aug_Fl)

aug_Ml = 'g'


class H_aug_Ml:
    def m(self):
        aug_Ml = 'o'

        class C:
            aug_Ml += 'v'
        return 'outer=%s cls=%s' % (_show(aug_Ml), _cls_attr(C, 'aug_Ml'))


r['Aug.method_shadow'] = _try(lambda: H_aug_Ml().m())


def f_aug_bound():
    aug_b = 'o'

    class C:
        aug_b = 'c'
        aug_b += 'v'
    return 'outer=%s cls=%s' % (_show(aug_b), _cls_attr(C, 'aug_b'))


r['Aug.bound_first'] = _try(f_aug_bound)

aug_i = 'g'


class B_aug_i:
    aug_i = 'b'


class C_aug_i(B_aug_i):
    aug_i += 'v'


r['Aug.inherited'] = 'cls=%s' % _cls_attr(C_aug_i, 'aug_i')


class C_aug_builtin:
    try:
        len += 1
    except TypeError:
        _r = 'TypeError'


r['Aug.builtin'] = 'r=%s bound=%s' % (C_aug_builtin._r, 'len' in vars(C_aug_builtin))

read_Fs = 'g'


def f_read_Fs():
    read_Fs = 'o'

    class C:
        _r = read_Fs
        read_Fs = 'c'
    return 'outer=%s r=%s' % (_show(read_Fs), _show(C._r))


r['Read.fn_shadow'] = _try(f_read_Fs)

read_Ml = 'g'


class H_read_Ml:
    def m(self):
        read_Ml = 'o'

        class C:
            _r = read_Ml
            read_Ml = 'c'
        return 'outer=%s r=%s' % (_show(read_Ml), _show(C._r))


r['Read.method_shadow'] = _try(lambda: H_read_Ml().m())


def f_read_Fl():
    read_Fl = 'o'

    class C:
        _r = read_Fl
        read_Fl = 'c'
    return 'r=%s' % _show(C._r)


r['Read.fn_local'] = _try(f_read_Fl)


def f_read_free():
    read_free = 'o'

    class C:
        _r = read_free
    return 'r=%s' % _show(C._r)


r['Read.free'] = _try(f_read_free)

# ---- Exec: the same reads in a class body compiled by exec().  A name the
# body binds, which neither the class nor the exec's globals have bound yet,
# raises NameError when the read runs -- not a failure to compile the exec.

def _exec_row(src, g=None):
    g = {} if g is None else g
    try:
        exec(src, g)
    except NameError as e:
        return 'NameError: %s' % e
    return 'ok' if 'r' not in g else 'r=%s' % _show(g['r'])


r['Exec.self_read'] = _exec_row("class F:\n    q = q\n")
r['Exec.augassign'] = _exec_row("class F:\n    q += 1\n")
r['Exec.augassign_not_run'] = _exec_row("class F:\n    if False:\n        q += 1\n")
r['Exec.read_then_bind'] = _exec_row("class F:\n    r = q\n    q = 1\n")
r['Exec.free_read'] = _exec_row("class F:\n    r = q\n")
r['Exec.bound_first'] = _exec_row("class F:\n    x = 1\n    x += 1\nr = F.x\n")
r['Exec.source_global'] = _exec_row("z = 'g'\nclass F:\n    z += 'v'\nr = (F.z, z)\n")
r['Exec.passed_global'] = _exec_row("class F:\n    q += 1\nr = F.q\n", {'q': 10})
r['Exec.builtin'] = _exec_row("class F:\n    len = len\nr = F.len is len\n")

EXPECTED = {
    'Aug.bound_first': "outer='o' cls='cv'",
    'Aug.builtin': 'r=TypeError bound=False',
    'Aug.fn_global': "outer='o' cls='ov'",
    'Aug.fn_local': "NameError: name 'aug_Fl' is not defined",
    'Aug.fn_shadow': "outer='o' cls='gv'",
    'Aug.inherited': "cls='gv'",
    'Aug.method_shadow': "outer='o' cls='gv'",
    'Aug.module': "outer='o' cls='ov'",
    'Exec.augassign': "NameError: name 'q' is not defined",
    'Exec.augassign_not_run': 'ok',
    'Exec.bound_first': 'r=2',
    'Exec.builtin': 'r=True',
    'Exec.free_read': "NameError: name 'q' is not defined",
    'Exec.passed_global': 'r=11',
    'Exec.read_then_bind': "NameError: name 'q' is not defined",
    'Exec.self_read': "NameError: name 'q' is not defined",
    'Exec.source_global': "r=('gv', 'g')",
    'FNn.assign': "outer='v' incls=False read='v'",
    'FNn.augassign': "outer='ov' incls=False read='ov'",
    'FNn.chain': "outer='v' incls=False read='v'",
    'FNn.del': 'outer=<unbound> incls=False read=NameError',
    'FNn.except_as': 'outer=<unbound> incls=False read=NameError',
    'FNn.except_body': "outer='v' incls=False read='v'",
    'FNn.for': "outer='v' incls=False read='v'",
    'FNn.for_unpack': "outer='v' incls=False read='v'",
    'FNn.from_as': "outer='/' incls=False read='/'",
    'FNn.from_plain': "outer=':' incls=False read=':'",
    'FNn.if_body': "outer='v' incls=False read='v'",
    'FNn.import_as': 'outer=mod:string incls=False read=mod:string',
    'FNn.match_capture': "outer='v' incls=False read='v'",
    'FNn.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'FNn.match_star': "outer=['v'] incls=False read=['v']",
    'FNn.star_unpack': "outer=['v'] incls=False read=['v']",
    'FNn.try_body': "outer='v' incls=False read='v'",
    'FNn.tuple_unpack': "outer='v' incls=False read='v'",
    'FNn.type_alias': 'outer=alias:int incls=False read=alias:int',
    'FNn.walrus': "outer='v' incls=False read='v'",
    'FNn.while_body': "outer='v' incls=False read='v'",
    'FNn.with_as': "outer='v' incls=False read='v'",
    'Fg.assign': "outer='v' incls=False read='v'",
    'Fg.augassign': "outer='ov' incls=False read='ov'",
    'Fg.chain': "outer='v' incls=False read='v'",
    'Fg.del': 'outer=<unbound> incls=False read=NameError',
    'Fg.except_as': 'outer=<unbound> incls=False read=NameError',
    'Fg.except_body': "outer='v' incls=False read='v'",
    'Fg.for': "outer='v' incls=False read='v'",
    'Fg.for_unpack': "outer='v' incls=False read='v'",
    'Fg.from_as': "outer='/' incls=False read='/'",
    'Fg.from_plain': 'outer=None incls=False read=None',
    'Fg.if_body': "outer='v' incls=False read='v'",
    'Fg.import_as': 'outer=mod:string incls=False read=mod:string',
    'Fg.match_capture': "outer='v' incls=False read='v'",
    'Fg.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'Fg.match_star': "outer=['v'] incls=False read=['v']",
    'Fg.star_unpack': "outer=['v'] incls=False read=['v']",
    'Fg.try_body': "outer='v' incls=False read='v'",
    'Fg.tuple_unpack': "outer='v' incls=False read='v'",
    'Fg.type_alias': 'outer=alias:int incls=False read=alias:int',
    'Fg.walrus': "outer='v' incls=False read='v'",
    'Fg.while_body': "outer='v' incls=False read='v'",
    'Fg.with_as': "outer='v' incls=False read='v'",
    'Fgs.assign': "outer='v' incls=False read='v'",
    'Fgs.augassign': "outer='ov' incls=False read='ov'",
    'Fgs.chain': "outer='v' incls=False read='v'",
    'Fgs.del': 'outer=<unbound> incls=False read=NameError',
    'Fgs.except_as': 'outer=<unbound> incls=False read=NameError',
    'Fgs.except_body': "outer='v' incls=False read='v'",
    'Fgs.for': "outer='v' incls=False read='v'",
    'Fgs.for_unpack': "outer='v' incls=False read='v'",
    'Fgs.from_as': "outer='/' incls=False read='/'",
    'Fgs.from_plain': "outer='.' incls=False read='.'",
    'Fgs.if_body': "outer='v' incls=False read='v'",
    'Fgs.import_as': 'outer=mod:string incls=False read=mod:string',
    'Fgs.match_capture': "outer='v' incls=False read='v'",
    'Fgs.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'Fgs.match_star': "outer=['v'] incls=False read=['v']",
    'Fgs.star_unpack': "outer=['v'] incls=False read=['v']",
    'Fgs.try_body': "outer='v' incls=False read='v'",
    'Fgs.tuple_unpack': "outer='v' incls=False read='v'",
    'Fgs.type_alias': 'outer=alias:int incls=False read=alias:int',
    'Fgs.walrus': "outer='v' incls=False read='v'",
    'Fgs.while_body': "outer='v' incls=False read='v'",
    'Fgs.with_as': "outer='v' incls=False read='v'",
    'Fmn.assign': "outer='v' incls=False read='v'",
    'Fmn.augassign': "outer='ov' incls=False read='ov'",
    'Fmn.chain': "outer='v' incls=False read='v'",
    'Fmn.del': 'outer=<unbound> incls=False read=NameError',
    'Fmn.except_as': 'outer=<unbound> incls=False read=NameError',
    'Fmn.except_body': "outer='v' incls=False read='v'",
    'Fmn.for': "outer='v' incls=False read='v'",
    'Fmn.for_unpack': "outer='v' incls=False read='v'",
    'Fmn.from_as': "outer='/' incls=False read='/'",
    'Fmn.from_plain': "outer='/bin:/usr/bin' incls=False read='/bin:/usr/bin'",
    'Fmn.if_body': "outer='v' incls=False read='v'",
    'Fmn.import_as': 'outer=mod:string incls=False read=mod:string',
    'Fmn.match_capture': "outer='v' incls=False read='v'",
    'Fmn.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'Fmn.match_star': "outer=['v'] incls=False read=['v']",
    'Fmn.star_unpack': "outer=['v'] incls=False read=['v']",
    'Fmn.try_body': "outer='v' incls=False read='v'",
    'Fmn.tuple_unpack': "outer='v' incls=False read='v'",
    'Fmn.type_alias': 'outer=alias:int incls=False read=alias:int',
    'Fmn.walrus': "outer='v' incls=False read='v'",
    'Fmn.while_body': "outer='v' incls=False read='v'",
    'Fmn.with_as': "outer='v' incls=False read='v'",
    'Fn.assign': "outer='v' incls=False read='v'",
    'Fn.augassign': "outer='ov' incls=False read='ov'",
    'Fn.chain': "outer='v' incls=False read='v'",
    'Fn.del': 'outer=<unbound> incls=False read=NameError',
    'Fn.except_as': 'outer=<unbound> incls=False read=NameError',
    'Fn.except_body': "outer='v' incls=False read='v'",
    'Fn.for': "outer='v' incls=False read='v'",
    'Fn.for_unpack': "outer='v' incls=False read='v'",
    'Fn.from_as': "outer='/' incls=False read='/'",
    'Fn.from_plain': "outer='\\n' incls=False read='\\n'",
    'Fn.if_body': "outer='v' incls=False read='v'",
    'Fn.import_as': 'outer=mod:string incls=False read=mod:string',
    'Fn.match_capture': "outer='v' incls=False read='v'",
    'Fn.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'Fn.match_star': "outer=['v'] incls=False read=['v']",
    'Fn.star_unpack': "outer=['v'] incls=False read=['v']",
    'Fn.try_body': "outer='v' incls=False read='v'",
    'Fn.tuple_unpack': "outer='v' incls=False read='v'",
    'Fn.type_alias': 'outer=alias:int incls=False read=alias:int',
    'Fn.walrus': "outer='v' incls=False read='v'",
    'Fn.while_body': "outer='v' incls=False read='v'",
    'Fn.with_as': "outer='v' incls=False read='v'",
    'M.assign': "outer='v' incls=False read='v'",
    'M.augassign': "outer='ov' incls=False read='ov'",
    'M.chain': "outer='v' incls=False read='v'",
    'M.del': 'outer=<unbound> incls=False read=NameError',
    'M.except_as': 'outer=<unbound> incls=False read=NameError',
    'M.except_body': "outer='v' incls=False read='v'",
    'M.for': "outer='v' incls=False read='v'",
    'M.for_unpack': "outer='v' incls=False read='v'",
    'M.from_as': "outer='/' incls=False read='/'",
    'M.from_plain': "outer='/' incls=False read='/'",
    'M.if_body': "outer='v' incls=False read='v'",
    'M.import_as': 'outer=mod:string incls=False read=mod:string',
    'M.match_capture': "outer='v' incls=False read='v'",
    'M.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'M.match_star': "outer=['v'] incls=False read=['v']",
    'M.star_unpack': "outer=['v'] incls=False read=['v']",
    'M.try_body': "outer='v' incls=False read='v'",
    'M.tuple_unpack': "outer='v' incls=False read='v'",
    'M.type_alias': 'outer=alias:int incls=False read=alias:int',
    'M.walrus': "outer='v' incls=False read='v'",
    'M.while_body': "outer='v' incls=False read='v'",
    'M.with_as': "outer='v' incls=False read='v'",
    'Men.assign': "outer='v' incls=False read='v'",
    'Men.augassign': "outer='ov' incls=False read='ov'",
    'Men.chain': "outer='v' incls=False read='v'",
    'Men.del': 'outer=<unbound> incls=False read=NameError',
    'Men.except_as': 'outer=<unbound> incls=False read=NameError',
    'Men.except_body': "outer='v' incls=False read='v'",
    'Men.for': "outer='v' incls=False read='v'",
    'Men.for_unpack': "outer='v' incls=False read='v'",
    'Men.from_as': "outer='/' incls=False read='/'",
    'Men.from_plain': "outer='/dev/null' incls=False read='/dev/null'",
    'Men.if_body': "outer='v' incls=False read='v'",
    'Men.import_as': 'outer=mod:string incls=False read=mod:string',
    'Men.match_capture': "outer='v' incls=False read='v'",
    'Men.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'Men.match_star': "outer=['v'] incls=False read=['v']",
    'Men.star_unpack': "outer=['v'] incls=False read=['v']",
    'Men.try_body': "outer='v' incls=False read='v'",
    'Men.tuple_unpack': "outer='v' incls=False read='v'",
    'Men.type_alias': 'outer=alias:int incls=False read=alias:int',
    'Men.walrus': "outer='v' incls=False read='v'",
    'Men.while_body': "outer='v' incls=False read='v'",
    'Men.with_as': "outer='v' incls=False read='v'",
    'Mnone.assign': "outer=<unbound> incls=True read='v'",
    'Mnone.chain': "outer=<unbound> incls=True read='v'",
    'Mnone.except_as': 'outer=<unbound> incls=False read=NameError',
    'Mnone.except_body': "outer=<unbound> incls=True read='v'",
    'Mnone.for': "outer=<unbound> incls=True read='v'",
    'Mnone.for_unpack': "outer=<unbound> incls=True read='v'",
    'Mnone.from_as': "outer=<unbound> incls=True read='/'",
    'Mnone.from_plain': "outer=<unbound> incls=True read='..'",
    'Mnone.if_body': "outer=<unbound> incls=True read='v'",
    'Mnone.import_as': 'outer=<unbound> incls=True read=mod:string',
    'Mnone.match_capture': "outer=<unbound> incls=True read='v'",
    'Mnone.match_map': "outer=<unbound> incls=True read={'k': 'v'}",
    'Mnone.match_star': "outer=<unbound> incls=True read=['v']",
    'Mnone.star_unpack': "outer=<unbound> incls=True read=['v']",
    'Mnone.try_body': "outer=<unbound> incls=True read='v'",
    'Mnone.tuple_unpack': "outer=<unbound> incls=True read='v'",
    'Mnone.type_alias': 'outer=<unbound> incls=True read=alias:int',
    'Mnone.walrus': "outer=<unbound> incls=True read='v'",
    'Mnone.while_body': "outer=<unbound> incls=True read='v'",
    'Mnone.with_as': "outer=<unbound> incls=True read='v'",
    'Ng.assign': "outer='v' incls=False read='v'",
    'Ng.augassign': "outer='ov' incls=False read='ov'",
    'Ng.chain': "outer='v' incls=False read='v'",
    'Ng.del': 'outer=<unbound> incls=False read=NameError',
    'Ng.except_as': 'outer=<unbound> incls=False read=NameError',
    'Ng.except_body': "outer='v' incls=False read='v'",
    'Ng.for': "outer='v' incls=False read='v'",
    'Ng.for_unpack': "outer='v' incls=False read='v'",
    'Ng.from_as': "outer='/' incls=False read='/'",
    'Ng.from_plain': "outer='.' incls=False read='.'",
    'Ng.if_body': "outer='v' incls=False read='v'",
    'Ng.import_as': 'outer=mod:string incls=False read=mod:string',
    'Ng.match_capture': "outer='v' incls=False read='v'",
    'Ng.match_map': "outer={'k': 'v'} incls=False read={'k': 'v'}",
    'Ng.match_star': "outer=['v'] incls=False read=['v']",
    'Ng.star_unpack': "outer=['v'] incls=False read=['v']",
    'Ng.try_body': "outer='v' incls=False read='v'",
    'Ng.tuple_unpack': "outer='v' incls=False read='v'",
    'Ng.type_alias': 'outer=alias:int incls=False read=alias:int',
    'Ng.walrus': "outer='v' incls=False read='v'",
    'Ng.while_body': "outer='v' incls=False read='v'",
    'Ng.with_as': "outer='v' incls=False read='v'",
    'Read.fn_local': "NameError: name 'read_Fl' is not defined",
    'Read.fn_shadow': "outer='o' r='g'",
    'Read.free': "r='o'",
    'Read.method_shadow': "outer='o' r='g'",
}


# What the SUnit side asserts (ClassBodyGlobalNonlocalStoresTestCase).
DIFFS = sorted(k for k in EXPECTED if r.get(k) != EXPECTED[k])


if __name__ == '__main__':
    import sys
    if '--emit' in sys.argv:
        print('EXPECTED = {')
        for k in sorted(r):
            print('    %r: %r,' % (k, r[k]))
        print('}')
    else:
        bad = 0
        for k in sorted(EXPECTED):
            ok = r.get(k) == EXPECTED[k]
            bad += 0 if ok else 1
            print('%-26s %s %s' % (k, 'OK ' if ok else 'DIFF', r.get(k)))
        print('%d difference(s)' % bad)
