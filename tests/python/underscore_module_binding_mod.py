"""Helper for underscore_module_binding.py: a module that defines ``_``."""


def _(s):
    return 'T:' + s


alias = _


def reader():
    return _


def safe_reader():
    try:
        return _
    except NameError as e:
        return ('NameError', str(e))
