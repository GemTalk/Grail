"""Fixture: PEP 695 generic class statements (``class C[T]: ...'') and generic
type aliases at module level.  Plan step P4.4e.

The parser rewrites ``@deco class C[T](B): body'' into the annotation scope
CPython builds -- a scope function holding T and the class, then ``C =
deco(___generic_parameters_of_C___())'' and a del (PythonParser >>
___rewriteTypeParamStatement___).  The class is a class inside a function,
built through IR as any method-local class is (P3); the scope function is a
top-level def (P4.3a).  P4.4e builds the assignment and the del through IR
too, where they were kept on text (``msr:typeParams'').

module_pep695_classes_ir_body.py holds the shapes; the two raise modules raise
at import.  Every check is CPython 3.14's answer:

  * name, qualname, module, ``__type_params__'', ``__orig_bases__'' and the
    implicit Generic base; a subclass of ``C[int]''; no scope function or
    parameter left in the module's globals;
  * bounds, constraints, defaults, TypeVarTuple and ParamSpec; a default that
    names an earlier parameter; bounds evaluated lazily, on first read, and a
    bound naming a class defined later;
  * T from the class body, a method and a lambda in it; module globals read
    and stored from the body; a private parameter (``__T''); annotations; a
    nested class; a generic method;
  * zero-argument super() and ``__class__'', with the receiver check, and
    with the name rebound later;
  * decorators made first and applied bottom-up, from ``<module>'' at the
    decorator's line; a decorator returning a wrapper class;
  * the class body's frame and its callers, at the top of the module, in an
    ``if'' and in a function; NamedTuple, Protocol, a metaclass
    with class keywords, a dataclass; generic type aliases;
  * tracebacks out of the class body, a decorator and a base -- at the top of
    the module and in an ``if''.

The scope function's frame is called ``<generic parameters of C>'' in
CPython.  Grail calls it ``___generic_parameters_of_C___'', on every arm; the
traceback checks name it SCOPE, and KNOWN holds the name itself.

KNOWN holds CPython's answer where Grail does not give it yet, on every arm,
kept out of DISAGREEMENTS:

  * ``scope_frame_name'': see above;
  * ``self_base'': ``class C[T](C)'' reads the EARLIER C, since CPython's
    annotation scope does not bind the class's name; Grail's scope function
    binds it, and its base read raises UnboundLocalError;
  * ``lazy_bound_frames'': CPython evaluates a lazy bound in a frame named
    for the parameter (``T''); Grail's runs inside the TypeVar's machinery.

Checked by ModuleClassesIRTestCase.  The text arm runs the class body in the
scope function's frame (decision D3 of the P4.4 design): the test lists what
it answers there.
"""
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
BODY = 'module_pep695_classes_ir_body'
RAISE = 'module_pep695_classes_ir_raise'
RAISE_TOP = 'module_pep695_classes_ir_raise_top'


def marker_line(name, module):
    with open(os.path.join(HERE, module + '.py')) as f:
        for n, text in enumerate(f, 1):
            if text.rstrip().endswith('# @' + name):
                return n
    raise LookupError(name)


def load(name):
    sys.modules.pop(name, None)
    return __import__(name)


SCOPE_NAMES = []


def frame_name(name):
    if name.startswith('<generic parameters of '):
        SCOPE_NAMES.append('<generic parameters of C>')
        return 'SCOPE'
    if name.startswith('___generic_parameters_of_'):
        SCOPE_NAMES.append('___generic_parameters_of_C___')
        return 'SCOPE'
    return name


def frames_of(e, module):
    return [(frame_name(fs.name), fs.lineno) for fs in traceback.extract_tb(e.__traceback__)
            if os.path.basename(fs.filename) == module + '.py']


def raise_frames(what):
    os.environ['GRAIL_PEP695_FIXTURE_RAISE'] = what
    try:
        load(RAISE)
    except Exception as e:
        return (type(e).__name__, str(e), frames_of(e, RAISE))
    finally:
        os.environ.pop('GRAIL_PEP695_FIXTURE_RAISE', None)
        sys.modules.pop(RAISE, None)
    return None


def raise_top():
    try:
        load(RAISE_TOP)
    except Exception as e:
        return (type(e).__name__, frames_of(e, RAISE_TOP))
    finally:
        sys.modules.pop(RAISE_TOP, None)
    return None


def bl(name):
    return marker_line(name, BODY)


def rl(name):
    return marker_line(name, RAISE)


def tl(name):
    return marker_line(name, RAISE_TOP)


m = load(BODY)
R = dict(m.R)
R['body_frames'] = [(frame_name(n), line) for n, line in R['body_frames']]
R['in_if_frames'] = ([frame_name(n) for n in R['in_if_frames'][0]], R['in_if_frames'][1])
R['method_local_frames'] = ([frame_name(n) for n in R['method_local_frames'][0]],
                            R['method_local_frames'][1])
