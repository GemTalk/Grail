"""A class header's ``**kwds``, and the namespace ``__prepare__`` answers.

* ``class C(**kwds)`` takes ``metaclass`` (and an enum's ``boundary``) out of
  the splat, as ``__build_class__`` does.  Grail split the keywords by name at
  compile time, which a splat has none of, so the whole dict went to
  ``__init_subclass__``: "C.__init_subclass__() takes no keyword arguments".
  A keyword given twice is CPython's TypeError, named for ``__build_class__``,
  and the splatted dict is left as it was.
* A namespace from ``__prepare__`` is offered what CPython's compiler binds
  outside the body's statements: ``__module__``, ``__qualname__``,
  ``__firstlineno__`` first and ``__static_attributes__`` last.  Grail offered
  only the first two.
* A class body reads a name the prepared namespace already holds, as
  LOAD_NAME does; a ``__prepare__`` that answers ``{'hello': 42}`` makes
  ``hello`` readable in the body and an attribute of the class.

Every expectation was measured against CPython 3.14.
"""

from enum import Flag, KEEP

RESULTS = {}


def check(name, fn, want):
    got = outcome(fn)
    RESULTS[name] = (got == want) or ('got: ' + repr(got)[:200])


def outcome(fn):
    try:
        return fn()
    except Exception as e:
        return type(e).__name__ + ': ' + str(e)


class Recorder(type):
    log = []

    @classmethod
    def __prepare__(metacls, name, bases, **kwds):
        Recorder.log.append(('prepare', name, sorted(kwds.items())))
        return {}

    def __new__(metacls, name, bases, ns, **kwds):
        Recorder.log.append(('new', name, sorted(kwds.items())))
        return super().__new__(metacls, name, bases, ns)

    def __init__(cls, name, bases, ns, **kwds):
        super().__init__(name, bases, ns)


# -- metaclass and other keywords through a splat ----------------------------

def metaclass_from_splat():
    kwds = {'metaclass': Recorder, 'other': 'haha'}
    Recorder.log.clear()

    class C(**kwds):
        pass
    return type(C) is Recorder, Recorder.log, kwds


check('metaclass= in a splat builds the class, the rest go to the metaclass',
      metaclass_from_splat,
      (True,
       [('prepare', 'C', [('other', 'haha')]), ('new', 'C', [('other', 'haha')])],
       {'metaclass': Recorder, 'other': 'haha'}))


def splat_after_bases_and_named():
    class B:
        pass
    bases = (object,)
    kwds = {'other': 'haha'}
    Recorder.log.clear()

    class C(B, metaclass=Recorder, *bases, **kwds):
        pass
    return C.__bases__ == (B, object), type(C) is Recorder, Recorder.log


check('a splat beside starred bases and a named metaclass',
      splat_after_bases_and_named,
      (True, True,
       [('prepare', 'C', [('other', 'haha')]), ('new', 'C', [('other', 'haha')])]))


def plain_splat_leaves_dict():
    kwds = {'metaclass': type}

    class C(**kwds):
        pass
    return type(C) is type, kwds == {'metaclass': type}


check('class C(**kwds) does not change kwds',
      plain_splat_leaves_dict, (True, True))


def splat_to_init_subclass():
    seen = []

    class Base:
        def __init_subclass__(cls, **kw):
            seen.append(sorted(kw.items()))

    class C(Base, **{'tag': 'x', 'n': 2}):
        pass
    return seen


check('a splat without metaclass reaches __init_subclass__',
      splat_to_init_subclass, [[('n', 2), ('tag', 'x')]])


def callable_metaclass_from_splat():
    def meta(name, bases, ns, **kw):
        return (name, bases, sorted(k for k in ns if not k.startswith('__')),
                sorted(kw.items()))

    class G(**{'metaclass': meta, 'x': 1}):
        a = 1
    return G


check('a callable metaclass in a splat is called with the namespace',
      callable_metaclass_from_splat, ('G', (), ['a'], [('x', 1)]))


