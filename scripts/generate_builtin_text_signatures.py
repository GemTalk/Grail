#!/usr/bin/env python3
"""Regenerate src/python/stdlib/_grail_text_signatures.py from CPython's own
``__text_signature__`` of the builtins.

A C-implemented callable carries its parameter list as text -- ``len`` has
``($module, obj, /)``, ``str.split`` ``($self, /, sep=None, maxsplit=-1)``,
``list`` ``(iterable=(), /)`` -- and inspect.signature() reads it.  Some have
none (``dict``, ``max``, ``dir``), and for those signature() raises
``ValueError: no signature found for builtin ...``.  Grail's builtins are
Smalltalk methods with no such text, so signature() answered ``()`` for every
one of them: rlcompleter then completed ``str.split()`` and ``dict()``, and
anything that introspects a builtin saw no parameters.

The table maps each builtin's ``__qualname__`` -- the builtins module's
functions, and every type in it with the methods its ``__dict__`` holds -- to
its text, or to None for one that has none, so that "known to have none" and
"not a builtin" stay two answers.  Grail's inspect.signature reads it.

A second table does the same for the functions of the modules CPython writes in
C -- ``math.sin'' is ``($module, x, /)'', ``os.stat'' ``($module, /, path, *,
dir_fd=None, follow_symlinks=True)'' -- keyed by module, as Grail's native
module functions answered ``()'' too (test_pydoc's test_module_level_callable
and the pydocfodder routines tests).

A third does the same for the types a C module defines, whose methods Grail
writes in Smalltalk -- ``datetime.date.isoformat'' is ``($self, /)'' --
keyed by module and then by the type's or the method's qualname (#3196).

Run with the SAME CPython version Grail vendors (3.14.x):
    ~/Documents/cpython-build-3.14.8/python.exe -I scripts/generate_builtin_text_signatures.py
"""
import builtins
import os
import sys
import types

HERE = os.path.dirname(os.path.abspath(__file__))
TARGET = os.path.join(HERE, "..", "src", "python", "stdlib", "_grail_text_signatures.py")
CALLABLE_KINDS = (types.BuiltinFunctionType, types.MethodDescriptorType,
                  types.WrapperDescriptorType, types.ClassMethodDescriptorType)
SINGLETON_TYPES = (type(None), type(Ellipsis), type(NotImplemented))
DESCRIPTOR_TYPES = (types.WrapperDescriptorType, types.MethodWrapperType,
                    types.MethodDescriptorType, types.ClassMethodDescriptorType,
                    types.BuiltinFunctionType, types.GetSetDescriptorType,
                    types.MemberDescriptorType, types.MethodType, types.FunctionType)


def entries():
    table = {}
    for name, value in vars(builtins).items():
        if isinstance(value, types.BuiltinFunctionType) and not name.startswith('_'):
            table[value.__qualname__] = value.__text_signature__
    for value in vars(builtins).values():
        if not isinstance(value, type):
            continue
        table[value.__qualname__] = value.__text_signature__
        for attribute in vars(value).values():
            if isinstance(attribute, CALLABLE_KINDS):
                table[attribute.__qualname__] = attribute.__text_signature__
    # The singletons' types, which builtins does not name: None's methods are
    # what rlcompleter completes ``None.'' from.  Keyed by the TYPE's name and
    # each name dir() lists, inherited ones too -- Grail answers every method of
    # None with a ``NoneType.'' qualname, where CPython's inherited ones say
    # ``object.''.
    for value in SINGLETON_TYPES:
        table[value.__qualname__] = value.__text_signature__
        for name in dir(value):
            attribute = getattr(value, name)
            if isinstance(attribute, CALLABLE_KINDS):
                table['%s.%s' % (value.__qualname__, name)] = attribute.__text_signature__
    # The types of the callables and descriptors themselves, which builtins
    # does not name either: ``object.__init__.__get__'' is a method-wrapper
    # whose qualname is ``wrapper_descriptor.__get__''.  Their methods only:
    # the types have no text, and CPython's signature() of one is not the
    # ValueError a None here would make it.
    for value in DESCRIPTOR_TYPES:
        for attribute in vars(value).values():
            if isinstance(attribute, CALLABLE_KINDS):
                table[attribute.__qualname__] = attribute.__text_signature__
    return table


# The modules whose functions CPython implements in C, by every name Grail may
# report as such a function's __module__: Grail's ``os.stat'' says ``os'' where
# CPython's says ``posix'', and its ``socket.close'' says ``_socket''.  So a
# public module that re-exports a C module's functions is listed beside it, and
# its entries are those functions under the public name.
MODULES = ('_bisect', '_codecs', '_io', '_operator', '_socket', '_sre',
           '_string', '_struct', '_thread', '_warnings', '_weakref', 'array',
           'atexit', 'binascii', 'cmath', 'errno', 'faulthandler', 'functools',
           'gc', 'io', 'itertools', 'marshal', 'math', 'operator', 'os', 'posix',
           'select', 'signal', 'socket', 'struct', 'sys', 'time', 'unicodedata',
           'warnings', 'zlib')


