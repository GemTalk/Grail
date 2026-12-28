# `marshal` for Grail.
#
# CPython uses marshal to serialize a restricted set of built-in value types
# (and compiled code objects) to a binary form.  Unlike pickle, marshal's wire
# format is EXPLICITLY an implementation detail: the docs state it is not
# portable across Python versions and must not be relied upon for persistent
# or transferred data.  So Grail is free to use its own encoding here, and
# reuses the tagged byte format the bounded `pickle` module already
# implements (see pickle.py) rather than growing a second serializer.
#
# What that buys: `marshal.loads(marshal.dumps(x))` round-trips every value
# type marshal actually supports.
#
# CODE OBJECTS, the one thing CPython's marshal is really FOR, are stored as
# their source.  Grail has no bytecode: a code object compile() made carries
# the source, filename, mode and optimize level it was made from
# (PyCode >> ___grailMarshalState___), and compiling those again makes an
# equivalent one.  That is what a Grail .pyc holds after CPython's 16-byte
# header, so py_compile, importlib's SourcelessFileLoader, runpy and
# pkgutil.read_code all work with it.  A def's or a lambda's code object has
# no source of its own and stays unmarshallable.  The stored form starts with
# _CODE_TAG, which no pickle starts with: CPython's own first byte for a code
# object (TYPE_CODE with FLAG_REF), then a name, so a CPython marshal reading
# one stops at once rather than misreading it.

import pickle

_CODE_TAG = b'\xe3grail-code\x00'
_code_type = type(compile('', '<marshal>', 'exec'))

# The types marshal accepts, per the CPython docs.  Anything else raises
# ValueError, matching CPython -- delegating to pickle unchecked would be
# strictly MORE permissive (pickle serializes arbitrary objects through
# __reduce__), and code that probes marshal to decide whether a value is a
# simple constant would then get the wrong answer.
# Exact types, used with ``type(x) in`` -- see _check.  Grail backs str with
# several GemStone classes, so the concrete ones are listed via samples.
_MARSHALLABLE = set()
for _sample in (None, True, 0, 0.0, 0j, '', b'', bytearray(), (), [], {},
                set(), frozenset()):
    _MARSHALLABLE.add(type(_sample))


def _check(value, _seen=None):
    """Recursively reject anything marshal does not support.

    EXACT types only, not isinstance: CPython's marshal handles the builtin
    types themselves and refuses subclasses, because it stores no class
    reference and so could not reconstruct one.  An isinstance test quietly
    accepted ``class MySet(set)`` and round-tripped it as a plain set --
    losing the class and any instance attributes.
    """
    if type(value) not in _MARSHALLABLE:
        raise ValueError("unmarshallable object")
    # Guard against self-referential containers: marshal has no memo, so a
    # cycle would recurse until the stack gives out.
    if type(value) in (tuple, list, set, frozenset, dict):
        if _seen is None:
            _seen = set()
        if id(value) in _seen:
            raise ValueError("unmarshallable object")
        _seen = _seen | {id(value)}
        if isinstance(value, dict):
            for k, v in value.items():
                _check(k, _seen)
                _check(v, _seen)
        else:
            for item in value:
                _check(item, _seen)


def _code_state(code):
    state = code.___grailMarshalState___()
    if state is None:
        raise ValueError("unmarshallable object")
    return state


def load(file, /, *, allow_code=True):
    return loads(file.read(), allow_code=allow_code)


def loads(data, /, *, allow_code=True):
    data = bytes(data)
    if data.startswith(_CODE_TAG):
        if not allow_code:
            raise ValueError("unmarshalling code objects is disallowed")
        source, filename, mode, flags, optimize = pickle.loads(
            data[len(_CODE_TAG):])
        return compile(source, filename, mode, flags, dont_inherit=True,
                       optimize=optimize)
    return pickle.loads(data)


def dump(value, file, version=None, /, *, allow_code=True):
    file.write(dumps(value, version, allow_code=allow_code))


def dumps(value, version=None, /, *, allow_code=True):
    if type(value) is _code_type:
        if not allow_code:
            raise ValueError("marshalling code objects is disallowed")
        return _CODE_TAG + pickle.dumps(_code_state(value))
    _check(value)
    return pickle.dumps(value)