def boundary_from_splat():
    kw = {'boundary': KEEP}

    class F(Flag, **kw):
        A = 1
        B = 2
    return F._boundary_ is KEEP


check('an enum boundary in a splat', boundary_from_splat, True)


# -- the errors -----------------------------------------------------------

def duplicate_metaclass():
    kwds = {'metaclass': type}

    class C(metaclass=type, **kwds):
        pass


check('metaclass named and splatted is refused',
      duplicate_metaclass,
      "TypeError: __build_class__() got multiple values for keyword argument 'metaclass'")


def duplicate_other():
    class C(a=1, **{'a': 2}):
        pass


check('any keyword named and splatted is refused',
      duplicate_other,
      "TypeError: __build_class__() got multiple values for keyword argument 'a'")


def splat_not_a_mapping():
    class C(**3):
        pass


check('a splat that is not a mapping',
      splat_not_a_mapping,
      'TypeError: __build_class__() argument after ** must be a mapping, not int')


def splat_key_not_a_string():
    class C(**{1: 2}):
        pass


check('a splat key that is not a string',
      splat_key_not_a_string, 'TypeError: keywords must be strings')


# -- what a prepared namespace is offered --------------------------------

class LoggingDict(dict):
    def __setitem__(self, key, value):
        self.writes.append(key)
        super().__setitem__(key, value)


class Logged(type):
    @classmethod
    def __prepare__(metacls, name, bases, **kwds):
        d = LoggingDict()
        d.writes = []
        return d

    def __new__(metacls, name, bases, ns, **kwds):
        cls = super().__new__(metacls, name, bases, ns)
        cls.writes = ns.writes
        return cls


def namespace_writes():
    class C(metaclass=Logged):
        foo = 2 + 2
        foo = 42
        bar = 123
    return C.writes, C.__firstlineno__ == namespace_writes.__code__.co_firstlineno + 1


check('the namespace sees __firstlineno__ first and __static_attributes__ last',
      namespace_writes,
      (['__module__', '__qualname__', '__firstlineno__', 'foo', 'foo', 'bar',
        '__static_attributes__'], True))


def static_attributes_value():
    class C(metaclass=Logged):
        def f(self):
            self.z = 3
            self.a = 1
    ns_static = [w for w in C.writes if w == '__static_attributes__']
    return ns_static, C.__static_attributes__


check('the namespace gets the class\'s __static_attributes__',
      static_attributes_value, (['__static_attributes__'], ('a', 'z')))


# -- a class body reads its prepared namespace ---------------------------

class Prefilled(type):
    @classmethod
    def __prepare__(metacls, *args, **kwds):
        d = super().__prepare__(*args, **kwds)
        d['hello'] = 42
        return d


def body_reads_prefilled():
    class C(metaclass=Prefilled):
        seen = hello
    return C.seen, C.hello


check('a body reads a name __prepare__ put in the namespace',
      body_reads_prefilled, (42, 42))


class Strict(dict):
    def __getitem__(self, k):
        if k == 'boom':
            raise RuntimeError('boom read')
        return dict.__getitem__(self, k)


class StrictMeta(type):
    @classmethod
    def __prepare__(metacls, *args, **kwds):
        return Strict()


def namespace_read_error():
    class C(metaclass=StrictMeta):
        v = boom


check('an error other than KeyError reading the namespace is the body\'s',
      namespace_read_error, 'RuntimeError: boom read')


def namespace_miss_reads_builtins():
    class C(metaclass=StrictMeta):
        v = len
    return C.v is len


check('a name the namespace lacks is still read from builtins',
      namespace_miss_reads_builtins, True)


def mismatches():
    return [name + ' ' + got for name, got in RESULTS.items() if got is not True]


if __name__ == '__main__':
    for name, got in RESULTS.items():
        if got is True:
            print('OK', name)
        else:
            print('FAIL', name, got)
