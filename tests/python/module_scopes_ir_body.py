"""The body module_scopes_ir.py imports: module-level statements holding
lambdas, comprehensions, the scope-reading calls, ``type X = ...'' and
``match'' (P4.3c).  Each records what it saw in R; markers name lines."""
import sys
import traceback

R = {}


def frames(tb):
    return [(f.name, f.lineno) for f in traceback.extract_tb(tb)]


# -- the scope-reading calls, ABOVE the defs below (#2166's markers) ---------
R['globals_is_dict'] = globals() is sys.modules[__name__].__dict__
R['locals_is_globals'] = locals() is globals()
R['vars_is_globals'] = vars() is globals()
R['later_def_above'] = ('later_def' in globals(), 'later_def' in dir(),
                        'later_def' in vars(), globals().get('later_def'),
                        'later_def' in locals())
R['dir_sorted'] = dir() == sorted(dir())
R['dir_has'] = ('R' in dir(), 'frames' in dir(), 'sys' in dir())
try:
    eval('later_def')
except NameError as e:
    R['eval_later_def'] = str(e)
seed = 40
R['eval_global'] = eval('seed + 2')
exec('from_exec = seed * 2')
R['exec_binds'] = from_exec
exec('seed = 41')
R['exec_rebinds'] = seed
R['eval_in_globals'] = eval('seed', globals())
try:
    super()
except RuntimeError as e:
    R['super'] = str(e)
try:
    (lambda: super())()
except RuntimeError as e:
    R['lambda_super'] = str(e)

# -- lambdas -----------------------------------------------------------------
k = 1
read_k = lambda: k
k = 2
R['lambda_late_global'] = read_k()
square = lambda x, y=k * 10, *rest, z=3, **kw: (x * x, y, rest, z, sorted(kw))  # @square
k = 100
R['lambda_defaults'] = (square(3), square(2, 1, 9, z=4, q=5))
R['lambda_meta'] = (square.__name__, square.__qualname__, square.__code__.co_firstlineno,
                    square.__module__ == __name__, square.__defaults__)
R['lambda_kwdefaults'] = square.__kwdefaults__
R['lambda_sorted'] = sorted(['bb', 'a', 'ccc'], key=lambda s: -len(s))
adder = lambda a: lambda b: a + b
R['lambda_nested'] = (adder(2)(3), adder(2).__qualname__)
gen_lambda = lambda: (yield 1)
R['lambda_generator'] = list(gen_lambda())
walrus_lambda = lambda v: (w := v + 1) * w
R['lambda_walrus'] = (walrus_lambda(2), 'w' in globals())
R['lambda_frame'] = (lambda: (sys._getframe().f_code.co_name, sys._getframe().f_back.f_code.co_name, sys._getframe().f_lineno))()  # @lambda_frame
R['lambda_frame_multiline'] = (lambda: (sys._getframe().f_code.co_name,
                                        sys._getframe().f_lineno))()  # @lambda_frame_multiline
boom = lambda d: 1 // d  # @boom
try:
    boom(0)  # @boom_call
except ZeroDivisionError as e:
    R['lambda_tb'] = frames(e.__traceback__)
R['lambda_globals'] = (lambda: globals() is sys.modules[__name__].__dict__)()
R['lambda_locals'] = (lambda p, q=2: sorted(locals().items()))(1)
R['lambda_eval'] = (lambda q: eval('q * 2'))(21)
if True:
    in_if = lambda: 'in if'
R['lambda_in_if'] = in_if()
try:
    in_try = lambda: 'in try'
    R['lambda_in_try'] = in_try()
except Exception:
    pass


def header_lambda(a, pred=lambda t: t > 1):  # @header_lambda
    return pred(a)


R['def_header_lambda'] = (header_lambda(1), header_lambda(2))

