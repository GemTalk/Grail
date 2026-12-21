"""Helper for underscore_module_binding.py: a module that never binds ``_``,
so a read of it reaches builtins, where gettext's install() puts it."""


def translate(s):
    return _(s)
