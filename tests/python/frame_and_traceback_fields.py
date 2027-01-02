"""The fields of a frame and of a traceback: read off the type, read off an
instance, stored and deleted (#3278).

CPython has a getset or member descriptor for each. Grail raised AttributeError
for most of them off the type, let Python code overwrite the read-only ones, and
a frame had no f_generator, f_lasti, f_trace, f_trace_lines or f_trace_opcodes.
Grail has no ``f_builtins``.
"""
import asyncio
import inspect
import sys

r = {}


def outcome(f, *args):
    try:
        return f(*args)
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


try:
    1 / 0
except ZeroDivisionError as e:
    tb = e.__traceback__
frame = tb.tb_frame
Frame, Traceback = type(frame), type(tb)
FRAME = ['f_back', 'f_code', 'f_generator', 'f_globals', 'f_lasti', 'f_lineno', 'f_locals',
         'f_trace', 'f_trace_lines', 'f_trace_opcodes']
TRACEBACK = ['tb_frame', 'tb_lasti', 'tb_lineno', 'tb_next']

for cls, names, obj in ((Frame, FRAME, frame), (Traceback, TRACEBACK, tb)):
    for name in names:
        d = getattr(cls, name)
        r[name + '_descriptor'] = [repr(d), type(d).__name__, d.__doc__, d.__name__,
                                   d.__objclass__ is cls, vars(cls)[name] is d,
                                   inspect.isgetsetdescriptor(d), inspect.ismemberdescriptor(d)]
    r[cls.__name__ + '_by_descriptor'] = [
        name for name in names if name not in ('f_locals', 'f_lineno', 'f_lasti')
        and getattr(cls, name).__get__(obj) is not getattr(obj, name)
        and getattr(cls, name).__get__(obj) != getattr(obj, name)]
    r[cls.__name__ + '_data_descriptors'] = [
        a.name for a in inspect.classify_class_attrs(cls) if a.kind == 'data' and a.name in names]
    r[cls.__name__ + '_dir'] = [name for name in names if name not in dir(cls) or name not in dir(obj)]
    r[cls.__name__ + '_set'] = [outcome(setattr, obj, name, 'x') for name in names]
    r[cls.__name__ + '_delete'] = [outcome(delattr, obj, name) for name in names]

r['values'] = [frame.f_code.co_name, type(frame.f_lasti), type(tb.tb_lasti), tb.tb_frame is frame,
               tb.tb_next, frame.f_generator].__repr__()


def trace_fields():
    f = sys._getframe()
    out = [f.f_trace, f.f_trace_lines, f.f_trace_opcodes]
    f.f_trace = len
    f.f_trace_lines = False
    f.f_trace_opcodes = True
    f = sys._getframe()
    out += [f.f_trace is len, f.f_trace_lines, f.f_trace_opcodes]
    del f.f_trace
    return out + [f.f_trace, outcome(setattr, f, 'f_trace_lines', 1),
                  outcome(setattr, f, 'f_lineno', 1)]


r['trace_fields'] = trace_fields()


def gen():
    yield sys._getframe()
    yield sys._getframe().f_generator


async def coro():
    return sys._getframe().f_generator


async def agen():
    yield sys._getframe().f_generator


def plain():
    return sys._getframe().f_generator


def below():
    return sys._getframe(1).f_generator, sys._getframe().f_generator


def calls():
    yield below()


def nested():
    def inner():
        yield sys._getframe().f_generator
    g = inner()
    return next(g) is g


g = gen()
f = next(g)
r['generator'] = [f.f_generator is g, g.gi_frame.f_generator is g, next(g) is g, plain()]
g = calls()
mine, called = next(g)
r['generator_of_the_caller'] = [mine is g, called]
r['nested_generator'] = nested()
g = (sys._getframe().f_generator for _ in (1,))
r['generator_expression'] = next(g) is g
c = coro()
try:
    c.send(None)
except StopIteration as e:
    r['coroutine'] = e.value is c


async def over_agen():
    a = agen()
    async for x in a:
        return x is a


r['async_generator'] = asyncio.run(over_agen())


def chain():
    """Re-linking a traceback still works."""
    def fail(n):
        if n:
            fail(n - 1)
        raise ValueError
    try:
        fail(2)
    except ValueError as e:
        first = e.__traceback__
    second = first.tb_next
    first.tb_next = second.tb_next
    out = [first.tb_next is second.tb_next]
    Traceback.tb_next.__set__(first, None)
    return out + [first.tb_next, outcome(setattr, second, 'tb_next', second),
                  outcome(setattr, second, 'tb_next', 1)]


r['tb_next'] = chain()

