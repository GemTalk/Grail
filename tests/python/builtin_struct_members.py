"""Struct members of built-in types read off the class: SyntaxError.msg, type(sys.flags).debug (#3082)."""
import inspect
import os
import pydoc
import sys
import time

r = {}


def t(key, fn):
    try:
        v = fn()
    except Exception as e:
        v = '%s: %s' % (type(e).__name__, str(e).replace(__name__ + '.', ''))
    r[key] = v


S = 'msg filename lineno offset text end_lineno end_offset print_file_and_line _metadata'.split()
for c, ns in ((SyntaxError, S), (ImportError, ['msg', 'name', 'path', 'name_from']), (OSError, 'characters_written errno strerror filename filename2'.split()), (type(sys.hash_info), ['width', 'modulus']), (type(sys.flags), ['debug', 'optimize']), (type(sys.float_info), ['max', 'dig']), (type(sys.version_info), ['major', 'serial']), (type(sys.int_info), ['bits_per_digit']), (type(sys.thread_info), ['name']), (os.stat_result, ['st_mode', 'st_mtime']), (time.struct_time, ['tm_year', 'tm_zone']), (os.terminal_size, ['columns']), (UnicodeDecodeError, ['start', 'object']), (StopIteration, ['value']), (SystemExit, ['code']), (AttributeError, ['name', 'obj']), (NameError, ['name'])):
    for n in ns:
        k = c.__name__ + '.' + n
        t(k, lambda: (type(getattr(c, n)).__name__, n in c.__dict__, type(c.__dict__.get(n)).__name__))
        t(k + ' doc', lambda: (getattr(c, n).__doc__, getattr(c, n).__name__, repr(getattr(c, n)).split(' at ')[0], getattr(c, n).__objclass__ is c, n in dir(c)))
e = SyntaxError('m', ('f', 1, 2, 't'))
t('get', lambda: (SyntaxError.msg.__get__(e), SyntaxError.lineno.__get__(e), SyntaxError.text.__get__(e, SyntaxError)))
def st():
    SyntaxError.msg.__set__(e, 'new'); return e.msg, str(e)
t('set', st)
def dl():
    SyntaxError.text.__delete__(e); return e.text
t('del', dl)
t('bad', lambda: SyntaxError.msg.__get__(ValueError()))
t('self', lambda: SyntaxError.msg.__get__(None, SyntaxError) is SyntaxError.msg)
t('flags', lambda: type(sys.flags).debug.__get__(sys.flags)); t('flags set', lambda: type(sys.flags).debug.__set__(sys.flags, 1))
t('ver', lambda: type(sys.version_info).major.__get__(sys.version_info))
class Sub(SyntaxError): msg = 'cls'
t('sub', lambda: (Sub.msg, Sub.lineno is SyntaxError.lineno, type(Sub.__dict__.get('lineno')).__name__))
t('mro', lambda: (type(IndentationError.msg).__name__, type(ModuleNotFoundError.msg).__name__, 'msg' in ModuleNotFoundError.__dict__))

t('cw', lambda: OSError.characters_written.__get__(BlockingIOError(1, 'x', 3)))
t('vars', lambda: (vars(SyntaxError('m')), vars(ImportError('m')), SyntaxError('m')._metadata))
t('names', lambda: [n for n in ('sys.flags', 'sys.hash_info') if "'%s' object has no attribute" % n in _miss(n)])
def _miss(n):
    try: getattr(sys, n[4:]).nope
    except AttributeError as e: return str(e)
t('pydoc', lambda: pydoc.render_doc(type(sys.hash_info).width, renderer=pydoc.plaintext).strip().split('\n')[-1])
t('classify', lambda: [a.kind for a in inspect.classify_class_attrs(SyntaxError) if a.name in ('msg', 'lineno')])

