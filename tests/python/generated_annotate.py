"""Fixture: the ``__annotate__`` function the compiler generates for a
function, a class and a module is CPython 3.14's.

CPython's (Python/codegen.c, codegen_setup_annotations_scope) is named
``__annotate__``, qualified by its owner, takes ``(format, /)``, and opens with
``if format > VALUE_WITH_FAKE_GLOBALS: raise NotImplementedError`` -- so it
answers VALUE and refuses FORWARDREF and STRING, which annotationlib then
computes itself.  test_type_annotations' test_generated_annotate and
test_module call it directly and check all of that.

Grail's was a ``<closure>`` with signature ``()`` that answered FORWARDREF and
STRING itself, and accepted any arguments.  It still can answer them -- Grail
has no code object to re-run under fake globals, so annotationlib asks it
privately -- which the last checks cover: annotationlib, a hand-written
annotate function and functools.singledispatch still get what CPython gives.

The defs and the class are built inside a function, as the CPython test
builds them inside a test method; the module's comes from exec(), as the
test's run_code does.  Every value here is CPython 3.14's.
"""

import annotationlib
import functools
import inspect

Format = annotationlib.Format


def outcome(thunk):
    """The call's dict, with classes by name, or its exception."""
    try:
        got = thunk()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)
    if isinstance(got, dict):
        return {k: (v.__name__ if isinstance(v, type) else v) for k, v in got.items()}
    return got


def build():
    def func(x: int):
        pass

    class X:
        x: int

    ns = {}
    exec('x: int', ns)
    return func.__annotate__, X.__annotate__, ns['__annotate__']


ANNOTATES = build()


# The other places an annotate function is generated, each its own emit path:
# a module-level def, a method, a static method, a nested class and its method,
# and a method of a class built inside a function.
def top(x: int) -> int:
    pass


class C:
    def meth(self, y: str):
        pass

    @staticmethod
    def st(z: float):
        pass

    class Inner:
        w: int

        def im(self, v: bytes):
            pass


def local_class():
    class L:
        def m(self, a: int):
            pass
    return L

r = {}

r['names'] = [(a.__name__, a.__qualname__) for a in ANNOTATES]
r['signatures'] = [str(inspect.signature(a)) for a in ANNOTATES]
r['formats'] = [[outcome(lambda: a(fmt)) for fmt in
                 (Format.VALUE, Format.VALUE_WITH_FAKE_GLOBALS, Format.FORWARDREF,
                  Format.STRING, 0, True)]
                for a in ANNOTATES]
r['a_format_that_does_not_compare'] = [outcome(lambda: a(None)) for a in ANNOTATES]
r['bound_like_format_slash'] = [
    [outcome(call) for call in (lambda: a(), lambda: a(1, 2), lambda: a(format=1),
                                lambda: a(1, x=2))]
    for a in ANNOTATES]

r['every_place_one_is_generated'] = [
    [a.__qualname__, str(inspect.signature(a)), outcome(lambda: a(1)), outcome(lambda: a(3))]
    for a in (top.__annotate__, C.meth.__annotate__, C().meth.__annotate__,
              C.st.__annotate__, C.Inner.__annotate__, C.Inner.im.__annotate__,
              local_class().m.__annotate__)]


def module_annotate_defers():
    # test_type_annotations.test_module, step by step.
    ns = {}
    exec('x: undefined = 1', ns)
    anno = ns['__annotate__']
    steps = [outcome(lambda: anno(3)), outcome(lambda: anno(1))]
    ns['undefined'] = 1
    steps.append(outcome(lambda: anno(1)))
    return steps


r['module_annotate_defers'] = module_annotate_defers()


def future_annotate():
    ns = {}
    exec('from __future__ import annotations\ndef f(x: int) -> str: pass', ns)
    a = ns['f'].__annotate__
    return [a.__name__, [outcome(lambda: a(fmt)) for fmt in (1, 2, 3, 4)]]


r['future_annotate_refuses_too'] = future_annotate()


def annotationlib_still_answers():
    def g(a: undefined, b: int) -> 'str':
        pass
    strings = annotationlib.get_annotations(g, format=Format.STRING)
    refs = annotationlib.get_annotations(g, format=Format.FORWARDREF)
    return [strings, [type(refs['a']).__name__, refs['a'].__forward_arg__,
                      refs['b'].__name__, refs['return']]]


