"""The frame of a PEP 649 annotate function is ``__annotate__``.

Reading ``f.__annotations__`` runs ``f.__annotate__``, and CPython names
that frame ``__annotate__`` whatever ``f`` is.  Grail named it after the def
it annotates (``foo``), after the function around that def, or ``<nested>``.
Its annotate function is a two-argument block, built at the def site like a
nested def's, and the traceback's frame walk named it by the line range it
falls in.  test_traceback's test_caret_in_type_annotation renders one of
these (#3069).

Not covered here: a method's annotations on the text arm, where the frames
are lost altogether (see the issue the PR names).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import importlib
import os
import sys
import tempfile
import traceback


def frame_names(f):
    """The traceback's function names below the caller of f."""
    try:
        f()
        return 'no error'
    except NameError as e:
        return [fs.name for fs in traceback.extract_tb(e.__traceback__)][1:]


def in_a_nested_def():
    def foo(a: NESTED_MISSING) -> int:
        return 0
    foo.__annotations__


def at_module_level(a: MODULE_DEF_MISSING) -> int:
    return 0


def a_return_annotation() -> RETURN_MISSING:
    pass


async def an_async_def(a: ASYNC_MISSING):
    pass


class AClassBody:
    y: CLASS_BODY_MISSING


def the_frame_reads_its_own_code():
    def foo(a: sys._getframe().f_code.co_name,
            b: sys._getframe(1).f_code.co_name):
        pass
    return foo.__annotations__


def the_stack_seen_from_an_annotation():
    def foo(a: [fs.name for fs in traceback.extract_stack()][-2:]):
        pass
    return foo.__annotations__


def module_annotations():
    d = tempfile.mkdtemp()
    with open(os.path.join(d, 'annotate_frame_name_mod.py'), 'w') as f:
        f.write('x: MODULE_LEVEL_MISSING\n')
    sys.path.insert(0, d)
    try:
        importlib.invalidate_caches()
        import annotate_frame_name_mod
        return frame_names(lambda: annotate_frame_name_mod.__annotations__)
    finally:
        sys.path.remove(d)


def rendered_frame_line():
    try:
        in_a_nested_def()
    except NameError as e:
        last = traceback.format_tb(e.__traceback__)[-1]
        return last.splitlines()[0].rsplit(', ', 1)[1]


RESULTS = {
    'a nested def': frame_names(in_a_nested_def),
    'a module-level def': frame_names(lambda: at_module_level.__annotations__),
    'a return annotation': frame_names(lambda: a_return_annotation.__annotations__),
    'an async def': frame_names(lambda: an_async_def.__annotations__),
    'a class body': frame_names(lambda: AClassBody.__annotations__),
    'a module': module_annotations(),
    'the frame reads its own code': the_frame_reads_its_own_code(),
    'the stack seen from an annotation': the_stack_seen_from_an_annotation(),
    'the rendered frame line': rendered_frame_line(),
}


EXPECTED = {
    'a nested def': ['in_a_nested_def', '__annotate__'],
    'a module-level def': ['<lambda>', '__annotate__'],
    'a return annotation': ['<lambda>', '__annotate__'],
    'an async def': ['<lambda>', '__annotate__'],
    'a class body': ['<lambda>', '__annotate__'],
    'a module': ['<lambda>', '__annotate__'],
    'the frame reads its own code': {'a': '__annotate__', 'b': 'the_frame_reads_its_own_code'},
    'the stack seen from an annotation': {'a': ['the_stack_seen_from_an_annotation', '__annotate__']},
    'the rendered frame line': 'in __annotate__',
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
