"""Companion of deleted_top_level_defs.py: a module IMPORTED FRESH whose body
deletes one of its own top-level defs, and whose other defs another module
deletes from outside.  The driver reads it after the import."""


def gone():
    return 'gone'


before = gone()
del gone


def call_gone():
    try:
        return gone()
    except NameError as e:
        return ('NameError', str(e))


def outside():
    return 'outside'


def call_outside():
    try:
        return outside()
    except NameError as e:
        return ('NameError', str(e))


def popped():
    return 'popped'


def call_popped():
    try:
        return popped()
    except NameError as e:
        return ('NameError', str(e))
