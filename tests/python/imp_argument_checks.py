"""_imp.create_dynamic and _imp.get_frozen_object check their arguments as
CPython's do (#3510).

``create_dynamic(spec)`` reads the spec's name and origin, and refuses either
if it is not a str and then if it holds a NUL, before it opens anything.  Grail checked
neither: a NUL reached dlopen, which stopped at it and looked for whatever
file name came before it.

``get_frozen_object(name, data)`` unmarshals the data, and reports data that
is empty or no code as ``ImportError: Frozen object named 'x' is invalid``.
Grail's frozen data is the module's source rather than marshalled code, and
it decoded any bytes as UTF-8, so bytes that were not raised
UnicodeDecodeError.  What find_frozen(..., withdata=True) answers still
makes a code object, an empty module's included.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import _imp
import sys

r = {}


def outcome(f):
    """f's answer, or its exception: type, message, and an ImportError's name."""
    try:
        return f()
    except ImportError as e:
        return [type(e).__name__, str(e), e.name]
    except Exception as e:
        return [type(e).__name__, str(e)]


def spec(**attrs):
    return type('Spec', (), attrs)()


class Str(str):
    pass


def dynamic(**attrs):
    return lambda: _imp.create_dynamic(spec(**attrs))


r['create_dynamic: a NUL in the name'] = outcome(dynamic(name='a\x00b', origin='abc'))
r['create_dynamic: a NUL in the origin'] = outcome(dynamic(name='abc', origin='a\x00b'))
r['create_dynamic: a NUL in a str subclass name'] = outcome(dynamic(name=Str('a\x00b'), origin='abc'))
r['create_dynamic: a NUL in the name, and no origin'] = outcome(dynamic(name='a\x00b'))
r['create_dynamic: a NUL in the name, and an origin that is not a str'] = outcome(
    dynamic(name='a\x00b', origin=b'abc'))
r['create_dynamic: a name that is not a str'] = outcome(dynamic(name=5, origin='abc'))
r['create_dynamic: an origin of None'] = outcome(dynamic(name='abc', origin=None))
r['create_dynamic: an origin that is not a str'] = outcome(dynamic(name='abc', origin=b'abc'))
r['create_dynamic: no origin'] = outcome(dynamic(name='abc'))
r['create_dynamic: no name'] = outcome(dynamic(origin='abc'))

NO_CODE = b"6'\xd5Cu\x12"
r['get_frozen_object: bytes that are no code'] = outcome(
    lambda: _imp.get_frozen_object('x', NO_CODE))
r['get_frozen_object: a bytearray that is no code'] = outcome(
    lambda: _imp.get_frozen_object('x', bytearray(NO_CODE)))
r['get_frozen_object: a memoryview that is no code'] = outcome(
    lambda: _imp.get_frozen_object('x', memoryview(NO_CODE)))
r['get_frozen_object: empty bytes'] = outcome(lambda: _imp.get_frozen_object('x', b''))
r['get_frozen_object: data that is not bytes'] = outcome(lambda: _imp.get_frozen_object('x', 5))
r['get_frozen_object: a name that is not a str'] = outcome(lambda: _imp.get_frozen_object(5))
r['get_frozen_object: a name that is not frozen, and no data'] = outcome(
    lambda: _imp.get_frozen_object('imp_argument_checks_not_frozen'))


def _round_trip(name):
    data = _imp.find_frozen(name, withdata=True)[0]
    code = _imp.get_frozen_object(name, data)
    return [len(bytes(data)) > 0, type(code).__name__, code.co_filename]


r['get_frozen_object: the data find_frozen answered'] = outcome(lambda: _round_trip('zipimport'))


def _an_empty_module():
    _imp._override_frozen_modules_for_tests(1)
    try:
        return _round_trip('__phello__.ham')
    finally:
        _imp._override_frozen_modules_for_tests(0)


r["get_frozen_object: an empty module's data"] = outcome(_an_empty_module)


EXPECTED = {
    'create_dynamic: a NUL in the name': ['ValueError', 'embedded null character'],
    'create_dynamic: a NUL in the origin': ['ValueError', 'embedded null character'],
    'create_dynamic: a NUL in a str subclass name': ['ValueError', 'embedded null character'],
    'create_dynamic: a NUL in the name, and no origin': ['AttributeError', "'Spec' object has no attribute 'origin'"],
    'create_dynamic: a NUL in the name, and an origin that is not a str': ['TypeError', 'module filename must be a string'],
    'create_dynamic: a name that is not a str': ['TypeError', 'module name must be a string'],
    'create_dynamic: an origin of None': ['TypeError', 'module filename must be a string'],
    'create_dynamic: an origin that is not a str': ['TypeError', 'module filename must be a string'],
    'create_dynamic: no origin': ['AttributeError', "'Spec' object has no attribute 'origin'"],
    'create_dynamic: no name': ['AttributeError', "'Spec' object has no attribute 'name'"],
    'get_frozen_object: bytes that are no code': ['ImportError', "Frozen object named 'x' is invalid", 'x'],
    'get_frozen_object: a bytearray that is no code': ['ImportError', "Frozen object named 'x' is invalid", 'x'],
    'get_frozen_object: a memoryview that is no code': ['ImportError', "Frozen object named 'x' is invalid", 'x'],
    'get_frozen_object: empty bytes': ['ImportError', "Frozen object named 'x' is invalid", 'x'],
    'get_frozen_object: data that is not bytes': ['TypeError', 'get_frozen_object() argument 2 must be bytes, not int'],
    'get_frozen_object: a name that is not a str': ['TypeError', 'get_frozen_object() argument 1 must be str, not int'],
    'get_frozen_object: a name that is not frozen, and no data': ['ImportError', "No such frozen object named 'imp_argument_checks_not_frozen'", 'imp_argument_checks_not_frozen'],
    'get_frozen_object: the data find_frozen answered': [True, 'code', '<frozen zipimport>'],
    "get_frozen_object: an empty module's data": [True, 'code', '<frozen __phello__.ham>'],
}


def mismatches():
    """The rows that differ from CPython's, as 'label: got X, CPython Y'."""
    return ['%s: got %r, CPython %r' % (k, r.get(k), v)
            for k, v in EXPECTED.items() if r.get(k) != v]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k in r:
            print('    %r: %r,' % (k, r[k]))
    else:
        for k in EXPECTED:
            actual = r.get(k)
            print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
        for extra in [k for k in r if k not in EXPECTED]:
            print('FAIL %s is not in EXPECTED' % extra)
