"""A module's function written in C has CPython's signature.

CPython's ``math.sin`` carries the text ``($module, x, /)``, and
inspect.signature() reads it: ``(x, /)``.  Grail's native module functions are
Smalltalk methods with no text, and every one answered ``()``: help(math.sin)
printed ``sin()`` and help(os.stat) ``stat()`` (test_pydoc's
test_module_level_callable and the pydocfodder routines tests).

They read CPython 3.14.8's text now (scripts/generate_builtin_text_signatures.py),
with what follows from it:

* a default naming a constant is the constant's value, looked up in the
  function's module -- zlib.compress's ``level=Z_DEFAULT_COMPRESSION`` is -1;
* a function with no text has no signature, CPython's ValueError (time.asctime);
* a text CPython's own parser refuses is refused too, though Python could
  compile it -- os.chmod's ``follow_symlinks=(os.name != 'nt')``.

Checked as CONTROLS, already right and kept that way: a builtin of the
builtins module, a method of a builtin type, and a Python function.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import cmath
import inspect
import math
import os
import pydoc
import struct
import sys
import time
import warnings
import zlib


def sig(f):
    try:
        return str(inspect.signature(f))
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def params(f):
    return [(p.name, p.kind.name, repr(p.default))
            for p in inspect.signature(f).parameters.values()]


def summary_line(o):
    # test_pydoc's TestDescriptions._get_summary_line.
    return pydoc.plain(pydoc.render_doc(o)).split('\n')[2]


SAMPLE = {
    'math': [math.sin, math.atan2, math.hypot, math.isclose, math.log, math.floor],
    'cmath': [cmath.exp, cmath.phase],
    'time': [time.time, time.sleep, time.asctime, time.strftime, time.monotonic],
    'os': [os.stat, os.getcwd, os.listdir, os.chmod, os.urandom, os.strerror],
    'sys': [sys.exit, sys.getrecursionlimit, sys.intern],
    'zlib': [zlib.crc32, zlib.adler32, zlib.compress, zlib.decompress, zlib.decompressobj],
    'struct': [struct.pack, struct.calcsize, struct.unpack],
    'warnings': [warnings.warn],
}


def _results():
    r = {}
    for module, functions in SAMPLE.items():
        r['signatures of ' + module] = [(f.__name__, sig(f)) for f in functions]
    r['a default names a constant of the module'] = [
        params(zlib.compress), params(zlib.decompress)]
    r['parameter kinds'] = [params(math.sin), params(os.stat), params(math.hypot)]
    r['pydoc summary lines'] = [summary_line(math.sin), summary_line(os.stat),
                                summary_line(zlib.crc32)]

    def py(a, b=2, *c, d, **e):
        pass
    r['controls'] = [sig(len), sig(pow), sig(str.split), sig('x'.split), sig(py)]
    return r


EXPECTED = {
    'signatures of math': [('sin', '(x, /)'), ('atan2', '(y, x, /)'), ('hypot', '(*coordinates)'), ('isclose', '(a, b, *, rel_tol=1e-09, abs_tol=0.0)'), ('log', 'ValueError: no signature found for builtin <built-in function log>'), ('floor', '(x, /)')],
    'signatures of cmath': [('exp', '(z, /)'), ('phase', '(z, /)')],
    'signatures of time': [('time', '()'), ('sleep', '(object, /)'), ('asctime', 'ValueError: no signature found for builtin <built-in function asctime>'), ('strftime', 'ValueError: no signature found for builtin <built-in function strftime>'), ('monotonic', '()')],
    'signatures of os': [('stat', '(path, *, dir_fd=None, follow_symlinks=True)'), ('getcwd', '()'), ('listdir', '(path=None)'), ('chmod', 'ValueError: <built-in function chmod> builtin has invalid signature'), ('urandom', '(size, /)'), ('strerror', '(code, /)')],
    'signatures of sys': [('exit', '(status=None, /)'), ('getrecursionlimit', '()'), ('intern', '(string, /)')],
    'signatures of zlib': [('crc32', '(data, value=0, /)'), ('adler32', '(data, value=1, /)'), ('compress', '(data, /, level=-1, wbits=15)'), ('decompress', '(data, /, wbits=15, bufsize=16384)'), ('decompressobj', "(wbits=15, zdict=b'')")],
    'signatures of struct': [('pack', 'ValueError: no signature found for builtin <built-in function pack>'), ('calcsize', '(format, /)'), ('unpack', '(format, buffer, /)')],
    'signatures of warnings': [('warn', '(message, category=None, stacklevel=1, source=None, *, skip_file_prefixes=())')],
    'a default names a constant of the module': [[('data', 'POSITIONAL_ONLY', "<class 'inspect._empty'>"), ('level', 'POSITIONAL_OR_KEYWORD', '-1'), ('wbits', 'POSITIONAL_OR_KEYWORD', '15')], [('data', 'POSITIONAL_ONLY', "<class 'inspect._empty'>"), ('wbits', 'POSITIONAL_OR_KEYWORD', '15'), ('bufsize', 'POSITIONAL_OR_KEYWORD', '16384')]],
    'parameter kinds': [[('x', 'POSITIONAL_ONLY', "<class 'inspect._empty'>")], [('path', 'POSITIONAL_OR_KEYWORD', "<class 'inspect._empty'>"), ('dir_fd', 'KEYWORD_ONLY', 'None'), ('follow_symlinks', 'KEYWORD_ONLY', 'True')], [('coordinates', 'VAR_POSITIONAL', "<class 'inspect._empty'>")]],
    'pydoc summary lines': ['sin(x, /)', 'stat(path, *, dir_fd=None, follow_symlinks=True)', 'crc32(data, value=0, /)'],
    'controls': ['(obj, /)', '(base, exp, mod=None)', '(self, /, sep=None, maxsplit=-1)', '(sep=None, maxsplit=-1)', '(a, b=2, *c, d, **e)'],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
