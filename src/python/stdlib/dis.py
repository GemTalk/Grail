# GRAIL: `dis` exists so that importing it succeeds, and nothing more.
#
# Every function here raises.  That is the whole design, and it is not
# laziness: Grail compiles Python to Smalltalk METHODS and keeps no bytecode
# anywhere, so there is no instruction stream to disassemble.  A code object
# in Grail is metadata -- name, filename, line, argument counts -- which is
# also why builtins.exec() refuses one as its first argument.  Anything this
# module could return would be invented, and a plausible-looking fake
# instruction list is far worse than an error: a test comparing opnames would
# report a conformance result about a bytecode Grail does not have.
#
# The reason it exists at all is that a single unsatisfied `import dis` at
# module scope costs a WHOLE module's score.  test_positional_only_arg has 28
# tests and touches dis in exactly one of them (test_annotations, via
# dis.get_instructions); without this file that one import scored the module
# IMPORTERROR and measured none of the other 27.
#
# So: import works, use raises, and the one test that really needs a
# disassembler errors on its own rather than taking its module with it.
# Grow this file the day Grail grows something to disassemble.
#
# Two exceptions are data rather than disassembly.  Positions: inspect's
# FrameInfo and Traceback records carry one (PEP 657's line and column range),
# and Grail's frames and tracebacks know those values.  And modulefinder's two
# private helpers, _find_imports and _find_store_names, at the end: what a
# module imports and which global names it binds are facts about its source,
# which a compile() result keeps, so they are answered from that.

import collections

__all__ = [
    "code_info",
    "dis",
    "disassemble",
    "distb",
    "disco",
    "findlinestarts",
    "findlabels",
    "get_instructions",
    "show_code",
    "stack_effect",
    "Bytecode",
    "Instruction",
]

_MSG = (
    "Grail compiles Python to Smalltalk methods and keeps no bytecode, so "
    "dis.%s() has nothing to disassemble"
)


def _unsupported(name):
    raise NotImplementedError(_MSG % name)


def code_info(x):
    _unsupported("code_info")


def dis(x=None, *, file=None, depth=None, show_caches=False, adaptive=False):
    _unsupported("dis")


def disassemble(co, lasti=-1, *, file=None, show_caches=False, adaptive=False):
    _unsupported("disassemble")


def distb(tb=None, *, file=None, show_caches=False, adaptive=False):
    _unsupported("distb")


def disco(co, lasti=-1, *, file=None, show_caches=False, adaptive=False):
    _unsupported("disco")


def findlinestarts(code):
    _unsupported("findlinestarts")


def findlabels(code):
    _unsupported("findlabels")


def get_instructions(x, *, first_line=None, show_caches=False, adaptive=False):
    _unsupported("get_instructions")


def show_code(co, *, file=None):
    _unsupported("show_code")


def stack_effect(opcode, oparg=None, *, jump=None):
    _unsupported("stack_effect")


# CPython's, field for field: the source range of one instruction, which
# inspect reports for the call a frame is making.
Positions = collections.namedtuple(
    'Positions',
    [
        'lineno',
        'end_lineno',
        'col_offset',
        'end_col_offset',
    ],
    defaults=[None] * 4
)


class Instruction:
    """CPython's Instruction is a namedtuple of bytecode fields.  Present so
    ``dis.Instruction`` resolves for an isinstance check or an annotation;
    constructing one is refused, since there is no instruction to describe."""

    def __init__(self, *args, **kwargs):
        _unsupported("Instruction")


class Bytecode:
    """CPython's Bytecode wraps a code object as an iterable of Instruction.
    Same story as Instruction above."""

    def __init__(self, *args, **kwargs):
        _unsupported("Bytecode")


# modulefinder's two helpers.  CPython's each read one code object's
# instructions, and modulefinder takes their union over a module's code object
# and every code object in its co_consts.  Grail answers that union for a
# compile() result, from the source it keeps (_grail_source_scan, which walks
# the tree the way CPython 3.14's compiler lays out its stores and drops its
# dead code).  A def's or a lambda's code object keeps no source of its own,
# its text being part of the module's, so it answers nothing: the module's
# code object has answered for it already.

def _find_imports(co):
    """Yield (name, level, fromlist) for each import the code makes: the
    arguments it passes to __import__."""
    yield from _scan_source(co)[0]


def _find_store_names(co):
    """Yield the names the code stores by name: in a module or class body,
    and those a function declares global."""
    yield from _scan_source(co)[1]


def _scan_source(co):
    # modulefinder asks both helpers about one code object in turn, and the
    # parse is most of the cost of either (40s of a 65,536-element literal in
    # test_extended_opargs), so the last answer is kept.  In SessionTemps, as
    # a module-level container of a deployed module would be committed.
    from _grail_session import SessionDict
    last = SessionDict('dis._scan_source')
    kept = last.get('code')
    if kept is not None and kept[0] is co:
        return kept[1]
    state = co.___grailMarshalState___()
    if state is None:
        return (), ()
    source, filename, mode, flags, optimize = state
    from _grail_source_scan import scan
    answer = scan(source, filename, mode, optimize)
    last['code'] = (co, answer)
    return answer