r['annotationlib_still_answers'] = annotationlib_still_answers()


def hand_written_gets_the_format():
    seen = []

    class H:
        def __annotate__(format):
            seen.append(int(format))
            if format == Format.VALUE:
                return {'q': int}
            raise NotImplementedError
    got = annotationlib.call_annotate_function(H.__annotate__, Format.FORWARDREF)
    return [seen[0], outcome(lambda: got)]


r['hand_written_gets_the_format'] = hand_written_gets_the_format()


def singledispatch_reads_the_annotation():
    @functools.singledispatch
    def sd(arg):
        return 'base'

    @sd.register
    def _(arg: int):
        return 'int'
    return [sd(1), sd('x')]


r['singledispatch_reads_the_annotation'] = singledispatch_reads_the_annotation()


EXPECTED = {
    'names': [('__annotate__', 'build.<locals>.func.__annotate__'),
              ('__annotate__', 'build.<locals>.X.__annotate__'),
              ('__annotate__', '__annotate__')],
    'signatures': ['(format, /)', '(format, /)', '(format, /)'],
    'formats': [[{'x': 'int'}, {'x': 'int'}, 'NotImplementedError: ',
                 'NotImplementedError: ', {'x': 'int'}, {'x': 'int'}]] * 3,
    'a_format_that_does_not_compare': [
        "TypeError: '>' not supported between instances of 'NoneType' and 'int'"] * 3,
    'bound_like_format_slash': [
        ["TypeError: build.<locals>.func.__annotate__() missing 1 required positional argument: 'format'",
         'TypeError: build.<locals>.func.__annotate__() takes 1 positional argument but 2 were given',
         "TypeError: build.<locals>.func.__annotate__() got some positional-only arguments passed as keyword arguments: 'format'",
         "TypeError: build.<locals>.func.__annotate__() got an unexpected keyword argument 'x'"],
        ["TypeError: build.<locals>.X.__annotate__() missing 1 required positional argument: 'format'",
         'TypeError: build.<locals>.X.__annotate__() takes 1 positional argument but 2 were given',
         "TypeError: build.<locals>.X.__annotate__() got some positional-only arguments passed as keyword arguments: 'format'",
         "TypeError: build.<locals>.X.__annotate__() got an unexpected keyword argument 'x'"],
        ["TypeError: __annotate__() missing 1 required positional argument: 'format'",
         'TypeError: __annotate__() takes 1 positional argument but 2 were given',
         "TypeError: __annotate__() got some positional-only arguments passed as keyword arguments: 'format'",
         "TypeError: __annotate__() got an unexpected keyword argument 'x'"]],
    'every_place_one_is_generated': [
        ['top.__annotate__', '(format, /)', {'x': 'int', 'return': 'int'}, 'NotImplementedError: '],
        ['C.meth.__annotate__', '(format, /)', {'y': 'str'}, 'NotImplementedError: '],
        ['C.meth.__annotate__', '(format, /)', {'y': 'str'}, 'NotImplementedError: '],
        ['C.st.__annotate__', '(format, /)', {'z': 'float'}, 'NotImplementedError: '],
        ['C.Inner.__annotate__', '(format, /)', {'w': 'int'}, 'NotImplementedError: '],
        ['C.Inner.im.__annotate__', '(format, /)', {'v': 'bytes'}, 'NotImplementedError: '],
        ['local_class.<locals>.L.m.__annotate__', '(format, /)', {'a': 'int'}, 'NotImplementedError: ']],
    'module_annotate_defers': ['NotImplementedError: ',
                               "NameError: name 'undefined' is not defined",
                               {'x': 1}],
    'future_annotate_refuses_too': ['__annotate__', [
        {'x': 'int', 'return': 'str'}, {'x': 'int', 'return': 'str'},
        'NotImplementedError: ', 'NotImplementedError: ']],
    'annotationlib_still_answers': [{'a': 'undefined', 'b': 'int', 'return': 'str'},
                                    ['ForwardRef', 'undefined', 'int', 'str']],
    'hand_written_gets_the_format': [3, {'q': 'int'}],
    'singledispatch_reads_the_annotation': ['int', 'base'],
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-42s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