def module_entries():
    """{module name: {qualname: text}} for each module-level C function of
    MODULES: one whose __self__ is a module, so not a bound method of an
    instance a module happens to hold (``random.random'').

    The text is False where CPython's own signature() refuses it as invalid:
    ``os.chmod'''s default ``follow_symlinks=(os.name != 'nt')'' is no name or
    literal, which _signature_fromstr will not evaluate.  Grail compiles the
    text instead, and would answer a signature CPython does not."""
    import importlib
    import inspect
    tables = {}
    for name in MODULES:
        module = importlib.import_module(name)
        table = {}
        for value in list(vars(module).values()):
            if (isinstance(value, types.BuiltinFunctionType)
                    and isinstance(getattr(value, '__self__', None), types.ModuleType)):
                text = value.__text_signature__
                if text is not None:
                    try:
                        inspect.signature(value)
                    except ValueError:
                        text = False
                table[value.__qualname__] = text
        if table:
            tables[name] = table
    return tables


# The modules whose TYPES CPython implements in C and Grail in Smalltalk, so
# that their methods answered () too: ``datetime.date.isoformat'' is
# ``($self, /)'' and ``datetime.datetime.now'' ``($type, /, tz=None)'' (#3196).
# A module is listed by the name its types report as their __module__.
TYPE_MODULES = ('datetime',)


def type_entries():
    """{module name: {qualname: text}} for each type of TYPE_MODULES that the
    module defines -- its own text, which for these is None -- and each
    method, descriptor or slot wrapper its __dict__ holds, keyed by that
    callable's qualname (``date.isoformat'').  As for the module functions,
    the text is False where CPython's own signature() refuses it:
    ``date.replace'''s defaults are ``unchanged'', a name nothing defines."""
    import importlib
    import inspect
    tables = {}
    for name in TYPE_MODULES:
        module = importlib.import_module(name)
        table = {}
        for value in list(vars(module).values()):
            if not (isinstance(value, type) and value.__module__ == name):
                continue
            table[value.__qualname__] = value.__text_signature__
            for attribute in vars(value).values():
                if isinstance(attribute, CALLABLE_KINDS):
                    text = attribute.__text_signature__
                    if text is not None:
                        try:
                            inspect.signature(attribute)
                        except ValueError:
                            text = False
                    table[attribute.__qualname__] = text
        tables[name] = table
    return tables


def main():
    table = entries()
    modules = module_entries()
    types_ = type_entries()
    count = sum(len(each) for each in modules.values())
    type_count = sum(len(each) for each in types_.values())
    lines = ['"""The __text_signature__ of each builtin, by __qualname__ -- None for one',
             'that has none.  %d of them, %d functions of %d modules, and %d types'
             % (len(table), count, len(modules), type_count),
             'and methods of %d module%s.' % (len(types_), '' if len(types_) == 1 else 's'),
             '',
             'GENERATED by scripts/generate_builtin_text_signatures.py from CPython %d.%d.%d --'
             % sys.version_info[:3],
             'do not edit by hand.  Read by inspect.signature for the builtins, whose',
             'Grail implementations carry no text of their own.',
             '"""',
             '',
             'TEXT_SIGNATURES = {']
    lines += ['    %r: %r,' % (name, table[name]) for name in sorted(table)]
    lines.append('}')
    lines += ['',
              '# A module function implemented in C, by the module it reports as its',
              '# __module__ and its __qualname__: its text, None for one that has none,',
              "# or False for one CPython's signature() refuses as invalid.",
              'MODULE_TEXT_SIGNATURES = {']
    for name in sorted(modules):
        lines.append('    %r: {' % name)
        lines += ['        %r: %r,' % (qualname, modules[name][qualname])
                  for qualname in sorted(modules[name])]
        lines.append('    },')
    lines.append('}')
    lines += ['',
              '# A type a C module defines, and each method its __dict__ holds, by the',
              '# module the type reports as its __module__ and the qualname: its text,',
              "# None for one that has none, or False for one CPython's signature()",
              '# refuses as invalid.',
              'TYPE_TEXT_SIGNATURES = {']
    for name in sorted(types_):
        lines.append('    %r: {' % name)
        lines += ['        %r: %r,' % (qualname, types_[name][qualname])
                  for qualname in sorted(types_[name])]
        lines.append('    },')
    lines.append('}')
    with open(TARGET, 'w') as out:
        out.write('\n'.join(lines) + '\n')
    print("wrote %d text signatures, %d module functions and %d types and methods into %s"
          % (len(table), count, type_count, os.path.relpath(TARGET)))


if __name__ == "__main__":
    main()
