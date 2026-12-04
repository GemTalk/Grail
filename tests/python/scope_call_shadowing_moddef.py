# Module body for scope_call_shadowing.py (#2374): a top-level def named dir,
# which is the builtin until its statement runs.  (Not deleted: a deleted
# top-level def is still called, #2362.)

R = {}


def kind(v):
    if isinstance(v, dict):
        if v.get('__name__') == __name__:
            return 'module-ns'
        return ('dict', sorted(k for k in v if not k.startswith('_')))
    if isinstance(v, list):
        if '__name__' in v:
            return 'module-dir'
        return ('list', sorted(x for x in v if not x.startswith('_')))
    return v


def reads_dir():
    here = 1
    return kind(dir())


R['module_def_before'] = kind(dir())
R['def_module_def_before'] = reads_dir()


class BeforeModuleDef:
    b = 1
    seen = kind(dir())


R['class_module_def_before'] = BeforeModuleDef.seen


def dir():
    return 'd-def'


R['module_def_after'] = dir()
R['def_module_def_after'] = reads_dir()


class AfterModuleDef:
    seen = dir()


R['class_module_def_after'] = AfterModuleDef.seen
