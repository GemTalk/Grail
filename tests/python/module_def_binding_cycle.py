"""Imported by module_def_binding_body.py in the middle of its body: reads that
module while it is partially initialized, as a circular import does (#2166).
A def above the import exists; one below it does not yet."""
import sys

body = sys.modules['module_def_binding_body']


def outcome(thunk):
    try:
        return ('value', thunk())
    except Exception as e:
        return (e.__class__.__name__, str(e))


def import_late():
    from module_def_binding_body import after_cycle  # noqa: F401
    return 'imported'


from module_def_binding_body import *  # noqa: E402,F401,F403

SEEN = {
    'above': (hasattr(body, 'later'), body.later()),
    'below_hasattr': hasattr(body, 'after_cycle'),
    'below_getattr': outcome(lambda: getattr(body, 'after_cycle'))[0],
    'below_from_import': outcome(import_late)[0],
    'below_listed': ('after_cycle' in vars(body), 'after_cycle' in dir(body),
                     'after_cycle' in body.__dict__),
    'star_import': ('later' in globals(), 'after_cycle' in globals()),
}


def late_read():
    return body.after_cycle()