EXPECTED = {
    'SyntaxError.msg': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.msg doc': ('exception msg', 'msg', "<member 'msg' of 'SyntaxError' objects>", True, True),
    'SyntaxError.filename': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.filename doc': ('exception filename', 'filename', "<member 'filename' of 'SyntaxError' objects>", True, True),
    'SyntaxError.lineno': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.lineno doc': ('exception lineno', 'lineno', "<member 'lineno' of 'SyntaxError' objects>", True, True),
    'SyntaxError.offset': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.offset doc': ('exception offset', 'offset', "<member 'offset' of 'SyntaxError' objects>", True, True),
    'SyntaxError.text': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.text doc': ('exception text', 'text', "<member 'text' of 'SyntaxError' objects>", True, True),
    'SyntaxError.end_lineno': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.end_lineno doc': ('exception end lineno', 'end_lineno', "<member 'end_lineno' of 'SyntaxError' objects>", True, True),
    'SyntaxError.end_offset': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.end_offset doc': ('exception end offset', 'end_offset', "<member 'end_offset' of 'SyntaxError' objects>", True, True),
    'SyntaxError.print_file_and_line': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError.print_file_and_line doc': ('exception print_file_and_line', 'print_file_and_line', "<member 'print_file_and_line' of 'SyntaxError' objects>", True, True),
    'SyntaxError._metadata': ('member_descriptor', True, 'member_descriptor'),
    'SyntaxError._metadata doc': ('exception private metadata', '_metadata', "<member '_metadata' of 'SyntaxError' objects>", True, True),
    'ImportError.msg': ('member_descriptor', True, 'member_descriptor'),
    'ImportError.msg doc': ('exception message', 'msg', "<member 'msg' of 'ImportError' objects>", True, True),
    'ImportError.name': ('member_descriptor', True, 'member_descriptor'),
    'ImportError.name doc': ('module name', 'name', "<member 'name' of 'ImportError' objects>", True, True),
    'ImportError.path': ('member_descriptor', True, 'member_descriptor'),
    'ImportError.path doc': ('module path', 'path', "<member 'path' of 'ImportError' objects>", True, True),
    'ImportError.name_from': ('member_descriptor', True, 'member_descriptor'),
    'ImportError.name_from doc': ('name imported from module', 'name_from', "<member 'name_from' of 'ImportError' objects>", True, True),
    'OSError.characters_written': ('getset_descriptor', True, 'getset_descriptor'),
    'OSError.characters_written doc': (None, 'characters_written', "<attribute 'characters_written' of 'OSError' objects>", True, True),
    'OSError.errno': ('member_descriptor', True, 'member_descriptor'),
    'OSError.errno doc': ('POSIX exception code', 'errno', "<member 'errno' of 'OSError' objects>", True, True),
    'OSError.strerror': ('member_descriptor', True, 'member_descriptor'),
    'OSError.strerror doc': ('exception strerror', 'strerror', "<member 'strerror' of 'OSError' objects>", True, True),
    'OSError.filename': ('member_descriptor', True, 'member_descriptor'),
    'OSError.filename doc': ('exception filename', 'filename', "<member 'filename' of 'OSError' objects>", True, True),
    'OSError.filename2': ('member_descriptor', True, 'member_descriptor'),
    'OSError.filename2 doc': ('second exception filename', 'filename2', "<member 'filename2' of 'OSError' objects>", True, True),
    'hash_info.width': ('member_descriptor', True, 'member_descriptor'),
    'hash_info.width doc': ('width of the type used for hashing, in bits', 'width', "<member 'width' of 'sys.hash_info' objects>", True, True),
    'hash_info.modulus': ('member_descriptor', True, 'member_descriptor'),
    'hash_info.modulus doc': ('prime number giving the modulus on which the hash function is based', 'modulus', "<member 'modulus' of 'sys.hash_info' objects>", True, True),
    'flags.debug': ('member_descriptor', True, 'member_descriptor'),
    'flags.debug doc': ('-d', 'debug', "<member 'debug' of 'sys.flags' objects>", True, True),
    'flags.optimize': ('member_descriptor', True, 'member_descriptor'),
    'flags.optimize doc': ('-O or -OO', 'optimize', "<member 'optimize' of 'sys.flags' objects>", True, True),
    'float_info.max': ('member_descriptor', True, 'member_descriptor'),
    'float_info.max doc': ('DBL_MAX -- maximum representable finite float', 'max', "<member 'max' of 'sys.float_info' objects>", True, True),
    'float_info.dig': ('member_descriptor', True, 'member_descriptor'),
    'float_info.dig doc': ('DBL_DIG -- maximum number of decimal digits that can be faithfully represented in a float', 'dig', "<member 'dig' of 'sys.float_info' objects>", True, True),
    'version_info.major': ('member_descriptor', True, 'member_descriptor'),
    'version_info.major doc': ('Major release number', 'major', "<member 'major' of 'sys.version_info' objects>", True, True),
    'version_info.serial': ('member_descriptor', True, 'member_descriptor'),
    'version_info.serial doc': ('Serial release number', 'serial', "<member 'serial' of 'sys.version_info' objects>", True, True),
    'int_info.bits_per_digit': ('member_descriptor', True, 'member_descriptor'),
    'int_info.bits_per_digit doc': ('size of a digit in bits', 'bits_per_digit', "<member 'bits_per_digit' of 'sys.int_info' objects>", True, True),
    'thread_info.name': ('member_descriptor', True, 'member_descriptor'),
    'thread_info.name doc': ('name of the thread implementation', 'name', "<member 'name' of 'sys.thread_info' objects>", True, True),
    'stat_result.st_mode': ('member_descriptor', True, 'member_descriptor'),
    'stat_result.st_mode doc': ('protection bits', 'st_mode', "<member 'st_mode' of 'os.stat_result' objects>", True, True),
    'stat_result.st_mtime': ('member_descriptor', True, 'member_descriptor'),
    'stat_result.st_mtime doc': ('time of last modification', 'st_mtime', "<member 'st_mtime' of 'os.stat_result' objects>", True, True),
    'struct_time.tm_year': ('member_descriptor', True, 'member_descriptor'),
    'struct_time.tm_year doc': ('year, for example, 1993', 'tm_year', "<member 'tm_year' of 'time.struct_time' objects>", True, True),
    'struct_time.tm_zone': ('member_descriptor', True, 'member_descriptor'),
    'struct_time.tm_zone doc': ('abbreviation of timezone name', 'tm_zone', "<member 'tm_zone' of 'time.struct_time' objects>", True, True),
    'terminal_size.columns': ('member_descriptor', True, 'member_descriptor'),
    'terminal_size.columns doc': ('width of the terminal window in characters', 'columns', "<member 'columns' of 'os.terminal_size' objects>", True, True),
    'UnicodeDecodeError.start': ('member_descriptor', True, 'member_descriptor'),
    'UnicodeDecodeError.start doc': ('exception start', 'start', "<member 'start' of 'UnicodeDecodeError' objects>", True, True),
    'UnicodeDecodeError.object': ('member_descriptor', True, 'member_descriptor'),
    'UnicodeDecodeError.object doc': ('exception object', 'object', "<member 'object' of 'UnicodeDecodeError' objects>", True, True),
    'StopIteration.value': ('member_descriptor', True, 'member_descriptor'),
    'StopIteration.value doc': ('generator return value', 'value', "<member 'value' of 'StopIteration' objects>", True, True),
    'SystemExit.code': ('member_descriptor', True, 'member_descriptor'),
    'SystemExit.code doc': ('exception code', 'code', "<member 'code' of 'SystemExit' objects>", True, True),
    'AttributeError.name': ('member_descriptor', True, 'member_descriptor'),
    'AttributeError.name doc': ('attribute name', 'name', "<member 'name' of 'AttributeError' objects>", True, True),
    'AttributeError.obj': ('member_descriptor', True, 'member_descriptor'),
    'AttributeError.obj doc': ('object', 'obj', "<member 'obj' of 'AttributeError' objects>", True, True),
    'NameError.name': ('member_descriptor', True, 'member_descriptor'),
    'NameError.name doc': ('name', 'name', "<member 'name' of 'NameError' objects>", True, True),
    'get': ('m', 1, 't'),
    'set': ('new', 'new (f, line 1)'),
    'del': None,
    'bad': "TypeError: descriptor 'msg' for 'SyntaxError' objects doesn't apply to a 'ValueError' object",
    'self': True,
    'flags': 0,
    'flags set': 'AttributeError: readonly attribute',
    'ver': 3,
    'sub': ('cls', True, 'NoneType'),
    'mro': ('member_descriptor', 'member_descriptor', False),
    'cw': 3,
    'vars': ({}, {}, None),
    'names': "NameError: name '_miss' is not defined",
    'pydoc': '    width of the type used for hashing, in bits',
    'classify': ['data', 'data'],
}


def mismatches():
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if '--emit' in sys.argv:
        for k, v in r.items():
            print('    %r: %r,' % (k, v))
        sys.exit(0)
    for k in EXPECTED:
        print('%-4s %r: %r' % ('OK' if r.get(k) == EXPECTED[k] else 'DIFF', k, r.get(k)))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('%-4s %s is not in EXPECTED' % ('DIFF', extra))