R['raise_body'] = raise_frames('body')
R['raise_decorator'] = raise_frames('decorator')
R['raise_base'] = raise_frames('base')
R['raise_top'] = raise_top()
R['self_base'] = raise_frames('self_base')
R['scope_frame_name'] = sorted(set(SCOPE_NAMES))


def lazy_bound_frames():
    def boom():
        raise KeyError('bound')

    ns = {'boom': boom}
    exec('class Z[T: boom()]:\n    pass\n', ns)
    try:
        ns['Z'].__type_params__[0].__bound__
    except KeyError as e:
        return [fs.name for fs in traceback.extract_tb(e.__traceback__)][1:]


R['lazy_bound_frames'] = lazy_bound_frames()


def lazy_bound_not_scope():
    # The lambda the parser makes of a lazy bound is stamped on the class's
    # line, inside the scope function: its frame is not named for the scope
    # (CPython names it for the parameter; see lazy_bound_frames).
    def boom():
        raise KeyError('bound')

    class Local[T: boom()]:
        pass
    try:
        Local.__type_params__[0].__bound__
    except KeyError as e:
        names = [fs.name for fs in traceback.extract_tb(e.__traceback__)]
    return [n for n in names
            if n.startswith('<generic parameters of ') or n.startswith('___generic_parameters_of_')]


R['lazy_bound_not_scope'] = lazy_bound_not_scope()

EXPECTED = {
    'plain': ('Plain', 'Plain', BODY, ['T'], ['typing.Generic[T]'], ['Generic'], True, 3,
              'Plain.get', BODY),
    'subclass': (['%s.Plain[int]' % BODY], (), ()),
    'names_after': ([], False),
    'kinds': (['TypeVar', 'TypeVar', 'TypeVarTuple'], True, (str, bytes), True, False,
              'ParamSpec', [int], 'list[T]'),
    'lazy': ([], True, ['bound']),
    'lazy_forward': True,
    'lazy_bound_not_scope': [],
    'resolution': (True, True, True, 'module_gx', True, 'Res.n'),
    'global_store': 'stored',
    'mangled': ('__T', True),
    'annotations': [('x', 'T'), ('y', 'list[T]')],
    'nested': ('Outer.Inner', True),
    'generic_method': (['U'], 4, 'WithGenericMethod.m'),
    'super': ('Sup>Base', True,
              ('TypeError', 'super(type, obj): obj (instance of Stranger) is not an instance '
                            'or subtype of type (Sup).')),
    'rebound_later': ('Later>Base', True),
    'decorated': (['make outer', 'make inner', 'body', 'apply inner', 'apply outer'],
                  'innerouter', 'T'),
    'decorated_wrapper': ('W', 'Wrapped', 'Wrapped>Base', True),
    'decorator_frame': ('<module>', bl('where_deco')),
    'body_frames': [('FrameProbe', bl('frame_probe_body')), ('SCOPE', bl('frame_probe')),
                    ('<module>', bl('frame_probe'))],
    'in_if_frames': (['InIf', 'SCOPE', '<module>'], 'InIf'),
    'method_local_frames': (['Local', 'SCOPE', 'local_frames'], 'local_frames.<locals>.Local'),
    'namedtuple': (1, ['NamedTuple', 'Generic']),
    'protocol': (["<class 'typing.Protocol'>", 'typing.Generic[T]'], True),
    'metaclass': ('Meta', {'flag': 1}, ['typing.Generic[T]']),
    'dataclass': ('DC(x=1)', True),
    'alias': ('TypeAliasType', 'Alias', ['T'], 'list[T]', 'Pair[str, int]', True, BODY),
    'raise_body': ('KeyError', "'body'", [('<module>', rl('body_class')), ('SCOPE', rl('body_class')),
                                          ('InBody', rl('body_raise'))]),
    'raise_decorator': ('ValueError', 'decorator', [('<module>', rl('deco_line')),
                                                    ('bad', rl('deco_raise'))]),
    'raise_base': ('KeyError', "'base'", [('<module>', rl('base_class')), ('SCOPE', rl('base_call')),
                                          ('bad_base', rl('base_raise'))]),
    'raise_top': ('KeyError', [('<module>', tl('top_class')), ('SCOPE', tl('top_class')),
                               ('TopRaises', tl('top_body_call')), ('helper', tl('top_helper_raise'))]),
}

KNOWN = {
    'scope_frame_name': ['<generic parameters of C>'],
    'self_base': ('LookupError', 'S2>S1', [('<module>', rl('self_raise'))]),
    'lazy_bound_frames': ['T', 'boom'],
}
KNOWN_DISAGREEING = sorted(k for k in KNOWN if R.get(k, '<missing>') != KNOWN[k])

DISAGREEMENTS = sorted(k for k in EXPECTED if R.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS,
    sorted(R) == sorted(list(EXPECTED) + list(KNOWN)))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = R.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    for key in KNOWN:
        actual = R.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == KNOWN[key] else 'KNOWN', key, actual))
    print(SUMMARY)