EXPECTED = {
    'f_back_descriptor': ["<attribute 'f_back' of 'frame' objects>", 'getset_descriptor', None, 'f_back', True, True, True, False],
    'f_code_descriptor': ["<attribute 'f_code' of 'frame' objects>", 'getset_descriptor', 'Return the code object being executed in this frame.', 'f_code', True, True, True, False],
    'f_generator_descriptor': ["<attribute 'f_generator' of 'frame' objects>", 'getset_descriptor', 'Return the generator or coroutine associated with this frame, or None.', 'f_generator', True, True, True, False],
    'f_globals_descriptor': ["<attribute 'f_globals' of 'frame' objects>", 'getset_descriptor', 'Return the global variables in the frame.', 'f_globals', True, True, True, False],
    'f_lasti_descriptor': ["<attribute 'f_lasti' of 'frame' objects>", 'getset_descriptor', 'Return the index of the last attempted instruction in the frame.', 'f_lasti', True, True, True, False],
    'f_lineno_descriptor': ["<attribute 'f_lineno' of 'frame' objects>", 'getset_descriptor', 'Return the current line number in the frame.', 'f_lineno', True, True, True, False],
    'f_locals_descriptor': ["<attribute 'f_locals' of 'frame' objects>", 'getset_descriptor', 'Return the mapping used by the frame to look up local variables.', 'f_locals', True, True, True, False],
    'f_trace_descriptor': ["<attribute 'f_trace' of 'frame' objects>", 'getset_descriptor', 'Return the trace function for this frame, or None if no trace function is set.', 'f_trace', True, True, True, False],
    'f_trace_lines_descriptor': ["<member 'f_trace_lines' of 'frame' objects>", 'member_descriptor', None, 'f_trace_lines', True, True, False, True],
    'f_trace_opcodes_descriptor': ["<attribute 'f_trace_opcodes' of 'frame' objects>", 'getset_descriptor', 'Return True if opcode tracing is enabled, False otherwise.', 'f_trace_opcodes', True, True, True, False],
    'frame_by_descriptor': [],
    'frame_data_descriptors': ['f_back', 'f_code', 'f_generator', 'f_globals', 'f_lasti', 'f_lineno', 'f_locals', 'f_trace', 'f_trace_lines', 'f_trace_opcodes'],
    'frame_dir': [],
    'frame_set': ["AttributeError: attribute 'f_back' of 'frame' objects is not writable", "AttributeError: attribute 'f_code' of 'frame' objects is not writable", "AttributeError: attribute 'f_generator' of 'frame' objects is not writable", "AttributeError: attribute 'f_globals' of 'frame' objects is not writable", "AttributeError: attribute 'f_lasti' of 'frame' objects is not writable", 'ValueError: lineno must be an integer', "AttributeError: attribute 'f_locals' of 'frame' objects is not writable", None, 'TypeError: attribute value type must be bool', 'TypeError: attribute value type must be bool'],
    'frame_delete': ["AttributeError: attribute 'f_back' of 'frame' objects is not writable", "AttributeError: attribute 'f_code' of 'frame' objects is not writable", "AttributeError: attribute 'f_generator' of 'frame' objects is not writable", "AttributeError: attribute 'f_globals' of 'frame' objects is not writable", "AttributeError: attribute 'f_lasti' of 'frame' objects is not writable", "AttributeError: attribute 'f_lineno' of 'frame' objects cannot be deleted", "AttributeError: attribute 'f_locals' of 'frame' objects is not writable", None, "TypeError: can't delete numeric/char attribute", "AttributeError: attribute 'f_trace_opcodes' of 'frame' objects cannot be deleted"],
    'tb_frame_descriptor': ["<member 'tb_frame' of 'traceback' objects>", 'member_descriptor', None, 'tb_frame', True, True, False, True],
    'tb_lasti_descriptor': ["<member 'tb_lasti' of 'traceback' objects>", 'member_descriptor', None, 'tb_lasti', True, True, False, True],
    'tb_lineno_descriptor': ["<attribute 'tb_lineno' of 'traceback' objects>", 'getset_descriptor', None, 'tb_lineno', True, True, True, False],
    'tb_next_descriptor': ["<attribute 'tb_next' of 'traceback' objects>", 'getset_descriptor', None, 'tb_next', True, True, True, False],
    'traceback_by_descriptor': [],
    'traceback_data_descriptors': ['tb_frame', 'tb_lasti', 'tb_lineno', 'tb_next'],
    'traceback_dir': [],
    'traceback_set': ['AttributeError: readonly attribute', 'AttributeError: readonly attribute', "AttributeError: attribute 'tb_lineno' of 'traceback' objects is not writable", "TypeError: expected traceback object, got 'str'"],
    'traceback_delete': ['AttributeError: readonly attribute', 'AttributeError: readonly attribute', "AttributeError: attribute 'tb_lineno' of 'traceback' objects is not writable", "TypeError: can't delete tb_next attribute"],
    'values': "['<module>', <class 'int'>, <class 'int'>, True, None, None]",
    'trace_fields': [None, True, False, True, False, True, None, 'TypeError: attribute value type must be bool', 'ValueError: f_lineno can only be set in a trace function'],
    'generator': [True, True, True, None],
    'generator_of_the_caller': [True, None],
    'nested_generator': True,
    'generator_expression': True,
    'coroutine': True,
    'async_generator': True,
    'tb_next': [True, None, 'ValueError: traceback loop detected', "TypeError: expected traceback object, got 'int'"],
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
