"""Fixture: locals(), f_locals and a bare eval/exec know a local by the name
the program wrote (#3087, #3143).

Grail spells some Python names differently in Smalltalk: ``_'' is
``___unused___'' (``___unusedN___'' for a later ``def _''), and ``self'',
``super'', ``true'', ``false'', ``nil'' and ``thisContext'' travel as
``___self___'' and so on wherever they are not a method's receiver.  Those
spellings look like Grail's own ``___x___'' temps, so ``locals()'' keyed ``_''
as ``___unused___'' and a frame's ``f_locals'' left all of them out.

The checks cover functions, methods, generators, coroutines, comprehensions
and lambdas, free variables, the traceback's frame, writes through a
generator's f_locals, and a bare eval or exec reading and writing such a name
(the bare call is seeded from the same snapshot locals() answers).

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import sys

RESULTS = {}


def items(mapping):
    return sorted(dict(mapping).items())


def check(label, fn):
    try:
        RESULTS[label] = fn()
    except Exception as e:
        RESULTS[label] = '%s: %s' % (type(e).__name__, e)


# -- locals() in a function -------------------------------------------------

def param_underscore(_):
    return items(locals())


def loop_underscore():
    for _ in range(1):
        pass
    return items(locals())


def reserved_params(self, _):
    return items(locals())


def reserved_body_locals():
    self = 3
    super = 4
    _ = 5
    return items(locals())


def reserved_not_yet_bound():
    r = sorted(locals())
    self = 1
    _ = 2
    return r


def deleted_underscore(_):
    del _
    return sorted(locals()), sorted(sys._getframe().f_locals)


def keyword_only(*, _=3, self=4):
    return items(locals())


def star_underscore(*_):
    return items(locals())


def pseudo_variable_params(true, false, nil):
    return items(locals()), items(sys._getframe().f_locals)


def two_underscore_defs():
    def _():
        return 1
    first = sys._getframe().f_locals['_']()

    def _():
        return 2
    return first, sys._getframe().f_locals['_'](), _(), locals()['_']()


check('locals(): a parameter _', lambda: param_underscore(5))
check('locals(): a loop target _', loop_underscore)
check('locals(): self and _ in a module function', lambda: reserved_params(7, 8))
check('locals(): self, super and _ as body locals', reserved_body_locals)
check('locals(): reserved locals not bound yet', reserved_not_yet_bound)
check('locals() and f_locals after del _', lambda: deleted_underscore(1))
check('locals(): keyword-only _ and self', keyword_only)
check('locals(): *_', lambda: star_underscore(1, 2))
check('locals() and f_locals: true, false, nil', lambda: pseudo_variable_params(1, 2, 3))
check('two def _ in one function', two_underscore_defs)


# -- f_locals of a live frame -----------------------------------------------

def frame_locals(_, self, a):
    return items(sys._getframe().f_locals)


def frame_body_locals():
    self = 3
    _ = 5
    return items(sys._getframe().f_locals)


check('f_locals: _ and self parameters', lambda: frame_locals(1, 2, 3))
check('f_locals: self and _ as body locals', frame_body_locals)


def traceback_frame(_, self):
    try:
        1 / 0
    except ZeroDivisionError as e:
        return sorted(e.__traceback__.tb_frame.f_locals)


check('a traceback frame lists _ and self', lambda: traceback_frame(1, 2))


# -- methods ----------------------------------------------------------------

class C:
    def m(self, _):
        return sorted(locals())

    def mf(self, _):
        return sorted(sys._getframe().f_locals)

    def me(self, _):
        return eval('(type(self).__name__, _)')

    def mx(self, _):
        exec('r = (type(self).__name__, _)')
        return 'r' in locals()

    def rebinds(self):
        self = 5
        return items(locals())

    def reserved_local(self):
        thisContext = 3
        return sorted(locals()), thisContext

    @classmethod
    def cm(cls, _):
        return sorted(locals())


check('method: locals()', lambda: C().m(9))
check('method: f_locals', lambda: C().mf(9))
check('method: bare eval reads self and _', lambda: C().me(9))
check('method: bare exec leaves locals() alone', lambda: C().mx(9))
check('method: rebinding self', lambda: C().rebinds())
check('method: thisContext as a local', lambda: C().reserved_local())
check('classmethod: locals()', lambda: C.cm(1))


# -- generators and coroutines ----------------------------------------------

def gen(_, self):
    yield _, self
    yield _, self


def gen_frame_locals():
    g = gen(1, 2)
    next(g)
    return items(g.gi_frame.f_locals)


def gen_locals(_, self):
    yield items(locals())


def gen_frame_write():
    g = gen(1, 2)
    next(g)
    g.gi_frame.f_locals['_'] = 9
    g.gi_frame.f_locals['self'] = 8
    return next(g)


async def coro(_):
    return items(locals())


def run_coro():
    c = coro(4)
    try:
        c.send(None)
    except StopIteration as e:
        return e.value


check('generator: gi_frame.f_locals', gen_frame_locals)
check('generator: locals()', lambda: next(gen_locals(1, 2)))
check('generator: a write through gi_frame.f_locals', gen_frame_write)
check('coroutine: locals()', run_coro)


# -- bare eval and exec -----------------------------------------------------

def eval_underscore(_):
    return eval('_ * 2')


def eval_reserved(self, _):
    return eval('(self, _)')


def exec_writes_underscore(_):
    exec('_ = 10; y = _ + 1')
    return items(locals())


def exec_writes_self(self):
    exec('self = 99')
    return items(locals())


def eval_locals(_):
    return items(eval('locals()'))


def exec_into_locals_dict(_):
    d = locals()
    exec('_ = _ + 1', globals(), d)
    return d['_']


check('bare eval reads _', lambda: eval_underscore(4))
check('bare eval reads self and _', lambda: eval_reserved(1, 2))
check('bare exec binds _ in its snapshot only', lambda: exec_writes_underscore(1))
check('bare exec binds self in its snapshot only', lambda: exec_writes_self(1))
check('locals() inside a bare eval', lambda: eval_locals(3))
check('exec into a locals() dict reads and writes _', lambda: exec_into_locals_dict(1))


# -- comprehensions ---------------------------------------------------------

def comp_in_function(_):
    return [sorted(locals()) for x in range(1)]


def comp_target_underscore():
    return [items(locals()) for _ in range(2, 3)]


def comp_shadows_param(_):
    return [items(locals()) for _ in range(5, 6)], _


def comp_eval_target():
    return [eval('_ + 1') for _ in range(1, 2)]


def comp_tuple_target():
    return [sorted(locals()) for _, x in [(1, 2)]]


def dict_comp_target():
    return {_: sorted(locals()) for _ in 'a'}


class K:
    r = [sorted(locals()) for _ in range(1)]


check('comprehension in a function with a parameter _', lambda: comp_in_function(1))
check('comprehension target _', comp_target_underscore)
check('comprehension target _ shadows a parameter _', lambda: comp_shadows_param(1))
check('bare eval reads a comprehension target _', comp_eval_target)
check('comprehension tuple target with _', comp_tuple_target)
check('dict comprehension target _', dict_comp_target)
check('class-body comprehension target _', lambda: K.r)


# -- lambdas and free variables ---------------------------------------------

lam_locals = lambda _: items(locals())
lam_eval = lambda _, self: eval('(_, self)')
lam_frame = lambda _: items(sys._getframe().f_locals)
lam_comp = lambda: [sorted(locals()) for _ in range(1)]


def lam_walrus():
    f = lambda: [(_ := 3), sorted(locals())]
    return f()


def free_underscore(_):
    def inner():
        return items(locals()), _
    return inner()


def free_reserved(self, _):
    def inner():
        return items(locals()), self, _
    return inner()


def free_reserved_frame(self):
    def inner():
        return self, items(sys._getframe().f_locals)
    return inner()


check('lambda: locals()', lambda: lam_locals(3))
check('lambda: bare eval', lambda: lam_eval(3, 4))
check('lambda: f_locals', lambda: lam_frame(3))
check('lambda: comprehension target _', lam_comp)
check('lambda: walrus _', lam_walrus)
check('free variable _', lambda: free_underscore(5))
check('free variables self and _', lambda: free_reserved(1, 2))
check('free variable self in f_locals', lambda: free_reserved_frame(5))


# -- dir() and vars() -------------------------------------------------------

def dir_names(_, self):
    return dir()


def vars_names(_, self):
    return sorted(vars())


check('dir()', lambda: dir_names(1, 2))
check('vars()', lambda: vars_names(1, 2))


EXPECTED = {
    'locals(): a parameter _': [('_', 5)],
    'locals(): a loop target _': [('_', 0)],
    'locals(): self and _ in a module function': [('_', 8), ('self', 7)],
    'locals(): self, super and _ as body locals': [('_', 5), ('self', 3), ('super', 4)],
    'locals(): reserved locals not bound yet': [],
    'locals() and f_locals after del _': ([], []),
    'locals(): keyword-only _ and self': [('_', 3), ('self', 4)],
    'locals(): *_': [('_', (1, 2))],
    'locals() and f_locals: true, false, nil': (
        [('false', 2), ('nil', 3), ('true', 1)], [('false', 2), ('nil', 3), ('true', 1)]),
    'two def _ in one function': (1, 2, 2, 2),
    'f_locals: _ and self parameters': [('_', 1), ('a', 3), ('self', 2)],
    'f_locals: self and _ as body locals': [('_', 5), ('self', 3)],
    'a traceback frame lists _ and self': ['_', 'e', 'self'],
    'method: locals()': ['_', 'self'],
    'method: f_locals': ['_', 'self'],
    'method: bare eval reads self and _': ('C', 9),
    'method: bare exec leaves locals() alone': False,
    'method: rebinding self': [('self', 5)],
    'method: thisContext as a local': (['self', 'thisContext'], 3),
    'classmethod: locals()': ['_', 'cls'],
    'generator: gi_frame.f_locals': [('_', 1), ('self', 2)],
    'generator: locals()': [('_', 1), ('self', 2)],
    'generator: a write through gi_frame.f_locals': (9, 8),
    'coroutine: locals()': [('_', 4)],
    'bare eval reads _': 8,
    'bare eval reads self and _': (1, 2),
    'bare exec binds _ in its snapshot only': [('_', 1)],
    'bare exec binds self in its snapshot only': [('self', 1)],
    'locals() inside a bare eval': [('_', 3)],
    'exec into a locals() dict reads and writes _': 2,
    'comprehension in a function with a parameter _': [['_', 'x']],
    'comprehension target _': [[('_', 2)]],
    'comprehension target _ shadows a parameter _': ([[('_', 5)]], 1),
    'bare eval reads a comprehension target _': [2],
    'comprehension tuple target with _': [['_', 'x']],
    'dict comprehension target _': {'a': ['_']},
    'class-body comprehension target _': [['_']],
    'lambda: locals()': [('_', 3)],
    'lambda: bare eval': (3, 4),
    'lambda: f_locals': [('_', 3)],
    'lambda: comprehension target _': [['_']],
    'lambda: walrus _': [3, ['_']],
    'free variable _': ([('_', 5)], 5),
    'free variables self and _': ([('_', 2), ('self', 1)], 1, 2),
    'free variable self in f_locals': (5, [('self', 5)]),
    'dir()': ['_', 'self'],
    'vars()': ['_', 'self'],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
