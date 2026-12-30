"""A star import binds what the module's attributes are (#3670).

``from math import *'' made pi a function in Grail, whose math is not Python
source: the import bound every method of such a module as a function, those that
answer a value included.  It also brought names CPython has not got.
"""

import cmath
import math
import numbers
import os
import sys
import time


def star(module):
    """What ``from module import *'' binds in a new module."""
    import importlib.util
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        name = 'star_import_probe_' + module.__name__
        path = os.path.join(d, name + '.py')
        with open(path, 'w') as f:
            f.write('from %s import *\nNAMES = dict(globals())\n' % module.__name__)
        spec = importlib.util.spec_from_file_location(name, path)
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        return m.NAMES


def differences(module):
    """The public names a star import binds that are not the attribute, those
    it leaves out, and those the module has not got."""
    got = star(module)
    public = getattr(module, '__all__', None)
    if public is None:
        public = [n for n in vars(module) if n[0] != '_']
    changed = [n for n in public
               if n in got and type(got[n]) is not type(getattr(module, n))]
    absent = [n for n in public if n not in got]
    extra = [n for n in got if n[0] != '_' and n not in public]
    return sorted(changed), sorted(absent), sorted(extra)


from math import *

r = {
    'pi': 2 * pi,
    'e, inf and tau': (e > 2, inf > 0, tau == 2 * pi),
    'a function': sqrt is math.sqrt and sqrt(4),
    'math': differences(math),
    'cmath': differences(cmath),
    'numbers': differences(numbers),
    'os': differences(os),
    'sys': differences(sys),
    'time': differences(time),
    'os.environ through a star import': star(os)['environ'] is os.environ,
}
NONE = ([], [], [])
EXPECTED = {
    'pi': 6.283185307179586,
    'e, inf and tau': (True, True, True),
    'a function': 2.0,
    'math': NONE,
    'cmath': NONE,
    'numbers': NONE,
    'os': NONE,
    'sys': NONE,
    'time': NONE,
    'os.environ through a star import': True,
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k)
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