# -- comprehensions ----------------------------------------------------------
base = [1, 2, 3]
R['comp_list'] = [x * seed for x in base]
R['comp_set'] = {x % 2 for x in base}
R['comp_dict'] = {x: str(x) for x in base if x > 1}
R['comp_nested'] = [(i, j) for i in range(3) for j in range(i) if j]
R['comp_target_leak'] = ('x' in globals(), 'i' in globals(), 'j' in globals())
x = 'module x'
R['comp_shadow'] = ([x for x in 'ab'], x)
R['comp_walrus'] = [last := n * 2 for n in base]
R['comp_walrus_global'] = last
lazy = (v + offset for v in base)
offset = 1000
R['genexp_late_global'] = list(lazy)
R['genexp_first_iter_eager'] = None
try:
    (v for v in undefined_name)  # @genexp_eager
except NameError as e:
    R['genexp_first_iter_eager'] = (str(e), frames(e.__traceback__))
R['comp_locals'] = [sorted(locals()) for p in [1]]
R['comp_eval'] = [eval('p') for p in [7]]
R['comp_eval_global'] = [eval('p + seed') for p in [1]]
R['comp_exec'] = ([exec('cz = p * 2') for p in [5]], 'cz' in globals())
R['comp_dir'] = [dir() for p in [1]]
R['comp_frame'] = [sys._getframe().f_code.co_name for p in [1]]
R['genexp_frame'] = next(sys._getframe().f_code.co_name for p in [1])
try:
    [1 // p for p in [0]]  # @comp_raise
except ZeroDivisionError as e:
    R['comp_tb'] = frames(e.__traceback__)
try:
    list(1 // p for p in [0])  # @genexp_raise
except ZeroDivisionError as e:
    R['genexp_tb'] = frames(e.__traceback__)
R['comp_of_lambdas'] = [f(10) for f in [lambda n, m=m: n + m for m in range(3)]]
total = sum(n for n in range(5))
R['genexp_sum'] = total
if seed:
    R['comp_in_if'] = [c.upper() for c in 'xy']
for outer in range(2):
    R['comp_in_for_%d' % outer] = [outer * c for c in range(2)]

# -- type X = ... ------------------------------------------------------------
type Alias = list[LaterClass]
R['alias'] = (Alias.__name__, type(Alias).__name__, Alias.__module__ == __name__)


class LaterClass:
    pass


R['alias_value'] = Alias.__value__ == list[LaterClass]
type Lazy = undefined_for_ever
try:
    Lazy.__value__
except NameError as e:
    R['alias_lazy'] = str(e)
try:
    type InTry = int | str
    R['alias_in_try'] = InTry.__value__ == int | str
except Exception:
    pass

# -- match -------------------------------------------------------------------
point = (3, 4)
match point:
    case (0, 0):
        R['match'] = 'origin'
    case (px, py) if px < py:
        R['match'] = ('below', px, py)
    case _:
        R['match'] = 'other'
R['match_globals'] = (globals().get('px'), globals().get('py'))
match {'kind': 'pt', 'x': 1, 'extra': 2}:
    case {'kind': 'pt', 'x': mx, **mrest}:
        R['match_mapping'] = (mx, mrest)
match 5:
    case 1 | 2:
        R['match_or'] = 'small'
    case int(big) if big > 4:
        R['match_or'] = ('big', big)
match [1, 2, 3]:
    case [first, *middle_rest]:
        R['match_star'] = (first, middle_rest)
match (1, 'no'):
    case (partial_a, 2):
        pass
    case _:
        R['match_partial'] = 'partial_a' in globals()
match 'go':
    case 'go':
        def in_case():
            return 'def in case'
        R['match_def'] = in_case()
match 7:
    case seven:
        R['match_capture_all'] = seven

# -- defs below the scope-reading calls --------------------------------------


def later_def():
    return 'later'


R['later_def_below'] = ('later_def' in globals(), 'later_def' in dir(), later_def())

# -- uncaught: the importer reads these (load_raising) ------------------------
probe = getattr(sys, '_grail_ir_scope_probe', None)
if probe == 'lambda':
    fail = lambda: {}['lambda key']  # @raise_lambda
    fail()  # @call_lambda
elif probe == 'comp':
    [{}[c] for c in ['comp key']]  # @raise_comp
elif probe == 'genexp':
    list({}[c] for c in ['genexp key'])  # @raise_genexp
elif probe == 'match':
    match probe:
        case 'match':
            raise LookupError('from match')  # @raise_match
