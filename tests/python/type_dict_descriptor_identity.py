"""A class __dict__ holds its staticmethod and classmethod entries.

CPython's type dict owns the objects in it, so an entry lives as long as the
class and every read answers the same one: ``vars(float)['fromhex'] is
vars(float)['fromhex']``.  Grail builds a class's __dict__ afresh on each
read.  The method handles in it were interned already, but the descriptors
wrapped around them were made new each time, for:

- a builtin type's class methods, CPython's classmethod_descriptor
  (``float.fromhex``, ``dict.fromkeys``, ``list.__class_getitem__``,
  ``object.__init_subclass__``, datetime's alternate constructors);
- a builtin type's static methods (``str.maketrans``) and BuiltinImporter's;
- a Python class's ``@staticmethod`` and ``@classmethod`` defs, and the
  ``__new__``, ``__init_subclass__`` and ``__class_getitem__`` type.__new__
  wraps implicitly.

Once a reader dropped one, it could be freed and its id() given to a later
object.  Code that deduplicates by id() without keeping what it saw then
skipped that object: doctest.DocTestFinder's ``seen`` table did, so which of
builtins' docstrings it found changed from install to install, and
test_builtin, whose load_tests adds DocTestSuite(builtins), collected 146
tests on one run and 147 on the next (#3138).

Every check is a boolean that CPython 3.14 answers True.
"""

import builtins
import datetime
import doctest

RESULTS = {}


def check(name, got, want=True):
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:300])


def same_per_read(cls, name):
    first = vars(cls)[name]
    return first is vars(cls)[name]


# A builtin type's class methods: classmethod_descriptor.
for cls, name in [
        (float, 'fromhex'), (float, 'from_number'), (float, '__getformat__'),
        (dict, 'fromkeys'), (int, 'from_bytes'), (bytes, 'fromhex'),
        (bytearray, 'fromhex'), (list, '__class_getitem__'),
        (dict, '__class_getitem__'), (tuple, '__class_getitem__'),
        (frozenset, '__class_getitem__'), (memoryview, '__class_getitem__'),
        (type, '__prepare__'), (object, '__subclasshook__'),
        (object, '__init_subclass__'), (datetime.date, 'today'),
        (datetime.datetime, 'now'), (datetime.time, 'fromisoformat')]:
    check('%s.%s same per read' % (cls.__name__, name), same_per_read(cls, name))

# A builtin type's static methods.
for cls in str, bytes, bytearray:
    check('%s.maketrans same per read' % cls.__name__, same_per_read(cls, 'maketrans'))

# The importer builtins was loaded by.
loader = builtins.__loader__
for name in 'create_module', 'exec_module', 'find_spec':
    check('BuiltinImporter.%s same per read' % name, same_per_read(loader, name))


def make_class():
    class C:
        @staticmethod
        def s():
            return 's'

        @classmethod
        def c(cls):
            return cls.__name__

        def __new__(cls):
            return super().__new__(cls)

        def __init_subclass__(cls):
            pass

        def __class_getitem__(cls, item):
            return item
    return C


C = make_class()
for name in 's', 'c', '__new__', '__init_subclass__', '__class_getitem__':
    check('Python class %s same per read' % name, same_per_read(C, name))

# Every entry of every builtin type, two reads apart.
fresh = []
for value in list(vars(builtins).values()):
    if isinstance(value, type):
        first, second = vars(value), vars(value)
        for key, entry in first.items():
            if entry is not second.get(key):
                fresh.append('%s.%s' % (value.__name__, key))
check('no builtin type dict entry is new per read', fresh, [])

# The descriptors still work.
check('fromhex descriptor binds the class',
      vars(float)['fromhex'].__get__(None, float)('0x1p1'), 2.0)
check('fromkeys descriptor binds a subclass',
      type(vars(dict)['fromkeys'].__get__(None, type('D', (dict,), {}))('ab')).__name__, 'D')
check('maketrans staticmethod calls through',
      vars(str)['maketrans'].__func__('a', 'b'), {97: 98})
check('kind of float.fromhex', type(vars(float)['fromhex']).__name__, 'classmethod_descriptor')
check('kind of str.maketrans', type(vars(str)['maketrans']).__name__, 'staticmethod')
check('Python staticmethod calls through', vars(C)['s'].__func__(), 's')
check('Python classmethod binds the class', vars(C)['c'].__get__(None, C)(), 'C')

# Each class has its own, and the entry follows the class.
D = make_class()
check('two classes from one body have their own staticmethod',
      vars(C)['s'] is not vars(D)['s'])
check('two classes from one body have their own classmethod',
      vars(C)['c'] is not vars(D)['c'])


def replacement(cls):
    return 'replaced'


E = make_class()
held = vars(E)['c']
new = classmethod(replacement)
E.c = new
check('a rebound classmethod is the new object', vars(E)['c'] is new)
check('a rebound classmethod calls the new function', E.c(), 'replaced')
check('the old descriptor is not the entry any more', vars(E)['c'] is not held)


# The original symptom: DocTestFinder dedups by id() without keeping objects.
class Recording(doctest.DocTestFinder):
    """Notes, without keeping it, the first object seen under each id()."""

    def __init__(self):
        super().__init__()
        self.first = {}
        self.reused = []

    def _find(self, tests, obj, name, module, source_lines, globs, seen):
        key = id(obj)
        if key in seen:
            before = self.first.get(key)
            if before is not None and before[1] != type(obj).__name__:
                self.reused.append('%s (%s) had the id of %s (%s)'
                                   % ((name, type(obj).__name__) + before))
        else:
            self.first[key] = (name, type(obj).__name__)
        return super()._find(tests, obj, name, module, source_lines, globs, seen)


class KeepingAlive(doctest.DocTestFinder):
    """Holds every object it visits, so no id() can be reused mid-walk."""

    def __init__(self):
        super().__init__()
        self.kept = []

    def _find(self, tests, obj, name, module, source_lines, globs, seen):
        self.kept.append(obj)
        return super()._find(tests, obj, name, module, source_lines, globs, seen)


recording = Recording()
plain = len(recording.find(builtins))
kept = len(KeepingAlive().find(builtins))
check('DocTestFinder over builtins finds as many as when every object is kept',
      plain, kept)
check('no object in the walk took the id() of a different one', recording.reused, [])


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    for k, v in RESULTS.items():
        if v is True:
            print('OK', k)
        else:
            print('FAIL', k, v)
