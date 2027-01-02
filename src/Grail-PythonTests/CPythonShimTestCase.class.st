Class {
	#name : 'CPythonShimTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Setup' }
CPythonShimTestCase >> setUp [
	"Ensure the shim library is loaded."

	CPythonShim current.

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testA128BitIntRoundTripsTheAbi3Way [
	"PyO3's abi3 build reads a 128-bit int as two unsigned 64-bit halves
	(PyLong_AsUnsignedLongLongMask, PyNumber_Rshift) and rebuilds one with
	PyLong_FromUnsignedLongLong / PyNumber_Lshift / PyNumber_Or.  The
	PyNumber_* were stubs answering NULL with no error, and the 64-bit
	conversions went through the signed SmallInteger path, so a UUID's int
	killed the gem."

	| shim n |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	n := 16r123456781234567812345678123456FF.
	self assert: (shim callModule: '_shimtest' method: 'test_u128' with: n) equals: n.
	n := (2 raisedTo: 128) - 1.
	self assert: (shim callModule: '_shimtest' method: 'test_u128' with: n) equals: n.
	self assert: (shim callModule: '_shimtest' method: 'test_u128' with: 5) equals: 5

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testABuiltinTypeCalledFromCReadsItsArgument [
	"list(x) and dict(x) called from C answered an empty one: the call went
	through the type's tp_new, which leaves the arguments to tp_init.  set,
	frozenset, slice and bytearray, with no tp_new, could not be called at
	all, and came back from C as other objects.  Values are CPython's."

	| shim call |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	call := [:type :arg | (shim callModule: '_shimtest' method: 'test_call_one'
		with: (self eval: type) with: (self eval: arg)) @env1:__repr__].
	#(
		#('list' '(1, 2)' '[1, 2]')
		#('list' '{"a": 1}.keys()' '[''a'']')
		#('list' 'iter("ab")' '[''a'', ''b'']')
		#('dict' '[("a", 1)]' '{''a'': 1}')
		#('tuple' '[1, 2]' '(1, 2)')
		#('int' '"12"' '12')
		#('bool' '[0]' 'True')
		#('str' '5' '''5''')
		#('bytes' '[65, 66]' 'b''AB''')
		#('float' '"1.5"' '1.5')
		#('set' '[1, 1]' '{1}')
		#('frozenset' '[1, 1]' 'frozenset({1})')
		#('slice' '3' 'slice(None, 3, None)')
		#('bytearray' '[65]' 'bytearray(b''A'')')
		#('complex' '2' '(2+0j)')
		#('lambda t: t is set' 'set' 'True')
		#('lambda t: t is slice' 'slice' 'True')
	) do: [:row | self
		assert: (call value: (row at: 1) value: (row at: 2))
		equals: (row at: 3)]

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testABytesTypeHasItsSecondBasesAttributes [
	"The same for numpy.bytes_, which is (bytes, character); here GenericBytes
	is (bytes, Generic).  An instance had none of bytes' own methods either,
	and its repr, which calls bytes' tp_repr as numpy does, killed the
	process: the slot was NULL.  bytes() of one finds __bytes__ and calls
	it.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
B = d.GenericBytes
b = B(b''ab'')
repr((b.dtype, b.item(), B.make(), B.item(b), b.upper(), b.hex(), b.decode(), b.startswith(b''a''), b.__len__(), b.__eq__(b''ab''), b.__hash__() == hash(b''ab''), hasattr(b, ''nosuch''), b.__bytes__(), bytes(b), type(bytes(b)).__name__, bytearray(b), repr(b), str(b), ''%r'' % (b,), len(b), bytes(B(b''''))))') equals: '(''dtype of GenericBytes'', ''item of GenericBytes'', ''made by GenericBytes'', ''item of GenericBytes'', b''AB'', ''6162'', ''ab'', True, 2, True, True, False, b''ab'', b''ab'', ''bytes'', bytearray(b''ab''), "GenericBytes(b''ab'')", "b''ab''", "GenericBytes(b''ab'')", 2, b'''')'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testACallAnswersCAListItCanReadInline [
	"A list or tuple a Grail callable answers to C is in CPython's layout, so C
	reads it inline.  numpy reads _commastring's list with PyList_GET_ITEM, and
	from a Grail wrapper that took the wrapper's magic for an item pointer:
	np.dtype(''S10,S9'') segfaulted.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr((d.capi(''call_inline'', lambda: [1, ''a'', (2, 3)]), d.capi(''call_inline'', lambda: (4, [5])), d.capi(''call_inline'', lambda: [])))') equals: '([1, ''a'', (2, 3)], [4, [5]], [])'

]

{ #category : 'Grail-Tests - Shim Memory' }
CPythonShimTestCase >> testACallReleasesTheCopiesOfItsArguments [
	"Once a call into a C extension returns, the shim releases the copies it
made of its list and tuple arguments in CPython's layout: its count of
released objects goes up by one for each.  They were never released
(docs/Shim_Memory.md, Step 1).  A copy C hands back to Grail during the
call is kept, because its Grail copy records it as its origin and that
record holds a reference until Step 2; capi('count') does not hand it back.
With GRAIL_SHIM_DEALLOC=off nothing is released."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def released(arg):
    before = d.capi("shim_memory")[1]
    d.capi("count", arg)
    return d.capi("shim_memory")[1] - before
repr((released([1, 2]), released((1, 2))))')
		equals: (CPythonShim current shimFreesCObjects ifTrue: ['(1, 1)'] ifFalse: ['(0, 0)'])

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testACFunctionObjectReprsPicklesAndRoundTrips [
	"A function object C made answers repr, __reduce__ and a __module__ store as
	CPython's builtin_function_or_method does, its type has __bases__, and a
	module function handed to C comes back as the very function Grail reads off
	the module, so pickle's ``obj is getattr(module, name)'' check holds.  numpy's
	ndarray reconstructor failed each of these in turn.  (Pickling d.add itself
	is left out: inside an SUnit eval it raises GemStone error 2727, index
	maintenance, though it works from a script.)  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
m = d.Cell(1).get
f = d.getattr_in_c(d, ''add'')
red = m.__reduce__()
m.__module__ = ''mod.x''
repr((f is d.add, m.__module__, repr(m).startswith(''<built-in method get of _grail_demo.Cell object at 0x''), red[0] == getattr, red[1][1], type(m).__bases__, issubclass(type(m), type)))') equals: '(True, ''mod.x'', True, True, ''get'', (<class ''object''>,), False)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testACFunctionsDocAndTextSignatureSplitAsCPythonSplitsThem [
	"A C function's internal doc is ``name(sig)\n--\n\ndoc'' when Argument Clinic
	wrote it: __doc__ is the text after the ``--'' line, __text_signature__ the
	signature, and inspect.signature reads that, dropping ``$module'' (CPython's
	find_signature / skip_signature).  A doc with no signature is all __doc__, and
	__text_signature__ is None.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, inspect
repr((d.sig_demo.__doc__, d.sig_demo.__text_signature__, str(inspect.signature(d.sig_demo)), d.add.__doc__, d.add.__text_signature__))') equals: '(''A function with a text signature.'', ''($module, a, /, b=2, *, c=None)'', ''(a, /, b=2, *, c=None)'', ''Add two integers.'', None)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAClassOnACTypeHasTheTypesWholeMro [
	"A Python class built on a C type inherits everything the type does, and its
	__mro__ says so.  numpy.float64's subclasses read (F, float64, object): no
	floating, no float.  So issubclass(F, float) was False, numbers.Real did not
	know one, singledispatch took the default for it, and a class made by type()
	had an MRO of itself alone.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, numbers, functools, abc
class F(d.Dual): pass
class G(F): pass
class Z(d.DualC): pass
class S(d.Text): pass
T = type(''T'', (d.Dual,), {''x'': 1})
@functools.singledispatch
def kind(v): return ''object''
kind.register(float, lambda v: ''float'')
kind.register(d.Cell, lambda v: ''cell'')
class Tagged(abc.ABC): pass
Tagged.register(d.Marker)
n = lambda c: [k.__name__ for k in c.__mro__]
f = G(2.5)
repr((n(F), n(G), n(Z), n(S), n(T), [k.__name__ for k in type.mro(G)], F.__bases__ == (d.Dual,), F.__mro__[1] is d.Dual, [issubclass(G, c) for c in (d.Dual, d.Marker, float, complex, numbers.Real, Tagged)], [isinstance(f, c) for c in (d.Dual, d.Marker, float, complex, numbers.Real, Tagged)], isinstance(Z(1j), numbers.Complex), isinstance(S(''a''), str), kind(f), kind(d.Dual(1.5)), kind(d.Cell(1)), kind(S(''a'')), f.hex(), hash(f) == hash(2.5), d.float_inline(f), T.x))') equals: '([''F'', ''Dual'', ''Marker'', ''float'', ''object''], [''G'', ''F'', ''Dual'', ''Marker'', ''float'', ''object''], [''Z'', ''DualC'', ''Marker'', ''complex'', ''object''], [''S'', ''Text'', ''str'', ''object''], [''T'', ''Dual'', ''Marker'', ''float'', ''object''], [''G'', ''F'', ''Dual'', ''Marker'', ''float'', ''object''], True, True, [True, True, True, False, True, True], [True, True, True, False, True, True], True, True, ''float'', ''float'', ''cell'', ''object'', ''0x1.4000000000000p+1'', True, 2.5, 1)'

]

{ #category : 'Grail-Tests - C Type Introspection' }
CPythonShimTestCase >> testAClassOnACTypeListsOnlyItsOwnNames [
	"A Python class on a C type has only its own names in its __dict__, as any
	class has.  It listed some 70 operators besides -- every one Grail's
	ShimForeignSubclass forwards to the C type, whatever the type defines -- so a
	class on a type with no __len__ was Sized, Iterable and Container, and one
	on ndarray Hashable.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
from collections.abc import Sized, Hashable, Iterable, Container
own = lambda T: sorted(k for k in T.__dict__ if k.startswith(''__'') and k not in (''__doc__'', ''__module__'', ''__dict__'', ''__weakref__'', ''__firstlineno__'', ''__static_attributes__''))
abcs = lambda T: [A.__name__ for A in (Sized, Hashable, Iterable, Container) if issubclass(T, A)]
class I(d.Init): pass
class L(d.Init):
    def __len__(self): return 0
class J(I): pass
repr([own(I), own(L), own(J), abcs(I), abcs(L), abcs(J), isinstance(I(), Sized), isinstance(I(), Iterable), isinstance(L(), Sized), len(L())])') equals: '[[], [''__len__''], [], [''Hashable''], [''Sized'', ''Hashable''], [''Hashable''], False, False, True, 0]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAClassOnACTypeMayHaveOtherBases [
	"A C type beside a Python class is the base whose layout the new class has,
	wherever it stands; what each gives follows the MRO.  ``class A(Dual, Mix)''
	was built on Mix with nothing of Dual in it.  Then Mix supplies only what
	the C type has not -- its __init__ and __len__, not its conjugate or
	__repr__ -- and everything when it comes first.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Mix:
    tag = ''mix''
    def __init__(self, *a): self.seen = a
    def __len__(self): return 7
    def __repr__(self): return ''Mix()''
    def conjugate(self): return ''mixed''
    def hi(self): return ''hi''
    @classmethod
    def fromhex(cls, s): return ''mixed '' + s
class A(d.Dual, Mix): pass
class B(Mix, d.Dual): pass
class C(A): pass
class Base(d.Dual): pass
class D(Base, Mix): pass
def row(c):
    x = c(2.5)
    return ([k.__name__ for k in c.__mro__], [k.__name__ for k in c.__bases__], isinstance(x, float), isinstance(x, Mix), x.seen, len(x), repr(x), x.conjugate(), x.hi(), c.tag)
repr([row(c) for c in (A, B, C, D)])') equals: '[([''A'', ''Dual'', ''Marker'', ''float'', ''Mix'', ''object''], [''Dual'', ''Mix''], True, True, (2.5,), 7, ''2.5'', 2.5, ''hi'', ''mix''), ([''B'', ''Mix'', ''Dual'', ''Marker'', ''float'', ''object''], [''Mix'', ''Dual''], True, True, (2.5,), 7, ''Mix()'', ''mixed'', ''hi'', ''mix''), ([''C'', ''A'', ''Dual'', ''Marker'', ''float'', ''Mix'', ''object''], [''A''], True, True, (2.5,), 7, ''2.5'', 2.5, ''hi'', ''mix''), ([''D'', ''Base'', ''Dual'', ''Marker'', ''float'', ''Mix'', ''object''], [''Base'', ''Mix''], True, True, (2.5,), 7, ''2.5'', 2.5, ''hi'', ''mix'')]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAClassOnACTypeRunsTheTypesInit [
	"A Python class on a C type runs the type's __init__, its tp_init, as a
	CPython subtype inherits it: when called, through ``super().__init__()''
	and ``self.__init__()'', and as ``Sub.__init__'', which is the type's slot
	wrapper.  object's ran instead, a no-op, so a subclass of
	numpy.random.PCG64 was left unseeded.  A C type with an __init__ of its own
	on another (InitChild on Init, PCG64 on BitGenerator) runs its own, even
	after the base's has been read.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class A(d.KwInit): pass
class B(d.KwInit):
    def __init__(self, *a, **k):
        super().__init__(*a, **k)
class C(A): pass
class Mix:
    def __init__(self, *a, **k):
        self.mixed = True
        super().__init__(*a, **k)
class D(Mix, d.KwInit): pass
class E(d.KwInit, Mix): pass
d.Init.__init__
class G(d.InitChild): pass
class H(d.InitChild):
    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.h = 1
def again():
    o = A(1)
    o.__init__(9, z=2)
    r = [o.seen[0]]
    o.__init__()
    r.append(o.seen[0])
    A.__init__(o, 4)
    return r + [o.seen[0]]
def fails(f):
    try: f()
    except ValueError as e: return str(e)
repr([A(1, b=2).seen, A().seen, B(1, b=2).seen, B().seen, C(3).seen, again(), A.__init__ is d.KwInit.__init__, ''__init__'' in A.__dict__, D(5).seen, D(5).mixed, E(5).seen, hasattr(E(5), ''mixed''), (G(1, k=2).args, G(1, k=2).kw, G(1).mark), (H(2).mark, H(2).h), fails(lambda: G(fail=1))])') equals: '[((1,), [''b''], [2], [-1]), ((), [], [], []), ((1,), [''b''], [2], [-1]), ((), [], [], []), ((3,), [], [], []), [(9,), (), (4,)], True, False, ((5,), [], [], []), True, ((5,), [], [], []), False, ((1,), {''k'': 2}, ''child''), (''child'', 1), ''InitChild refuses fail'']'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAClassStatementMaySubclassAWheelType [
	"Step 1 of docs/Shim_Foreign_Subclassing.md (option C): ``class Sub(Box)'' succeeds,
	its bases and MRO name the C type, issubclass reaches it, and calling it refuses with
	CPython's ``cannot create'' -- because Box has no tp_new: a static type on object that
	sets none is DISALLOW_INSTANTIATION in CPython, and the shim's PyType_Ready gave it
	object's (Box() answered a bare Box).  It used to raise ``cannot subclass a non-class
	base (ShimForeignObject)'' (numpy's memmap, recarray, record and matrix)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.Box):
    extra = 1
class SubSub(Sub):
    pass
def make(cls):
    try:
        cls()
        return ''created''
    except TypeError as e:
        return str(e).split('':'')[0]
repr((Sub.extra, make(Sub), make(SubSub), make(d.Box), issubclass(SubSub, d.Box), Sub.__bases__ == (d.Box,), SubSub.__mro__ == (SubSub, Sub, d.Box, object)))') equals: '(1, "cannot create ''Sub'' instances", "cannot create ''SubSub'' instances", "cannot create ''_grail_demo.Box'' instances", True, True, True)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAComplexCrossesInCPythonsLayout [
	"A Grail complex crosses as CPython's PyComplexObject, its value at cval, so a
	wheel's PyComplex_Check (an inline compare against PyComplex_Type) passes and
	it reads the parts inline; a complex C makes comes back as one, and the type
	answers ``complex''.  PyComplex_Type was a zeroed placeholder: numpy took 1j
	for an object (np.array(1j) had dtype object), and np.fft refused it.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr((t(d.capi, ''complex_inline'', 1+2j), t(d.capi, ''complex_inline'', complex(-0.5, 0.25)), t(d.capi, ''complex_inline'', 1.5), t(d.capi, ''complex_from''), type(d.capi(''complex_from'')) is complex, t(d.capi, ''build_value'') is not None))') equals: '((True, 1.0, 2.0), (True, -0.5, 0.25), (False,), (1.5-2j), True, True)'

]

{ #category : 'Grail-Tests - C Type Introspection' }
CPythonShimTestCase >> testACTypeAnswersMroAndSubclasses [
	"``T.mro()'' and ``T.__subclasses__()'' of a C type, the latter also as
	``type.__subclasses__(T)'': the Python classes built directly on it.  mro()
	raised (object's, bound to object), __subclasses__() answered object's
	subclasses, and the unbound spelling was an uncatchable
	MessageNotUnderstood.  Only this test's classes are compared: CPython holds
	subclasses weakly, while Grail's record keeps a class for the session, so
	a second run in one session also lists the first run's.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class SubA(d.Init):
    pass
class SubB(d.Init):
    pass
class SubC(SubA):
    pass
repr((d.Vec.mro() == [d.Vec, object], d.Cell.mro() == list(d.Cell.__mro__), [c for c in d.Init.__subclasses__() if c in (SubA, SubB)] == [SubA, SubB], [c for c in type.__subclasses__(d.Init) if c in (SubA, SubB)] == [SubA, SubB], SubA.__subclasses__() == [SubC], d.Vec.__subclasses__()))') equals: '(True, True, True, True, True, [])'

]

{ #category : 'Grail-Tests - C Type Introspection' }
CPythonShimTestCase >> testACTypeDictIsAReadOnlyViewOfItsOwnEntries [
	"``T.__dict__'' of a C type is a mappingproxy of its own entries -- its
	methods as method descriptors, its members -- and refuses a store; __doc__ is
	the type's own doc (None when it sets none) and a method's doc is its ml_doc.
	vars(T) is that mapping, and vars() of an instance with no __dict__ is
	CPython's TypeError.  __dict__ and __doc__ were misses, and vars(T) listed the
	proxy's Smalltalk slots (cPtr, typeName, ...).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
def store():
    d.Cell.__dict__[''x''] = 1
D = d.Cell.__dict__
repr((type(D).__name__, sorted(k for k in D if not k.startswith(''__'')), type(D[''get'']).__name__, D[''get''](d.Cell(4)), t(store)[:2], d.Cell.get.__doc__, d.Cell.__doc__, sorted(k for k in vars(d.Cell) if not k.startswith(''__'')), t(vars, d.Cell(1)), vars(d.make_box(1))))') equals: '(''mappingproxy'', [''describe'', ''get'', ''value''], ''method_descriptor'', 4, (''raised'', ''TypeError''), ''the value'', None, [''describe'', ''get'', ''value''], (''raised'', ''TypeError'', ''vars() argument must have __dict__ attribute''), {})'

]

{ #category : 'Grail-Tests - C Type Introspection' }
CPythonShimTestCase >> testACTypeDictListsTheOperatorsItDefines [
	"A C type's __dict__ has a slot wrapper for each operator slot the type sets
	itself, and ``__hash__ = None'' when it makes itself unhashable, as CPython's
	add_operators puts them there; not the ones it inherits, which a read finds
	on the base that defines them.  BoxChild, on Box, sets __neg__ and an
	unhashable tp_hash.  None of them were listed, so collections.abc, which
	reads these dicts, called ndarray Hashable and neither Sized nor Iterable.
	A sequence's sq_item answers iter() but is no __iter__.  And Box.__dict__,
	whose getset table names __dict__, recursed until the gem ran out of
	memory.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
from collections.abc import Sized, Hashable, Iterable, Container
own = lambda T: sorted(k for k in T.__dict__ if k.startswith(''__'') and k not in (''__doc__'', ''__module__''))
abcs = lambda T: [A.__name__ for A in (Sized, Hashable, Iterable, Container) if issubclass(T, A)]
it = iter(d.Row([1, 2]))
repr([own(d.Box), own(d.BoxChild), own(d.Init), own(d.InitPlain), own(d.Row), d.BoxChild.__dict__[''__hash__''], d.BoxChild.__hash__, d.BoxChild.__add__ is d.Box.__add__, d.Box.__dict__[''__len__''] is d.Box.__len__, d.InitPlain.__new__ is d.Init.__new__, type(d.Box.__dict__[''__dict__'']).__name__, [abcs(T) for T in (d.Box, d.BoxChild, d.Init, d.Row)], next(it), ''__iter__'' in d.Row.__dict__])') equals: '[[''__add__'', ''__bool__'', ''__contains__'', ''__dict__'', ''__eq__'', ''__ge__'', ''__getitem__'', ''__gt__'', ''__hash__'', ''__iter__'', ''__le__'', ''__len__'', ''__lt__'', ''__ne__'', ''__neg__'', ''__radd__''], [''__hash__'', ''__neg__''], [''__init__'', ''__new__''], [], [''__getitem__'', ''__len__'', ''__new__''], None, None, True, True, True, ''getset_descriptor'', [[''Sized'', ''Hashable'', ''Iterable'', ''Container''], [''Sized'', ''Iterable'', ''Container''], [''Hashable''], [''Sized'', ''Hashable'']], 1, False]'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testACTypeRegisteredWithAnABCIsItsSubclass [
	"issubclass() of a C extension's type asks the ABC's own hook, as for a class:
	numpy registers np.number with numbers.Number, and ``issubclass(np.number,
	numbers.Number)'' answered False while numbers.Number.__subclasscheck__
	answered True -- numpy's test_abc failed in every test.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
import numbers
numbers.Integral.register(d.Marker)
repr((issubclass(d.Marker, numbers.Integral), issubclass(d.Dual, numbers.Integral), issubclass(d.Dual, numbers.Real), issubclass(d.Cell, numbers.Integral), isinstance(d.Dual(1.5), numbers.Integral)))') equals: '(True, True, True, False, True)'

]

{ #category : 'Grail-Tests - C Type Introspection' }
CPythonShimTestCase >> testACTypeReprsAsItsClass [
	"repr() and str() of a C type are CPython's type_repr, <class 'module.name'>,
	for a static type, a spec-built one and one with its own metatype, alone and
	inside a container.  They read ``<ShimForeignObject _grail_demo.Cell @0x...>''.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr((repr(d.Cell), str(d.Vec), repr([d.Init]), repr(d.WithMeta), repr(type(d.Cell(1))), d.Cell.__name__, d.Cell.__qualname__, d.Cell.__module__))') equals: '("<class ''_grail_demo.Cell''>", "<class ''_grail_demo.Vec''>", "[<class ''_grail_demo.Init''>]", "<class ''_grail_demo.WithMeta''>", "<class ''_grail_demo.Cell''>", ''Cell'', ''Cell'', ''_grail_demo'')'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testACTypesBytesIsABytesToGrail [
	"The same for numpy.bytes_, which had no operators either: neither + nor []
	nor iteration, and == to a bytes was False.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, os, re, base64, hashlib, struct
B = d.GenericBytes
x = B(b''ab'')
def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return type(e).__name__
repr((os.path.join(b''x'', x), os.path.join(x, x), re.match(b''a'', x).group(), re.compile(x).sub(b''z'', b''xab''), b''-''.join([x, b''c'']), b''xab''.find(x), b''xabx''.split(x), b''xab''.replace(x, b''c''), x in b''xab'', x[0], x[0:1], list(x), list(reversed(x)), 97 in x, b''a'' in x, x + b''c'', b''c'' + x, x + x, x * 2, 2 * x, B(b''%s'') % x, x == b''ab'', b''ab'' == x, x < b''b'', b''b'' > x, hash(x) == hash(b''ab''), {x: 1}[b''ab''], {b''ab'': 1}[x], base64.b64encode(x), hashlib.md5(x).hexdigest(), struct.unpack(''2s'', x), bytes(memoryview(x)), x.decode(), type(x.upper()).__name__, type(x).__name__, x.dtype, isinstance(x, bytes), isinstance(x, d.Generic), t(lambda: x + ''c''), t(lambda: x + 1), t(lambda: x < ''c''), all(x)))') equals: '(b''x/ab'', b''ab/ab'', b''a'', b''xz'', b''ab-c'', 1, [b''x'', b''x''], b''xc'', True, 97, b''a'', [97, 98], [98, 97], True, True, b''abc'', b''cab'', b''abab'', b''abab'', b''abab'', b''ab'', True, True, True, True, True, 1, 1, b''YWI='', ''187ef4436122d1cc2f40dc2b92f0eba0'', (b''ab'',), b''ab'', ''ab'', ''bytes'', ''GenericBytes'', ''dtype of GenericBytes'', True, True, ''TypeError'', ''TypeError'', ''TypeError'', True)'

]

{ #category : 'Grail-Tests - CPython Slot Semantics' }
CPythonShimTestCase >> testACTypesDescriptorsReadAsCPythons [
	"A C type's __dict__ holds the operators that type itself defines, and each
	reads as CPython's: slot wrappers, methods, members and method-wrappers have
	their kind and their type in the repr, a docstring and a signature
	(#2700, #2702).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import re
def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
def own(T):
    return sorted({re.sub('' at 0x[0-9a-f]+'', '''', repr(v)) for v in T.__dict__.values() if ''descriptor'' in type(v).__name__})
b = d.make_box(3)
repr((own(d.BoxChild), own(d.Cell), own(d.Buf), own(d.Init), re.sub(''0x[0-9a-f]+'', '''', repr(b.__add__)), d.Box.__add__.__doc__, d.Box.__radd__.__doc__, d.Box.__len__.__doc__, b.__neg__.__doc__, d.Box.__add__.__text_signature__, d.Box.__len__.__text_signature__, d.BoxChild.__add__.__objclass__, b.__add__.__self__ is b, [T.__dict__.get(''__module__'') for T in (d.InitHeap, d.Row, d.Sealed, d.Box)]))') equals: '(["<slot wrapper ''__neg__'' of ''_grail_demo.BoxChild'' objects>"], ["<member ''value'' of ''_grail_demo.Cell'' objects>", "<method ''__reversed__'' of ''_grail_demo.Cell'' objects>", "<method ''describe'' of ''_grail_demo.Cell'' objects>", "<method ''get'' of ''_grail_demo.Cell'' objects>", "<slot wrapper ''__add__'' of ''_grail_demo.Cell'' objects>", "<slot wrapper ''__radd__'' of ''_grail_demo.Cell'' objects>"], ["<method ''inline'' of ''_grail_demo.Buf'' objects>", "<method ''values'' of ''_grail_demo.Buf'' objects>", "<slot wrapper ''__add__'' of ''_grail_demo.Buf'' objects>", "<slot wrapper ''__buffer__'' of ''_grail_demo.Buf'' objects>", "<slot wrapper ''__radd__'' of ''_grail_demo.Buf'' objects>", "<slot wrapper ''__release_buffer__'' of ''_grail_demo.Buf'' objects>"], ["<member ''args'' of ''_grail_demo.Init'' objects>", "<member ''kw'' of ''_grail_demo.Init'' objects>", "<slot wrapper ''__init__'' of ''_grail_demo.Init'' objects>"], "<method-wrapper ''__add__'' of _grail_demo.Box object at >", ''Return self+value.'', ''Return value+self.'', ''Return len(self).'', ''-self'', ''($self, value, /)'', ''($self, /)'', <class ''_grail_demo.Box''>, True, [''_grail_demo'', ''_grail_demo'', ''_grail_demo'', None])'

]

{ #category : 'Grail-Tests - CPython Slot Semantics' }
CPythonShimTestCase >> testACTypesMethodChecksItsSelf [
	"A method or operator of a C type taken off the type refuses an object of
	another type, or none: np.ndarray.sum(3) answered 3.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import re
def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
repr((t(lambda: d.Cell.get()), t(lambda: d.Cell.get(3)), t(lambda: d.Box.__add__(3, 4)), t(lambda: d.Box.__add__()), t(lambda: d.Cell.get.__get__(3))))') equals: '(''TypeError: unbound method Cell.get() needs an argument'', "TypeError: descriptor ''get'' for ''_grail_demo.Cell'' objects doesn''t apply to a ''int'' object", "TypeError: descriptor ''__add__'' requires a ''_grail_demo.Box'' object but received a ''int''", "TypeError: descriptor ''__add__'' of ''_grail_demo.Box'' object needs an argument", "TypeError: descriptor ''get'' for ''_grail_demo.Cell'' objects doesn''t apply to a ''int'' object")'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testACTypesStrIsAStrToGrail [
	"Grail's own code can use a C type's str as the str it is.  numpy.str_ was
	an opaque proxy, which no test for a string accepted and no primitive
	took: '-'.join raised a TypeError, and os.path.join, re.match, html.escape
	and str.strip ended the process.  It is still the C object to C, and has
	the C type's own attributes.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, os, re, json, html, string, enum
S = d.GenericStr
x, y = S(''ab''), S(''a<b'')
m = re.match(''(a)'', x)
repr((os.path.join(''x'', x), os.path.join(x, ''x''), os.path.join(x, x), re.match(''a'', x).group(), re.match(x, ''abc'').group(), m.string is x, re.sub(''a'', ''z'', x), re.split(S('',''), S(''a,b'')), ''-''.join([x, ''c'']), ''xab''.find(x), ''xabx''.split(x), ''abx''.strip(x), ''xab''.replace(x, ''c''), x in ''xab'', ''xab''.startswith((x, ''q'')), html.escape(y), html.unescape(S(''&lt;'')), json.dumps({x: x}), string.Template(S(''$a'')).substitute(a=x), enum.Enum(S(''E''), S(''A B'')).A.name, int(S(''12'')), float(S(''1.5'')), getattr(''x'', S(''upper''))(), {x: 1}[''ab''], {''ab'': 1}[x], sorted([x, ''aa'']), ''%s'' % x, x == ''ab'', ''ab'' == x, ''ab'' < S(''b''), type(x).__name__, type(x.upper()).__name__, type(str(x)).__name__, x.dtype, isinstance(x, str), isinstance(x, S), isinstance(x, d.Generic), isinstance(''ab'', S), [c for c in str.__subclasses__() if ''Foreign'' in c.__name__]))') equals: '(''x/ab'', ''ab/x'', ''ab/ab'', ''a'', ''ab'', True, ''zb'', [''a'', ''b''], ''ab-c'', 1, [''x'', ''x''], ''x'', ''xc'', True, False, ''a&lt;b'', ''<'', ''{"ab": "ab"}'', ''ab'', ''A'', 12, 1.5, ''X'', 1, 1, [''aa'', ''ab''], ''ab'', True, True, True, ''GenericStr'', ''str'', ''str'', ''dtype of GenericStr'', True, True, True, False, [])'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testACTypesStrThatHasItsOwnUpperKeepsIt [
	"A C type that redefines one of str's methods is asked for it: Grail
	compiles x.upper() as a message a plain string would answer.  And a copy
	of a C type's str is text, not the C object: html.escape changes a copy
	in place, and its answer read as the text it was copied from.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, html
x = d.LoudStr(''ab'')
y = d.GenericStr(''a<b'')
repr((x.upper(), x.lower(), len(x), x + ''c'', x == ''ab'', isinstance(x, str), type(x).__name__, html.escape(y), y, y.replace(''<'', ''x''), y, str(y)))') equals: '("LoudStr''s upper of ab", ''ab'', 2, ''abc'', True, True, ''LoudStr'', ''a&lt;b'', ''a<b'', ''axb'', ''a<b'', ''a<b'')'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testACTypeWithNoInitRunsItsBases [
	"A C type with no tp_init of its own, on one that has one, runs its base's
	when called, as CPython's type_ready copies tp_init down: InitPlain (static)
	and InitHeap (from a spec) on Init.  The shim's PyType_Ready and
	type_from_spec left it NULL, so ``InitPlain(1).args'' was None, and
	``InitPlain.__init__'' answered object's.  inherits_init(T) reads the slot
	off the struct, as a wheel's C does.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Q(d.InitPlain): pass
class R(d.InitHeap):
    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.r = 1
o = d.InitPlain.__new__(d.InitPlain)
d.InitPlain.__init__(o, 9)
repr([(d.InitPlain(1, k=2).args, d.InitPlain(1, k=2).kw), (d.InitPlain().args, d.InitPlain().kw), (d.InitHeap(3).args, d.InitHeap(3, z=1).kw), (d.InitChild(6).args, d.InitChild(6).mark), Q(7).args, (R(8).args, R(8).r), o.args, [d.inherits_init(T) for T in (d.InitPlain, d.InitHeap, d.InitChild)], d.InitPlain.__init__ is d.Init.__init__, d.InitHeap.__init__ is d.Init.__init__, ''__init__'' in d.InitPlain.__dict__])') equals: '[((1,), {''k'': 2}), ((), None), ((3,), {''z'': 1}), ((6,), ''child''), (7,), ((8,), 1), (9,), [True, True, False], True, True, False]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testACTypeWithTwoBasesHasItsC3Mro [
	"A C type whose second base is float or complex -- numpy.float64 is
	(numpy.floating, float) -- has CPython's C3 MRO, so it is a float to
	isinstance, issubclass and the numbers ABCs, an instance reaches float's and
	complex's own methods (hex, __complex__, conjugate, __format__), and
	complex() of one keeps its imaginary part.  The MRO followed tp_base alone:
	isinstance(np.float64(1), float) was False and complex(np.complex128(2-1j))
	was (2+0j).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
import numbers
numbers.Integral.register(d.Marker)
x, z = d.Dual(2.5), d.DualC(1-2j)
repr(([c.__name__ for c in d.Dual.__mro__], [c.__name__ for c in d.DualC.__mro__], isinstance(x, float), isinstance(z, complex), issubclass(d.Dual, float), isinstance(x, numbers.Real), isinstance(x, numbers.Integral), isinstance(d.Cell(1), numbers.Integral), t(x.hex), format(x, ''.2f''), f''{x:>6}'', complex(z), t(z.conjugate), complex(x), issubclass(type(d.WithMeta), type), issubclass(d.Cell, type), repr(x), str(z)))') equals: '([''Dual'', ''Marker'', ''float'', ''object''], [''DualC'', ''Marker'', ''complex'', ''object''], True, True, True, True, True, False, ''0x1.4000000000000p+1'', ''2.50'', ''   2.5'', (1-2j), (1+2j), (2.5+0j), True, False, ''2.5'', ''(1-2j)'')'

]

{ #category : 'Grail-Tests - FastAPI Phase 6' }
CPythonShimTestCase >> testADictLookupOnAnUnhashableKeyReportsOrSuppressesItsError [
	"A dict lookup on an unhashable key raises TypeError.  PyDict_GetItem must
	SUPPRESS it (and keep an error already set); PyDict_GetItemRef,
	PyDict_GetItemWithError and PyDict_Contains must REPORT it.  The shim left
	it pending in GCI instead, PyDict_GetItemRef answered absent on top of it,
	and a later unrelated call raised the stale TypeError -- pydantic_core's
	Literal validator, which takes the TypeError as a miss, then panicked with
	a Rust ``capacity overflow'' (FastAPI's ``Schema(type=[...])'').  The
	TypeError also searched Grail's handlers from inside the C call, so a
	script's own ``except'' caught it on top of C frames."

	| shim d |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	d := dict new.
	d at: 'string' put: 1.
	self
		assert: (shim callModule: '_shimtest' method: 'test_dict_unhashable'
			with: d with: (list withAll: #('string')) with: 'string')
		equals: 'GetItem:NULL+none Ref:-1+TypeError WithError:NULL+TypeError Contains:-1+TypeError Preserved:yes Good:1+none'

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testADottedExtensionNameCallsPositionally [
	"#1433 cause 2: shimCall read any dot in the module name as the combined
	'module.method' form, so every positional call into an extension loaded
	inside a package -- markupsafe._speedups, numpy._core._multiarray_umath --
	looked up the top-level package and failed 'Module not found'."

	| soPath mod |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	mod := CPythonShim loadDynamicModule: 'grailpkg._grail_demo' fromPath: soPath.
	self assert: (mod @env1:_add: { 3 . 4 } kw: nil) equals: 7

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testAFailedExtensionLoadLeavesSysModules [
	"An extension module whose exec slot fails is not left in sys.modules (a
	second import used to find the half-built module), and importing it again
	fails again.  Which exception it is differs deliberately -- ImportError.gs
	explains why -- so only that both raise is compared.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_nestbad.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_nestbad.so not built'].
	self assert: (self eval: 'import sys
def fails():
    try:
        __import__(''_grail_nestbad'')
        return False
    except (ImportError, RuntimeError):
        return True
repr((fails(), ''_grail_nestbad'' in sys.modules, fails(), ''_grail_nest1'' in sys.modules))') equals: '(True, False, True, True)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAFloatCrossesWithItsValueAtObFval [
	"A wheel reads a float with the inline PyFloat_AS_DOUBLE; a Grail float's wrapper held
	its OOP there, and numpy's np.subtract(2.0, 0.0) answered -6e-323."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.float_inline(2.5), d.float_inline(-0.125), d.float_inline(1e300)))') equals: '(2.5, -0.125, 1e+300)'

]

{ #category : 'Grail-Tests - NumPy Dispatch' }
CPythonShimTestCase >> testAGeneratorDispatcherIsIteratedInGrail [
	"Some of numpy's dispatchers are generators.  C cannot iterate a Grail generator from a
	callback (its body runs on its own GsProcess); Grail can."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def _gdisp(*xs):
    yield from xs
repr(d.Dispatcher(_gdisp, lambda *xs: sum(xs))(1, 2, 3))') equals: '6'

]

{ #category : 'Grail-Tests - FastAPI Phase 6' }
CPythonShimTestCase >> testAGeneratorStartedInsideACallbackRuns [
	"A generator's body runs on a forked GsProcess, and the VM refuses a
	process switch while a user action is active -- uncontinuably.  So a
	generator started inside a C extension's callback ended the thread at its
	first next(): pydantic_core repring a model (``''.join(... for ...)'') for
	a ValidationError message, FastAPI's ResponseValidationError.  Such a
	generator now runs inline; what it yields, returns and raises reaches the
	consumer in CPython's order."

	| shim fn |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	fn := self eval: 'def f(xs):
    def gen():
        for x in xs:
            yield str(x)
    def failing():
        yield 1
        yield 2
        raise KeyError("k")
    out = []
    try:
        for v in failing():
            out.append(v)
    except KeyError:
        out.append("caught")
    return "-".join(gen()) + "|" + "".join(c for c in "ab") + "|" + repr(out)
f'.
	self
		assert: (shim callModule: '_shimtest' method: 'test_call_one'
			with: fn with: (list withAll: #(1 2 3)))
		equals: '1-2-3|ab|[1, 2, ''caught'']'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAKeywordListReachesACMethodInCPythonsLayout [
	"A keyword argument to a C method of a wheel's object reaches C in CPython's
layout when it is a list or tuple.  The shim's builtin-method call took the
keyword values out of a Grail dict as Grail objects, and C read the list's
wrapper as items: numpy's ndarray.view(dtype=[...]) segfaulted.  Values are
CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.Buf()
repr([b.inline(seq=s) for s in ([(''a'', ''i4''), (''b'', ''f4'', (2,))], [1, 2, 3], (4, 5), [])] + [b.inline()])') equals: '[[2, 3], [1, 2, 3], [4, 5], [], None]'

]

{ #category : 'Grail-Tests - NumPy Dispatch' }
CPythonShimTestCase >> testALikeDispatcherAndADispatcherErrorGoThroughC [
	"A like= dispatcher (no relevant_arg_func) is left to C, and so is a call its dispatcher
	rejects: it runs again there and raises as numpy would."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def _disp(x):
    return (x,)
f = d.Dispatcher(_disp, lambda x: x)
def err():
    try:
        f(1, 2)
    except TypeError as e:
        return str(e)
repr((d.Dispatcher(None, lambda x: x * 3)(5), err()))') equals: '(15, ''_disp() takes 1 positional argument but 2 were given'')'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testAListPassedByKeywordIsTheCallersList [
	"A list passed by keyword reaches C as one passed by position does: in
	CPython's layout, which C reads inline, and as the caller's list when C keeps
	it or appends to it.  C read it from the keyword dict as a Grail wrapper, so
	numpy.random.SeedSequence(entropy=[1, 2, 3]) never came back.  KwInit's last
	item is the length of each list or tuple.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.KwInit):
    def __init__(self, **k):
        d.KwInit.__init__(self, **k)
L = [1]
r = [d.KwInit(a=[1, 2, 3], b=(1, 2), c=''x'', d=[]).seen, d.KwInit(a=[[1, 2], (3,)], b=([1],)).seen]
r.append((d.KwInit(grow=L).seen[2][0] is L, L[:]))
r.append((Sub(grow=L).seen[3], d.Vec()(grow=L), L[:]))
both = d.KwInit(a=L, b=L)
L.append(''later'')
r.append((both.seen[2][0] is L, both.seen[2][1] is L, both.seen[2][0][-1]))
repr(r)') equals: '[((), [''a'', ''b'', ''c'', ''d''], [[1, 2, 3], (1, 2), ''x'', []], [3, 2, -1, 0]), ((), [''a'', ''b''], [[[1, 2], (3,)], ([1],)], [2, 1]), (True, [1, None]), ([2], (''vectorcall'', 0, (''grow'',)), [1, None, None, None]), (True, True, ''later'')]'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAManagedDictIsTheInstancesOwn [
	"A type with Py_TPFLAGS_MANAGED_DICT leaves its instances' dict to the
	interpreter, and the shim had no place for one.  Cython's function type is
	such a type.  managed_dict_stale counts new instances that have a freed
	one's attribute.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f):
    try: return f()
    except Exception as e: return (type(e).__name__, str(e))
r = []
for T in (d.Managed, d.ManagedChild):
    class S(T): k = 5
    o, p, s, e = T(), T(), S(), {"q": 2}
    o.zz = 1
    s.a = 1
    r.append((T.__dictoffset__, o.zz, dict(o.__dict__), hasattr(p, "zz"), s.a, s.k, s.__dict__))
    o.__dict__ = e
    o.r = 3
    del o.q
    r.append((o.__dict__ is e, e, t(lambda: o.zz), t(lambda: delattr(o, "nope"))))
    r.append((t(lambda: setattr(o, "__dict__", 3)), t(lambda: delattr(o, "__dict__")), d.managed_dict_stale(T)))
repr(r)') equals: '[(-1, 1, {''zz'': 1}, False, 1, 5, {''a'': 1}), (True, {''r'': 3}, (''AttributeError'', "''_grail_demo.Managed'' object has no attribute ''zz''"), (''AttributeError'', "''_grail_demo.Managed'' object has no attribute ''nope''")), ((''TypeError'', "__dict__ must be set to a dictionary, not a ''int''"), (''TypeError'', ''cannot delete __dict__''), 0), (-1, 1, {''zz'': 1}, False, 1, 5, {''a'': 1}), (True, {''r'': 3}, (''AttributeError'', "''_grail_demo.ManagedChild'' object has no attribute ''zz''"), (''AttributeError'', "''_grail_demo.ManagedChild'' object has no attribute ''nope''")), ((''TypeError'', "__dict__ must be set to a dictionary, not a ''int''"), (''TypeError'', ''cannot delete __dict__''), 0)]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAMetaclassMroOnACTypeNamesItsClasses [
	"A metaclass's mro() over type.mro(cls) sees the C type's classes and may
	answer them; super() still reaches the C type.  It saw Grail's
	ShimForeignSubclass.  A generic base beside a C type is accepted, and an
	MRO that cannot be made names the C type.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, typing
class Upper(type):
    def mro(cls):
        cls.saw = [k.__name__ for k in type.mro(cls)]
        return type.mro(cls)
class M(d.Dual, metaclass=Upper):
    def hex(self): return ''M '' + super().hex()
class P(d.Text, typing.Generic[typing.TypeVar(''V'')]): pass
def bad(*bases):
    try: return type(''Bad'', bases, {}).__mro__
    except TypeError as e: return str(e)
class F(d.Dual): pass
repr((M.saw, [k.__name__ for k in M.__mro__], M(2.5).hex(), [k.__name__ for k in P.__mro__], bad(d.Dual, F).replace(''\n'', '' '')))') equals: '([''M'', ''Dual'', ''Marker'', ''float'', ''object''], [''M'', ''Dual'', ''Marker'', ''float'', ''object''], ''M 0x1.4000000000000p+1'', [''P'', ''Text'', ''str'', ''Generic'', ''object''], ''Cannot create a consistent method resolution order (MRO) for bases Dual, F'')'

]

{ #category : 'Grail-Tests - NumPy Printing' }
CPythonShimTestCase >> testAMetatypeGetsetIsReadOffTheType [
	"On a TYPE, a getset of its metatype is a data descriptor and comes first, as in
	CPython's type_getattro.  numpy's _DTypeMeta gives each DType class ``_legacy'', and
	dtype.name reads ``type(dtype)._legacy'' -- so str(dtype) failed."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.WithMeta._legacy, type(d.WithMeta).__name__))') equals: '(''legacy:_grail_demo.WithMeta'', ''Meta'')'

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testAMethodReadOffAWheelTypeIsAStableDescriptor [
	"An instance method or a getset read off a wheel's TYPE answered nothing.
	numpy reads ndarray.__array_finalize__ and four more this way and compares
	later lookups against them by identity.  31 = an object (1), the same one
	twice (2), a method_descriptor (4), the property too (8), callable (16)."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_type_descriptors') equals: 31

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testAModuleDictOnlyNameIsAnAttribute [
	"numpy stores its ufuncs with PyDict_SetItemString into PyModule_GetDict.
	A module attribute read from C, and the export Grail builds the module
	from, both looked only at the PyModule_AddObject table."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_module_dict_attr') equals: 7.
	self assert: ((shim moduleAttrs: '_shimtest') at: #DICT_ONLY otherwise: nil) equals: 7

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testAModuleFunctionCrossesAsItsBuiltinFunction [
	"A function of a dynamically loaded C module reached C as a wrapper of the
	Grail BoundMethod it is read as, so a type test against PyCFunction_Type
	failed -- numpy's add_docstring, and ``import numpy'' with it
	(_core/overrides.py).  It now crosses as the module's own
	builtin_function_or_method.  The answer is CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.function_name(d.add), d.function_name(d.scale), d.function_name(1)))') equals: '(''add'', ''scale'', None)'

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testAModuleFunctionCrossesAsOneObject [
	"Each crossing hands C the same function object, so a docstring written
	into it, or a pointer compared, holds from one call to the next."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.same_object(d.add, d.add))') equals: 'True'

]

{ #category : 'Grail-Tests - CPython Shim' }
CPythonShimTestCase >> testAnArgumentErrorReadsAsCPythons [
	"PyArg_Parse, PyArg_ParseTuple, PyArg_ParseTupleAndKeywords and
	PyArg_UnpackTuple word an error as CPython does (#2699): the function's name
	with its parentheses, the place in a nested tuple, a format's own message
	after a semicolon.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def p(how, fmt, args, name=''parse''):
    try:
        return d.capi(name, how, fmt, args)
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
T, K, S = ''tuple'', ''keywords'', ''single''
repr([t(d.kw_conv, 1, 2), t(d.capi, ''parse_subtype'', (1,)), t(d.capi, ''parse_paren'', (''x'', ''u'')), t(d.capi, ''parse_paren'', ((1, (), 2), ''u'')), t(d.capi, ''parse_paren'', ((1, ()), ''u'')), p(T, ''s;my own text'', (5,)), p(T, ''i;my own text'', ()), p(T, ''i:f'', ()), p(T, ''i'', (1, 2)), p(T, ''|i:f'', (1, 2)), p(T, ''i:f'', [1]), p(T, ''((s)):f'', (((5,),),)), p(T, ''((s)):f'', ((5,),)), p(T, ''(i):f'', ([5, 6],)), p(T, ''(i):f'', ([5],)), p(T, ''(O&):f'', ((None,),)), p(T, ''q:f'', (1,)), p(S, ''i:f'', 5), p(S, ''s:f'', 5), p(S, ''(s)'', (5,)), p(S, ''|i:f'', 1), p(K, ''s;own text'', (5,)), p(K, ''(s):f'', ((5,),)), p(K, ''|q:f'', ()), p(K, ''ii:f'', (1,)), p(K, '':f'', (1,)), p(''f'', (1, 2), (), ''unpack''), p(''f'', (1, 1), (1, 2), ''unpack''), p(''f'', (0, 2), (1, 2, 3), ''unpack''), p(None, (1, 2), (), ''unpack''), p(''f'', (1, 3), (1, 2), ''unpack'')])') equals: '[''TypeError: kw_conv() argument 2 must be str, not int'', ''TypeError: parse_subtype() argument 1 must be _grail_demo.Marker, not int'', ''TypeError: parse_paren() argument 1 must be 3-item tuple, not str'', ''TypeError: parse_paren() argument 1, item 2 must be str, not int'', ''TypeError: parse_paren() argument 1 must be tuple of length 3, not 2'', ''TypeError: my own text'', ''TypeError: my own text'', ''TypeError: f() takes exactly 1 argument (0 given)'', ''TypeError: function takes exactly 1 argument (2 given)'', ''TypeError: f() takes at most 1 argument (2 given)'', ''SystemError: new style getargs format but argument is not a tuple'', ''TypeError: f() argument 1, item 0, item 0 must be str, not int'', ''TypeError: f() argument 1, item 0 must be 1-item tuple, not int'', ''TypeError: f() argument 1 must be sequence of length 1, not 2'', 5, ''SystemError: f() argument 1, item 0 (unspecified)'', ''SystemError: f() argument 1 (impossible<bad format char>)'', 5, ''TypeError: f() argument must be str, not int'', ''TypeError: argument 1 must be str, not int'', ''SystemError: old style getargs format uses new features'', ''TypeError: own text'', ''TypeError: f() argument 1, item 0 must be str, not int'', None, "SystemError: more argument specifiers than keyword list entries (remaining format:''i:f'')", ''SystemError: More keyword list entries (1) than format specifiers (0)'', ''TypeError: f expected at least 1 argument, got 0'', ''TypeError: f expected 1 argument, got 2'', ''TypeError: f expected at most 2 arguments, got 3'', ''TypeError: unpacked tuple should have at least 1 element, but has 0'', 2]'

]

{ #category : 'Grail-Tests - NumPy Dispatch' }
CPythonShimTestCase >> testAnArgumentWithNdarraysArrayFunctionIsNotAnOverride [
	"An argument whose __array_function__ is ndarray's -- the default -- or that has none
	(a wheel object without one, a Grail int) lets Grail call the implementation itself,
	as numpy's C does; nested four deep, so a wrong answer reached the nesting limit of
	two that GemStone had before 4.0.0.a8."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
D = d.Dispatcher
def _disp(x):
    return (x,)
def nest(depth, f):
    for _ in range(depth):
        f = (lambda g: D(_disp, lambda x: g(x)))(f)
    return f
def _impl(x):
    return ''impl''
repr((nest(4, D(_disp, _impl))(d.NdLike()), nest(4, D(_disp, _impl))(d.make_box(1)), nest(4, D(_disp, _impl))(7)))') equals: '(''impl'', ''impl'', ''impl'')'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAnArrayConcatenatesAndRepeats [
	"array.array's + and += with another array of its typecode, * and *= by an
	integer from either side, and a slice that is an array.  Grail's list-backed
	array had none of them, and hypothesis builds a table with
	``array(''H'', [0]) * n'' at module scope.  Values are CPython's."

	self assert: (self eval: 'def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
from array import array
def ints(a):
    return (type(a).__name__, a.typecode, a.tolist())
a = array(''i'', [1])
b = a
a += array(''i'', [2])
a *= 2
repr((ints(array(''H'', [0]) * 3), ints(2 * array(''H'', [1, 2])), ints(array(''i'', [1]) + array(''i'', [2, 3])), a is b, a.tolist(), ints(array(''i'', [1, 2, 3])[1:]), t(lambda: array(''i'', [1]) + [2]), t(lambda: array(''i'', [1]) + array(''h'', [2]))))') equals: '((''array'', ''H'', [0, 0, 0]), (''array'', ''H'', [1, 2, 1, 2]), (''array'', ''i'', [1, 2, 3]), True, [1, 2, 1, 2], (''array'', ''i'', [2, 3]), (''raised'', ''TypeError'', ''can only append array (not "list") to array''), (''raised'', ''TypeError'', ''bad argument type for built-in operation''))'

]

{ #category : 'Grail-Tests - NumPy Dispatch' }
CPythonShimTestCase >> testAnArrayFunctionOverrideStillReceivesTheCall [
	"An argument with an __array_function__ of its own -- a Grail class's, or a wheel type's
	other than ndarray's -- is left to C, which hands it the call."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Over:
    def __array_function__(self, func, types, args, kwargs):
        return (''python override'', func is f, len(args), sorted(kwargs))
f = d.Dispatcher(lambda a, b=None: (a, b), lambda a, b=None: ''impl'')
repr((f(Over(), b=2), f(d.OverLike(), 5)[0], f(d.OverLike(), 5)[1][1], f(d.NdLike(), 5)))') equals: '((''python override'', True, 1, [''b'']), ''overridden'', 5, ''impl'')'

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testANativeTypeInstanceIsItsTypesSubtype [
	"A datetime.date -- a natively implemented type -- crossed typed as
	``object'', so PyObject_TypeCheck against the date type failed and
	pydantic_core refused a real date."

	| shim pair |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	pair := self eval: 'import datetime
(datetime.date(2017, 1, 1), datetime.date, datetime.datetime)'.
	self assert: (shim callModule: '_shimtest' method: 'test_type_check'
		with: (pair at: 1) with: (pair at: 2)) equals: true.
	self assert: (shim callModule: '_shimtest' method: 'test_type_check'
		with: (pair at: 1) with: (pair at: 3)) equals: false

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAnEnumOnACTypeIsRefused [
	"CPython makes this enum.  Grail cannot yet -- a member would need a body in
	the C type's layout -- and says so, where it ended the process with a
	MessageNotUnderstood no Python code could catch."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, enum
def t():
    try:
        class E(d.Dual, enum.Enum):
            X = 2.5
    except TypeError as e: return str(e)
repr(t())') equals: '"Grail cannot yet make an Enum of the C type ''Dual''"'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAnErrorInTheDictApiIsPendingInC [
	"PyDict_DelItem and its neighbours raised on top of C's frames, so deleting
	a missing attribute of a C type's instance with a dict ran until the memory
	was gone.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f):
    try: return f()
    except Exception as e: return (type(e).__name__, str(e))
class H:
    def __hash__(self): raise ValueError("no hash")
x = {"a": 1}
b = d.make_box(1)
b.u = 1
r = [t(lambda: d.capi(op, x, k)) for op in ("dict_del", "dict_set", "dict_setdefault", "dict_has") for k in ([], H())]
r += [t(lambda: d.capi(op, x, k)) for op, k in (("dict_del", "nope"), ("dict_merge", {"b": 2}), ("dict_pop", "zz"), ("dict_pop", "b"), ("dict_del", "a"))]
r += [x, t(lambda: delattr(b, "nope")), t(lambda: delattr(b, "u")), b.__dict__, d.capi("dict_pop", {}, [])]
repr(r)') equals: '[(''TypeError'', "cannot use ''list'' as a dict key (unhashable type: ''list'')"), (''ValueError'', ''no hash''), (''TypeError'', "cannot use ''list'' as a dict key (unhashable type: ''list'')"), (''ValueError'', ''no hash''), (''TypeError'', "cannot use ''list'' as a dict key (unhashable type: ''list'')"), (''ValueError'', ''no hash''), (''TypeError'', "cannot use ''list'' as a dict key (unhashable type: ''list'')"), (''ValueError'', ''no hash''), (''KeyError'', "''nope''"), None, ''absent'', 2, None, {}, (''AttributeError'', "''_grail_demo.Box'' object has no attribute ''nope''"), None, {}, ''absent'']'

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testAnErrorSetAsATypeAndAValueIsAnInstance [
	"An error C sets as a type and a value is that type's instance, made as
	CPython makes it, for an extension's own type, a Python class over it, a
	Python exception class and a built-in one.  The first three were raised as
	their nearest built-in base, so ``except'' with the type itself caught
	nothing (#4063).  The expected text is what CPython 3.14 prints for this
	extension."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, copy
try: d.error_as(''object'', None, ''x'')
except Exception as e: C = type(e)
P = d.PlainError
class Sub(C): pass
class Mine(ValueError):
    pass
class Init(Exception):
    def __init__(self, a, b=2): self.a = a; self.b = b; super().__init__(a)
    def __str__(self): return ''Init %r %r'' % (self.a, self.b)
class Quiet(C):
    def __init__(self, a): self.a = a
class New(C):
    def __new__(cls, a): return super().__new__(cls, a + ''!'', 1)
def made(f):
    try: e = f()
    except Exception as x: return (type(x).__name__, str(x))
    return (type(e).__name__, e.args, str(e), repr(e), getattr(e, ''code'', None), e.__dict__)
def t(how, c, v):
    try: d.error_as(how, c, v)
    except BaseException as e:
        return (how, type(e).__name__, type(e) is (c if c not in (None, True) else P if c else C), isinstance(e, ValueError), e.args, str(e), getattr(e, ''code'', None), getattr(e, ''b'', None), repr(e.__cause__))
def rows():
    r = []
    for c in (None, True, Sub, Mine, Init, KeyError):
        for how, v in ((''object'', ''text''), (''object'', (''a'', 5)), (''object'', None), (''object'', 3), (''none'', None), (''string'', ''text''), (''format'', ''x''), (''restore'', ''back''), (''cause'', ''c'')):
            r.append(t(how, c, v))
    r.append(t(''object'', None, ''refused'')); r.append(t(''string'', None, ''refused'')); r.append(t(''object'', None, C(''given''))); r.append(t(''object'', Mine, Mine(1, 2)))
    r += [made(lambda: C(''a'')), made(lambda: C(''a'', 5)), made(lambda: C(''refused'')), made(lambda: Sub()), made(lambda: Quiet(''q'')), made(lambda: New(''n'')), made(lambda: copy.copy(Sub(''s'', 1))), made(lambda: P(''p'', 1))]
    r.append((''__repr__'' in C.__dict__, ''__str__'' in C.__dict__))
    try: d.error_as(''object'', None, ''text'')
    except C as e: r.append(''caught'')
    return r
repr(rows())') equals: '[(''object'', ''CodedError'', True, True, (''text'',), ''text'', 43, None, ''None''), (''object'', ''CodedError'', True, True, (''a'', 5), "(''a'', 5)", 44, None, ''None''), (''object'', ''CodedError'', True, True, (), '''', 42, None, ''None''), (''object'', ''CodedError'', True, True, (3,), ''3'', 43, None, ''None''), (''none'', ''CodedError'', True, True, (), '''', 42, None, ''None''), (''string'', ''CodedError'', True, True, (''text'',), ''text'', 43, None, ''None''), (''format'', ''CodedError'', True, True, (''x and 7'',), ''x and 7'', 43, None, ''None''), (''restore'', ''CodedError'', True, True, (''back'',), ''back'', 43, None, ''None''), (''cause'', ''CodedError'', True, True, (''c'',), ''c'', 43, None, "KeyError(''why'')"), (''object'', ''PlainError'', True, True, (''text'',), "plain (''text'',)", None, None, ''None''), (''object'', ''PlainError'', True, True, (''a'', 5), "plain (''a'', 5)", None, None, ''None''), (''object'', ''PlainError'', True, True, (), ''plain ()'', None, None, ''None''), (''object'', ''PlainError'', True, True, (3,), ''plain (3,)'', None, None, ''None''), (''none'', ''PlainError'', True, True, (), ''plain ()'', None, None, ''None''), (''string'', ''PlainError'', True, True, (''text'',), "plain (''text'',)", None, None, ''None''), (''format'', ''PlainError'', True, True, (''x and 7'',), "plain (''x and 7'',)", None, None, ''None''), (''restore'', ''PlainError'', True, True, (''back'',), "plain (''back'',)", None, None, ''None''), (''cause'', ''PlainError'', True, True, (''c'',), "plain (''c'',)", None, None, "KeyError(''why'')"), (''object'', ''Sub'', True, True, (''text'',), ''text'', 43, None, ''None''), (''object'', ''Sub'', True, True, (''a'', 5), "(''a'', 5)", 44, None, ''None''), (''object'', ''Sub'', True, True, (), '''', 42, None, ''None''), (''object'', ''Sub'', True, True, (3,), ''3'', 43, None, ''None''), (''none'', ''Sub'', True, True, (), '''', 42, None, ''None''), (''string'', ''Sub'', True, True, (''text'',), ''text'', 43, None, ''None''), (''format'', ''Sub'', True, True, (''x and 7'',), ''x and 7'', 43, None, ''None''), (''restore'', ''Sub'', True, True, (''back'',), ''back'', 43, None, ''None''), (''cause'', ''Sub'', True, True, (''c'',), ''c'', 43, None, "KeyError(''why'')"), (''object'', ''Mine'', True, True, (''text'',), ''text'', None, None, ''None''), (''object'', ''Mine'', True, True, (''a'', 5), "(''a'', 5)", None, None, ''None''), (''object'', ''Mine'', True, True, (), '''', None, None, ''None''), (''object'', ''Mine'', True, True, (3,), ''3'', None, None, ''None''), (''none'', ''Mine'', True, True, (), '''', None, None, ''None''), (''string'', ''Mine'', True, True, (''text'',), ''text'', None, None, ''None''), (''format'', ''Mine'', True, True, (''x and 7'',), ''x and 7'', None, None, ''None''), (''restore'', ''Mine'', True, True, (''back'',), ''back'', None, None, ''None''), (''cause'', ''Mine'', True, True, (''c'',), ''c'', None, None, "KeyError(''why'')"), (''object'', ''Init'', True, False, (''text'',), "Init ''text'' 2", None, 2, ''None''), (''object'', ''Init'', True, False, (''a'',), "Init ''a'' 5", None, 5, ''None''), (''object'', ''TypeError'', False, False, ("Init.__init__() missing 1 required positional argument: ''a''",), "Init.__init__() missing 1 required positional argument: ''a''", None, None, ''None''), (''object'', ''Init'', True, False, (3,), ''Init 3 2'', None, 2, ''None''), (''none'', ''TypeError'', False, False, ("Init.__init__() missing 1 required positional argument: ''a''",), "Init.__init__() missing 1 required positional argument: ''a''", None, None, ''None''), (''string'', ''Init'', True, False, (''text'',), "Init ''text'' 2", None, 2, ''None''), (''format'', ''Init'', True, False, (''x and 7'',), "Init ''x and 7'' 2", None, 2, ''None''), (''restore'', ''Init'', True, False, (''back'',), "Init ''back'' 2", None, 2, ''None''), (''cause'', ''Init'', True, False, (''c'',), "Init ''c'' 2", None, 2, "KeyError(''why'')"), (''object'', ''KeyError'', True, False, (''text'',), "''text''", None, None, ''None''), (''object'', ''KeyError'', True, False, (''a'', 5), "(''a'', 5)", None, None, ''None''), (''object'', ''KeyError'', True, False, (), '''', None, None, ''None''), (''object'', ''KeyError'', True, False, (3,), ''3'', None, None, ''None''), (''none'', ''KeyError'', True, False, (), '''', None, None, ''None''), (''string'', ''KeyError'', True, False, (''text'',), "''text''", None, None, ''None''), (''format'', ''KeyError'', True, False, (''x and 7'',), "''x and 7''", None, None, ''None''), (''restore'', ''KeyError'', True, False, (''back'',), "''back''", None, None, ''None''), (''cause'', ''KeyError'', True, False, (''c'',), "''c''", None, None, "KeyError(''why'')"), (''object'', ''LookupError'', False, False, (''no such CodedError'',), ''no such CodedError'', None, None, ''None''), (''string'', ''LookupError'', False, False, (''no such CodedError'',), ''no such CodedError'', None, None, ''None''), (''object'', ''CodedError'', True, True, (''given'',), ''given'', 43, None, ''None''), (''object'', ''Mine'', True, True, (1, 2), ''(1, 2)'', None, None, ''None''), (''CodedError'', (''a'',), ''a'', "<coded 43 (''a'',)>", 43, {}), (''CodedError'', (''a'', 5), "(''a'', 5)", "<coded 44 (''a'', 5)>", 44, {}), (''LookupError'', ''no such CodedError''), (''Sub'', (), '''', ''<coded 42 ()>'', 42, {}), (''Quiet'', (''q'',), ''q'', "<coded 42 (''q'',)>", 42, {''a'': ''q''}), (''New'', (''n'',), ''n'', "<coded 43 (''n'',)>", 43, {}), (''Sub'', (''s'', 1), "(''s'', 1)", "<coded 44 (''s'', 1)>", 44, {}), (''PlainError'', (''p'', 1), "plain (''p'', 1)", "PlainError(''p'', 1)", None, {}), (True, False), ''caught'']'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testAnExceptionCMakesIsTheOneRaised [
	"C makes an exception of one of Python's own types, raises it and lets go of
	it, as Cython compiles ``raise ValueError(...)''.  What arrives is that class
	with those arguments, not a class built for the C type with the text.  One
	of C's own exception type arrives as that type, its C fields still readable
	(pydantic_core's ValidationError).  Both were freed while still pending, and
	numpy.random's integers(5, 1) killed the process.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def made(t, *a):
    try:
        C(''raise_new'', t, a)
    except Exception as e:
        return (type(e) is t, e.args)
def renamed():
    try:
        C(''raise_new'', OSError, (2, ''gone''))
    except FileNotFoundError as e:
        return (type(e) is FileNotFoundError, e.errno)
def coded():
    try:
        C(''raise_coded'', None, (''c'',))
    except ValueError as e:
        for i in range(50):
            d.Buf()
            made(ValueError, ''x'')
        return (type(e).__name__, e.code)
repr((made(ValueError, ''a <= 0''), made(ValueError), made(KeyError, 5), made(OverflowError, ''a'', 2), renamed(), coded()))') equals: '((True, (''a <= 0'',)), (True, ()), (True, (5,)), (True, (''a'', 2)), (True, 2), (''CodedError'', 43))'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAnExceptionIsNotTakenForATokenByWhatLiesBesideIt [
	"The shim's token for a pending error has a tag at offset 68, and a Grail
	exception's wrapper is 32 bytes.  The test for a token read past the
	wrapper's end, and the tag was the start of every Grail object's own: an
	exception beside one in memory stood for its neighbour's reference count,
	1, and so for None (#4140)."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self
		assert: (shim callModule: '_shimtest' method: 'test_exception_beside_other_memory'
			with: (self eval: 'KeyError("k", 2)')) @env1:__repr__
		equals: '["(''k'', 2)", "(''k'', 2)", "(''k'', 2)"]'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAnExtensionCanBeTheParentOfADottedImport [
	"An extension module can be the PARENT of a dotted import, and a submodule it
	makes the way PyO3 does -- PyModule_FromDefAndSpec, PyModule_ExecDef, bound on
	its parent and put in sys.modules -- reads like any module.  hypothesis 6.170
	imports ``hypothesis._native.internal.floats'' so: the library would not
	dlopen (both functions were missing), the parent walk tried source and
	namespace packages but never an extension, and the submodule's names and
	dotted __name__ were not readable from Grail.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/grail_extpkg/_host.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/grail_extpkg/_host.so not built'].
	self assert: (self eval: ('GRAILLIB = ''' , importlib grailDir , '/lib''
' , 'import sys
sys.path.insert(0, GRAILLIB)
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
from grail_extpkg._host.inner import VALUE
import grail_extpkg._host.inner as inner
import grail_extpkg._host as host
repr((VALUE, inner.__name__, inner.VALUE, host.inner is inner, t(getattr, inner, ''missing'')[:2], sorted(k for k in sys.modules if k.startswith(''grail_extpkg''))))')) equals: '(42, ''grail_extpkg._host.inner'', 42, True, (''raised'', ''AttributeError''), [''grail_extpkg'', ''grail_extpkg._host'', ''grail_extpkg._host.inner''])'

]

{ #category : 'Grail-Tests - FastAPI Phase 5' }
CPythonShimTestCase >> testAnImportedModuleKeepsAReferenceInTheImportCache [
	"PyImport_ImportModule answers a NEW reference, which PyO3 drops when it is
	done, and the shim's C-side import cache keeps the pointer for the life of
	the process.  The cache handed it out uncounted and held no reference of its
	own, so a few import/decref cycles took the module's wrapper to zero and
	CPythonShim>>sweep freed it under the cache.  Once that memory held a str,
	pydantic_core's ``re.compile'' failed with ``'str' object has no attribute
	'compile''' -- or the gem segfaulted -- after enough other imports."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_import_refcount'
		with: 'json' with: 5) >= 1.
	self assert: (shim callModule: '_shimtest' method: 'test_import_refcount'
		with: 'json' with: 5) >= 1

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAnIntTooBigForCIsAnOverflowError [
	"PyLong_AsLong and PyLong_AsSsize_t raise OverflowError for an int that
	does not fit in 64 bits, as CPython's do.  The failed conversion was left
	as a GCI error that no except clause could catch, so numpy's
	np.copyto(np.arange(3), 2**80) ended the pytest session.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr([t(d.capi, k, v) for k in (''as_long'', ''as_ssize_t'') for v in (5, -(2**62), 2**63 - 1, 2**63, -(2**80), 2**80)])') equals: '[5, -4611686018427387904, 9223372036854775807, (''raised'', ''OverflowError'', ''Python int too large to convert to C long''), (''raised'', ''OverflowError'', ''Python int too large to convert to C long''), (''raised'', ''OverflowError'', ''Python int too large to convert to C long''), 5, -4611686018427387904, 9223372036854775807, (''raised'', ''OverflowError'', ''Python int too large to convert to C ssize_t''), (''raised'', ''OverflowError'', ''Python int too large to convert to C ssize_t''), (''raised'', ''OverflowError'', ''Python int too large to convert to C ssize_t'')]'

]

{ #category : 'Grail-Tests - CPython Shim' }
CPythonShimTestCase >> testANumberReadFromAnObjectThatIsNoneIsAnError [
	"PyLong_AsLong, PyFloat_AsDouble and PyComplex_AsCComplex of an object that is
	no number raise CPython's TypeError.  The first sent __index__ from C with
	nothing around it: with a handler for Error below the C frame, as ./grail has
	around a program, that ran until the gem was out of memory.  What __index__,
	__float__ and __complex__ raise goes to the caller."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def p(how, fmt, args, name=''parse''):
    try:
        return d.capi(name, how, fmt, args)
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
class X:
    def __index__(self): raise KeyError(''index'')
class F:
    def __float__(self): raise KeyError(''float'')
class G:
    def __float__(self): return ''x''
class C:
    def __complex__(self): return 3j
class D:
    def __complex__(self): return 3
class R:
    real = 1.0
    imag = 2.0
repr([[type(v).__name__] + [p(''tuple'', u + '':f'', (v,)) for u in (''i'', ''n'', ''L'', ''d'', ''D'')] for v in (None, (), int, d.make_box(3), X(), F(), G(), C(), D(), R())] + [p(''tuple'', ''i'', (1.5,)), p(''tuple'', ''K'', (d.make_box(3),))])') equals: '[[''NoneType'', "TypeError: ''NoneType'' object cannot be interpreted as an integer", "TypeError: ''NoneType'' object cannot be interpreted as an integer", "TypeError: ''NoneType'' object cannot be interpreted as an integer", ''TypeError: must be real number, not NoneType'', ''TypeError: must be real number, not NoneType''], [''tuple'', "TypeError: ''tuple'' object cannot be interpreted as an integer", "TypeError: ''tuple'' object cannot be interpreted as an integer", "TypeError: ''tuple'' object cannot be interpreted as an integer", ''TypeError: must be real number, not tuple'', ''TypeError: must be real number, not tuple''], [''type'', "TypeError: ''type'' object cannot be interpreted as an integer", "TypeError: ''type'' object cannot be interpreted as an integer", "TypeError: ''type'' object cannot be interpreted as an integer", ''TypeError: must be real number, not type'', ''TypeError: must be real number, not type''], [''Box'', "TypeError: ''_grail_demo.Box'' object cannot be interpreted as an integer", "TypeError: ''_grail_demo.Box'' object cannot be interpreted as an integer", "TypeError: ''_grail_demo.Box'' object cannot be interpreted as an integer", ''TypeError: must be real number, not _grail_demo.Box'', ''TypeError: must be real number, not _grail_demo.Box''], [''X'', "KeyError: ''index''", "KeyError: ''index''", "KeyError: ''index''", "KeyError: ''index''", "KeyError: ''index''"], [''F'', "TypeError: ''F'' object cannot be interpreted as an integer", "TypeError: ''F'' object cannot be interpreted as an integer", "TypeError: ''F'' object cannot be interpreted as an integer", "KeyError: ''float''", "KeyError: ''float''"], [''G'', "TypeError: ''G'' object cannot be interpreted as an integer", "TypeError: ''G'' object cannot be interpreted as an integer", "TypeError: ''G'' object cannot be interpreted as an integer", ''TypeError: G.__float__ returned non-float (type str)'', ''TypeError: G.__float__ returned non-float (type str)''], [''C'', "TypeError: ''C'' object cannot be interpreted as an integer", "TypeError: ''C'' object cannot be interpreted as an integer", "TypeError: ''C'' object cannot be interpreted as an integer", ''TypeError: must be real number, not C'', 3j], [''D'', "TypeError: ''D'' object cannot be interpreted as an integer", "TypeError: ''D'' object cannot be interpreted as an integer", "TypeError: ''D'' object cannot be interpreted as an integer", ''TypeError: must be real number, not D'', ''TypeError: __complex__ returned non-complex (type int)''], [''R'', "TypeError: ''R'' object cannot be interpreted as an integer", "TypeError: ''R'' object cannot be interpreted as an integer", "TypeError: ''R'' object cannot be interpreted as an integer", ''TypeError: must be real number, not R'', ''TypeError: must be real number, not R''], "TypeError: ''float'' object cannot be interpreted as an integer", ''TypeError: argument 1 must be int, not _grail_demo.Box'']'

]

{ #category : 'Grail-Tests - NumPy Dispatch' }
CPythonShimTestCase >> testANumpyFunctionCallsItsImplementationFromGrail [
	"A numpy public function (an _ArrayFunctionDispatcher, here the demo's miniature of one)
	called from Grail runs its dispatcher and implementation in Grail
	(ShimForeignObject>>___callArrayDispatch:args:kwargs:).  Through C each call cost two
	user-action re-entries, so a Python-written numpy function calling another needed a
	third, which GemStone refused before 4.0.0.a8 (INT_MAX_USER_ACTION was 2, error 2138):
	np.linspace failed.  testUserActionsNestSixtyFourDeep checks the limit itself.
	Four levels deep here."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
D = d.Dispatcher
def _disp(x):
    return (x,)
inner = D(_disp, lambda x: x + 1)
mid = D(_disp, lambda x: inner(x) * 2)
outer = D(_disp, lambda x: mid(x) + 100)
top = D(_disp, lambda x: outer(x) - 1)
repr((top(3), top._implementation(3), inner._implementation is not None))') equals: '(107, 107, True)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAnUnsignedLongOfTwoToTheSixtyThreeStaysPositive [
	"PyLong_FromUnsignedLong keeps a value of 2**63 or more positive: unsigned
	long is 64 bits here, and numpy's uint64 is one.  A signed cast made
	Generator.bit_generator.random_raw() answer negative numbers.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr(d.capi(''ulong''))') equals: '(18446744073709551615, 9223372036854775808)'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testAPendingExceptionHoldsAReference [
	"The error indicator owns a reference to its exception, and each call that
	puts one in or takes one out passes the reference on as CPython does: after
	PyErr_SetObject, PyErr_Fetch, PyErr_Restore, PyErr_GetRaisedException and
	PyErr_SetRaisedException there are two, the caller's and the one passed on,
	and after PyErr_Clear the caller's alone."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.cython(''exception_refs''))') equals: '(True, 2, 2, 2, 2, 2, 1)'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testAPendingExceptionOutlivesADealloc [
	"A Python callable's exception, pending while C frees an object and reads a
	dict with PyDict_GetItemString, is raised again as the same object.  Both
	save the error and put it back, and it came back as a new KeyError with the
	same text."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class E(KeyError):
    pass
the_error = E(''k'')
the_error.extra = 5
def boom():
    raise the_error
def same():
    try:
        d.cython(''call_then_release'', boom)
    except E as e:
        return (e is the_error, e.extra)
    except KeyError as e:
        return (''another'', type(e).__name__)
repr(same())') equals: '(True, 5)'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testAPrivateDefInAClassBodyBlockIsMangled [
	"A private ``def __helper'' inside a class-body ``if'' or ``try'' binds and is
	called under its mangled name, _K__helper, as a nested class or an
	assignment already was.  Its emit declared the temp and stored the attribute
	under the written name while the def assigned the mangled one, so the
	module failed to compile -- sortedcontainers' SortedDict, which hypothesis
	imports.  Values are CPython's."

	self assert: (self eval: 'class K:
    if True:
        def __helper(x):
            return ''h'' + x
        a = __helper(''a'')
    b = __helper(''b'')
    try:
        def __other(x):
            return x * 2
    except Exception:
        pass
    c = __other(3)
repr((K.a, K.b, K.c, sorted(k for k in vars(K) if k.startswith(''_K''))))') equals: '(''ha'', ''hb'', 6, [''_K__helper'', ''_K__other''])'

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testARealLayoutTupleComesBackAsItself [
	"A tuple C built in CPython's layout, stored in a dict and read back, is the
	same object and readable with an inlined PyTuple_GET_ITEM.  It came back as
	a wrapper, and numpy's get_info_no_cast read NULL past it."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_real_tuple_roundtrip'
		with: (self eval: '{}')) equals: 1

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testARebindingDecoratorMayAnswerACObject [
	"A module-level def that a decorator rebinds to a C object is called
	through it from another function of the module (tests/python/
	shim_rebound_def.py): numpy's allclose calls isclose, which
	@array_function_dispatch rebinds to a dispatcher.  The call takes the
	probe-then-branch path, ___pyCallValue___:kw:, which a foreign object did
	not answer -- ``'ShimForeignObject' object is not callable''.  Values are
	CPython's, from the same module."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	importlib @env1:modules removeKey: #'shim_rebound_def' ifAbsent: [].
	importlib
		loadModuleFromPath: (importlib grailDir, '/tests/python/shim_rebound_def.py')
		name: 'shim_rebound_def'.
	self assert: (self eval: 'import shim_rebound_def as m
repr((m.caller(), m.caller2()))') equals: '((''vectorcall'', 1, (''k'',)), (''vectorcall'', 1, None))'

]

{ #category : 'Grail-Tests - CPython Slot Semantics' }
CPythonShimTestCase >> testAReprThatFailsInCRaisesAndAStrGrows [
	"PyUnicode_Resize of a str that is in use makes a longer copy, which is how
	Cython's ``s += t'' works; it failed, and repr() dropped the error and
	printed a proxy for numpy's SeedSequence (#2694).  An error a C tp_repr
	raises is repr()'s.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import re
def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
s = ''abc''
b = d.capi(''bad_repr'', None)
repr(([d.capi(''double_str'', x) for x in (s, chr(233), chr(8364) + ''1'', chr(128512), '''')], s, t(lambda: repr(b)), t(lambda: str(b)), t(lambda: f''{b}''), t(lambda: [b].__repr__())))') equals: '([''abcabc'', ''éé'', ''€1€1'', ''😀😀'', ''''], ''abc'', ''ValueError: no repr today'', ''ValueError: no repr today'', ''ValueError: no repr today'', ''ValueError: no repr today'')'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testArgumentParsingTakesNestedTuplesStrAndSubtypes [
	"PyArg_ParseTuple's ``(...)'' unit (a sequence of exactly that many items, each
	converted) and ``U'' (a str object), which numpy's ndarray.__setstate__ and
	scalar __format__ use, and ``O!'' given an instance of a subtype of a subtype
	of the type it names.  The first two were ``unsupported format char'', and O!
	looked one base deep -- Dual reaches Marker only through its MRO.  Values
	are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr((t(d.capi, ''parse_paren'', ((1, (2, 3), ''x''), ''u'')), t(d.capi, ''parse_paren'', ((1, (2,)), ''u''))[:2], t(d.capi, ''parse_paren'', ((1, (), ''x''), 5))[:2], t(d.capi, ''parse_subtype'', (d.Dual(1.5),)), t(d.capi, ''parse_subtype'', (5,))[:2]))') equals: '((1, (2, 3), ''x'', ''u''), (''raised'', ''TypeError''), (''raised'', ''TypeError''), True, (''raised'', ''TypeError''))'

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testAsLongOfAStrRaisesTypeError [
	"PyLong_AsLong of a str answered 0 with no error set, so PyO3 read a str
	literal as the integer 0."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_as_long' with: 'abc')
		equals: 'TypeError'.
	self assert: (shim callModule: '_shimtest' method: 'test_as_long' with: 41)
		equals: 41
	"Not asserted for a plain object(): that still goes through the __index__
	PROBE, whose expected DNU raised under SUnit's handlers is the 6011 loop
	CPythonShim>>___betweenShimCalls describes, not a TypeError."

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testASlotWrapperInitReachesTheCTpInit [
	"``T.__init__(self, ...)'' on a C type runs its tp_init with the arguments as
	a real tuple, as numpy.random's MT19937 calls BitGenerator.__init__; from a
	Python subclass's __init__ too, which recursed when the slot wrapper took
	tp_init from the instance's type rather than T.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
o = d.Init(1)
first = (o.args, o.kw)
d.Init.__init__(o, 2, 3, k=4)
class Sub(d.Init):
    def __init__(self, x):
        d.Init.__init__(self, x, ''via sub'')
s = Sub(5)
repr((first, o.args, o.kw, s.args, s.kw, type(s).__name__))') equals: '(((1,), None), (2, 3), {''k'': 4}, (5, ''via sub''), None, ''Sub'')'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testASpecTypeIsCalledThroughVectorcall [
	"A type made by PyType_FromSpecWithBases with a tuple of bases, whose
	instances are called through vectorcall (its __vectorcalloffset__ member),
	as a Cython function is: keywords arrive as kwnames, not as a dict that
	Cython's tp_call sizes inline.  Its tp_new's tp_alloc is inherited -- it was
	NULL.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
v = d.Vec()
repr((t(v, 1, 2), t(v, 1, k=2), type(v).__name__, d.Vec.__bases__ == (object,), d.Vec.__mro__ == (d.Vec, object)))') equals: '((''vectorcall'', 2, None), (''vectorcall'', 1, (''k'',)), ''Vec'', True, True)'

]

{ #category : 'Grail-Tests - CPython Slot Semantics' }
CPythonShimTestCase >> testASpecTypesOwnModuleAttributeWins [
	"PyType_FromSpec stores __module__ in the type's dict (#2703), but not over a
	__module__ the type declares: Cython's function type has one, each
	function's own module, and with the spec's in its place pickle did not find
	a function numpy pickles.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import re
def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
o = d.capi(''own_module'', None)
T = type(o)
repr((o.__module__, type(T.__dict__[''__module__'']).__name__, type(d.InitHeap.__dict__[''__module__'']).__name__))') equals: '("the instance''s own", ''getset_descriptor'', ''str'')'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testASpecTypeWithNoNewTakesItsBases [
	"A C type from a spec that names no tp_new has its base's, as CPython's
	type_ready_set_new gives a heap type it: NewHeap (on Init) makes instances
	and runs Init's __init__, Plain (on object) makes them with object's, which
	refuses arguments when there is no __init__ to take them (``Plain(1)'',
	and ``S(1)'' for a Python subclass defining neither), and Sealed, with
	Py_TPFLAGS_DISALLOW_INSTANTIATION, has none.  The shim's type_from_spec
	left every one NULL, so each of them, and every Python subclass of one,
	answered ``cannot create''.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def tryit(f):
    try:
        return f()
    except Exception as e:
        return f''{type(e).__name__}: {e}''
class S(d.Plain): pass
class SI(d.Plain):
    def __init__(self, x):
        self.x = x
class N(d.NewHeap): pass
class Q(d.Sealed): pass
repr([
    type(tryit(lambda: d.Plain())).__name__, tryit(lambda: d.Plain(1)), tryit(lambda: d.Plain(k=1)),
    tryit(lambda: (d.NewHeap(1, k=2).args, d.NewHeap(1, k=2).kw)), d.inherits_init(d.NewHeap),
    tryit(lambda: d.Sealed()), tryit(lambda: Q()),
    type(tryit(lambda: S())).__name__, tryit(lambda: S(1)), tryit(lambda: SI(5).x),
    tryit(lambda: N(3).args), tryit(lambda: type(N(3)).__name__),
    [''__new__'' in T.__dict__ for T in (d.NewHeap, d.Plain, d.Sealed)],
    d.NewHeap.__new__ is d.Init.__new__,
    tryit(lambda: type(d.NewHeap.__new__(d.NewHeap)).__name__),
    tryit(lambda: type(d.Plain.__new__(d.Plain)).__name__),
])') equals: '[''Plain'', ''TypeError: _grail_demo.Plain() takes no arguments'', ''TypeError: _grail_demo.Plain() takes no arguments'', ((1,), {''k'': 2}), True, "TypeError: cannot create ''_grail_demo.Sealed'' instances", "TypeError: cannot create ''Q'' instances", ''S'', ''TypeError: S() takes no arguments'', 5, (3,), ''N'', [False, False, False], True, ''NewHeap'', ''Plain'']'

]

{ #category : 'Grail-Tests - CPython Slot Semantics' }
CPythonShimTestCase >> testAStaticCTypeRefusesStoresAndObjectNew [
	"A C type that is no heap type cannot be changed, and object.__new__ of a C
	type says what CPython says (#2695, #2707).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import re
def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
def store():
    d.Box.zz = 1
def delete():
    del d.Box.__add__
repr((t(store), t(delete), hasattr(d.Box, ''zz''), t(lambda: object.__new__(d.Box)), t(lambda: object.__new__(d.Cell)), t(lambda: object.__new__(d.Row)), ''upper'' in dir(d.GenericStr), ''upper'' in dir(d.Generic)))') equals: '("TypeError: cannot set ''zz'' attribute of immutable type ''_grail_demo.Box''", "TypeError: cannot set ''__add__'' attribute of immutable type ''_grail_demo.Box''", False, "TypeError: cannot create ''_grail_demo.Box'' instances", ''TypeError: object.__new__(_grail_demo.Cell) is not safe, use _grail_demo.Cell.__new__()'', ''TypeError: object.__new__(_grail_demo.Row) is not safe, use _grail_demo.Row.__new__()'', True, False)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAStringToDoubleSetsItsEndAsCPythonDoes [
	"PyOS_string_to_double sets *endptr, as CPython's does: numpy's loadtxt
	compares it with the start of its buffer.  It was never set, so loadtxt
	read every number or none by what the stack held, and np.loadtxt failed
	outright under a new kernel's stack layout.  Without an end pointer the
	whole string must be a number; a hex float and leading space are not
	numbers, which strtod alone would take.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr(([t(d.capi, ''string_to_double'', s) for s in [''1.5e3xyz'', ''abc'', '' 1'', '''', ''-inf'', ''nan'', ''1e999'', ''0x1p3'', ''-0X2'', ''12'']], t(d.capi, ''string_to_double_whole'', ''2.5''), t(d.capi, ''string_to_double_whole'', ''2.5x''), t(d.capi, ''string_to_double_whole'', ''1e999'')))') equals: '([(1500.0, 5), (''raised'', <class ''ValueError''>, 0), (''raised'', <class ''ValueError''>, 0), (''raised'', <class ''ValueError''>, 0), (-inf, 4), (nan, 3), (inf, 5), (0.0, 1), (-0.0, 2), (12.0, 2)], 2.5, (''raised'', ''ValueError'', "could not convert string to float: ''2.5x''"), (''raised'', ''OverflowError'', "value too large to convert to float: ''1e999''"))'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAStrSubtypeIsAStrToCAndToGrail [
	"An instance of a C str subtype (numpy.str_; here Text) is built by str's
	tp_new in CPython's layout, so C reads its text; str's own tp_str and
	tp_repr exist for its type to call; and in Grail it answers str's methods,
	operators, len and truth from that text, unbound str methods included
	(np.char calls str.upper on each element).  It was a zeroed instance, str()
	of it called a NULL tp_str, and np.char raised a MessageNotUnderstood.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
x = d.Text(''h\u00e9llo'')
ascii((str(x), repr(x), x.upper(), str.upper(x), t(str.split, d.Text(''a b'')), isinstance(x, str), type(x).__name__, t(d.capi, ''str_read'', x), t(d.capi, ''str_slots'', d.Text(''ab'')), t(d.capi, ''str_slots'', ''ab''), len(x), x + ''!'', ''>'' + x, x * 2, x == ''h\u00e9llo'', hash(x) == hash(''h\u00e9llo''), ''ll'' in x, x[1], list(d.Text(''ab'')), bool(d.Text('''')), bool(x)))') equals: '(''h\xe9llo'', "Text(''h\xe9llo'')", ''H\xc9LLO'', ''H\xc9LLO'', [''a'', ''b''], True, ''Text'', (5, ''h\xe9llo''), (''ab'', "''ab''"), (''ab'', "''ab''"), 5, ''h\xe9llo!'', ''>h\xe9llo'', ''h\xe9lloh\xe9llo'', True, True, True, ''\xe9'', [''a'', ''b''], False, True)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testAStrTypeHasItsSecondBasesAttributes [
	"A C type has the attributes of every type in its MRO.  numpy.str_ is
	(str, character) and str is its tp_base, so what numpy.generic defines --
	dtype, item, about eighty names -- was an AttributeError: the search
	followed tp_base alone.  str still comes first, for its __format__ as for
	upper, and its operators are there to read off an instance.  Here
	GenericStr is (str, Generic).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__)
S = d.GenericStr
x = S(''ab'')
repr(([c.__name__ for c in S.__mro__], x.dtype, x.item(), x.make(), S.make(), S.item(x), S.dtype is d.Generic.dtype, S.item is d.Generic.item, S.dtype.__get__(x), x.upper(), S.upper(x), x.__len__(), x.__eq__(''ab''), x.__lt__(''b''), x.__hash__() == hash(''ab''), hasattr(x, ''nosuch''), hasattr(S, ''nosuch''), format(x, ''>4''), x.__format__(''>4''), S.__format__(x, ''>4''), d.Generic.__format__(x, ''''), [n in dir(x) for n in (''dtype'', ''item'', ''make'')], t(setattr, x, ''dtype'', 1), x.dtype))') equals: '([''GenericStr'', ''str'', ''Generic'', ''object''], ''dtype of GenericStr'', ''item of GenericStr'', ''made by GenericStr'', ''made by GenericStr'', ''item of GenericStr'', True, True, ''dtype of GenericStr'', ''AB'', ''AB'', 2, True, True, True, False, False, ''  ab'', ''  ab'', ''  ab'', "Generic''s format", [True, True, True], (''raised'', ''AttributeError''), ''dtype of GenericStr'')'

]

{ #category : 'Grail-Tests - Wrapping' }
CPythonShimTestCase >> testAStrWrapperWithoutAPrefixHasABlankFront [
	"has_grail_prefix (cpython.cc) reads the 16 bytes in front of every object
	whose type is exactly int, str, bytes, complex, slice or bytearray.  A
	value wrap: cannot give CPython's layout -- a PyStrSurrogate, a StrEnum
	member, both crossing as an exact str -- got a plain 32-byte wrapper with
	nothing in front, so the read ran off its block, and the gem died of
	SIGBUS when the block began a mapped region (#2710).  Such a wrapper now
	sits 16 bytes into a block whose front is zero, kept until the wrapper is
	swept, and still crosses back as itself."

	| shim strType |
	shim := CPythonShim current.
	strType := shim typeAddrFor: 'x'.
	{ self eval: 'chr(0xDCC2) + ''x'''.
	  self eval: 'import enum
class Hue(enum.StrEnum):
    RED = ''r''
Hue.RED' } do: [:value | | wrapper block |
		wrapper := shim wrap: value.
		self assert: (wrapper int64At: 8) equals: strType.
		self assert: (wrapper int64At: 24) equals: 16r475241494C575031.
		block := (SessionTemps current at: #GrailShimWrapperBlocks otherwise: Dictionary new)
			at: value otherwise: nil.
		self assert: block notNil.
		self assert: block memoryAddress + 16 equals: wrapper memoryAddress.
		self assert: (block int64At: 0) equals: 0.
		self assert: (block int64At: 8) equals: 0.
		self assert: (shim callModule: '_shimtest' method: 'test_tuple_roundtrip'
				with: 1 with: value with: 3) == value]

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testATupleReadFromADictHasCPythonsLayout [
	"A tuple Python stored in a dict reaches C in CPython's layout, so C can read
it with PyTuple_GET_SIZE and PyTuple_GET_ITEM, and two lookups answer the
same object.  The size field of the Grail wrapper is its OOP: numpy's
as_strided, which rebuilds an array from an __array_interface__ dict with
new ""shape"" and ""strides"" tuples, failed with ""number of dimensions must be
within [0, 64], got 1385564417"".  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
s = (2, 3)
repr([d.capi(''dict_tuple_inline'', {''k'': v}) for v in (s, tuple([4]), (), (''a'', (1, 2)), [1, 2])])') equals: '[(2, [2, 3], True), (1, [4], True), (0, [], True), (2, [''a'', (1, 2)], True), None]'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testATupleSliceHasCPythonsLayout [
	"PyTuple_GetSlice answers a tuple in CPython's layout, with CPython's bounds
clamping, so C can read it with PyTuple_GET_SIZE and PyTuple_GET_ITEM.  It
answered a Grail tuple, whose size field is its OOP: numpy's dtype parser
slices ('x', 'i4', (2,)) to ('i4', (2,)), so every structured dtype with a
subarray field raised ""Tuple must have size 2, but has size 756128001"".
Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr([d.capi(''tuple_slice_inline'', t) for t in ((''x'', ''i4'', (2,)), (), (1,), tuple(range(6)))])') equals: '[[(2, [''i4'', (2,)]), (3, [''x'', ''i4'', (2,)]), (2, [''x'', ''i4'']), (0, [])], [(0, []), (0, []), (0, []), (0, [])], [(0, []), (1, [1]), (1, [1]), (0, [])], [(2, [1, 2]), (6, [0, 1, 2, 3, 4, 5]), (2, [0, 1]), (0, [])]]'

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testATypesNamesInCAreCPythons [
	"tp_name of a class statement's class is its bare name, and a C type's has
	its module (#3841): re.search('a', Out()) said ``got '__main__.Out'''.  The
	name, qualname and module C asks for are the class's own.  Values are
	CPython's, from the same extension."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, collections, re
def f():
    class In: pass
    return In
class Out:
    class Nested: pass
class Meta(type): pass
class S(d.Plain): pass
M = type(''M'', (), {''__module__'': ''pkg.mod'', ''__qualname__'': ''A.M''})
def got(o):
    try: re.search(''a'', o)
    except TypeError as e: return str(e).split(''got '')[1]
repr([d.type_names(c)[:3] for c in (f(), Out.Nested, Meta, M, S, d.Plain, int, collections.deque, collections.Counter)] + [d.type_names(M)[3], d.type_names(collections.deque)[3], d.type_names(int)[3], got(f()()), got(Out()), got(M()), got(collections.deque())])') equals: '[(''In'', ''In'', ''f.<locals>.In''), (''Nested'', ''Nested'', ''Out.Nested''), (''Meta'', ''Meta'', ''Meta''), (''M'', ''M'', ''A.M''), (''S'', ''S'', ''S''), (''_grail_demo.Plain'', ''Plain'', ''Plain''), (''int'', ''int'', ''int''), (''collections.deque'', ''deque'', ''deque''), (''Counter'', ''Counter'', ''Counter''), ''pkg.mod'', ''collections'', ''builtins'', "''In''", "''Out''", "''M''", "''collections.deque''"]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testATypesOwnNewIsFoundBeforeItsBases [
	"T.__new__ is T's own tp_new even after a base's __new__ was read and
	cached: numpy.float32.__new__(numpy.float32, 1.5) was 0.0 once
	numpy.generic.__new__ had been read.  And C reading an attribute of str or
	float has Grail's: it had object's __format__ and __repr__.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def made(c, v):
    r = c.__new__(c, v)
    return type(r).__name__, str(r)
g = d.Generic.__new__
first = made(d.GenericStr, ''ab''), made(d.GenericBytes, b''ab'')
repr((g(d.Generic), first, d.GenericStr.__new__ is g, d.getattr_in_c(str, ''__format__'')(''ab'', ''>4''), d.getattr_in_c(str, ''__repr__'')(''ab''), d.getattr_in_c(str, ''upper'')(''ab''), d.getattr_in_c(float, ''__format__'')(1.5, ''.2f''), d.getattr_in_c(float, ''__name__''), d.getattr_in_c(d.GenericStr(''ab''), ''dtype''), d.getattr_in_c(d.GenericStr, ''dtype'') is d.Generic.dtype))') equals: '(None, ((''GenericStr'', ''ab''), (''GenericBytes'', "b''ab''")), False, ''  ab'', "''ab''", ''AB'', ''1.50'', ''float'', ''dtype of GenericStr'', True)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testATypeWhoseMetatypeSubclassesTypeKeepsItsName [
	"A type is named by its own tp_name when its metatype is a SUBCLASS of type, not only
	type itself (numpy's DTypes are _DTypeMeta instances; np.dtypes.BoolDType was missing)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.WithMeta.__name__,))') equals: '(''WithMeta'',)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelFloatSubclassHasItsValue [
	"float's tp_new builds a subtype with its value at ob_fval (np.float64(0.5) was 0.0), and
	the subtype uses float's arithmetic, comparison and conversions."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.float_inline(d.MyFloat(2.5)), d.MyFloat(2.5) + 1, d.MyFloat() + 0, d.float_inline(d.MyFloat(''1.25'')), 0.5 == d.MyFloat(0.5), d.MyFloat(0.5) == 0.5, float(d.MyFloat(1.5)), -d.MyFloat(2.0)))') equals: '(2.5, 3.5, 0.0, 1.25, True, True, 1.5, -2.0)'

]

{ #category : 'Grail-Tests - NumPy Builtins' }
CPythonShimTestCase >> testAWheelModuleFunctionIsABuiltin [
	"A C extension's module function is a builtin_function_or_method, as a native module's
	is: type(), isinstance with types.BuiltinFunctionType / FunctionType, and repr.  It
	read as a Python ``function'', so numpy's add_newdoc took its own C functions for pure
	Python and warned 30 times at import."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import types, math
import _grail_demo as d
repr([(type(f).__name__, isinstance(f, types.BuiltinFunctionType), isinstance(f, types.FunctionType), repr(f)) for f in (d.add, math.sqrt, len)])') equals: '[(''builtin_function_or_method'', True, False, ''<built-in function add>''), (''builtin_function_or_method'', True, False, ''<built-in function sqrt>''), (''builtin_function_or_method'', True, False, ''<built-in function len>'')]'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelObjectThatComparesWithoutHashingIsUnhashable [
	"tp_richcompare and PyObject_HashNotImplemented -- ndarray's case."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def unhashable():
    try:
        hash(d.make_nohash())
        return ''hashed''
    except TypeError as e:
        return str(e)
nh = d.make_nohash()
repr((unhashable(), nh == nh))') equals: '("unhashable type: ''_grail_demo.NoHash''", True)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelObjectWithoutSlotsComparesByIdentity [
	"No tp_richcompare and no tp_hash: == is identity and the hash is object's, decided at
	the proxy's birth without a user action (numpy's DType classes, which key its cast
	tables -- a hash that needed a nested user action missed inside np.linspace)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
p = d.make_plain()
q = d.make_plain()
repr((p == p, p == q, p != q, {p: 1}[p], hash(p) == hash(p)))') equals: '(True, False, True, 1, True)'

]

{ #category : 'Grail-Tests - FastAPI Phase 6' }
CPythonShimTestCase >> testAWheelsOwnExceptionTypeMatchesItsBases [
	"A heap exception type over ValueError -- how PyO3 builds pydantic_core's
	ValidationError -- matches ValueError and Exception and not TypeError.  It
	matched nothing: pydantic_core's convert_err then took a ValidationError
	that a wrap validator let through for an internal error, and ``AnyUrl |
	str'' refused a relative URL instead of trying str."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self
		assert: (shim callModule: '_shimtest' method: 'test_heap_exception_matches')
		equals: 'ValueError:1 Exception:1 TypeError:0'

]

{ #category : 'Grail-Tests - FastAPI Phase 6' }
CPythonShimTestCase >> testAWheelsOwnIteratorIterates [
	"A wheel's own iterator type -- pydantic_core's ValidatorIterator, what
	``Iterable[Model]'' validates to -- iterates through its tp_iter /
	tp_iternext, from C and from Python.  The shim's PyObject_GetIter /
	PyIter_Next sent it round through Grail, whose proxy knew no iteration, so
	serialising one failed (``Error serializing to JSON'') and ``list(v)'' was
	``'ShimForeignObject' object is not iterable''.  A length hint asked of it
	is CPython's TypeError, not an uncatchable MessageNotUnderstood."

	| shim obj fn |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self
		assert: (shim callModule: '_shimtest' method: 'test_iterate_counter') asArray
		equals: #(1 2 3).
	obj := shim callModule: '_shimtest' method: 'test_make_counter'.
	fn := self eval: 'def f(c):
    try:
        len(c)
        has_len = True
    except TypeError:
        has_len = False
    return repr((list(c), list(c), has_len))
f'.
	self
		assert: (fn @env1:___pyCallValue___: { obj } kw: nil)
		equals: '([1, 2, 3], [], False)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelSubclassInstanceIsItsCTypeInC [
	"PyObject_TypeCheck in C walks the subtype mirror to the base, and a C slot (nb_add)
	runs on the body, forward and reflected."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.Cell):
    label = ''sub''
    def doubled(self):
        return self.value * 2
class SubSub(Sub):
    pass
s = Sub(5)
repr((d.is_cell(s), d.is_cell(SubSub(1)), d.is_cell(5), s + 1, 1 + s))') equals: '(True, True, False, 6, 6)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelSubclassInstanceStoresItsOwnAttributes [
	"A name the C type has no descriptor for is the instance's own; a C member is a DATA
	descriptor even when read-only, so storing it is refused as CPython refuses it rather
	than shadowed by the Grail half (shimDataDescriptorNames)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.Cell):
    label = ''sub''
    def doubled(self):
        return self.value * 2
s = Sub(5)
s.note = ''x''
try:
    s.value = 1
    refused = None
except AttributeError as e:
    refused = str(e)
repr((s.note, refused, s.value))') equals: '(''x'', ''readonly attribute'', 5)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelSubclassMakesInstancesOfItself [
	"Step 2 of docs/Shim_Foreign_Subclassing.md (option A): ``class Sub(Cell)'' over a
	type with its own tp_new makes instances -- a C body of Sub's subtype mirror, allocated
	through tp_alloc, and a Grail half -- that are Subs and Cells, read the C member, and run
	both Python and C methods.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.Cell):
    label = ''sub''
    def doubled(self):
        return self.value * 2
s = Sub(5)
repr((type(s) is Sub, isinstance(s, Sub), isinstance(s, d.Cell), s.value, s.doubled(), s.get(), [c.__name__ for c in Sub.__mro__], d.Cell(7).value))') equals: '(True, True, True, 5, 10, 5, [''Sub'', ''Cell'', ''object''], 7)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testAWheelSubclassRunsItsInitAndNew [
	"``cls(...)'' runs __new__ then a Python __init__; a Python __new__ reaches the C
	tp_new through ``super().__new__(cls, ...)'' -- object's, further up the Smalltalk
	chain, made a half with no body (Super>>___pyAttrLoad___:) -- and keywords reach
	tp_new too."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class WithInit(d.Cell):
    def __init__(self, value):
        self.extra = value + 1
class WithNew(d.Cell):
    def __new__(cls, value):
        return super().__new__(cls, value * 10)
w = WithInit(3)
repr((w.value, w.extra, WithNew(4).value, type(WithNew(4)).__name__, WithInit(value=9).value))') equals: '(3, 4, 40, ''WithNew'', 9)'

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectLeftBetween [
	"bisect_left for a non-present value is the same as bisect_right."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_left'
		withList: #(1.0 2.0 3.0 4.0 5.0) andDouble: 2.5.
	self assert: result equals: 2.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectLeftPresent [
	"bisect_left finds the insertion point before an existing element."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_left'
		withList: #(1.0 2.0 3.0 4.0 5.0) andDouble: 3.0.
	self assert: result equals: 2.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectRightAfterAll [
	"bisect_right returns list size when value is larger than all elements."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_right'
		withList: #(10.0 20.0 30.0) andDouble: 99.0.
	self assert: result equals: 3.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectRightBeforeAll [
	"bisect_right returns 0 when value is smaller than all elements."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_right'
		withList: #(10.0 20.0 30.0) andDouble: 5.0.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectRightBetween [
	"bisect_right finds the insertion point for a value between elements."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_right'
		withList: #(1.0 2.0 3.0 4.0 5.0) andDouble: 2.5.
	self assert: result equals: 2.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectRightEmptyList [
	"bisect_right on an empty list returns 0."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_right'
		withList: #() andDouble: 42.0.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectRightPresent [
	"bisect_right finds the insertion point after an existing element."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'bisect_right'
		withList: #(1.0 2.0 3.0 4.0 5.0) andDouble: 3.0.
	self assert: result equals: 3.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testBisectWithDuplicates [
	"bisect_left and bisect_right differ for duplicate elements."

	| shim left right |
	shim := CPythonShim current.
	left := shim callModule: '_bisect' method: 'bisect_left'
		withList: #(1.0 2.0 2.0 2.0 3.0) andDouble: 2.0.
	right := shim callModule: '_bisect' method: 'bisect_right'
		withList: #(1.0 2.0 2.0 2.0 3.0) andDouble: 2.0.
	self assert: left equals: 1.
	self assert: right equals: 4.

]

{ #category : 'Grail-Tests - Argument Parsing' }
CPythonShimTestCase >> testBuildValueNested [
	"Py_BuildValue '(ns[nn])' builds a tuple of int, str, and nested list."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_build_value'
		with: 2 with: 'hi'.
	self assert: result size equals: 3.
	self assert: (result at: 1) equals: 3.
	self assert: (result at: 2) equals: 'hi'.
	self assert: (result at: 3) asArray equals: #(2 2).

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testBuildValueSkipsSeparatorsBeforeAnyUnit [
	"numpy builds '{s, [(i), (i, i), (i)]}' -- ', ' between a dict's key and
	value -- and the dict case only stepped over a ':'."

	| shim result |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	result := shim callModule: '_shimtest' method: 'test_build_value_separators'.
	"'(i)' is a 1-tuple, as in CPython."
	self assert: (result @env1:__repr__) asString equals: '{''k'': [(1,), (2, 3)]}'

]

{ #category : 'Grail-Tests - Bytearray' }
CPythonShimTestCase >> testByteArrayRoundtrip [
	"PyByteArray_FromStringAndSize creates a Grail bytearray instance."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_bytearray'
		with: 'abc' asByteArray.
	self assert: result class name equals: #bytearray.
	self assert: result size equals: 3.
	self assert: (result at: 1) equals: 97.
	self assert: (result at: 3) equals: 99.

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testBytesAsStringRefusesANonBytes [
	"PyBytes_AsString answered the bytes of whatever it was given.  numpy's
	string_to_long_double tries it on a float and falls back to the number on
	NULL, so a float identity read as the empty string and module init failed
	with 'invalid literal for long double: '."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_bytes_as_string'
		with: (self eval: 'b"abcd"')) equals: 4.
	self assert: (shim callModule: '_shimtest' method: 'test_bytes_as_string'
		with: 1.5) equals: 'TypeError'.
	self assert: (shim callModule: '_shimtest' method: 'test_bytes_as_string'
		with: 'abc') equals: 'TypeError'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiAnExceptionTakenFromACallbackIsTheOneRaised [
	"The exception a Grail callback raised, taken by C as one object
	(PyErr_GetRaisedException, PyO3's whole error path) and handed back, is the
	very object raised.  It came back a NEW exception of the same type, with no
	__dict__: pydantic_core hands a validator's ValueError back in its error's
	ctx, and FastAPI's jsonable_encoder answers vars() of it
	(query_params_str_validations tutorial015).  Values are CPython's; its
	__traceback__ is not compared -- Grail's is None there, the shim's guard
	having caught the exception before any Python handler did."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
box = []
def f():
    e = ValueError(''bad id''); box.append(e); raise e
got = d.capi(''raised_by'', f)
repr((got is box[0], vars(got), type(got).__name__, str(got)))') equals: '(True, {}, ''ValueError'', ''bad id'')'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiBuffersSequencesAndBuiltinTypes [
	"A bytes object's buffer outlives the call that took it (kept, then read back in a later
	call, after memory of its size has been reused): numpy's frombuffer keeps the view's pointer
	in the array, and from the per-call cache it read freed memory.  PyObject_GetBuffer is
	CPython's -- PyBuffer_FillInfo refusing a WRITABLE view of a bytes, a bytearray writable,
	format and shape on request, and no buffer for a str (nor does PyObject_CheckBuffer
	claim one).  PySequence_Check asks a Grail object's class for a real __getitem__ (a
	range, a class defining one) and not a dict; int's and None's refusal methods do not
	count.  PyType_Ready on the shim's own bytes, str or int (numpy's setup_scalartypes
	readies the first two) leaves them callable in Grail -- it gave them object's tp_new, and
	PyObject_Bytes(b'xy') answered five zero bytes.  A wheel's bytes subtype is built in
	CPython's layout and passes PyBytes_Check, as numpy.bytes_ needs."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(*a):
    try:
        return d.capi(*a)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Seq:
    def __getitem__(self, i):
        return i
class Mapping(dict):
    pass
WRITABLE, FORMAT, ND = 1, 4, 8
data = bytes([1, 0, 2, 0]) * 10
t(''buffer_keep'', data)
filler = [t(''bytes_from_string'', ''x'' * n) for n in range(40)]
ascii((t(''buffer_keep''),
 t(''getbuffer'', b''ab'', 0), t(''getbuffer'', b''ab'', WRITABLE), t(''getbuffer'', bytearray(b''ab''), WRITABLE),
 t(''getbuffer'', b''ab'', FORMAT | ND), t(''getbuffer'', ''h\u00e9'', 0), t(''getbuffer'', ''ab'', WRITABLE),
 [t(''sequence_check'', o) for o in (range(3), Seq(), [1], (1,), ''ab'', b''ab'', {}, Mapping(), {1}, 5, None)],
 [t(''check_buffer'', o) for o in (b''ab'', bytearray(b''a''), ''ab'', 5)], t(''ready_then_call'', b''xy'', 12), t(''bytesub'', b''ab\x00c'')))') equals: '(b''\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00\x01\x00\x02\x00'', (1, 2, None, 1, 0, -1), (''raised'', ''BufferError'', ''Object is not writable.''), (0, 2, None, 1, 0, -1), (1, 2, ''B'', 1, 1, 2), (''raised'', ''TypeError'', "a bytes-like object is required, not ''str''"), (''raised'', ''TypeError'', "a bytes-like object is required, not ''str''"), [1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0], [1, 1, 0, 0], (b''xy'', ''12'', b''xy'', 12), (''_grail_demo.ByteSub'', 4, b''ab\x00c''))'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCApiBuildValueSmallIntsAndCharacters [
	"Py_BuildValue's b, B, h, H, c and C units: B and H raised ''unsupported
	format char'', and c built a str where CPython builds a bytes of length 1.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
ascii(t(d.capi, ''build_value''))') equals: '(-3, 200, -300, 60000, b''x'', ''\u20ac'')'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiBytes [
	"PyBytes_FromString and PyBytes_AsStringAndSize (with and without a length; an embedded
	null refused without one).
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii((t(''bytes_from_string'', ''h\u00e9llo''), t(''bytes_as_string_and_size'', b''ab\x00cd''), t(''bytes_as_string_no_len'', b''ab\x00cd''), t(''bytes_as_string_no_len'', b''abcd''),))') equals: '(b''h\xc3\xa9llo'', (5, b''ab\x00cd''), (''raised'', ''ValueError'', ''embedded null byte''), b''abcd'')'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiErrors [
	"PyErr_FormatV, PyErr_NormalizeException (Fetch answers the text; normalizing builds the
	instance), PyErr_SetFromErrno (OSError(errno, text), so a FileNotFoundError), PyErr_WarnFormat
	and PyErr_WarnEx (through warnings.warn -- WarnEx was a silent no-op), PyErr_Print and
	PyErr_WriteUnraisable (they report and clear), PyException_SetCause/Context/Traceback.
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii((t(''err_formatv''), t(''normalize''), t(''set_from_errno''), t(''warn_format''), t(''print_clears''), t(''unraisable_clears'', o), (r is e1, e1.__cause__ is e2, e1.__suppress_context__, e1.__context__ is e3, e1.__traceback__),))') equals: '((''raised'', ''ValueError'', ''x=5 y=abc''), (True, KeyError(''k'')), (''raised'', ''FileNotFoundError'', ''[Errno 2] No such file or directory''), (''warned'', ''UserWarning'', ''warned 7 times''), True, True, (True, True, True, True, None))'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiHashCapsuleAndUniqueness [
	"_Py_HashDouble and PyObject_Hash agree with hash() (PyObject_Hash sent Smalltalk's #hash), a
	capsule's context and name, and IsUniqueReferencedTemporary's always-safe 0.
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii(((t(''hash_double'', 1.5) == hash(1.5), t(''hash_double'', 2.0) == hash(2.0)), t(''capsule''), t(''unique_temporary'', [1]),))') equals: '((True, True), (1, 42, 7), 0)'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiNumbers [
	"PyFloat_FromString, PyLong_FromUnicodeObject (through int(), which C could not call: the
	shim's PyLong_Type had no tp_new), PyLong_As/FromVoidPtr, PyLong_IsZero.
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii(((t(''float_from_string'', ''1.5''), t(''float_from_string'', ''x'')), (t(''long_from_unicode'', ''ff'', 16), t(''long_from_unicode'', '' 12 '', 10), t(''long_from_unicode'', ''zz'', 10)), (t(''void_ptr_roundtrip'', 123456789), t(''void_ptr_roundtrip'', 0)), (t(''long_is_zero'', 0), t(''long_is_zero'', 5), t(''long_is_zero'', 2 ** 80)),))') equals: '((1.5, (''raised'', ''ValueError'', "could not convert string to float: ''x''")), (255, 12, (''raised'', ''ValueError'', "invalid literal for int() with base 10: ''zz''")), (123456789, 0), (1, 0, 0))'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiObjects [
	"PyEval_GetBuiltins, PyDict_ContainsString, PyMapping_GetItemString, PyMemoryView_FromObject,
	PyMethod_New, PyObject_AsFileDescriptor, PyObject_Bytes, PyObject_Format, PyObject_GenericGetAttr,
	PyObject_LengthHint, PyObject_Not, PyObject_Print.
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii((t(''builtins_len'')([1, 2, 3]), (t(''dict_contains_string'', {''k'': 1}, ''k''), t(''dict_contains_string'', {''k'': 1}, ''z'')), (t(''mapping_get_item_string'', {''k'': ''v''}, ''k''), t(''mapping_get_item_string'', {}, ''k'')), t(''memoryview_bytes'', b''xyz''), t(''method_new_call'', meth, o), (t(''as_fd'', 3), t(''as_fd'', Fd()), t(''as_fd'', -1), t(''as_fd'', ''x'')), (t(''object_bytes'', [104, 105]), t(''object_bytes'', b''q'')), (t(''object_format'', 3.14159, ''.2f''), t(''object_format'', 42, ''>5'')), (t(''generic_getattr'', o, ''x''), t(''generic_getattr'', o, ''nope'')[:2]), (t(''length_hint'', [1, 2, 3], 0), t(''length_hint'', Hint(), 0), t(''length_hint'', Obj(), 4)), (t(''object_not'', 0), t(''object_not'', [1]), t(''object_not'', '''')), t(''object_print'', ''q''),))') equals: '(3, (True, False), (''v'', (''raised'', ''KeyError'', "''k''")), b''xyz'', (''bound to'', ''Obj''), (3, 5, (''raised'', ''ValueError'', ''file descriptor cannot be a negative integer (-1)''), (''raised'', ''TypeError'', ''argument must be an int, or have a fileno() method.'')), (b''hi'', b''q''), (''3.14'', ''   42''), (''xv'', (''raised'', ''AttributeError'')), (3, 9, 4), (1, 0, 1), "''q''q")'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiSequences [
	"PySequence_Concat / Repeat and the in-place forms (a list reaches C as a copy, so only the
	result is compared, not the identity).
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii(((t(''seq_concat'', [1], [2]), t(''seq_concat'', (1,), (2,)), t(''seq_concat'', ''a'', ''b'')), (t(''seq_repeat'', [0], 3), t(''seq_repeat'', ''ab'', 2)), t(''seq_inplace_concat'', lst, [3])[0], t(''seq_inplace_repeat'', [7], 2)[0],))') equals: '(([1, 2], (1, 2), ''ab''), ([0, 0, 0], ''abab''), [1, 2, 3], [7, 7])'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testCApiUnicode [
	"Encoding, UCS4 in and out, PyUnicode_FromKindAndData, PyUnicode_Format, FromEncodedObject,
	Replace, Tailmatch, and the _PyUnicode_Is* character classes (titlecase is category Lt, not
	str.istitle).
	These were shim_numpy.cc stubs that answered as if they had succeeded."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import warnings, os, io, sys
import _grail_demo as d
def t(*a):
    try:
        with warnings.catch_warnings(record=True) as w:
            warnings.simplefilter(''always'')
            r = d.capi(*a)
        if w:
            return (''warned'', w[0].category.__name__, str(w[0].message))
        return r
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Hint:
    def __length_hint__(self):
        return 9
class Fd:
    def fileno(self):
        return 5
class Obj:
    pass
o = Obj(); o.x = ''xv''
def meth(self):
    return (''bound to'', type(self).__name__)
e1, e2, e3 = ValueError(''a''), KeyError(''b''), TypeError(''c'')
r = t(''set_cause'', e1, e2, e3)
lst = [1, 2]
ascii(((t(''as_ascii'', ''abc''), t(''as_ascii'', ''\u00e9'')[:2], t(''as_latin1'', ''\u00e9''), t(''as_encoded'', ''\u00e9'', ''utf-8'')), (t(''as_ucs4'', ''a\u00e9\u20ac\U0001f600''), t(''as_ucs4_copy'', ''xy\u20ac''), t(''as_ucs4_short_buffer'', ''abcd'')), (t(''from_kind_and_data'', 1, [104, 233]), t(''from_kind_and_data'', 2, [8364, 65]), t(''from_kind_and_data'', 4, [128512, 66])), t(''unicode_format'', ''%s-%d'', (''a'', 3)), (t(''from_encoded'', b''h\xc3\xa9'', ''utf-8''), t(''from_encoded'', b''\xff'', ''utf-8'')[:2]), (t(''unicode_replace'', ''aaaa'', ''a'', ''b''), t(''unicode_replace'', ''aaaa'', ''a'', ''b'', 2)), (t(''tailmatch'', ''hello'', ''he''), t(''tailmatch'', ''hello'', ''lo'')), [t(''char_classes'', ord(ch)) for ch in ''aZ5 \u0663\u2155\u01c5\u00e9''],))') equals: '((b''abc'', (''raised'', ''UnicodeEncodeError''), b''\xe9'', b''\xc3\xa9''), ([97, 233, 8364, 128512], [120, 121, 8364], (''raised'', ''SystemError'', ''string is longer than the buffer'')), (''h\xe9'', ''\u20acA'', ''\U0001f600B''), ''a-3'', (''h\xe9'', (''raised'', ''UnicodeDecodeError'')), (''bbbb'', ''bbaa''), ((1, 0), (0, 1)), [(1, 0, 0, 1, 0, 0, 0, 0), (1, 0, 0, 0, 0, 0, 1, 0), (0, 1, 1, 0, 1, 0, 0, 0), (0, 0, 0, 0, 0, 0, 0, 1), (0, 1, 1, 0, 1, 0, 0, 0), (0, 0, 0, 0, 1, 0, 0, 0), (1, 0, 0, 0, 0, 1, 0, 0), (1, 0, 0, 1, 0, 0, 0, 0)])'

]

{ #category : 'Grail-Tests - Capsules' }
CPythonShimTestCase >> testCapsuleRoundtrip [
	"PyCapsule_New / GetPointer / GetName / IsValid round-trip in C."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_capsule_roundtrip'.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testCapsulesCarryTheExportedCapsuleType [
	"A wheel inlines PyCapsule_CheckExact as ob_type == &PyCapsule_Type; the
	shim's capsules carried a private type, so numpy refused its own promoter."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_capsule_exact') equals: 1

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCBindsAGrailFunctionItFindsOnTheType [
	"A Grail function C finds on a type (_PyType_Lookup) has a tp_descr_get that
	binds it, as CPython's function type does.  Cython's ``with lock:'' looks
	__enter__ up so (__Pyx_PyObject_LookupSpecial), and numpy.random's
	BitGenerator called threading.Lock's __enter__ unbound, with no self:
	``unbound method __enter__ must be called with an instance''.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class CM:
    def __init__(s, n): s.n = n
    def __enter__(s): return (''entered'', s.n)
    def __exit__(s, *a): return (''exited'', s.n, a)
repr((t(d.capi, ''lookup_special'', CM(3), ''__enter__''), t(d.capi, ''lookup_special'', CM(1), ''__nothing__'')))') equals: '((''entered'', 3), None)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCBindsEveryKindOfFunction [
	"A Python function in a C type's dict binds to the instance it is read
	through, whatever made it: a def a decorator returned, a lambda, a
	module-level def, a class's method.  Only the last crossed to C typed as a
	function; the rest were plain objects there, and C called them with no self.
	numpy wraps SeedSequence.generate_state in a nested def (@np.errstate), so
	``import numpy.random'' failed: ``expected a sequence of integers or a single
	integer, got <class numpy.uint32>''.  A @staticmethod and a builtin do not
	bind.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, functools
def deco(f):
    @functools.wraps(f)
    def inner(*a, **k): return (''wrapped'', f(*a, **k))
    return inner
def glob(*a): return [type(x).__name__ for x in a]
class K:
    def meth(*a): return [type(x).__name__ for x in a]
kinds = {''wraps'': deco(glob), ''lambda'': lambda *a: len(a), ''def'': glob, ''method'': K.meth, ''static'': staticmethod(glob), ''builtin'': len}
out = []
v = d.Vec()
for k, f in kinds.items():
    d.setattr_in_c(d.Vec, ''grail_test_binds'', f)
    out.append((k, v.grail_test_binds(''x'')))
repr(out)') equals: '[(''wraps'', (''wrapped'', [''Vec'', ''str''])), (''lambda'', 2), (''def'', [''Vec'', ''str'']), (''method'', [''Vec'', ''str'']), (''static'', [''str'']), (''builtin'', 1)]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCDeletesAnAttributeBySettingNull [
	"PyObject_SetAttr with a NULL value deletes, from a Grail object and from a C
	module alike, and a missing name is an AttributeError.  It answered -1 with
	no error set, so numpy.random.mtrand's top-level ``del method, method_name''
	failed its import with no exception to show.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class O: pass
o = O(); o.a = 1
repr((t(d.capi, ''delattr'', o, ''a''), hasattr(o, ''a''), t(d.capi, ''delattr'', o, ''a'')[:2], t(d.capi, ''setattr_module'', ''_grail_scratch'', 1), t(d.capi, ''delattr_module'', ''_grail_scratch''), t(d.capi, ''delattr_module'', ''_grail_scratch'')[:2]))') equals: '(True, False, (''raised'', ''AttributeError''), True, True, (''raised'', ''AttributeError''))'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCDescriptorFoundOnAType [
	"_PyType_Lookup answers what the class holds, and the caller binds it.  It
	answered what a read off the class gives, which had run the descriptor
	already: a __get__ saw no instance, and a @staticmethod's function -- which C
	can tell is a function -- would have been passed a self.  The usual ``def
	__get__(self, obj, owner=None)'' was not seen as a descriptor at all.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Fixed:
    def __get__(self, obj, owner): return lambda: (''fixed'', type(obj).__name__, owner.__name__)
class Defaulted:
    def __get__(self, obj, owner=None): return lambda: (''defaulted'', type(obj).__name__, owner.__name__)
def outer():
    def inner(*a): return (''inner'', len(a))
    return inner
def glob(*a): return (''glob'', len(a))
class T:
    fixed = Fixed()
    defaulted = Defaulted()
    inner = outer()
    gfn = glob
    lam = lambda *a: (''lam'', len(a))
    def meth(*a): return (''meth'', len(a))
    @staticmethod
    def static(*a): return (''static'', len(a))
    static_inner = staticmethod(outer())
    @classmethod
    def cls(*a): return (''cls'', a[0].__name__)
    @property
    def prop(self): return lambda: ''prop''
class Sub(T): pass
repr([d.capi(''lookup_special'', o, n) for o in (T(), Sub()) for n in (''fixed'', ''defaulted'', ''inner'', ''gfn'', ''lam'', ''meth'', ''static'', ''static_inner'', ''cls'', ''prop'')])') equals: '[(''fixed'', ''T'', ''T''), (''defaulted'', ''T'', ''T''), (''inner'', 1), (''glob'', 1), (''lam'', 1), (''meth'', 1), (''static'', 0), (''inner'', 0), (''cls'', ''T''), ''prop'', (''fixed'', ''Sub'', ''Sub''), (''defaulted'', ''Sub'', ''Sub''), (''inner'', 1), (''glob'', 1), (''lam'', 1), (''meth'', 1), (''static'', 0), (''inner'', 0), (''cls'', ''Sub''), ''prop'']'

]

{ #category : 'Grail-Tests - cffi' }
CPythonShimTestCase >> testCffiByteArrayCrossesInItsOwnLayout [
	"A bytearray crosses as CPython's PyByteArrayObject, typed bytearray, its
	bytes the shim's copy refreshed at each crossing.  It crossed typed
	BYTES, and cffi -- which tests PyBytes_Check first and then reads
	PyBytes_GET_SIZE inline -- took its OOP for the length: ``p[0:3] =
	bytearray(b'pqr')'' answered ''need a string of length 3, got
	240897025''.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
def t(*a):
    try:
        return C(*a)
    except Exception as e:
        return (type(e).__name__, str(e))
ba = bytearray(b''pqr'')
first = C(''bytearray_inline'', ba)
ba.extend(b''stu'')
repr((first, C(''bytearray_inline'', ba), C(''bytearray_inline'', bytearray()), C(''bytearray_inline'', b''x'')))') equals: '((0, b''pqr''), (0, b''pqrstu''), (0, b''''), None)'

]

{ #category : 'Grail-Tests - cffi' }
CPythonShimTestCase >> testCffiBytesOfAForeignBuffer [
	"bytes(), bytearray() and join of a C object that exports a buffer take
	its bytes, after __index__ as CPython does.  A proxy answers every
	operator selector, so bytes() took the buffer for a count: argon2's
	``bytes(ffi.buffer(buf, n))'' raised ''_cffi_backend.buffer'' object
	cannot be interpreted as an integer.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
def t(*a):
    try:
        return C(*a)
    except Exception as e:
        return (type(e).__name__, str(e))
b = d.Buf()
repr((bytes(b), bytearray(b), b''''.join([b]), b''-''.join([b''x'', b])))') equals: '(b''\n\x00\x00\x00\x14\x00\x00\x00\x1e\x00\x00\x00'', bytearray(b''\n\x00\x00\x00\x14\x00\x00\x00\x1e\x00\x00\x00''), b''\n\x00\x00\x00\x14\x00\x00\x00\x1e\x00\x00\x00'', b''x-\n\x00\x00\x00\x14\x00\x00\x00\x1e\x00\x00\x00'')'

]

{ #category : 'Grail-Tests - cffi' }
CPythonShimTestCase >> testCffiNumberConversionsAskPython [
	"PyNumber_Index / Long / Float of a Grail object are operator.index(),
	int() and float().  PyNumber_Index raised for every Grail object --
	``__index__'' never asked -- and PyNumber_Long went through a
	Py_ssize_t, truncating a big int.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
def t(*a):
    try:
        return C(*a)
    except Exception as e:
        return (type(e).__name__, str(e))
class Idx:
    def __index__(self): return 6
class I:
    def __int__(self): return 7
repr([t(''number_index'', Idx()), t(''number_index'', 2**70), t(''number_index'', 3.5), t(''number_long'', ''12''), t(''number_long'', 2**70), t(''number_long'', 3.7), t(''number_long'', I()), t(''number_float'', ''1.5''), t(''number_float'', Idx())])') equals: '[6, 1180591620717411303424, (''TypeError'', "''float'' object cannot be interpreted as an integer"), 12, 1180591620717411303424, 3, 7, 1.5, 6.0]'

]

{ #category : 'Grail-Tests - cffi' }
CPythonShimTestCase >> testCffiNumberSlotsOfAPythonClass [
	"A Python class's type mirror carries nb_int / nb_float / nb_index for
	the conversions it defines, and only those.  cffi converts a non-int
	through an inline ``tp_as_number->nb_int'', and with no slot it
	refused ffi.cast('int', obj) as ''an integer is required''.  Values
	are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
def t(*a):
    try:
        return C(*a)
    except Exception as e:
        return (type(e).__name__, str(e))
class Both:
    def __int__(self): return 3
    def __index__(self): return 4
class F:
    def __float__(self): return 1.5
class P: pass
repr([C(''nb_slots'', x) for x in (Both(), F(), P())])') equals: '[(3, None, 4), (None, 1.5, None), (None, None, None)]'

]

{ #category : 'Grail-Tests - cffi' }
CPythonShimTestCase >> testCffiSliceCrossesInItsOwnLayout [
	"A slice crosses as CPython's PySliceObject, its start, stop and step
	readable off the struct as cffi's cdata slicing reads them.  They read
	the wrapper's OOP and magic: ``p[0:2] = ...'' answered ''__index__
	raised''.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
def t(*a):
    try:
        return C(*a)
    except Exception as e:
        return (type(e).__name__, str(e))
repr([C(''slice_inline'', s) for s in (slice(1, 5), slice(None, 3, 2), slice(''a'', [1]), slice(2**70))])') equals: '[(1, 5, None), (None, 3, 2), (''a'', [1], None), (None, 1180591620717411303424, None)]'

]

{ #category : 'Grail-Tests - cffi' }
CPythonShimTestCase >> testCffiWeakrefCalledFromC [
	"A weakref called from C answers its referent.  The shim's
	PyObject_Call goes through ___pyCallValue___:kw:, which WeakReference
	did not implement, so cffi's type cache -- a dict of weakrefs it calls
	-- failed every cffi call with ''WeakReference'' object is not
	callable.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
def t(*a):
    try:
        return C(*a)
    except Exception as e:
        return (type(e).__name__, str(e))
import weakref
class A: pass
a = A()
r = weakref.ref(a)
repr((C(''call_no_args'', r) is a, t(''call_no_args'', 5)))') equals: '(True, (''TypeError'', "''int'' object is not callable"))'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCInstancesCopyThroughReduceEx [
	"copy and deepcopy of an instance of a C type with no __reduce__ of its own go
	through object.__reduce_ex__, which C instances lacked: un(shallow)copyable
	object (#2692).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import copy
def t(f):
    try: return f()
    except Exception as e: return (type(e).__name__, str(e)[:70])
objs = (d.Text("ab"), d.Plain(), d.MyFloat(2.5), d.LoudStr("ab"))
r = {}
for o in objs:
    x = o.__reduce_ex__(4)
    c, e = copy.copy(o), copy.deepcopy(o)
    r[type(o).__name__] = (x[0].__name__, x[1][0] is type(o), x[1][1:], x[2:], type(c) is type(o), type(e) is type(o), c is o)
r["values"] = repr(copy.copy(objs[0])), str(copy.copy(objs[3])), copy.copy(objs[2]) + 1
repr(r)') equals: '{''Text'': (''__newobj__'', True, (''ab'',), (None, None, None), True, True, False), ''Plain'': (''__newobj__'', True, (), (None, None, None), True, True, False), ''MyFloat'': (''__newobj__'', True, (2.5,), (None, None, None), True, True, False), ''LoudStr'': (''__newobj__'', True, (''ab'',), (None, None, None), True, True, False), ''values'': ("Text(''ab'')", ''ab'', 3.5)}'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCInstancesHaveObjectsMethods [
	"An instance of a C type has every method of object, bound to it: most were
	missing (#4128).  Asking one of a complex type for __getattribute__ ended the
	process (#4127).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import copy
def t(f):
    try: return f()
    except Exception as e: return (type(e).__name__, str(e)[:70])
names = [n for n in dir(object) if n not in ("__class__", "__doc__")]
objs = (d.Text("ab"), d.Plain(), d.MyFloat(2.5), d.Buf())
r = {"missing": [[n for n in names if not hasattr(o, n)] for o in objs]}
r["dir"] = [sorted(o.__dir__()) == sorted(dir(o)) for o in objs]
r["called"] = [(o.__getstate__(), o.__init__(), o.__init_subclass__(), o.__subclasshook__(int)) for o in objs]
r["eq"] = [o.__eq__(3) for o in objs]
r["sizeof"] = [o.__sizeof__() > 0 for o in objs]
r["same"] = [(o.__format__("") == str(o), o.__hash__() == hash(o)) for o in objs]
r["nope"] = t(lambda: d.Plain().nope)
r["complex"] = hasattr(d.Cplx(1j), "__getattribute__"), hasattr(d.Cplx, "__getattribute__")
repr(r)') equals: '{''missing'': [[], [], [], []], ''dir'': [True, True, True, True], ''called'': [(None, None, None, NotImplemented), (None, None, None, NotImplemented), (None, None, None, NotImplemented), (None, None, None, NotImplemented)], ''eq'': [NotImplemented, NotImplemented, False, NotImplemented], ''sizeof'': [True, True, True, True], ''same'': [(True, True), (True, True), (True, True), (True, True)], ''nope'': (''AttributeError'', "''_grail_demo.Plain'' object has no attribute ''nope''"), ''complex'': (True, True)}'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCInstancesWithNoDictRefuseAnAttribute [
	"An instance of a C type with no __dict__ refuses a new attribute, and a
	store over a method: Grail kept both on its proxy (#4133).  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f):
    try: return f()
    except Exception as e: return (type(e).__name__, str(e))
r = [(t(lambda: setattr(o, "zz", 1)), t(lambda: delattr(o, "zz")), t(lambda: setattr(o, "__dir__", 1)), hasattr(o, "zz")) for o in (d.Plain(), d.Text("ab"), d.MyFloat(2.5), d.Buf())]
repr(r)') equals: '[((''AttributeError'', "''_grail_demo.Plain'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.Plain'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.Plain'' object attribute ''__dir__'' is read-only"), False), ((''AttributeError'', "''_grail_demo.Text'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.Text'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.Text'' object attribute ''__dir__'' is read-only"), False), ((''AttributeError'', "''_grail_demo.MyFloat'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.MyFloat'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.MyFloat'' object attribute ''__dir__'' is read-only"), False), ((''AttributeError'', "''_grail_demo.Buf'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.Buf'' object has no attribute ''zz'' and no __dict__ for setting new attributes"), (''AttributeError'', "''_grail_demo.Buf'' object attribute ''__dir__'' is read-only"), False)]'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testCMakesMoreTuplesThanTheRegistryOnceHeld [
	"C can build any number of tuples and fill each one.  The shim records
	the tuples C makes in CPython's layout, and its record was a fixed set
	that stopped taking entries at 131072.  numpy makes dozens per ufunc
	call, so about 2000 calls of assert_array_equal in, a new tuple went
	unrecorded, PyTuple_SetItem took it for a Grail object, and the error
	that followed failed inside its own handlers until the stack ran out."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.capi(''many_tuples'', 300000))') equals: '(None,)'

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testComplexFromDoublesRoundTrips [
	"The complex API was log-once stubs answering 0 with no error set."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: ((shim callModule: '_shimtest' method: 'test_complex_parts'
		with: 1.5 with: -2.0) @env1:__repr__) asString equals: '(1.5, -2.0)'

]

{ #category : 'Grail-Tests - Heap Types' }
CPythonShimTestCase >> testCounterBufferProtocol [
	"PyObject_GetBuffer consults a heap type's bf_getbuffer slot."

	| shim ptr text |
	shim := CPythonShim current.
	ptr := shim callModuleReturnCPtr: '_shimtest' method: 'test_make_counter'.
	text := shim callModule: '_shimtest' method: 'test_counter_text' with: ptr.
	self assert: text equals: 'counter!'.

]

{ #category : 'Grail-Tests - Heap Types' }
CPythonShimTestCase >> testCounterMethodsAndGetSet [
	"shimCallTyped on a heap type: METH_NOARGS method, tp_getset getter,
	and (new) tp_getset SETTER via the flags bit-4 path."

	| shim ptr |
	shim := CPythonShim current.
	ptr := shim callModuleReturnCPtr: '_shimtest' method: 'test_make_counter'.
	self assert: (shim callTyped: '_shimtest' type: 'Counter' method: 'incr' selfPtr: ptr) equals: 1.
	self assert: (shim callTyped: '_shimtest' type: 'Counter' method: 'incr' selfPtr: ptr) equals: 2.
	self assert: (shim callTyped: '_shimtest' type: 'Counter' method: 'value' selfPtr: ptr) equals: 2.
	shim callTyped: '_shimtest' type: 'Counter' setattr: 'value' selfPtr: ptr value: 41.
	self assert: (shim callTyped: '_shimtest' type: 'Counter' method: 'value' selfPtr: ptr) equals: 41.
	self assert: (shim callTyped: '_shimtest' type: 'Counter' method: 'incr' selfPtr: ptr) equals: 42.

]

{ #category : 'Grail-Tests - CRC32C' }
CPythonShimTestCase >> testCrc32cEmptyBytes [
	"crc32c of empty bytes should be 0."

	| result |
	result := CPythonShim current
		callModule: '_crc32c' method: 'crc32c'
		withBytes: #[].
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - CRC32C' }
CPythonShimTestCase >> testCrc32cExtendChaining [
	"Chaining extend should produce the same result as a single crc32c call."

	| shim crc1 crc2 |
	shim := CPythonShim current.
	crc1 := shim callModule: '_crc32c' method: 'extend'
		extendCrc: 0 withBytes: '1234' asByteArray.
	crc2 := shim callModule: '_crc32c' method: 'extend'
		extendCrc: crc1 withBytes: '56789' asByteArray.
	self assert: crc2 equals: 16rE3069283.

]

{ #category : 'Grail-Tests - CRC32C' }
CPythonShimTestCase >> testCrc32cKnownValue [
	"crc32c of '123456789' should be 0xE3069283 (standard check value)."

	| result |
	result := CPythonShim current
		callModule: '_crc32c' method: 'crc32c'
		withBytes: '123456789' asByteArray.
	self assert: result equals: 16rE3069283.

]

{ #category : 'Grail-Tests - CRC32C' }
CPythonShimTestCase >> testCrc32cSingleByte [
	"crc32c of a single byte should return a valid checksum."

	| result |
	result := CPythonShim current
		callModule: '_crc32c' method: 'crc32c'
		withBytes: #[0].
	self assert: (result isKindOf: Integer).
	self assert: (result >= 0).

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCReadsASlicesBoundsThroughIndex [
	"PySlice_Unpack reads each bound through __index__ and clamps it to a
	Py_ssize_t, as CPython's _PyEval_SliceIndex does.  A bound reached C as it
	stood and was read as a SmallInteger, so a[i:i + np.int64(3)] -- np.load's
	chunk loop -- died with an uncatchable ArgumentError 2163.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class Idx:
    def __init__(s, v): s.v = v
    def __index__(s): return s.v
repr([t(d.capi, ''slice_unpack'', x) for x in [slice(Idx(1), Idx(4)), slice(True, 3), slice(None, 2**70), slice(-2**70, None, -1), slice(''a'', 2), slice(1, 2, 0), slice(None, None, Idx(2))]])') equals: '[(1, 4, 1), (1, 3, 1), (0, 9223372036854775807, 1), (-9223372036854775808, -9223372036854775808, -1), (''raised'', ''TypeError'', ''slice indices must be integers or None or have an __index__ method''), (''raised'', ''ValueError'', ''slice step cannot be zero''), (0, 9223372036854775807, 2)]'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testCReadsAWheelSubclassInstancesPythonAttributes [
	"C's PyObject_GetAttrString on a subclass instance's body finds what the PYTHON class
	defines (the shim's subtype_python_attr), as numpy reads __array_priority__ and
	__array_finalize__; and the mirror's tp_name is the bare class name, as a CPython heap
	type's is."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.Cell):
    label = ''sub''
    def doubled(self):
        return self.value * 2
class SubSub(Sub):
    label = ''subsub''
repr((Sub(1).describe(), SubSub(2).describe(), SubSub(2).doubled()))') equals: '(''Sub:sub'', ''SubSub:subsub'', 4)'

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testCSeesAClassesMetaclass [
	"Py_TYPE of a class is its metaclass in C too (#4058).  It was ``type'' for
	every class, so pydantic_core, which knows an enum member by its class's
	metaclass, took any object for one.  Each row: the metaclass C sees, whether
	it is the object the metaclass itself crosses as, whether the class is a
	type, and whether the metaclass is a subtype of the one named.  Then
	PyObject_IsInstance and PyObject_IsSubclass, which ask a metaclass's hooks.
	The last two rows name the iterators PyIter_Check denies, and the others it
	accepts: both empty.  It answered yes for every object.
	The expected text is what CPython 3.14 prints for this extension."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, abc, enum, collections.abc, decimal, collections, itertools, io, re, csv
class Meta(type): pass
class Hook(type):
    def __instancecheck__(cls, x): return x == ''yes''
    def __subclasscheck__(cls, c): return c is int
class MetaMeta(type): pass
class Meta2(type, metaclass=MetaMeta): pass
class SubMeta(Meta): pass
class Plain: pass
class M(metaclass=Meta): pass
class N(M): pass
class S(metaclass=SubMeta): pass
class H(metaclass=Hook): pass
class K(H): pass
class T(metaclass=Meta2): pass
class A(abc.ABC): pass
class B(A): pass
A.register(Plain)
class E(enum.Enum): X = 1
class IE(enum.IntEnum): X = 1
class Err(Exception, metaclass=Meta): pass
def n(c): return [(x.__name__ if isinstance(x, type) else x) for x in c]
def t(f, *a):
    try: return f(*a)
    except Exception as e: return type(e).__name__
def rows():
    r = []
    for c, m in ((Plain, type), (M, Meta), (N, Meta), (S, Meta), (S, SubMeta), (T, Meta2), (A, abc.ABCMeta), (B, abc.ABCMeta),
                 (E, enum.EnumType), (E, type(enum.Enum)), (IE, enum.EnumMeta), (enum.Enum, enum.EnumType), (Err, Meta),
                 (Meta, type), (enum.EnumType, type), (abc.ABCMeta, type), (int, type), (type, type), (object, type),
                 (ValueError, type), (collections.OrderedDict, type), (decimal.Decimal, type), (collections.abc.Sized, abc.ABCMeta),
                 (d.Cell, type), (Plain, enum.EnumType), (M, type)):
        r.append((c.__name__, m.__name__, n(d.metaclass_in_c(c, m))))
    for x, c in ((M(), M), (N(), M), (N(), N), (M(), N), (K(), H), (H(), H), (''yes'', H), (Plain(), A), (B(), A), (A(), B), (E.X, E), (E.X, enum.Enum),
                 (IE.X, int), (IE.X, enum.Enum), ([], collections.abc.Sized), (M, Meta), (E, enum.EnumType), (Plain, type), (Err(), Exception), (Err(), Err)):
        r.append((c.__name__, t(d.instance_in_c, x, c, False)))
    for x, c in ((N, M), (M, M), (M, N), (M, object), (K, H), (H, H), (int, H), (Plain, A), (B, A), (IE, int), (IE, enum.Enum), (Meta, type), (list, collections.abc.Sized), (Err, Exception), (bool, int)):
        r.append((c.__name__, t(d.instance_in_c, x, c, True)))
    class Nx:
        def __next__(self): return 1
    class Sub(Nx): pass
    class Got:
        def __getattr__(self, n): return lambda: 1
    class MNx(type):
        def __next__(cls): return 1
    class OfM(metaclass=MNx): pass
    class Off: pass
    o = Off(); o.__next__ = lambda: 1
    def gen(): yield 1
    async def agen(): yield 1
    its = [iter(x) for x in ([1], (1,), {1: 2}, {1}, frozenset([1]), ''a'', b''a'', bytearray(b''a''), range(2), {1: 2}.items(), {1: 2}.values(), collections.deque([1]), collections.OrderedDict(a=1), memoryview(b''a''))]
    its += [zip(), map(str, []), filter(None, []), enumerate([]), reversed([1]), reversed((1,)), iter(int, 0), itertools.count(), itertools.chain(), itertools.cycle([1]),
            itertools.islice([1], 1), itertools.repeat(1), itertools.product([1]), itertools.groupby([1]), gen(), (x for x in []), io.StringIO(''a''), io.BytesIO(b''a''), re.finditer(''a'', ''a''), csv.reader([]), Nx(), Sub(), OfM]
    nots = [1, 1.5, ''a'', b''a'', None, [], (), {}, set(), range(2), {}.items(), collections.deque(), collections.OrderedDict(), object(), Plain(), Plain, int, Nx, Got(), o, gen, print, len, M, M(), E, E.X, agen(), slice(1), memoryview(b''a''), decimal.Decimal(1), d.Plain if hasattr(d, ''Plain'') else 0, d.Cell(1), re.compile(''a''), NotImplemented]
    r.append((''iterators'', [type(x).__name__ for x in its if not d.iter_check(x)]))
    r.append((''others'', [type(x).__name__ for x in nots if d.iter_check(x)]))
    return r
repr(rows())') equals: '[(''Plain'', ''type'', [''type'', 1, 1, 1]), (''M'', ''Meta'', [''Meta'', 1, 1, 1]), (''N'', ''Meta'', [''Meta'', 1, 1, 1]), (''S'', ''Meta'', [''SubMeta'', 0, 1, 1]), (''S'', ''SubMeta'', [''SubMeta'', 1, 1, 1]), (''T'', ''Meta2'', [''Meta2'', 1, 1, 1]), (''A'', ''ABCMeta'', [''ABCMeta'', 1, 1, 1]), (''B'', ''ABCMeta'', [''ABCMeta'', 1, 1, 1]), (''E'', ''EnumType'', [''EnumType'', 1, 1, 1]), (''E'', ''EnumType'', [''EnumType'', 1, 1, 1]), (''IE'', ''EnumType'', [''EnumType'', 1, 1, 1]), (''Enum'', ''EnumType'', [''EnumType'', 1, 1, 1]), (''Err'', ''Meta'', [''Meta'', 1, 1, 1]), (''Meta'', ''type'', [''type'', 1, 1, 1]), (''EnumType'', ''type'', [''type'', 1, 1, 1]), (''ABCMeta'', ''type'', [''type'', 1, 1, 1]), (''int'', ''type'', [''type'', 1, 1, 1]), (''type'', ''type'', [''type'', 1, 1, 1]), (''object'', ''type'', [''type'', 1, 1, 1]), (''ValueError'', ''type'', [''type'', 1, 1, 1]), (''OrderedDict'', ''type'', [''type'', 1, 1, 1]), (''Decimal'', ''type'', [''type'', 1, 1, 1]), (''Sized'', ''ABCMeta'', [''ABCMeta'', 1, 1, 1]), (''Cell'', ''type'', [''type'', 1, 1, 1]), (''Plain'', ''EnumType'', [''type'', 0, 1, 0]), (''M'', ''type'', [''Meta'', 0, 1, 1]), (''M'', True), (''M'', True), (''N'', True), (''N'', False), (''H'', False), (''H'', True), (''H'', True), (''A'', True), (''A'', True), (''B'', False), (''E'', True), (''Enum'', True), (''int'', True), (''Enum'', True), (''Sized'', True), (''Meta'', True), (''EnumType'', True), (''type'', True), (''Exception'', True), (''Err'', True), (''M'', True), (''M'', True), (''N'', False), (''object'', True), (''H'', False), (''H'', False), (''H'', True), (''A'', True), (''A'', True), (''int'', True), (''Enum'', True), (''type'', True), (''Sized'', True), (''Exception'', True), (''int'', True), (''iterators'', []), (''others'', [])]'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCSubscriptsAGrailContainerThroughItsMappingSlot [
	"str, bytes, list, tuple and dict have the mapping slots, which Cython calls
	inline to subscript a value it cannot type, and a list or tuple they answer
	is in CPython's layout, which it then reads inline.  numpy.random's mtrand
	failed at import with ``'list' object is unsliceable'', and then segfaulted
	reading the slice's items.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr((t(d.capi, ''mp_subscript'', [1, 2, 3, 4], slice(1, 3)), t(d.capi, ''mp_subscript'', (1, 2, 3), slice(None, None, -1)), t(d.capi, ''mp_subscript'', {''a'': [5, 6]}, ''a''), t(d.capi, ''mp_subscript'', ''abc'', 1), t(d.capi, ''mp_subscript'', [1], 5), t(d.capi, ''mp_subscript'', b''xy'', 0)))') equals: '((''list'', 2, 3), (''tuple'', 3, 2, 1), (''list'', 5, 6), (''other'', ''b''), (''raised'', ''IndexError'', ''list index out of range''), (''other'', 120))'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testCTakesATruthValueAsCPythonDoes [
	"PyObject_IsTrue of a wheel's object asks its type's nb_bool, then its length,
	then -- for a subclass of float, complex or str -- its value; of a Grail
	instance, Grail's bool().  It answered true for both, so numpy.random's
	``if np.prod(size) == 0:'' took the empty path on a numpy.bool False, and
	every integers(..., size=n) came back zeros.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class L0:
    def __len__(s): return 0
class B0:
    def __bool__(s): return False
class O: pass
repr([t(d.capi, ''is_true'', v) for v in [d.Dual(0.0), d.Dual(1.5), d.DualC(0j), d.DualC(1j), d.Text(''''), d.Text(''a''), L0(), B0(), O(), [], [0], d.Cell(1)]])') equals: '[0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1]'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonCallsNumberSlotsDirectly [
	"Number slots of int, bool and float called through tp_as_number, as Cython's
	fast paths call them; int's were NULL, so ``a & b'' in numpy.random's
	_bounded_integers raised TypeError.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr([t(C, ''nb'', op, a, b) for op, a, b in ((''and'', 12, 10), (''or'', 12, 3), (''xor'', True, True), (''and'', True, False), (''add'', 1.5, 2.0), (''mul'', 2**40, 3), (''lshift'', 1, 70), (''floordiv'', 7, 2))])') equals: '[8, 15, False, False, 3.5, 3298534883328, 1180591620717411303424, 3]'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonCallsTpIternext [
	"next(it) as Cython compiles it: tp_iternext called directly, NULL with no
	error meaning exhausted.  A Grail iterator's type mirror had none, so next()
	of an itertools.cycle answered NULL without an error.  tp_iter answers the
	iterator.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
import itertools
class It:
    def __init__(self): self.n = 0
    def __iter__(self): return self
    def __next__(self):
        self.n += 1
        if self.n > 2: raise StopIteration
        return self.n
class Iterable:
    def __iter__(self): return It()
it = It()
cyc = itertools.cycle([7, 8])
repr(([t(C, ''next'', it) for _ in range(3)], [t(C, ''next'', cyc) for _ in range(3)], t(C, ''iter'', it), t(C, ''iter'', Iterable())))') equals: '([1, 2, ''exhausted''], [7, 8, 7], (True, True), (False, True))'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonCountsKeywordsInline [
	"Cython takes the number of keywords of an __init__ from the dict's ma_used,
	read inline.  A Grail dict held its OOP there, so
	numpy.random.SeedSequence(5, spawn_key=(1,)) killed the process.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.KwInit):
    def __init__(self, *a, **k):
        d.KwInit.__init__(self, *a, extra=1, **k)
repr([x.seen for x in (d.KwInit(1, 2), d.KwInit(1, b=2), d.KwInit(a=1, b=''x''), d.KwInit(**{}), d.KwInit(**{''a'': 1, ''b'': 2}), Sub(1, z=3))])') equals: '[((1, 2), [], [], []), ((1,), [''b''], [2], [-1]), ((), [''a'', ''b''], [1, ''x''], [-1, -1]), ((), [], [], []), ((), [''a'', ''b''], [1, 2], [-1, -1]), ((1,), [''extra'', ''z''], [1, 3], [-1, -1])]'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonFormatsANumberThroughItsType [
	"Cython formats an int or a float in an f-string by calling its type's
	tp_repr directly.  It was NULL, so numpy.random.default_rng(1.5) killed the
	process instead of naming 1.5 in its TypeError."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr([d.cython(''number_repr'', x) for x in (1.5, -0.0, 7, -2**80, True)])') equals: '[''1.5'', ''-0.0'', ''7'', ''-1208925819614629174706176'', ''True'']'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonLeavesAWithBlockOnAnException [
	"An exception that has passed through a Cython function has a traceback, and
	Cython hands it to __exit__ with no test for NULL.  PyTraceBack_Here added
	none, so numpy.random.RandomState(-1), refused under a lock, killed the
	process."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.cython(''with_exit'', lambda t, v, tb: (t is ValueError, str(v))))') equals: '(True, ''in the block'')'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonMatchesKeywordNamesByHash [
	"Keyword names matched against interned ones as a Cython def function matches
	them, hash field first.  numpy.random's SeedSequence(pool_size=...) did not
	match before the shim computed str hashes itself.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr((t(d.match_kw, alpha=1, beta=2, gamma=3), t(d.match_kw, **{''al'' + ''pha'': 1})))') equals: '([(''alpha'', 0), (''beta'', 1), (''gamma'', -1)], [(''alpha'', 0)])'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonReadsADictsSizeInline [
	"Cython reads ma_used for ``if d:'' too, so the size is kept where C reads
	it: when a dict crosses, after each call of C's that changes one, and after a
	call C makes of Python code that does.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, collections
C = d.cython
class D(dict): pass
class P: pass
p = P(); p.x = 1
def add(x): x[''new''] = 1
def clear(x): x.clear(); raise ValueError(''after'')
g = {''a'': 1}
r = [C(''dict_size'', x) for x in ({}, {1: 2}, D(a=1, b=2), collections.OrderedDict(a=1), p.__dict__)]
r += [C(''dict_changes'', {''p'': 1, ''q'': 2}), C(''dict_call'', add, g), C(''dict_call'', clear, g)]
g[''again''] = 1
repr((r, C(''dict_size'', g), C(''dict_size'', vars(collections)) == len(vars(collections))))') equals: '([0, 1, 2, 1, 1, [0, 1, 1, 2, 3, 5, 4, 3, 4, 3, 4, 4, 0, 2], 2, 0], 1, True)'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonReadsAndWritesTheExceptionInTheThreadState [
	"Cython keeps the pending exception in tstate->current_exception and reads and
	writes it there, not through PyErr_*.  A Grail exception raised in a callback
	is in the slot for C to fetch, and taking it clears the indicator; an
	exception C writes into the slot is what Grail raises -- a Grail exception
	object there crashed the gem, reading it as a C struct; and an error set
	through the API is in the slot until cleared.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
def boom():
    raise KeyError(''k'')
repr((t(C, ''err_fetch'', boom), t(C, ''err_fetch'', lambda: 5), t(C, ''err_restore'', ValueError(''from tstate'')), t(C, ''err_seen''), t(C, ''std_exceptions'') == (GeneratorExit, UnboundLocalError)))') equals: '((''KeyError'', "''k''", True), 5, (''raised'', ''ValueError'', ''from tstate''), (True, ''set by the API'', True), True)'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonReadsAnIntInline [
	"An int read as Cython reads one with CYTHON_USE_PYLONG_INTERNALS: lv_tag's sign
	and digit count, and the 30-bit digits, straight from the struct.  A Grail int
	crosses in CPython's layout (the GRAILPX1 prefix holds its OOP before the
	object); a SmallInteger OOP's tag bits read as a negative sign, and uint64
	values numpy.random seeds with came out wrong.  True and False have the same
	layout.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr([t(C, ''int'', x) for x in (0, 1, -5, 2**30, 2**31 + 5, -(2**40), 2**64 - 1, True, False)])') equals: '[(1, 0, [], 0), (0, 1, [1], 1), (2, 1, [5], 5), (0, 2, [0, 1], 1073741824), (0, 2, [5, 2], 2147483653), (2, 2, [0, 1024], 1099511627776), (0, 3, [1073741823, 1073741823, 15], 0), (0, 1, [1], 1), (1, 0, [], 0)]'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonReadsAStrInline [
	"A str read as Cython reads one: length, kind, ASCII flag and the code points
	through PyUnicode_DATA, for each kind.  And Cython's string equality, which
	says unequal when both hash fields are set and differ: the shim caches one
	hash, computed in C, so a Grail String and Symbol of the same text agree.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr(([t(C, ''str'', s) for s in ('''', ''abc'', ''h\u00e9llo'', ''a\u20acb'', ''\U0001d11ex'')], [t(C, ''str_eq'', a, b) for a, b in ((''alpha'', ''al'' + ''pha''), (''alpha'', ''alphb''), (''\u20ac1'', ''\u20ac'' + ''1''), (''ab'', ''abc''))]))') equals: '([(0, 1, True, []), (3, 1, True, [97, 98, 99]), (5, 1, False, [104, 233, 108, 108, 111]), (3, 2, False, [97, 8364, 98]), (2, 4, False, [119070, 120])], [True, False, True, False])'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonReadsBytesInline [
	"A bytes read with PyBytes_GET_SIZE and PyBytes_AS_STRING, NUL terminator
	included, as Cython reads a capsule's signature; and one made by
	PyBytes_FromStringAndSize(NULL, n) then written in place, which crashed.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr(([t(C, ''bytes'', b) for b in (b'''', b''abc'', bytes(range(256)))], t(C, ''bytes_fill'', 30)))') equals: '([(0, 0, 0), (3, 294, 0), (256, 32640, 0)], b''abcdefghijklmnopqrstuvwxyzabcd'')'

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testCythonReadsTypeSlots [
	"A readied type has the tp_bases and tp_mro tuples and tp_dict that Cython
	reads inline, a metatype that passes PyType_Check, and the builtin types have
	CPython 3.14's tp_basicsize and tp_itemsize, which Cython checks when it
	imports them (''builtins.type size changed'').  __bases__ and __mro__ of a C
	type answer those tuples, and a C type is an instance of type.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr(([t(C, ''type'', T) for T in (d.Cell, d.WithMeta, d.Init, d.Vec)], [t(C, ''basicsize'', T) for T in (type, object, int, bool, float, str, bytes, tuple, list, dict)], d.Cell.__bases__ == (object,), d.Cell.__mro__ == (d.Cell, object), d.Cell.__base__ is object, isinstance(d.Cell, type), isinstance(d.Vec, type), isinstance(d.add, type)))') equals: '([(''_grail_demo.Cell'', [''object''], [''_grail_demo.Cell'', ''object''], True, 24, True), (''_grail_demo.WithMeta'', [''object''], [''_grail_demo.WithMeta'', ''object''], True, 16, True), (''_grail_demo.Init'', [''object''], [''_grail_demo.Init'', ''object''], True, 32, True), (''_grail_demo.Vec'', [''object''], [''_grail_demo.Vec'', ''object''], True, 24, True)], [(936, 40), (16, 0), (24, 4), (24, 4), (24, 0), (64, 0), (33, 1), (32, 8), (40, 0), (48, 0)], True, True, True, True, True, False)'

]

{ #category : 'Grail-Tests - Error Handling' }
CPythonShimTestCase >> testDeadWrapperIsRefusedRatherThanSentToNil [
	"A block that is NOT a live Grail wrapper must come back as ONE ordinary
	Python-level error naming the fault -- never as a message sent to nil.

	Built by construction, because it does not reproduce by running anything:
	the nightly CPython run hits it in test.test_re
	(ReTests.test_large_subn) on x86_64 Linux, 2 of the last 5 nights, and
	5 local runs plus a five-point GEM_TEMPOBJ_CACHE_SIZE sweep on arm64
	Darwin never did.

	The fourth word is the GRAILWP1 sentinel wrap: stamps at offset 24, so a
	block whose sentinel is stale -- a gcMalloc block freed and REUSED, see
	docs/Shim_Foreign_Proxy_Misattribution.md -- reaches is_foreign() as
	``foreign'', and foreign_proxy_oop then refuses to dereference its
	ob_type and answers nil.  0x41 is the exact ob_type the nightly
	reported.

	Before the guard in PyUnicode_AsUTF8 that nil was the RECEIVER of
	``encodeAsUTF8''.  A DNU inside a user action is signalled with the C
	frame still live, so a caller's broad Smalltalk handler runs on top of
	it and its terminating return is refused with 2758 rather than 2010 --
	which is why probe_failed_for_real's expected-DNU fallback never fired,
	and why the nightly scored ONE failure twice (166 tests for 165 cases,
	2 errors: an escaped MessageNotUnderstood and a RuntimeError naming
	encodeAsUTF8, neither naming the dead block)."

	"AbstractException, not Error: the refusal arrives as Grail's Python
	SystemError, which is not a kind of Smalltalk Error -- an ``on: Error''
	here let it straight through to PythonTestCase>>performTest, which
	re-signals it, and the test ERRORED while the fix was working perfectly."

	| buf raised text |
	buf := CByteArray gcMalloc: 32.
	buf int64At: 0 put: 1.            "refcnt"
	buf int64At: 8 put: 16r41.        "ob_type -- the value the nightly reported"
	buf int64At: 16 put: 0.           "oop slot: nothing behind it"
	buf int64At: 24 put: 0.           "sentinel: NOT GRAILWP1, so 'foreign'"
	raised := false.
	[ CPythonShim current
		callModule: '_shimtest' method: 'test_asutf8_at' with: buf memoryAddress ]
		on: AbstractException
		do: [:e |
			raised := true.
			text := (e messageText ifNil: ['']) asString.
			self assert: (text includesString: 'no Grail object behind')
				description: 'expected the refusal, got: ' , text.
			self deny: (text includesString: 'encodeAsUTF8')
				description: 'must name the dead block, not the probe: ' , text].
	self assert: raised
		description: 'PyUnicode_AsUTF8 on a dead wrapper must raise, not answer bytes'

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictClear [
	"PyDict_Clear empties the dictionary."

	| dict result |
	dict := KeyValueDictionary new.
	dict at: 'a' put: 1; at: 'b' put: 2.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_clear'
		with: dict.
	self assert: result equals: 0.
	self assert: dict size equals: 0.

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictContains [
	"test_dict_contains returns true after adding a key."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_contains'
		with: 'key1'.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testDictCopyOfAnInstanceDictIsIndependent [
	"PyDict_Copy of an instance's __dict__ answered a second VIEW of the same
	instance, and PyDict_DelItem sent the view removeKey: -- so pydantic_core's
	validate_assignment edited the model in place, or failed."

	| shim inst copy |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	inst := self eval: 'class _ShimP6:
    pass
_shimp6 = _ShimP6()
_shimp6.a = 1
_shimp6.b = 2
_shimp6'.
	copy := shim callModule: '_shimtest' method: 'test_dict_copy_del'
		with: (inst @env1:___pyAttrLoad___: #'__dict__') with: 'a'.
	self assert: (copy @env1:__len__) equals: 1.
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 1.
	self assert: (inst @env1:___pyAttrLoad___: #b) equals: 2

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictDel [
	"test_dict_del removes a key, size becomes 0."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_del'
		with: 'removeMe' with: 42.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictItemsCount [
	"PyDict_Items returns a list of (key, value) tuples."

	| dict result |
	dict := KeyValueDictionary new.
	dict at: 'a' put: 1; at: 'b' put: 2; at: 'c' put: 3.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_items_count'
		with: dict.
	self assert: result equals: 3.

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictKeys [
	"PyDict_Keys returns a list of the keys."

	| dict result |
	dict := KeyValueDictionary new.
	dict at: 'a' put: 1; at: 'b' put: 2.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_keys'
		with: dict.
	self assert: result size equals: 2.
	self assert: (result includes: 'a').
	self assert: (result includes: 'b').

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictMerge [
	"PyDict_Merge with override=false keeps existing entries."

	| a b |
	a := KeyValueDictionary new. a at: 'k' put: 1.
	b := KeyValueDictionary new. b at: 'k' put: 2. b at: 'n' put: 3.
	CPythonShim current
		callModule: '_shimtest' method: 'test_dict_merge'
		with: a with: b with: false.
	self assert: (a at: 'k') equals: 1.
	self assert: (a at: 'n') equals: 3.

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testDictNextWalksTwoDictsInLockstep [
	"PyDict_Next serves a walk from one snapshot taken at pos 0 (the shim's
	g_dn ring), which halved a model_dump's crossings.  Two walks in flight
	at once must each see their own dict, in insertion order."

	| shim r |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	r := shim callModule: '_shimtest' method: 'test_dict_next'
		with: (self eval: '{"a": 1, "b": 2, "c": 3}')
		with: (self eval: '{"x": 10, "y": 20}').
	self assert: r asArray equals: #('a' 1 'x' 10 'b' 2 'y' 20 'c' 3)

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictRoundtrip [
	"test_dict_roundtrip sets a key-value pair and retrieves it."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_roundtrip'
		with: 'hello' with: 42.
	self assert: result equals: 42.

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictRoundtripFloat [
	"test_dict_roundtrip with float values."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_roundtrip'
		with: 'pi' with: 3.14.
	self assert: result equals: 3.14.

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictSetDefault [
	"PyDict_SetDefault returns existing values and stores defaults."

	| dict shim |
	shim := CPythonShim current.
	dict := KeyValueDictionary new.
	dict at: 'a' put: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_dict_setdefault'
		with: dict with: 'a' with: 99) equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_dict_setdefault'
		with: dict with: 'b' with: 99) equals: 99.
	self assert: (dict at: 'b') equals: 99.

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testDictSetDefaultRef [
	"0 and the default when it inserts, 1 and the existing value when the key
	is already there."

	| shim d |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	d := self eval: '{}'.
	self assert: ((shim callModule: '_shimtest' method: 'test_dict_setdefault_ref'
		with: d with: 'k' with: 'v') @env1:__repr__) asString equals: '(0, ''v'')'.
	self assert: ((shim callModule: '_shimtest' method: 'test_dict_setdefault_ref'
		with: d with: 'k' with: 'w') @env1:__repr__) asString equals: '(1, ''v'')'

]

{ #category : 'Grail-Tests - Dict API' }
CPythonShimTestCase >> testDictStringKey [
	"test_dict_string_key sets via C string key and retrieves."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_dict_string_key'
		with: 99.
	self assert: result equals: 99.

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testDictValuesReadInline [
	"PyDict_Values answers a real-layout list (numpy's ufunc dispatch reads its loop table
	with PySequence_Fast_GET_ITEM)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.dict_values_inline({''a'': 1, ''b'': (2, 3), ''c'': [4]}))') equals: '(1, (2, 3), [4])'

]

{ #category : 'Grail-Tests - C Type Introspection' }
CPythonShimTestCase >> testDirOfACTypeAndInstanceListsItsCNames [
	"dir() of a C type lists its methods, members and getsets with object's names,
	and dir() of an instance adds its instance dict; inspect.getmembers follows.
	dir() listed only names the Grail proxy class defines.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
import inspect
b = d.make_box(1)
b.label = ''x''
want = (''get'', ''describe'', ''value'', ''__init__'', ''__repr__'', ''label'', ''tag'', ''count'')
repr(([n for n in want if n in dir(d.Cell)], [n for n in want if n in dir(d.Cell(1))], [n for n in want if n in dir(b)], dir(d.Cell) == sorted(dir(d.Cell)), [n for n, _ in inspect.getmembers(d.Cell) if n in want]))') equals: '([''get'', ''describe'', ''value'', ''__init__'', ''__repr__''], [''get'', ''describe'', ''value'', ''__init__'', ''__repr__''], [''value'', ''__init__'', ''__repr__'', ''label'', ''tag'', ''count''], True, [''__init__'', ''__repr__'', ''describe'', ''get'', ''value''])'

]

{ #category : 'Grail-Tests - Wrapper lifetime' }
CPythonShimTestCase >> testDuringCallDoRestoresDepthAndReturnsValue [
	"___duringCallDo: passes the block value through, and sweeping resumes
	after the call -- including after a NON-LOCAL EXIT out of it.

	How it resumes changed.  There used to be an
	``ensure: [callDepth := callDepth - 1]'', which restored the counter
	eagerly; that ensure: was removed because an ensure: between a caller's
	handler and a live user-action C frame turns the VM's refusal of that
	unwind into an unbounded 6011 loop (CPythonShim>>___betweenShimCalls,
	scripts/probe_handler_recursion.gs).  So an escape now SKIPS the
	decrement and the guard repairs it instead.  The contract this test
	holds to is the one that matters -- sweeping resumes -- not the
	mechanism, so it asserts the guard directly.

	On a shim of its OWN, not the session's.  The guard judges a call by the
	entry recorded for the outermost one, and the session's singleton carries
	whatever an earlier test left there -- a callDepth drifted negative, an
	entry recorded at another depth or on a generator's forked process -- so
	which shard this test landed in decided whether it passed: in CI's shard 4
	of 16, as the plan stood on 2026-11-06, it failed in both arms for two of
	the merge queue's groups and passed for the others.  The counter and the
	entry are all the guard reads, and a fresh shim starts with neither."

	| shim |
	shim := CPythonShim basicNew.
	self assert: (shim ___duringCallDo: [42]) equals: 42.
	self assert: shim ___betweenShimCalls.
	"Nested use unwinds cleanly."
	self assert: (shim ___duringCallDo: [shim ___duringCallDo: [7]]) equals: 7.
	self assert: shim ___betweenShimCalls.
	"A non-local exit leaves the counter high; the guard must repair it, or
	sweeping would stop for the rest of the session."
	[shim ___duringCallDo: [Error signal: 'escape from a shim call']]
		on: Error do: [:ex | ex return: nil].
	self assert: shim ___betweenShimCalls.
	"And a call still defers sweeps after that repair."
	self deny: (shim ___duringCallDo: [shim ___betweenShimCalls])

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testDynLoadCallAdd [
	"Call _grail_demo.add(3, 4) via shimCall after dynamic loading."

	| soPath result |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	System userAction: #shimDynLoad withArgs: { soPath . '_grail_demo' }.
	result := CPythonShim current
		callModule: '_grail_demo' method: 'add' with: 3 with: 4.
	self assert: result equals: 7.

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testDynLoadGrailDemo [
	"shimDynLoad should load _grail_demo.so and return method names."

	| soPath methodNames |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	methodNames := System userAction: #shimDynLoad withArgs: { soPath . '_grail_demo' }.
	self assert: (methodNames isKindOf: Array).
	self assert: methodNames asSortedCollection asArray
		equals: #('add' 'append_to' 'append_to_kept' 'as_long_overflow' 'capi' 'cython' 'descr_def_name'
			'dict_values_inline' 'dot_product' 'error_as' 'float_inline' 'function_name' 'getattr_in_c' 'give_singletons'
			'inherits_init' 'instance_in_c' 'interp_matches' 'is_cell' 'iter_check' 'keep' 'kept' 'kw_conv'
			'kw_mixed' 'kw_plain' 'make_box' 'make_nohash' 'make_plain' 'managed_dict_stale' 'match_kw'
			'metaclass_in_c'
			'optional_attr' 'same_object' 'scale' 'seq_fast_len' 'setattr_in_c' 'sig_demo' 'singletons'
			'sum_inline' 'type_names' 'unicode_compare' 'wapi').

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testDynLoadModule [
	"loadDynamicModule:fromPath: should create a module subclass with compiled
	methods. The generated methods use the `_name:kw:` varargs shape; calling
	through the varargs entry point exercises the same path Phase 4d codegen
	dispatches to for `module.method(args)` call sites."

	| soPath mod result |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	mod := CPythonShim loadDynamicModule: '_grail_demo' fromPath: soPath.
	self assert: mod class name equals: #'_grail_demo'.
	self assert: (mod class superclass == module).
	result := mod @env1:_add: { 10 . 20 } kw: nil.
	self assert: result equals: 30.

]

{ #category : 'Grail-Tests - Module Attrs' }
CPythonShimTestCase >> testDynLoadModuleAllFilledInPlace [
	"A C module that stores __all__ EMPTY and appends its exports to it
	afterwards -- as PyO3's PyModule::add does (_grail_demo's pyo3_style_add)
	-- exports every name, as under CPython.  The module's __dict__ was given
	a copy of the list when it was stored, still empty, and that copy won over
	the attribute table: rpds-py's __all__ was [] and its package's
	``from .rpds import *'' exported nothing."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
ns = {}
exec(''from _grail_demo import *'', ns)
repr((d.__all__, sorted(k for k in ns if not k.startswith(''__''))))') equals: '([''Box'', ''Cell'', ''Text''], [''Box'', ''Cell'', ''Text''])'

]

{ #category : 'Grail-Tests - Module Attrs' }
CPythonShimTestCase >> testDynLoadModuleConstants [
	"Dynamically loaded modules run Py_mod_exec (previously skipped) and
	expose their PyModule_Add*Constant values as Python attributes."

	| soPath mod |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	mod := CPythonShim loadDynamicModule: '_grail_demo' fromPath: soPath.
	self assert: (mod @env1:DEMO_VERSION) equals: 7.
	self assert: (mod @env1:DEMO_NAME) equals: 'grail-demo'.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalBisectLeft [
	"Evaluate bisect_left through Python source.

	>>> import _bisect
	>>> _bisect.bisect_left([1.0, 2.0, 3.0, 4.0, 5.0], 3.0)
	2"

	| result |
	result := self eval:
'import _bisect
result = _bisect.bisect_left([1.0, 2.0, 3.0, 4.0, 5.0], 3.0)
result
'.
	self assert: result equals: 2.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalBisectRight [
	"Evaluate the same Python source that CPython uses for _bisect.

	>>> import _bisect
	>>> _bisect.bisect_right([1.0, 2.0, 3.0, 4.0, 5.0], 3.0)
	3"

	| result |
	result := self eval:
'import _bisect
result = _bisect.bisect_right([1.0, 2.0, 3.0, 4.0, 5.0], 3.0)
result
'.
	self assert: result equals: 3.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalCrc32cBasic [
	"Evaluate crc32c through Python source with the standard check value.

	>>> import _crc32c
	>>> _crc32c.crc32c(b'123456789')
	3808858755"

	| result |
	result := self eval:
'import _crc32c
result = _crc32c.crc32c(b''123456789'')
result
'.
	self assert: result equals: 16rE3069283.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalCrc32cEmpty [
	"Evaluate crc32c of empty bytes through Python source.

	>>> import _crc32c
	>>> _crc32c.crc32c(b'')
	0"

	| result |
	result := self eval:
'import _crc32c
result = _crc32c.crc32c(b'''')
result
'.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalCrc32cExtend [
	"Evaluate crc32c extend chaining through Python source.

	>>> import _crc32c
	>>> crc = _crc32c.extend(0, b'1234')
	>>> _crc32c.extend(crc, b'56789')
	3808858755"

	| result |
	result := self eval:
'import _crc32c
crc = _crc32c.extend(0, b''1234'')
result = _crc32c.extend(crc, b''56789'')
result
'.
	self assert: result equals: 16rE3069283.

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testEvalImportGrailDemo [
	"End-to-end: Python source 'import _grail_demo; _grail_demo.add(3, 4)' returns 7."

	| soPath result |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	result := self eval:
'import _grail_demo
result = _grail_demo.add(3, 4)
result
'.
	self assert: result equals: 7.

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testEvalImportGrailDemoDotProduct [
	"End-to-end: dot_product via Python import."

	| soPath result |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	result := self eval:
'import _grail_demo
result = _grail_demo.dot_product([1.0, 2.0, 3.0], [4.0, 5.0, 6.0])
result
'.
	self assert: result equals: 32.0.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalInsortRight [
	"Evaluate insort_right through Python source — modifies list in place.

	>>> import _bisect
	>>> a = [1.0, 3.0, 5.0]
	>>> _bisect.insort_right(a, 4.0)
	>>> a
	[1.0, 3.0, 4.0, 5.0]"

	| result |
	result := self eval:
'import _bisect
a = [1.0, 3.0, 5.0]
_bisect.insort_right(a, 4.0)
a
'.
	self assert: result asArray equals: #(1.0 3.0 4.0 5.0).

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalSreAsciiIscased [
	"Evaluate _sre.ascii_iscased via Python source."

	| result |
	result := self eval:
'import _sre
result = _sre.ascii_iscased(65)
result
'.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalSreAsciiTolower [
	"Evaluate _sre.ascii_tolower via Python source."

	| result |
	result := self eval:
'import _sre
result = _sre.ascii_tolower(90)
result
'.
	self assert: result equals: 122.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalSreImport [
	"import _sre should succeed and module should be accessible."

	| result |
	result := self eval:
'import _sre
result = _sre.getcodesize()
result
'.
	self assert: result equals: 4.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalStatisticsFromImport [
	"Evaluate the same Python source that CPython uses for _statistics.

	>>> from _statistics import _normal_dist_inv_cdf
	>>> _normal_dist_inv_cdf(0.5, 0.0, 1.0)
	0.0"

	| result |
	result := self eval:
'from _statistics import _normal_dist_inv_cdf
result = _normal_dist_inv_cdf(0.5, 0.0, 1.0)
result
'.
	self assert: result equals: 0.0.

]

{ #category : 'Grail-Tests - Python Eval' }
CPythonShimTestCase >> testEvalStatisticsKnownValue [
	"Evaluate _statistics with a known result through Python source.

	>>> from _statistics import _normal_dist_inv_cdf
	>>> _normal_dist_inv_cdf(0.975, 0.0, 1.0)
	1.959963984540054"

	| result |
	result := self eval:
'from _statistics import _normal_dist_inv_cdf
result = _normal_dist_inv_cdf(0.975, 0.0, 1.0)
result
'.
	self assert: (result - 1.959963984540054) abs < 1e-10.

]

{ #category : 'Grail-Tests - CPython Shim' }
CPythonShimTestCase >> testEveryArgumentUnitChecksItsValue [
	"Each unit of a PyArg_Parse format converts, refuses and checks the range of
	its value as CPython does (#2699).  The integer units stored whatever they
	were given and went on; B, H, D, C, S, Y, es, et, s* and w* were not known."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def p(how, fmt, args, name=''parse''):
    try:
        return d.capi(name, how, fmt, args)
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
class I:
    def __index__(self): return 7
row = lambda u, *vs: [p(''tuple'', u + '':f'', (v,)) for v in vs]
rows = [row(''b'', 255, 256, -1, ''x''), row(''B'', 255, 256, -1), row(''h'', -32768, 32768), row(''H'', -1, 65536), row(''i'', 2**31 - 1, 2**31, True, I()), row(''I'', -1, 2**32), row(''l'', 2**63 - 1, 2**63), row(''k'', -1, 1.5), row(''L'', 2**63 - 1, 2**63), row(''K'', -1, 2**64, ''x''), row(''n'', 2**63 - 1, 2**63, 1.5)]
rows += [row(''f'', 1.5, 2**70), row(''d'', 2**70, 2**2000, ''x''), row(''D'', 1 + 2j, 3, ''x''), row(''c'', b''x'', b''xy'', bytearray(b''q''), ''x''), row(''C'', ''x'', chr(0x20ac), chr(0x1f600), ''xy'', 5), row(''p'', [], [0])]
rows += [row(''s'', ''x'', ''a'' + chr(0), b''x'', None), row(''s#'', ''a'' + chr(0), b''x'', bytearray(b''x''), 5), row(''s*'', ''x'', bytearray(b''q'')), row(''z'', None, 5), row(''z#'', None), row(''z*'', None), row(''y'', b''x'', bytes(1), bytearray(b''q''), ''x''), row(''y#'', bytes(1), memoryview(b''x'')), row(''y*'', b''x'', bytearray(b''q''), memoryview(b''mv''), ''x'')]
rows += [row(''S'', b''x'', ''x''), row(''Y'', bytearray(b''q''), b''q''), row(''U'', ''x'', b''x''), row(''O!'', (1,), 1), row(''es'', chr(0xe9), chr(0x20ac), b''x'', chr(0)), row(''et'', b''x'', 5), row(''es#'', chr(0)), row(''w*'', bytearray(b''q''), b''x''), row(''w'', 1), p(''buffer'', ''es#:f'', (''abc'',)), p(''buffer'', ''es#:f'', (''abcd'',))]
repr(rows)') equals: '[[255, ''OverflowError: unsigned byte integer is greater than maximum'', ''OverflowError: unsigned byte integer is less than minimum'', "TypeError: ''str'' object cannot be interpreted as an integer"], [255, 0, 255], [-32768, ''OverflowError: signed short integer is greater than maximum''], [65535, 0], [2147483647, ''OverflowError: signed integer is greater than maximum'', 1, 7], [4294967295, 0], [9223372036854775807, ''OverflowError: Python int too large to convert to C long''], [18446744073709551615, ''TypeError: f() argument 1 must be int, not float''], [9223372036854775807, ''OverflowError: int too big to convert''], [18446744073709551615, 0, ''TypeError: f() argument 1 must be int, not str''], [9223372036854775807, ''OverflowError: Python int too large to convert to C ssize_t'', "TypeError: ''float'' object cannot be interpreted as an integer"], [1.5, 1.1805916207174113e+21], [1.1805916207174113e+21, ''OverflowError: int too large to convert to float'', ''TypeError: must be real number, not str''], [(1+2j), (3+0j), ''TypeError: must be real number, not str''], [b''x'', ''TypeError: f() argument 1 must be a byte string of length 1, not a bytes object of length 2'', b''q'', ''TypeError: f() argument 1 must be a byte string of length 1, not str''], [120, 8364, 128512, ''TypeError: f() argument 1 must be a unicode character, not a string of length 2'', ''TypeError: f() argument 1 must be a unicode character, not int''], [0, 1], [b''x'', ''ValueError: embedded null character'', ''TypeError: f() argument 1 must be str, not bytes'', ''TypeError: f() argument 1 must be str, not None''], [b''a\x00'', b''x'', ''TypeError: f() argument 1 must be read-only bytes-like object, not bytearray'', "TypeError: a bytes-like object is required, not ''int''"], [(b''x'', True), (b''q'', False)], [None, ''TypeError: f() argument 1 must be str or None, not int''], [None], [(b'''', True)], [b''x'', ''ValueError: embedded null byte'', ''TypeError: f() argument 1 must be read-only bytes-like object, not bytearray'', "TypeError: a bytes-like object is required, not ''str''"], [b''\x00'', ''TypeError: f() argument 1 must be read-only bytes-like object, not memoryview''], [(b''x'', True), (b''q'', False), (b''mv'', True), "TypeError: a bytes-like object is required, not ''str''"], [b''x'', ''TypeError: f() argument 1 must be bytes, not str''], [bytearray(b''q''), ''TypeError: f() argument 1 must be bytearray, not bytes''], [''x'', ''TypeError: f() argument 1 must be str, not bytes''], [(1,), ''TypeError: f() argument 1 must be tuple, not int''], [b''\xe9'', "UnicodeEncodeError: ''latin-1'' codec can''t encode character ''\\u20ac'' in position 0: ordinal not in range(256)", ''TypeError: f() argument 1 must be str, not bytes'', ''TypeError: f() argument 1 must be encoded string without null bytes, not str''], [b''x'', ''TypeError: f() argument 1 must be str, bytes or bytearray, not int''], [b''\x00''], [(b''q'', False), ''TypeError: f() argument 1 must be read-write bytes-like object, not bytes''], ["SystemError: f() argument 1 (invalid use of ''w'' format character)"], b''abc'', ''ValueError: encoded string too long (4, maximum length 3)'']'

]

{ #category : 'Grail-Tests - Error Handling' }
CPythonShimTestCase >> testExceptionMatchesHierarchy [
	"PyErr_ExceptionMatches: KeyError matches LookupError and Exception."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_exc_matches'.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - Cython' }
CPythonShimTestCase >> testExtensionsImportingExtensionsThreeDeep [
	"Three extension modules, each importing the next from its exec slot -- by
	PyImport_ImportModuleLevelObject and by PyImport_ImportModule -- as
	numpy.random's do.  Each load was a user action, and GemStone allows two in
	flight; the nested ones now load in C.  The middle module calls the
	bottom one's functions through __pyx_capi__, which the bottom one exports in
	two batches into the dict PyModule_GetDict answers, and each module's dict
	holds its __name__.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_nest3.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_nest3.so not built'].
	self assert: (self eval: 'import sys
import _grail_nest3 as n3
repr((n3.depth, n3.inner.depth, n3.inner.inner.depth, n3.called, n3.inner.called, sorted(n3.inner.inner.__pyx_capi__), n3.name_in_dict, n3.inner.name_in_dict, n3.inner.inner.name_in_dict, ''_grail_nest1'' in sys.modules))') equals: '(3, 2, 1, (42, -5), (42, -5), [''doubled'', ''negated''], ''_grail_nest3'', ''_grail_nest2'', ''_grail_nest1'', True)'

]

{ #category : 'Grail-Tests - FastAPI Phase 3' }
CPythonShimTestCase >> testFloatAsDoubleFollowsCPython [
	"PyFloat_AsDouble read anything that was not a SmallInteger or a Float with
	GciOopToFlt -- ``The given object is not a float'' for a bool or a dict,
	``not representable'' for an int beyond 64 bits -- which pydantic hit
	building FastAPI's OpenAPI document.  Now CPython's nb_float / nb_index,
	with TypeError and OverflowError, and no exception raised inside the user
	action."

	| shim r |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_as_double' with: 2) equals: 2.0.
	self assert: (shim callModule: '_shimtest' method: 'test_as_double' with: 1.5) equals: 1.5.
	self assert: (shim callModule: '_shimtest' method: 'test_as_double' with: true) equals: 1.0.
	r := shim callModule: '_shimtest' method: 'test_as_double' with: (self eval: '10**20').
	self assert: r equals: 1.0e20.
	self assert: (shim callModule: '_shimtest' method: 'test_as_double' with: (self eval: '10**400'))
		equals: 'OverflowError'.
	self assert: (shim callModule: '_shimtest' method: 'test_as_double' with: (self eval: '{1: 2}'))
		equals: 'TypeError'.
	self assert: (shim callModule: '_shimtest' method: 'test_as_double'
			with: (self eval: '__import__(''fractions'').Fraction(1, 4)'))
		equals: 0.25

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testFloatingPointErrorFromCIsAnArithmeticError [
	"FloatingPointError and ImportWarning from C are the real classes, so
	``except FloatingPointError'' catches numpy's errstate(invalid='raise').  They
	were placeholder objects the shim's name table did not know: the error
	reached Grail as an ``UnknownError'' no except clause caught, and it ended a
	pytest session.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
def catch():
    try:
        d.capi(''raise_fpe'')
    except FloatingPointError as e:
        return (''FloatingPointError'', str(e), isinstance(e, ArithmeticError))
repr((catch(), [k.__name__ for k in d.capi(''import_warning'')], d.capi(''import_warning'')[0] is ImportWarning))') equals: '((''FloatingPointError'', ''invalid value encountered'', True), [''ImportWarning'', ''FloatingPointError''], True)'

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testForeignAttributeStoreLandsInTheInstanceDict [
	"``obj.attr = value'' on a wheel's own object stores in its instance dict
	(tp_dictoffset), read back from Python and from C alike.  It used to stay
	on the Grail proxy, invisible to C and to the proxy's own reads."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.make_box(1)
b.label = ''x''
repr((b.label, d.getattr_in_c(b, ''label''), b.__dict__))') equals: '(''x'', ''x'', {''label'': ''x''})'

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testForeignDictReadFromC [
	"``__dict__'' asked from C, where the type's getset is
	PyObject_GenericGetDict.  That answered PyObject_GetAttrString(obj,
	'__dict__'), which found the same getset, and recursed until the gem's C
	stack overflowed (numpy's _ArrayFunctionDispatcher under functools.wraps)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.make_box(1)
b.label = ''x''
repr(d.getattr_in_c(b, ''__dict__''))') equals: '{''label'': ''x''}'

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testForeignMemberStores [
	"A writable member stores into the struct, not the dict; a read-only one
	refuses with CPython's message (PyMember_SetOne)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.make_box(1)
b.tag = ''T''
try:
    b.count = 5
    refused = None
except AttributeError as e:
    refused = str(e)
repr((b.tag, d.getattr_in_c(b, ''tag''), b.__dict__, refused, b.count))') equals: '(''T'', ''T'', {}, ''readonly attribute'', 1)'

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testForeignObjectUnderFunctoolsWraps [
	"What numpy/_core/overrides.py does to every dispatcher it makes."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import functools
import _grail_demo as d
def impl(a):
    ''the doc''
w = functools.wraps(impl)(d.make_box(1))
repr((w.__name__, w.__doc__, w.__wrapped__ is impl, w.__qualname__.endswith(''impl'')))') equals: '(''impl'', ''the doc'', True, True)'

]

{ #category : 'Grail-Tests - NumPy Stage 2' }
CPythonShimTestCase >> testForeignStructMembersRead [
	"A wheel object's struct fields (tp_members) read through
	PyMember_GetOne: numpy's ``dtype.type'' is one, and
	_core/_type_aliases.py reads it for every typeinfo entry.  ``tag'' is a
	_Py_T_OBJECT member (code 6, which the shim's header numbered 16) left
	unset, so it reads None."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.make_box(''v'')
repr((b.value, b.count, b.tag))') equals: '(''v'', 1, None)'

]

{ #category : 'Grail-Tests - String API' }
CPythonShimTestCase >> testFromFormatObjectConversions [
	"PyUnicode_FromFormat handles %R (repr), %S (str), and %d."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_from_format'
		with: 'hi'.
	self assert: result equals: 'repr=<''hi''> str=<hi> n=42'.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testGetattr [
	"test_getattr on an integer returns __class__."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_getattr'
		with: 42 with: '__class__'.
	self assert: (result isKindOf: Behavior).

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testGetAttrObjectName [
	"PyObject_GetAttr (PyObject* name variant)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_getattr_obj'
		with: 42 with: '__class__'.
	self assert: (result isKindOf: Behavior).

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testGetOptionalAttrWritesItsResult [
	"It was a stub answering 0 without writing *result (numpy's PyArray_LookupSpecial)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.optional_attr(d.make_box(4), ''value''), d.optional_attr(d.make_box(4), ''nope'')))') equals: '((1, 4), (0, None))'

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testHasattrFalse [
	"test_hasattr returns false for a non-existing attribute."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_hasattr'
		with: 42 with: 'nonexistent_attribute_xyz'.
	self assert: result equals: false.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testHasattrTrue [
	"test_hasattr returns true for an existing attribute."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_hasattr'
		with: 'hello' with: '__len__'.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqHeapify [
	"heapify transforms a list into a heap in-place."

	| shim heap result |
	shim := CPythonShim current.
	heap := OrderedCollection withAll: { 5.0 . 3.0 . 1.0 . 4.0 . 2.0 }.
	shim callModule: '_heapq' method: 'heapify' with: heap.
	"After heapify, the smallest element should be at position 0."
	result := shim callModule: '_heapq' method: 'heappop' with: heap.
	self assert: result equals: 1.0.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqHeapifyPreservesAll [
	"heapify + repeated heappop returns all original elements sorted."

	| shim heap sorted |
	shim := CPythonShim current.
	heap := OrderedCollection withAll: { 9.0 . 7.0 . 5.0 . 3.0 . 1.0 . 8.0 . 6.0 . 4.0 . 2.0 }.
	shim callModule: '_heapq' method: 'heapify' with: heap.
	sorted := OrderedCollection new.
	9 timesRepeat: [
		sorted addLast: (shim callModule: '_heapq' method: 'heappop' with: heap).
	].
	self assert: sorted asArray equals: #(1.0 2.0 3.0 4.0 5.0 6.0 7.0 8.0 9.0).

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqHeappushpop [
	"heappushpop pushes an item and then pops the smallest."

	| shim heap result |
	shim := CPythonShim current.
	heap := OrderedCollection withAll: { 2.0 . 4.0 . 6.0 }.
	shim callModule: '_heapq' method: 'heapify' with: heap.
	"Push 1.0 which is smaller than current min (2.0), so it comes right back."
	result := shim callModule: '_heapq' method: 'heappushpop' with: heap with: 1.0.
	self assert: result equals: 1.0.
	"Push 3.0 which is bigger than current min (2.0), so 2.0 pops."
	result := shim callModule: '_heapq' method: 'heappushpop' with: heap with: 3.0.
	self assert: result equals: 2.0.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqHeapreplace [
	"heapreplace pops the smallest and pushes a new item."

	| shim heap result |
	shim := CPythonShim current.
	heap := OrderedCollection withAll: { 1.0 . 3.0 . 5.0 }.
	shim callModule: '_heapq' method: 'heapify' with: heap.
	result := shim callModule: '_heapq' method: 'heapreplace' with: heap with: 2.0.
	self assert: result equals: 1.0.
	"The new smallest should be 2.0."
	result := shim callModule: '_heapq' method: 'heappop' with: heap.
	self assert: result equals: 2.0.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqMaxHeap [
	"_heapify_max + _heappop_max gives elements in descending order."

	| shim heap result |
	shim := CPythonShim current.
	heap := OrderedCollection withAll: { 1.0 . 5.0 . 3.0 . 2.0 . 4.0 }.
	shim callModule: '_heapq' method: '_heapify_max' with: heap.
	result := shim callModule: '_heapq' method: '_heappop_max' with: heap.
	self assert: result equals: 5.0.
	result := shim callModule: '_heapq' method: '_heappop_max' with: heap.
	self assert: result equals: 4.0.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqPopEmpty [
	"heappop on an empty heap raises a catchable Python IndexError (the
	shim translates the raw error via ___translateShimError:)."

	self should: [
		CPythonShim current
			callModule: '_heapq' method: 'heappop'
			with: OrderedCollection new.
	] raise: IndexError.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqPushPop [
	"heappush + heappop maintains sorted order."

	| shim heap result |
	shim := CPythonShim current.
	heap := OrderedCollection new.
	shim callModule: '_heapq' method: 'heappush' with: heap with: 3.0.
	shim callModule: '_heapq' method: 'heappush' with: heap with: 1.0.
	shim callModule: '_heapq' method: 'heappush' with: heap with: 2.0.
	result := shim callModule: '_heapq' method: 'heappop' with: heap.
	self assert: result equals: 1.0.
	result := shim callModule: '_heapq' method: 'heappop' with: heap.
	self assert: result equals: 2.0.
	result := shim callModule: '_heapq' method: 'heappop' with: heap.
	self assert: result equals: 3.0.

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqSortIntegers [
	"Use heapq to sort a list of integers."

	| shim heap sorted |
	shim := CPythonShim current.
	heap := OrderedCollection new.
	#(5 1 4 2 3) do: [:each |
		shim callModule: '_heapq' method: 'heappush' with: heap with: each.
	].
	sorted := OrderedCollection new.
	5 timesRepeat: [
		sorted addLast: (shim callModule: '_heapq' method: 'heappop' with: heap).
	].
	self assert: sorted asArray equals: #(1 2 3 4 5).

]

{ #category : 'Grail-Tests - Heapq' }
CPythonShimTestCase >> testHeapqSortStrings [
	"Use heapq to sort strings."

	| shim heap sorted |
	shim := CPythonShim current.
	heap := OrderedCollection new.
	#('banana' 'apple' 'cherry' 'date') do: [:each |
		shim callModule: '_heapq' method: 'heappush' with: heap with: each.
	].
	sorted := OrderedCollection new.
	4 timesRepeat: [
		sorted addLast: (shim callModule: '_heapq' method: 'heappop' with: heap).
	].
	self assert: sorted asArray equals: #('apple' 'banana' 'cherry' 'date').

]

{ #category : 'Grail-Tests - Heap Types' }
CPythonShimTestCase >> testHeapTypeBase [
	"PyType_FromSpecWithBases with a single type base sets tp_base and
	inherits the subclass-identity flag (PyLong_Check passes)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_heap_type_base'.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - Heap Types' }
CPythonShimTestCase >> testHeapTypeOperatorsAreItsSlots [
	"A heap type's operators are its slots, as a PyO3 pyclass's are: [] is
	mp_subscript, len() mp_length, ``in'' sq_contains, ``|'' nb_or, ==
	tp_richcompare, hash() tp_hash, and dir() lists their dunders.  The slot
	search stopped at every type the shim's PyType_FromSpec built and that
	function dropped the number slots, so rpds-py's HashTrieMap was ``not
	subscriptable'' and had ``no len()''.  The value is CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
p = d.Pmap({''a'': 1}); q = d.Pmap({''b'': 2})
repr((p[''a''], len(p), ''a'' in p, ''z'' in p, sorted(p), p == d.Pmap({''a'': 1}), p == q, p != q, hash(p), sorted((p | q).__iter__()), type(p).__getitem__(p, ''a''), sorted(n for n in dir(p) if n in (''__getitem__'', ''__len__'', ''__contains__'', ''__iter__'', ''__or__'', ''__ror__'', ''__add__''))))') equals: '(1, 1, True, False, [''a''], True, False, True, 1001, [''a'', ''b''], 1, [''__contains__'', ''__getitem__'', ''__iter__'', ''__len__'', ''__or__'', ''__ror__''])'

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testImportGetAttr [
	"_PyImport_GetModuleAttrString imports a module and reads an attribute."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_import_attr'
		with: 'math' with: 'pi'.
	self assert: (result - Float pi) abs < 1e-12.

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testInsortLeft [
	"insort_left inserts before an existing duplicate."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'insort_left'
		insortList: #(1.0 2.0 3.0) value: 2.0.
	self assert: result equals: #(1.0 2.0 2.0 3.0).

]

{ #category : 'Grail-Tests - Bisect' }
CPythonShimTestCase >> testInsortRight [
	"insort_right inserts a value into the correct position."

	| result |
	result := CPythonShim current
		callModule: '_bisect' method: 'insort_right'
		insortList: #(1.0 3.0 5.0) value: 4.0.
	self assert: result equals: #(1.0 3.0 4.0 5.0).

]

{ #category : 'Grail-Tests - Statistics' }
CPythonShimTestCase >> testInvCdfErrorAtOne [
	"inv_cdf(1.0, 0, 1) raises a catchable Python ValueError (the shim
	translates the raw error via ___translateShimError:)."

	self should: [
		CPythonShim current
			callModule: '_statistics'
			method: '_normal_dist_inv_cdf'
			doubles: { 1.0 . 0.0 . 1.0 }.
	] raise: ValueError.

]

{ #category : 'Grail-Tests - Statistics' }
CPythonShimTestCase >> testInvCdfErrorAtZero [
	"inv_cdf(0.0, 0, 1) raises a catchable Python ValueError (the shim
	translates the raw error via ___translateShimError:)."

	self should: [
		CPythonShim current
			callModule: '_statistics'
			method: '_normal_dist_inv_cdf'
			doubles: { 0.0 . 0.0 . 1.0 }.
	] raise: ValueError.

]

{ #category : 'Grail-Tests - Statistics' }
CPythonShimTestCase >> testInvCdfKnownValue [
	"inv_cdf(0.975, 0, 1) ≈ 1.96 — the 97.5th percentile of standard normal."

	| result |
	result := CPythonShim current
		callModule: '_statistics'
		method: '_normal_dist_inv_cdf'
		doubles: { 0.975 . 0.0 . 1.0 }.
	self assert: (result - 1.959963984540054) abs < 1e-10.

]

{ #category : 'Grail-Tests - Statistics' }
CPythonShimTestCase >> testInvCdfMedian [
	"inv_cdf(0.5, 0, 1) = 0.0 — the median of the standard normal distribution."

	| result |
	result := CPythonShim current
		callModule: '_statistics'
		method: '_normal_dist_inv_cdf'
		doubles: { 0.5 . 0.0 . 1.0 }.
	self assert: result equals: 0.0.

]

{ #category : 'Grail-Tests - Statistics' }
CPythonShimTestCase >> testInvCdfMedianWithMu [
	"inv_cdf(0.5, mu, sigma) = mu — the median always equals mu."

	| result |
	result := CPythonShim current
		callModule: '_statistics'
		method: '_normal_dist_inv_cdf'
		doubles: { 0.5 . 10.0 . 5.0 }.
	self assert: result equals: 10.0.

]

{ #category : 'Grail-Tests - Statistics' }
CPythonShimTestCase >> testInvCdfSymmetry [
	"inv_cdf(p) and inv_cdf(1-p) should be symmetric around the mean."

	| shim low high |
	shim := CPythonShim current.
	low := shim callModule: '_statistics' method: '_normal_dist_inv_cdf'
		doubles: { 0.1 . 0.0 . 1.0 }.
	high := shim callModule: '_statistics' method: '_normal_dist_inv_cdf'
		doubles: { 0.9 . 0.0 . 1.0 }.
	self assert: (low + high) abs < 1e-10.

]

{ #category : 'Grail-Tests - FastAPI Phase 3' }
CPythonShimTestCase >> testIsinstanceAgainstAForeignType [
	"A type defined in a C extension reaches Grail as a proxy, not a Behavior,
	and ``isinstance(x, T)'' raised ``arg 2 must be a type'' -- fastapi's
	jsonable_encoder asks it of pydantic_core's PydanticUndefinedType for every
	value.  Answered in C now (shimForeignTypeCheck), and type() of a proxy is
	its C type, by identity."

	| shim bi obj typ |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	bi := builtins @env1:instance.
	obj := shim callModule: '_shimtest' method: 'test_make_counter'.
	typ := shim callModule: '_shimtest' method: 'test_counter_type'.
	self assert: (bi @env1:isinstance: obj _: typ).
	self deny: (bi @env1:isinstance: 5 _: typ).
	self assert: (bi @env1:isinstance: obj _: (self eval: '(int, )') , { typ }).
	self assert: (bi @env1:issubclass: typ _: typ).
	self deny: (bi @env1:issubclass: (self eval: 'int') _: typ).
	self assert: (bi @env1:type: obj) == typ

]

{ #category : 'Grail-Tests - Truthiness' }
CPythonShimTestCase >> testIsTrueEmptyContainersAreFalsy [
	"PyObject_IsTrue: empty str/list/dict and 0.0 are falsy; non-empty truthy."

	| shim |
	shim := CPythonShim current.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: '') equals: 0.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: 'x') equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: OrderedCollection new) equals: 0.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: (OrderedCollection withAll: { 1 })) equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: KeyValueDictionary new) equals: 0.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: 0.0) equals: 0.
	self assert: (shim callModule: '_shimtest' method: 'test_is_true' with: 0.5) equals: 1.

]

{ #category : 'Grail-Tests - Shim Memory' }
CPythonShimTestCase >> testIterNextAnswersANewReference [
	"PyIter_Next answers a new reference, as CPython's does, when a Grail
iterator yields a C object.  It answered the object's address and added
nothing, so a Cython loop that DECREFs each item -- numpy.random's
SeedSequence.generate_state, over itertools.cycle(self.pool) -- took one
reference per item from whoever owned it, and the pool's scalars were
released while the cycle still handed them out (found in quarantine mode,
docs/Shim_Memory.md, Step 1).  The value is CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.Buf()
repr(d.capi("iter_next_ref", iter([b, b])))') equals: '1'

]

{ #category : 'Grail-Tests - PyO3' }
CPythonShimTestCase >> testIterNextAnswersTuplesInCPythonsLayout [
	"PyIter_Next answers a tuple from a Grail iterator in CPython's layout, as
	a dict lookup does, so C that reads it with the inline PyTuple_GET_SIZE
	gets 2.  PyO3 does: rpds-py's HashTrieMap(d.items()) read a pair's OOP as
	its size and raised ''expected tuple of length 2, but got tuple of length
	5331970049''.  The value is CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.capi(''iter_pairs_inline'', {''a'': 1, ''b'': (2, 3)}.items()), d.capi(''iter_pairs_inline'', [(''x'', [4]), (5, 6)]), d.capi(''iter_pairs_inline'', iter([]))))') equals: '([(''a'', 1), (''b'', (2, 3))], [(''x'', [4]), (5, 6)], [])'

]

{ #category : 'Grail-Tests - Iteration' }
CPythonShimTestCase >> testIterSum [
	"PyObject_GetIter + PyIter_Next traverse a Python list."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_iter_sum'
		with: (OrderedCollection withAll: { 1 . 2 . 3 }).
	self assert: result equals: 6.

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testKeywordValuesReachVectorcallInRealLayout [
	"A keyword argument of a vectorcall call reaches C in the layout a positional
	one does, so C may read a list of tuples inline -- a gufunc's
	``axes=[(0,), (), (0,)]'' (np.fft, np.matmul with axes=) segfaulted.
	Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
v = d.Vec()
repr(t(v, 1, inline=[(0,), (), (0, 1)]))') equals: '(''inline'', [1, 0, 2])'

]

{ #category : 'Grail-Tests - Kwargs' }
CPythonShimTestCase >> testKwargsFastcall [
	"METH_FASTCALL|METH_KEYWORDS receives kwnames + trailing values."

	| shim kw result |
	shim := CPythonShim current.
	kw := KeyValueDictionary new.
	kw at: 'x' put: 3.
	result := shim callModule: '_shimtest' method: 'test_kwargs'
		args: { 1 . 2 } kwargs: kw.
	self assert: result equals: 303.  "1 + 2 + 100*3"
	kw at: 'y' put: 1.
	result := shim callModule: '_shimtest' method: 'test_kwargs'
		args: { } kwargs: kw.
	self assert: result equals: 10300.  "100*3 + 10000*1"
	result := shim callModule: '_shimtest' method: 'test_kwargs'
		args: { 5 } kwargs: nil.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - Kwargs' }
CPythonShimTestCase >> testKwargsRejectedByPositionalOnly [
	"A method without METH_KEYWORDS raises a catchable Python TypeError
	when kwargs are given (the shim translates the raw error via
	___translateShimError:)."

	| kw |
	kw := KeyValueDictionary new.
	kw at: 'x' put: 1.
	self should: [
		CPythonShim current
			callModule: '_shimtest' method: 'test_int'
			args: { 1 } kwargs: kw.
	] raise: TypeError.

]

{ #category : 'Grail-Tests - Kwargs' }
CPythonShimTestCase >> testKwargsVarargsDict [
	"METH_VARARGS|METH_KEYWORDS receives a kwargs dict."

	| kw result |
	kw := KeyValueDictionary new.
	kw at: 'key' put: 'val'.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_kwargs_dict'
		args: { } kwargs: kw.
	self assert: result equals: 'val'.

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testLenAndBoolOfACBytesSubclassReadItsLength [
	"len() and bool() of a C subclass of bytes read its length, as numpy.bytes_
needs.  The type has no length slot of its own and the search stopped at
the shim's bytes, so len() raised TypeError and an empty one was true:
np.array([b''], 'S3').astype(bool) answered True.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr([(t(len, o), t(bool, o)) for o in (d.capi(''bytesub_obj'', b''''), d.capi(''bytesub_obj'', b''\x00''), d.capi(''bytesub_obj'', b''ab''))])') equals: '[(0, False), (1, True), (2, True)]'

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testLengthList [
	"test_length on a list returns its size."

	| oc result |
	oc := OrderedCollection withAll: { 1 . 2 . 3 . 4 . 5 }.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_length'
		with: oc.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testLengthString [
	"test_length on a string returns its size."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_length'
		with: 'hello'.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - Session-Local State' }
CPythonShimTestCase >> testLibraryPathChangeDoesDiscardTheWrapperMap [
	"The one case where dropping the wrappers is correct: a library CHANGE.
	Each wrapper caches a tp_* address from the old library at offset 8, and
	those do not survive a reload, so they must not be reused.

	The change has to be a REAL one.  This test used to re-set the SAME path
	and assert a discard, which only held because >>libraryPath: discarded
	unconditionally -- so the test was a session poisoner: it threw away the
	live wrappers belonging to every other test in the session.  C structures
	outlive their refcount (_Py_Dealloc is a no-op), so a regex compiled
	earlier kept pointing into freed memory and failed much later and
	somewhere else.  Sharding hid it; one session did not.

	It also has to put the map BACK, because even a genuine change discards
	the real session's wrappers.  The ensure: restores the path first and
	only then reinstates the very same map object -- restoring the path is
	itself a change and would discard whatever we had just put back."

	| shim value saved savedMap |
	shim := CPythonShim current.
	value := Array with: 19 with: 20.
	shim wrap: value.
	savedMap := SessionTemps current at: #GrailShimWrapperMap otherwise: nil.
	self assert: savedMap notNil.

	saved := CPythonShim libraryPath.
	[CPythonShim libraryPath: saved , '.reload-probe'.
	 self assert: (SessionTemps current at: #GrailShimWrapperMap otherwise: nil) isNil
		description: 'a library CHANGE must discard wrappers holding old tp_* addresses']
		ensure: [
			CPythonShim libraryPath: saved.
			savedMap ifNotNil: [
				SessionTemps current at: #GrailShimWrapperMap put: savedMap].
			CPythonShim current]

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testListAndTupleArgumentsReadInline [
	"A Grail list or tuple argument reaches a wheel as a real-layout copy, nested ones too
	(np.dtype([('a', 'f8')]) read its list with PyList_GET_ITEM)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.sum_inline([1, 2, 3]), d.sum_inline([(1, 2), (3, 4), 5])))') equals: '(6, 15)'

]

{ #category : 'Grail-Tests - List API' }
CPythonShimTestCase >> testListAsTuple [
	"PyList_AsTuple converts list to tuple (Array)."

	| oc result |
	oc := OrderedCollection withAll: { 1 . 2 }.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_list_astuple'
		with: oc.
	self assert: (result isKindOf: Array).
	self assert: result asArray equals: #(1 2).

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testListAWheelChangesReachesTheCallersList [
	"A list a wheel changes is the caller's list changed, as in CPython (#2301):
	one the wheel keeps, when it comes back and when the wheel lets go of it,
	and one it changes in place as an argument."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
a = [1]
d.keep(a)
d.append_to_kept(2)
r1 = (d.kept() is a, a[:])
d.append_to_kept(3)
d.keep(None)
r2 = a[:]
b = [0]
d.append_to(b, 9)
repr((r1, r2, b))')
		equals: '((True, [1, 2]), [1, 2, 3], [0, 9])'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testListAWheelKeepsComesBackAsTheCallersList [
	"A list a wheel keeps and hands back is the list Python gave it, nested
	ones too, and a change made in Python shows in it (#2301): rpds-py's
	HashTrieMap.fromkeys(keys, []) answered a new list for every m[k]."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
a = [1]
d.keep(a)
r1 = d.kept() is a
a.append(2)
r2 = d.kept() is a
inner = [3]
outer = [inner, 4]
d.keep(outer)
r3 = d.kept() is outer and d.kept()[0] is inner
d.keep(None)
repr((r1, r2, a, r3))')
		equals: '(True, True, [1, 2], True)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testListBothSidesChangedComesBackAsANewList [
	"A kept list that Python and the wheel have both changed comes back as a
	new list, and the caller's keeps Python's change (#2301).  CPython
	answers the one list with both changes; the wheel's copy cannot see
	Python's, so neither is written over the other."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
a = [1]
d.keep(a)
a.append(2)
d.append_to_kept(3)
k = d.kept()
d.keep(None)
repr((k is a, a, k))')
		equals: '(False, [1, 2], [1, 3])'

]

{ #category : 'Grail-Tests - List API' }
CPythonShimTestCase >> testListGetSlice [
	"PyList_GetSlice returns a clamped sub-list."

	| oc result |
	oc := OrderedCollection withAll: { 10 . 20 . 30 . 40 }.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_list_slice'
		with: oc with: 1 with: 3.
	self assert: result asArray equals: #(20 30).

]

{ #category : 'Grail-Tests - List API' }
CPythonShimTestCase >> testListReverseInPlace [
	"PyList_Reverse reverses in place."

	| oc |
	oc := OrderedCollection withAll: { 1 . 2 . 3 }.
	CPythonShim current
		callModule: '_shimtest' method: 'test_list_reverse'
		with: oc.
	self assert: oc asArray equals: #(3 2 1).

]

{ #category : 'Grail-Tests - List API' }
CPythonShimTestCase >> testListSortInPlace [
	"PyList_Sort sorts in place via Python __lt__."

	| oc |
	oc := OrderedCollection withAll: { 3 . 1 . 2 }.
	CPythonShim current
		callModule: '_shimtest' method: 'test_list_sort'
		with: oc.
	self assert: oc asArray equals: #(1 2 3).

]

{ #category : 'Grail-Tests - Module Loading' }
CPythonShimTestCase >> testLoadBisect [
	"The _bisect module should load successfully."

	self assert: (CPythonShim current loadModule: '_bisect') equals: true.

]

{ #category : 'Grail-Tests - Module Loading' }
CPythonShimTestCase >> testLoadCrc32c [
	"The _crc32c module should load successfully."

	self assert: (CPythonShim current loadModule: '_crc32c') equals: true.

]

{ #category : 'Grail-Tests - Module Loading' }
CPythonShimTestCase >> testLoadHeapq [
	"The _heapq module should load successfully."

	self assert: (CPythonShim current loadModule: '_heapq') equals: true.

]

{ #category : 'Grail-Tests - Module Loading' }
CPythonShimTestCase >> testLoadShimtest [
	"The _shimtest module should load successfully."

	self assert: (CPythonShim current loadModule: '_shimtest') equals: true.

]

{ #category : 'Grail-Tests - Module Loading' }
CPythonShimTestCase >> testLoadSre [
	"The _sre module should load successfully."

	self assert: (CPythonShim current loadModule: '_sre') equals: true.

]

{ #category : 'Grail-Tests - Module Loading' }
CPythonShimTestCase >> testLoadStatistics [
	"The _statistics module should load successfully."

	self assert: (CPythonShim current loadModule: '_statistics') equals: true.

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testLongAsLongAndOverflowReportsOverflow [
	"Both were stubs that never wrote *overflow; numpy's ``np.arange(3) == 1'' read the
	garbage as out of range and answered all False."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.as_long_overflow(5), d.as_long_overflow(-5), d.as_long_overflow(2 ** 70), d.as_long_overflow(-2 ** 70)))') equals: '((5, 0, 5, 0), (-5, 0, -5, 0), (-1, 1, -1, 1), (-1, -1, -1, -1))'

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testLongCheckAcceptsBool [
	"bool is an int subclass in CPython: PyLong_Check(True) is 1."

	| shim |
	shim := CPythonShim current.
	self assert: (shim callModule: '_shimtest' method: 'test_long_check' with: true) equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_long_check' with: 3) equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_long_check' with: 'x') equals: 0.

]

{ #category : 'Grail-Tests - Integer API' }
CPythonShimTestCase >> testLongLongRoundtrip [
	"PyLong_AsLongLong / PyLong_FromLongLong handle values beyond 32 bits."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_long64'
		with: 10000000000.
	self assert: result equals: 20000000000.

]

{ #category : 'Grail-Tests - PyO3' }
CPythonShimTestCase >> testMappingItemsPairsAreInCPythonsLayout [
	"PyMapping_Items answers its pairs in CPython's layout, as PyDict_Items
	does, so C that reads them with the inline PyTuple_GET_SIZE gets 2.  PyO3
	does: rpds-py's HashTrieMap({''a'': 1}) read a pair's OOP as its size and
	raised ''expected tuple of length 2, but got tuple of length 3992094721''."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import collections
repr((d.capi(''mapping_items_inline'', {''a'': 1, ''b'': (2, 3)}), d.capi(''mapping_items_inline'', collections.OrderedDict(x=[4])), d.capi(''mapping_items_inline'', {})))') equals: '([(''a'', 1), (''b'', (2, 3))], [(''x'', [4])], [])'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testMembersAndMethodsReadOffAWheelTypeAreDescriptors [
	"A struct member read off the type is a member_descriptor, and C reads every descriptor's
	definition at CPython's offset 40 (numpy's add_docstring); the shim's descriptors kept it
	at 16.  ``count'' read off the type first, then off an instance, binds."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b3 = d.make_box(3)
repr((type(d.Box.value).__name__, type(d.Box.twice).__name__, d.descr_def_name(d.Box.value), d.descr_def_name(d.Box.twice), b3.twice(), d.make_box(''v'').value, type(d.Box.count).__name__, d.make_box(1).count))') equals: '(''member_descriptor'', ''method_descriptor'', ''value'', ''twice'', 6, ''v'', ''member_descriptor'', 1)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testMemoryviewOverACBuffer [
	"memoryview of a C object is a view of its buffer -- format, itemsize,
	readonly and shape from bf_getbuffer, the contents read again on each access,
	a write through a byte cast reaching the object -- where it raised ``a
	bytes-like object is required''.  And a native 'l' is 8 bytes:
	memoryview(array('l', [1, 2])) read [1, 0, 2, 0].  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.cython
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
import array
b = d.Buf()
m = memoryview(b)
first = (m.tolist(), m.format, m.itemsize, m.readonly, m.nbytes, m.shape, m.obj is b)
memoryview(b).cast(''B'')[0] = 7
repr((first, m.tolist(), b.values(), m[1:].tolist(), memoryview(array.array(''l'', [1, 2])).tolist(), memoryview(array.array(''l'', [1])).itemsize))') equals: '(([10, 20, 30], ''i'', 4, False, 12, (3,), True), [7, 20, 30], (7, 20, 30), [20, 30], [1, 2], 8)'

]

{ #category : 'Grail-Tests - NumPy Census Gaps' }
CPythonShimTestCase >> testMinAndMaxTakeTheTruthOfAComparison [
	"min and max test the truth of a rich comparison's answer, as CPython's
	PyObject_RichCompareBool does: a comparison may answer any object, and
	numpy's answers numpy.bool.  They branched on it directly, so
	min(5, np.int64(3)) -- which np.load's chunk loop calls -- died with an
	uncatchable ``Expected numpy.bool to be a Boolean''.  Values are
	CPython's."

	self assert: (self eval: 'def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
class T:
    def __init__(s, v): s.v = v
    def __bool__(s): return s.v
class R:
    def __init__(s, n): s.n = n
    def __lt__(s, o): return T(s.n < o.n)
    def __gt__(s, o): return T(s.n > o.n)
    def __repr__(s): return ''R%d'' % s.n
repr((t(min, R(2), R(1)), t(max, R(1), R(2)), t(min, [R(3), R(1), R(2)]), t(max, [R(3), R(5), R(2)]), t(min, R(2), R(1), R(3)), t(max, [1, 2], key=lambda i: R(-i))))') equals: '(R1, R2, R1, R5, R1, 1)'

]

{ #category : 'Grail-Tests - Module Attrs' }
CPythonShimTestCase >> testModuleAttrsExport [
	"shimModuleAttrs exports PyModule_AddIntConstant / AddStringConstant /
	AddObjectRef values -- and a C-ONLY object (here a capsule) as its
	foreign proxy.

	The capsule used to be SKIPPED, which is what the fixture's name still
	says: only Grail value types were exported.  CPython exposes a capsule as
	an ordinary module attribute (datetime.datetime_CAPI), and a PyO3 module
	exports every class and function this way, so skipping left
	``from pydantic_core._pydantic_core import SchemaValidator'' with nothing
	to find (docs/Support_Pydantic.md, Phase 2 wall 6)."

	| attrs |
	attrs := CPythonShim current moduleAttrs: '_shimtest'.
	self assert: (attrs at: #MAGIC_INT) equals: 42.
	self assert: (attrs at: #MAGIC_STR) equals: 'grail'.
	self assert: (attrs at: #MAGIC_FLOAT) equals: 2.5.
	self assert: ((attrs at: #SKIPPED_CAPSULE ifAbsent: [nil]) isKindOf: ShimForeignObject)
		description: 'the capsule should cross as a foreign proxy: '
			, (attrs at: #SKIPPED_CAPSULE ifAbsent: [nil]) printString.

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testMoreThanFiveArgumentsReachACFunction [
	"A C function called with more than five positional arguments gets them
	all.  The call path had five slots and a three-bit count: a sixth argument
	on was dropped, eight arrived as none (np.result_type with eight dtypes:
	``at least one array or dtype is required''), and seven read past the slots
	and segfaulted.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(f, *a, **k):
    try:
        return f(*a, **k)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
repr([d.capi(''count'', *range(n)) for n in (0, 4, 5, 6, 7, 8, 9, 12)])') equals: '[0, 4, 5, 6, 7, 8, 9, 12]'

]

{ #category : 'Grail-Tests - Error Handling' }
CPythonShimTestCase >> testNewExceptionRaisesByName [
	"PyErr_NewException creates a class, and what C raises is an instance of
	it, as in CPython."

	| raised |
	raised := nil.
	[ CPythonShim current callModule: '_shimtest' method: 'test_new_exception' ]
		on: ValueError
		do: [:e | raised := BaseException ___payloadOf___: e. e return: nil].
	self assert: (raised class @env1:___pyAttrLoad___: #'__name__') equals: 'CustomError'.
	self assert: raised @env1:__str__ equals: 'custom failure'.

]

{ #category : 'Grail-Tests - Shim Memory' }
CPythonShimTestCase >> testNewReferencesAddOneToTheCObjectTheyAnswer [
	"Each API whose CPython contract answers a new reference adds one to the
count of the C object it answers: an attribute, an item, a call's result,
a + and an == through a Grail object; PyTuple_Pack's and Py_BuildValue's
(O, N and a list) hold on to their item; PyContextVar_Get's value; and
PySequence_Fast's list holds what an iterator gave it once.  They
answered the object's address and added nothing.  Harmless while the shim
freed nothing; once it frees, the caller's release of what it was given
took a reference someone else owned (found in quarantine mode on the numpy
census -- a ufunc's result -- docs/Shim_Memory.md, Step 1).  Values are
CPython's but one: Py_BuildValue's dict is a Grail dict, which holds the
object through its proxy and adds nothing (CPython's adds 1).  It added 1
and never gave it back."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b = d.Buf()
class Holder:
    def __add__(self, other):
        return b
    def __eq__(self, other):
        return b
h = Holder()
h.b = b
repr(d.capi("new_refs", (b, h, {"b": b}, lambda: b, iter([b]))))') equals: '[1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1]'

]

{ #category : 'Grail-Tests - Py_None Wrapping' }
CPythonShimTestCase >> testNoneWrapperEmbedsSingletonOop [
	"None crosses into C as the shim's own static Py_None (_Py_NoneStruct),
	not as a wrapper: an extension tests ``x == Py_None'' by pointer, and a
	wrapper is another address (abi3 PyO3 took Grail's None for not-None --
	docs/Support_Pydantic.md, Phase 5).  It used to be a wrapper carrying the
	None OOP at offset 16; the static is 16 bytes and has no such field, and
	the shim answers the None OOP for it instead.  So: the pointer is the
	shim's, and a C round trip still yields None, not nil."

	| addr |
	addr := (CPythonShim current wrap: None) memoryAddress.
	self assert: addr equals: (System userAction: #shimTypeAddr with: 'None').
	self assert: (CPythonShim current wrap: true) memoryAddress
		equals: (System userAction: #shimTypeAddr with: 'True').
	self assert: (CPythonShim current wrap: false) memoryAddress
		equals: (System userAction: #shimTypeAddr with: 'False').
	self assert: (CPythonShim current callModule: '_shimtest' method: 'test_bool_not' with: false) == true.

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testNotImplementedAndEllipsisAreTheCSingletons [
	"Both cross as CPython's own singletons, compared by pointer in C (numpy's binary slots
	answer Py_NotImplemented; its indexing tests ``index == Py_Ellipsis'').
	_Py_EllipsisObject was a pointer variable, so Py_Ellipsis was the pointer's address."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.singletons(NotImplemented, ...), d.singletons(None, None), d.give_singletons()[0] is NotImplemented, d.give_singletons()[1] is Ellipsis))') equals: '((True, True), (False, False), True, True)'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testNumbersConvertInC [
	"Numbers between C and Python: PyNumber_Long and PyNumber_Float of a C
	object that is a str or bytes (#4068), the tp_new of int, list, dict and
	tuple, PyIndex_Check, ints wider than 64 bits (#2693), a callback that
	leaves the floating-point flags alone (#2697), and a call of more than 16
	arguments (#2698).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
C = d.capi
class I(int): pass
class F(float): pass
class Ix:
    def __index__(self): return 7
class In:
    def __int__(self): return 8
    def __float__(self): return 8.5
class Bad:
    def __int__(self): raise KeyError(''mine'')
def t(*a):
    try: r = C(*a)
    except Exception as e: return type(e).__name__ + '': '' + str(e)
    return (type(r).__name__, r)
def rows():
    r = []
    vals = [5, True, I(6), 2 ** 80, 1.9, F(2.5), ''12'', '' 3 '', ''x'', b''14'', bytearray(b''15''), d.GenericStr(''16''), d.GenericStr(''x''),
            d.GenericBytes(b''17''), d.GenericStr(''1.5''), d.GenericStr(str(3 ** 60)), Ix(), In(), Bad(), None, [1], d.Generic()]
    for v in vals:
        r.append((t(''number_long'', v), t(''number_float'', v)))
    for T, a in ((int, (''12'',)), (int, (''ff'', 16)), (int, ()), (int, (''x'',)), (bool, ([],)), (bool, (3,)), (list, (''ab'',)), (dict, ([(1, 2)],)), (tuple, ([1, 2],)), (tuple, ())):
        r.append(t(''type_new'', T, a))
    for v in vals + [1.5, int, d.GenericStr, Ix]:
        r.append(t(''index_check'', v))
    for v in (0, 5, -1, 2 ** 63 - 1, 2 ** 63, 2 ** 64 - 1, 2 ** 64, -2 ** 63, I(6), I(2 ** 63), True, ''x'', 1.5, [1], None, Ix(), d.GenericStr(''16'')):
        r.append((t(''as_ulong'', v), t(''long_as_double'', v), t(''as_ulonglong'', v), t(''as_ulonglong_mask'', v)))
    for v in (2 ** 70, -2 ** 1000, 2 ** 1023, 10 ** 400, -10 ** 400, 2 ** 53 + 1, 2 ** 64 + 2 ** 11, 2 ** 64 + 2 ** 11 + 1):
        r.append(t(''long_as_double'', v))
    for v in (1.5, -1.5, 1e25, -2.0 ** 63, 2.0 ** 63, 2.0 ** 64, 1e308, float(''inf''), float(''nan''), F(3.5)):
        r.append(t(''long_from_double'', v))
    for f in (lambda: str(1.5), lambda: int(''12''), lambda: str(2 ** 70), lambda: float(''1.5''), lambda: int(2.0 ** 70), lambda: ''%.3f'' % 2.5, lambda: round(2.567, 1), lambda: [3, 1, 2].sort(), lambda: 7 // 2, lambda: 7.5 % 2):
        r.append(t(''raises_invalid'', f))
    for n in (3, 15, 16, 17, 40, 300):
        r.append(t(''last_argument'', *range(n)))
    return r
ascii(rows())') equals: '[((''int'', 5), (''float'', 5.0)), ((''int'', 1), (''float'', 1.0)), ((''int'', 6), (''float'', 6.0)), ((''int'', 1208925819614629174706176), (''float'', 1.2089258196146292e+24)), ((''int'', 1), (''float'', 1.9)), ((''int'', 2), (''float'', 2.5)), ((''int'', 12), (''float'', 12.0)), ((''int'', 3), (''float'', 3.0)), ("ValueError: invalid literal for int() with base 10: ''x''", "ValueError: could not convert string to float: ''x''"), ((''int'', 14), (''float'', 14.0)), ((''int'', 15), (''float'', 15.0)), ((''int'', 16), (''float'', 16.0)), ("ValueError: invalid literal for int() with base 10: ''x''", "ValueError: could not convert string to float: ''x''"), ((''int'', 17), (''float'', 17.0)), ("ValueError: invalid literal for int() with base 10: ''1.5''", (''float'', 1.5)), ((''int'', 42391158275216203514294433201), (''float'', 4.23911582752162e+28)), ((''int'', 7), (''float'', 7.0)), ((''int'', 8), (''float'', 8.5)), ("KeyError: ''mine''", "TypeError: float() argument must be a string or a real number, not ''Bad''"), ("TypeError: int() argument must be a string, a bytes-like object or a real number, not ''NoneType''", "TypeError: float() argument must be a string or a real number, not ''NoneType''"), ("TypeError: int() argument must be a string, a bytes-like object or a real number, not ''list''", "TypeError: float() argument must be a string or a real number, not ''list''"), ("TypeError: int() argument must be a string, a bytes-like object or a real number, not ''NoneType''", "TypeError: float() argument must be a string or a real number, not ''NoneType''"), (''int'', 12), (''int'', 255), (''int'', 0), "ValueError: invalid literal for int() with base 10: ''x''", (''bool'', False), (''bool'', True), (''list'', []), (''dict'', {}), (''tuple'', (1, 2)), (''tuple'', ()), (''bool'', True), (''bool'', True), (''bool'', True), (''bool'', True), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', True), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), ((''int'', 0), (''float'', 0.0), (''int'', 0), (''int'', 0)), ((''int'', 5), (''float'', 5.0), (''int'', 5), (''int'', 5)), ("OverflowError: can''t convert negative value to unsigned int", (''float'', -1.0), "OverflowError: can''t convert negative int to unsigned", (''int'', 18446744073709551615)), ((''int'', 9223372036854775807), (''float'', 9.223372036854776e+18), (''int'', 9223372036854775807), (''int'', 9223372036854775807)), ((''int'', 9223372036854775808), (''float'', 9.223372036854776e+18), (''int'', 9223372036854775808), (''int'', 9223372036854775808)), ((''int'', 18446744073709551615), (''float'', 1.8446744073709552e+19), (''int'', 18446744073709551615), (''int'', 18446744073709551615)), (''OverflowError: Python int too large to convert to C unsigned long'', (''float'', 1.8446744073709552e+19), ''OverflowError: int too big to convert'', (''int'', 0)), ("OverflowError: can''t convert negative value to unsigned int", (''float'', -9.223372036854776e+18), "OverflowError: can''t convert negative int to unsigned", (''int'', 9223372036854775808)), ((''int'', 6), (''float'', 6.0), (''int'', 6), (''int'', 6)), ((''int'', 9223372036854775808), (''float'', 9.223372036854776e+18), (''int'', 9223372036854775808), (''int'', 9223372036854775808)), ((''int'', 1), (''float'', 1.0), (''int'', 1), (''int'', 1)), (''TypeError: an integer is required'', ''TypeError: an integer is required'', ''TypeError: an integer is required'', "TypeError: ''str'' object cannot be interpreted as an integer"), (''TypeError: an integer is required'', ''TypeError: an integer is required'', ''TypeError: an integer is required'', "TypeError: ''float'' object cannot be interpreted as an integer"), (''TypeError: an integer is required'', ''TypeError: an integer is required'', ''TypeError: an integer is required'', "TypeError: ''list'' object cannot be interpreted as an integer"), (''TypeError: an integer is required'', ''TypeError: an integer is required'', ''TypeError: an integer is required'', "TypeError: ''NoneType'' object cannot be interpreted as an integer"), (''TypeError: an integer is required'', ''TypeError: an integer is required'', ''TypeError: an integer is required'', (''int'', 7)), (''TypeError: an integer is required'', ''TypeError: an integer is required'', ''TypeError: an integer is required'', "TypeError: ''_grail_demo.GenericStr'' object cannot be interpreted as an integer"), (''float'', 1.1805916207174113e+21), (''float'', -1.0715086071862673e+301), (''float'', 8.98846567431158e+307), ''OverflowError: int too large to convert to float'', ''OverflowError: int too large to convert to float'', (''float'', 9007199254740992.0), (''float'', 1.8446744073709552e+19), (''float'', 1.8446744073709556e+19), (''int'', 1), (''int'', -1), (''int'', 10000000000000000905969664), (''int'', -9223372036854775808), (''int'', 9223372036854775808), (''int'', 18446744073709551616), (''int'', 100000000000000001097906362944045541740492309677311846336810682903157585404911491537163328978494688899061249669721172515611590283743140088328307009198146046031271664502933027185697489699588559043338384466165001178426897626212945177628091195786707458122783970171784415105291802893207873272974885715430223118336), ''OverflowError: cannot convert float infinity to integer'', ''ValueError: cannot convert float NaN to integer'', (''int'', 3), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''bool'', False), (''tuple'', (4, 2)), (''tuple'', (16, 14)), (''tuple'', (17, 15)), (''tuple'', (18, 16)), (''tuple'', (41, 39)), (''tuple'', (301, 299))]'

]

{ #category : 'Grail-Tests - Generic Calling' }
CPythonShimTestCase >> testObjectCallNoArgs [
	"PyObject_CallNoArgs calls a zero-arg callable."

	| callable result |
	callable := BoundMethod @env1:receiver: 'hello' selector: #'__len__'.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_call_noargs'
		with: callable.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - Generic Calling' }
CPythonShimTestCase >> testObjectCallOneArg [
	"PyObject_CallOneArg routes through the server's PyObject_Call:args:."

	| callable result |
	callable := BoundMethod @env1:receiver: 10 selector: #'__add__'.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_call_one'
		with: callable with: 5.
	self assert: result equals: 15.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testObjectGetItem [
	"PyObject_GetItem reads dict[key] via __getitem__."

	| dict result |
	dict := KeyValueDictionary new.
	dict at: 'a' put: 41.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_obj_getitem'
		with: dict with: 'a'.
	self assert: result equals: 41.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testObjectSetItem [
	"PyObject_SetItem stores dict[key] = value via __setitem__."

	| dict |
	dict := KeyValueDictionary new.
	CPythonShim current
		callModule: '_shimtest' method: 'test_obj_setitem'
		with: dict with: 'k' with: 99.
	self assert: (dict at: 'k') equals: 99.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeBool [
	"test_ob_type on true returns 'bool'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: true.
	self assert: result equals: 'bool'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeBytes [
	"test_ob_type on a ByteArray returns 'bytes'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: #[1 2 3].
	self assert: result equals: 'bytes'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeDict [
	"test_ob_type on a KeyValueDictionary returns 'dict'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: KeyValueDictionary new.
	self assert: result equals: 'dict'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeFloat [
	"test_ob_type on a float returns 'float'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: 3.14.
	self assert: result equals: 'float'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeInt [
	"test_ob_type on an integer returns 'int'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: 42.
	self assert: result equals: 'int'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeList [
	"test_ob_type on an OrderedCollection returns 'list'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: (OrderedCollection withAll: { 1 . 2 . 3 }).
	self assert: result equals: 'list'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeString [
	"test_ob_type on a string returns 'str'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: 'hello'.
	self assert: result equals: 'str'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testObTypeTuple [
	"test_ob_type on an Array returns 'tuple'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: #(1 2 3).
	self assert: result equals: 'tuple'.

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testOperatorConcatUsesTheSequenceConcatSlot [
	"operator.concat tries the first operand's own sq_concat before +, as
CPython's PySequence_Concat does, and a list or tuple takes only its own
type.  It was a + b, so numpy's operator.concat(array, array) added the
arrays elementwise where numpy's sq_concat raises TypeError, and
operator.concat(list, array) let the array's __radd__ answer.  Values are
CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d, operator
def t(f, *a):
    try:
        return f(*a)
    except Exception as e:
        return (''raised'', type(e).__name__, str(e))
def tt(f, *a):
    r = t(f, *a)
    return r[:2] if isinstance(r, tuple) and r[:1] == (''raised'',) else r
b = d.Buf()
repr([t(operator.concat, *p) for p in ((b, 5), (b, [1]), (d.Text(''ab''), ''c''), ([1], [2]), ([1], (2,)), ((1,), [2]), ((1,), (2,)), (''a'', ''b''), (5, b))] + [tt(operator.concat, [1], b), tt(operator.concat, (1,), b), t(lambda: ([1] + b)[:2])])') equals: '[(''buf_concat'', 5), (''buf_concat'', [1]), ''abc'', [1, 2], (''raised'', ''TypeError'', ''can only concatenate list (not "tuple") to list''), (''raised'', ''TypeError'', ''can only concatenate tuple (not "list") to tuple''), (1, 2), ''ab'', (''raised'', ''TypeError'', "''int'' object can''t be concatenated"), (''raised'', ''TypeError''), (''raised'', ''TypeError''), (''buf_add'', [1])]'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testOperatorDundersReadOffAWheelTypeAreSlotWrappers [
	"``Box.__add__'' is a wrapper_descriptor and ``b.__add__'' a method-wrapper, as
	PyType_Ready puts them in CPython; numpy reads ``dtype.__ge__'' at import."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b3 = d.make_box(3)
repr((type(d.Box.__add__).__name__, d.Box.__add__(b3, 1), type(b3.__add__).__name__, b3.__add__(2), d.Box.__add__.__name__))') equals: '(''wrapper_descriptor'', 4, ''method-wrapper'', 5, ''__add__'')'

]

{ #category : 'Grail-Tests - FastAPI Phase 6' }
CPythonShimTestCase >> testOutsideACallbackGeneratorsSuspend [
	"Only a generator started on top of C frames runs inline.  Anywhere else it
	must SUSPEND, so a consumer can act between yields -- os.walk is pruned by
	mutating dirnames (PathWalkAndMountTestCase).  A record of user actions
	kept by the shim once went stale and made every later generator in the gem
	run inline; the test is now the VM's own entry count, which this checks is
	not raised outside a shim call, including after one that raised."

	| shim gen |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self deny: CPythonShim ___userActionActiveHere.
	[shim callModule: '_shimtest' method: 'test_call_one'
		with: (self eval: 'def boom(x):
    raise KeyError(x)
boom') with: 1]
		on: Exception do: [:ex | ex return: nil].
	self deny: CPythonShim ___userActionActiveHere.
	gen := self eval: 'def f():
    seen = []
    def g():
        for i in range(3):
            seen.append(i)
            yield i
    it = g()
    first = next(it)
    return (first, list(seen))
f()'.
	self assert: (gen @env1:__repr__) equals: '(0, [0])'

]

{ #category : 'Grail-Tests - C API' }
CPythonShimTestCase >> testParseTupleAndKeywordsRefusesWhatCPythonRefuses [
	"PyArg_ParseTupleAndKeywords accepted whatever it was given: an unknown
	keyword, an argument given by position and by name, and positional arguments
	past the last were ignored, so np.frombuffer(b'abcd', dtype='u1', nope=1)
	answered an array.  It now refuses them in CPython's words.  kw_mixed is
	(a, /, b, c=None, *, d=None), kw_plain (x=None) with no name in its format,
	and kw_conv (n, s='-', f=0.0) converts to C values.  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def t(func, *a, **k):
    try: return func(*a, **k)
    except TypeError as e: return str(e)
M, P, C = d.kw_mixed, d.kw_plain, d.kw_conv
repr([t(M, 1, 2, 3, d=4), t(M, 1, b=2, c=3, d=4), t(M, 1, 2), t(M, 1, 2, e=5), t(M, 1, 2, dd=5), t(M, 1, 2, B=5), t(M, 1, 2, b=3), t(M, b=2, a=1), t(M, 1), t(M, 1, c=3), t(M, 1, 2, 3, 4), t(M, 1, 2, 3, d=4, e=5),
    t(P), t(P, x=2), t(P, 1, 2), t(P, y=1), t(P, x=1, y=2), t(P, xx=1),
    t(C, f=1.5, n=7), t(C, 5, s=''a''), t(C, 1, ff=2.0), t(C, 1, abcdefghijklmnopqrstuvwxyz=1),
    t(d.Cell, valu=1), t(d.Cell, 1, value=2)])') equals: '[(1, 2, 3, 4), (1, 2, 3, 4), (1, 2, None, None), "kw_mixed() got an unexpected keyword argument ''e''", "kw_mixed() got an unexpected keyword argument ''dd''. Did you mean ''d''?", "kw_mixed() got an unexpected keyword argument ''B''. Did you mean ''b''?", "argument for kw_mixed() given by name (''b'') and position (2)", ''kw_mixed() takes at least 1 positional argument (0 given)'', "kw_mixed() missing required argument ''b'' (pos 2)", "kw_mixed() missing required argument ''b'' (pos 2)", ''kw_mixed() takes at most 3 positional arguments (4 given)'', ''kw_mixed() takes at most 4 arguments (5 given)'', None, 2, ''function takes at most 1 argument (2 given)'', "this function got an unexpected keyword argument ''y''", ''function takes at most 1 keyword argument (2 given)'', "this function got an unexpected keyword argument ''xx''. Did you mean ''x''?", (7, ''-'', 1.5), (5, ''a'', 0.0), "kw_conv() got an unexpected keyword argument ''ff''. Did you mean ''f''?", "kw_conv() got an unexpected keyword argument ''abcdefghijklmnopqrstuvwxyz''", "Cell() got an unexpected keyword argument ''valu''. Did you mean ''value''?", ''Cell() takes at most 1 argument (2 given)'']'

]

{ #category : 'Grail-Tests - Argument Parsing' }
CPythonShimTestCase >> testParseTupleFormats [
	"PyArg_ParseTuple 'snd' parses str, ssize_t, double."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_parse_tuple'
		with: 'abc' with: 4 with: 0.5.
	self assert: result equals: 7.5.

]

{ #category : 'Grail-Tests - Shim Memory' }
CPythonShimTestCase >> testQuarantineKeepsWhatItReleases [
	"In quarantine mode (GRAIL_SHIM_DEALLOC=quarantine) the shim keeps and
poisons each object it releases, so a stale use is reported by name rather
than reading whatever malloc put there next.  It kept only what reached the
shim's own PyObject_Free, and object's tp_free -- which numpy's ndarray and
this module's Buf inherit -- was libc's free: cpython.h defines
PyObject_Free as free, and cpython.cc took the macro.  An array released
early went back to malloc, the next array took its address, and the stale
proxy read garbage or corrupted malloc's free list, which hung the numpy
census (docs/Shim_Memory.md, Step 1).  The answer is what one release moves
the counts by: (released, quarantined)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.capi("quarantine_keeps"))') equals: '(1, 1)'

]

{ #category : 'Grail-Tests - Error Handling' }
CPythonShimTestCase >> testRealLayoutListAppendTakesAReference [
	"PyList_Append must INCREF what it stores.

	PyList_New answers a real-layout ShimListObject whose ob_item holds raw
	PyObject*, and for a Grail-backed item that raw pointer is all the C side
	has: the wrapper's only strong reference is its entry in the session
	wrapper map, and CPythonShim>>sweep drops that entry the moment the
	refcount reaches 0.  Every CPython caller appends and then releases its own
	reference -- sre.c's pattern_subx is PyList_Append followed by Py_DECREF --
	so an append that does not take one leaves the element at refcount 0 while
	the list still points at it.  A sweep then frees the block and the next read
	of that element is a dead wrapper.

	Measured that way in ReTests.test_large_subn, whose re.subn('', '',
	'a'*5147) builds a 10295-element list of exactly such elements and then
	reads every one of them back in PyUnicode_Join.  The delta is the assertion
	because it is the invariant; the crash it prevents needs the freed block to
	be REUSED as well, which is why the nightly saw it only intermittently."

	| delta |
	delta := CPythonShim current
		callModule: '_shimtest' method: 'test_list_append_refcount'
		with: 'a wrapper of its own' copy.
	self assert: delta equals: 1
		description: 'PyList_Append must add one reference, not zero'

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testReprInteger [
	"test_repr on an integer returns its __repr__."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_repr'
		with: 42.
	self assert: result equals: '42'.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testReprString [
	"test_repr on a string returns a quoted representation."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_repr'
		with: 'hello'.
	self assert: result equals: '''hello'''.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testReversedCallsAWheelClasssReversed [
	"reversed(x) answers what x's C type's __reversed__ answers, as CPython's
	does, when that __reversed__ is an ordinary method-table entry -- a PyO3
	#[pymethods] one, as rpds-py's List has (#2300).  Grail built a generic
	reversed object instead, whose iteration failed for want of a
	__getitem__.  _shimtest's Counter answers a list from it, so the result
	shows which happened.  The TYPE is not reversed through its instances'
	method: reversed(Counter) does not answer such a list."

	| shim obj typ fn |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	obj := shim callModule: '_shimtest' method: 'test_make_counter'.
	typ := shim callModule: '_shimtest' method: 'test_counter_type'.
	fn := self eval: 'def f(c, T):
    r = reversed(c)
    try:
        t = type(reversed(T)) is list
    except TypeError:
        t = False
    return repr((r, type(r) is list, c.__reversed__(), t))
f'.
	self
		assert: (fn @env1:___pyCallValue___: { obj . typ } kw: nil)
		equals: '([2, 1, 0], True, [2, 1, 0], False)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testReversedCallsTheReversedASubclassInheritsFromAWheelClass [
	"An instance of a Python subclass of a wheel's type is reversed by the
	__reversed__ it inherits from the C base (#2300), unless the subclass
	defines its own or blocks it with None, as in CPython.  _grail_demo's
	Cell answers ('reversed', value) from its method-table __reversed__."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Sub(d.Cell):
    pass
class Own(d.Cell):
    def __reversed__(self):
        return ''own''
class Blocked(d.Cell):
    __reversed__ = None
def blocked():
    try:
        reversed(Blocked(1))
    except TypeError as e:
        return str(e)
repr((reversed(d.Cell(5)), reversed(Sub(7)), reversed(Own(1)), blocked()))')
		equals: '((''reversed'', 5), (''reversed'', 7), ''own'', "''Blocked'' object is not reversible")'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testReversedOfAWheelClassIsNotReversible [
	"reversed() of a wheel's CLASS is refused as CPython refuses it: the class's
	type, ``type'', has no sq_item, so it is ``not reversible'' (#2314).  Grail
	asked the class's proxy for __getitem__, which it has, and reported the
	length check's ``has no len()'' instead.  The expected strings are CPython
	3.14's, from _grail_demo built against it."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def r(x):
    try:
        return list(reversed(x))
    except TypeError as e:
        return str(e)
repr((r(d.Pmap), r(d.Row), r(d.Box)))')
		equals: '("''type'' object is not reversible", "''type'' object is not reversible", "''type'' object is not reversible")'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testReversedRefusesAWheelObjectThatIsNotASequence [
	"reversed() of a wheel's object with no __reversed__ takes it only when
	CPython's PySequence_Check does: its type has sq_item and is not a dict
	subclass (#2313).  Grail asked the proxy for __getitem__, which every proxy
	has, and built a reversed object that failed only when iterated -- rpds-py's
	HashTrieMap with a KeyError, its Queue with ``not subscriptable''.

	Pmap is HashTrieMap's shape, a spec type whose subscript is mp_subscript;
	Box has a mapping subscript too, and Plain none at all.  Row's sq_item makes
	it a sequence, so it is reversed.  The expected strings are CPython 3.14's,
	from _grail_demo built against it."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def r(x):
    try:
        return list(reversed(x))
    except TypeError as e:
        return str(e)
repr((r(d.Pmap({''a'': 1})), r(d.make_plain()), r(d.make_box([1, 2])), r(d.Row([1, 2, 3]))))')
		equals: '("''_grail_demo.Pmap'' object is not reversible", "''_grail_demo.Plain'' object is not reversible", "''_grail_demo.Box'' object is not reversible", [3, 2, 1])'

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareFloatLt [
	"1.5 < 2.5 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 1.5 with: 2.5 with: 0.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntEq [
	"7 == 7 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 7 with: 7 with: 2.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntGe [
	"5 >= 3 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 5 with: 3 with: 5.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntGt [
	"5 > 3 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 5 with: 3 with: 4.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntLe [
	"3 <= 3 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 3 with: 3 with: 1.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntLt [
	"1 < 2 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 1 with: 2 with: 0.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntLtFalse [
	"2 < 1 is false."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 2 with: 1 with: 0.
	self assert: result equals: false.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareIntNe [
	"3 != 5 is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 3 with: 5 with: 3.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testRichCompareObject [
	"PyObject_RichCompare returns the comparison result as an object."

	| shim |
	shim := CPythonShim current.
	self assert: (shim callModule: '_shimtest' method: 'test_richcompare_obj'
		with: 1 with: 2 with: 0) equals: true.   "1 < 2"
	self assert: (shim callModule: '_shimtest' method: 'test_richcompare_obj'
		with: 1 with: 2 with: 4) equals: false.  "1 > 2"

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testRichCompareOfStrAndNoneIsFalse [
	"PyObject_RichCompareBool sent the bare __eq__, which answers
	NotImplemented for str and None, and C read that as TRUE -- so
	exclude_defaults dropped a str field whose default is None."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_richcompare'
		with: 'z' with: (Python at: #None) with: 2) equals: false.
	self assert: (shim callModule: '_shimtest' method: 'test_richcompare'
		with: (Python at: #None) with: 'q' with: 2) equals: false.
	self assert: (shim callModule: '_shimtest' method: 'test_richcompare'
		with: 'z' with: (Python at: #None) with: 3) equals: true

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareStringEq [
	"'abc' == 'abc' is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 'abc' with: 'abc' with: 2.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Rich Comparison' }
CPythonShimTestCase >> testRichCompareStringLt [
	"'abc' < 'def' is true."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_richcompare'
		with: 'abc' with: 'def' with: 0.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - Session-Local State' }
CPythonShimTestCase >> testSameLibraryPathKeepsTheWrapperMap [
	"Re-setting the SAME library path must keep the wrapper map, and every
	wrapper in it, byte-for-byte identical.

	Nothing about the loaded library moved, so every tp_* cached at a
	wrapper's offset 8 is still valid and the C structures pointing into
	those wrappers are still live.  Dropping the map there is a pure
	use-after-free generator: the map is the only strong reference to a
	wrapper and -- as the map's KEY -- to the Smalltalk object whose OOP sits
	at offset 16, so the Smalltalk object is collected and C reads back a
	dangling OOP.  It cost 170 reported errors in a single-session suite run,
	all of them one orphaned regex groupindex dict."

	| shim value wrapper saved map |
	shim := CPythonShim current.
	value := Array with: 21 with: 22.
	wrapper := shim wrap: value.
	map := SessionTemps current at: #GrailShimWrapperMap otherwise: nil.
	self assert: map notNil.

	saved := CPythonShim libraryPath.
	CPythonShim libraryPath: saved.

	self assert: (SessionTemps current at: #GrailShimWrapperMap otherwise: nil) == map
		description: 'a same-path libraryPath: must keep the very same wrapper map'.
	self assert: (CPythonShim current wrap: value) == wrapper
		description: 'a wrapper must survive a same-path libraryPath:, or every '
			, 'C structure holding its pointer reads a dangling OOP'

]

{ #category : 'Grail-Tests - Sequence API' }
CPythonShimTestCase >> testSequenceContains [
	"PySequence_Contains uses __contains__."

	| shim oc |
	shim := CPythonShim current.
	oc := OrderedCollection withAll: { 1 . 2 . 3 }.
	self assert: (shim callModule: '_shimtest' method: 'test_seq_contains'
		with: oc with: 2) equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_seq_contains'
		with: oc with: 9) equals: 0.

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testSequenceFastAnswersARealLayoutSequence [
	"PySequence_Fast was a stub answering NULL with no error, so np.array([...]) answered
	nothing.  (A Grail GENERATOR cannot be iterated from C: its body runs on its own
	GsProcess, which a user action cannot switch to.)"

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr((d.seq_fast_len([7, 8]), d.seq_fast_len((9,)), d.seq_fast_len(range(4)), d.seq_fast_len({''a'': 1, ''b'': 2}.keys())))') equals: '((2, 7), (1, 9), (4, 0), (2, ''a''))'

]

{ #category : 'Grail-Tests - Shim Memory' }
CPythonShimTestCase >> testSequenceGetItemAnswersANewReference [
	"PySequence_GetItem answers a new reference from a list or a tuple, as
CPython's does.  It answered PyList_GetItem's and PyTuple_GetItem's
borrowed one, so numpy's concatenate, which DECREFs each item it gets, took
the list's own reference to each array: releasing the list after the call
released arrays Grail still held (found in quarantine mode,
docs/Shim_Memory.md, Step 1).  Values are CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.capi("sequence_getitem_ref"))') equals: '(1, 1)'

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testSequenceGetItemString [
	"PySequence_GetItem on a str exercises the server fallback path
	(strings are neither PyList nor PyTuple on the C side)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_seq_getitem'
		with: 'hello' with: 1.
	self assert: result equals: 'e'.

]

{ #category : 'Grail-Tests - NumPy Dispatch' }
CPythonShimTestCase >> testSetattrFromCStoresANewAttribute [
	"PyObject_SetAttrString on a Grail object is setattr(): a new attribute is stored and a
	__setattr__ override sees it.  It sent the env-1 setter, which exists only for a
	declared attribute, and raised AttributeError (numpy's finfo, so np.polyfit)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
class Seen:
    def __setattr__(self, k, v):
        object.__setattr__(self, k, (''seen'', v))
class Plain:
    pass
o = Plain()
s = Seen()
d.setattr_in_c(o, ''fresh'', 1)
d.setattr_in_c(s, ''x'', 2)
repr((o.fresh, s.x))') equals: '(1, (''seen'', 2))'

]

{ #category : 'Grail-Tests - Sets' }
CPythonShimTestCase >> testSetRoundtrip [
	"PySet_New/Add/Contains/Size/Check against the Grail set class."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_set_roundtrip'
		with: 'a'.
	self assert: (result isKindOf: Set).
	self assert: result size equals: 1.
	self assert: (result includes: 'a').

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testSetsCrossAsTheSetTypes [
	"pyo3-ffi INLINES PySet_Check as a compare against &PySet_Type, which the
	shim never initialised; a Grail set crossed as ``object''."

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_set_type'
		with: (self eval: '{1, 2}')) equals: 1.
	self assert: (shim callModule: '_shimtest' method: 'test_set_type'
		with: (self eval: 'frozenset((1,))')) equals: 2.
	self assert: (shim callModule: '_shimtest' method: 'test_set_type'
		with: (self eval: '[1]')) equals: 0

]

{ #category : 'Grail-Tests - Session-Local State' }
CPythonShimTestCase >> testShimSingletonLivesInSessionTempsNotCommitted [
	"Regression: CPythonShim current must live in SessionTemps, not a classInstVar.
	A committed singleton holds stale C-backed CByteArray wrappers after a session
	restart, and two concurrent sessions writing the same slot cause a conflict.
	After CPythonShim current, the instance must be in SessionTemps."

	| shim |
	shim := CPythonShim current.
	self assert: (SessionTemps current at: #CPythonShim ifAbsent: [nil]) == shim.
	"reset clears the SessionTemps entry."
	CPythonShim reset.
	self assert: (SessionTemps current at: #CPythonShim ifAbsent: [nil]) isNil.
	"setUp will reinitialize via the next test's setUp call; restore now."
	CPythonShim current.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestBoolNotFalse [
	"test_bool_not(false) -> true"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_bool_not'
		with: false.
	self assert: result equals: true.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestBoolNotTrue [
	"test_bool_not(true) -> false"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_bool_not'
		with: true.
	self assert: result equals: false.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestBytesLen [
	"test_bytes_len(b) -> len(b)"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_bytes_len'
		with: 'hello' asByteArray.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestBytesRoundtrip [
	"test_bytes_roundtrip creates bytes from C and returns the size."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_bytes_roundtrip'
		with: #[10 20 30 40 50].
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestError [
	"test_error() raises a catchable Python ValueError (the shim
	translates the raw error via ___translateShimError:)."

	self should: [
		CPythonShim current
			callModule: '_shimtest' method: 'test_error'.
	] raise: ValueError.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestErrorFormat [
	"test_error_format raises a catchable, formatted Python TypeError
	(the shim translates the raw error via ___translateShimError:)."

	self should: [
		CPythonShim current
			callModule: '_shimtest' method: 'test_error_format'
			with: 42.
	] raise: TypeError.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestFloat [
	"test_float(x) -> x * 2.0"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_float'
		with: 3.14.
	self assert: result equals: 6.28.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestFloatNegative [
	"test_float works with negative values."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_float'
		with: -5.0.
	self assert: result equals: -10.0.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestInt [
	"test_int(n) -> n + 1"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_int'
		with: 41.
	self assert: result equals: 42.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestListInsert [
	"test_list_insert inserts a value at a given index."

	| oc |
	oc := OrderedCollection withAll: { 1.0 . 3.0 . 5.0 }.
	CPythonShim current
		callModule: '_shimtest' method: 'test_list_insert'
		with: oc with: 1 with: 2.0.
	self assert: oc asArray equals: #(1.0 2.0 3.0 5.0).

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestListModify [
	"test_list_modify appends to an existing list."

	| oc result |
	oc := OrderedCollection withAll: { 1.0 . 2.0 . 3.0 }.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_list_modify'
		with: oc with: 4.0.
	self assert: result equals: 4.
	self assert: oc size equals: 4.
	self assert: (oc at: 4) equals: 4.0.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestListSetItem [
	"test_list_setitem sets an element and returns it."

	| oc result |
	oc := OrderedCollection withAll: { 10.0 . 20.0 . 30.0 }.
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_list_setitem'
		with: oc with: 1 with: 99.0.
	self assert: result equals: 99.0.
	self assert: (oc at: 2) equals: 99.0.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestListSum [
	"test_list_sum(n) -> sum of [1..n] = n*(n+1)/2"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_list_sum'
		with: 5.
	self assert: result equals: 15.0.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestNone [
	"test_none() -> Python ``None`` (Py_None round-trips to the singleton)"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_none'.
	self assert: result equals: None.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestStringLen [
	"test_string_len(s) -> len(s)"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_string_len'
		with: 'hello'.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - ShimTest API' }
CPythonShimTestCase >> testShimtestStringRoundtrip [
	"test_string_roundtrip creates a new string from C and returns it."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_string_roundtrip'
		with: 'hello world'.
	self assert: result equals: 'hello world'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testSizeofType [
	"sizeof(PyTypeObject) should be > 200 bytes (full CPython 3.14 layout)."

	| size |
	size := CPythonShim current
		callModule: '_shimtest' method: 'test_sizeof_type'.
	self assert: size > 200.

]

{ #category : 'Grail-Tests - Slices' }
CPythonShimTestCase >> testSliceAdjustIndices [
	"PySlice_AdjustIndices clamps like CPython: len 5, [-3:10:1] -> 3 items from 2 to 5."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_slice_adjust'
		with: 5 with: -3 with: 10 with: 1.
	self assert: result asArray equals: #(3 2 5).

]

{ #category : 'Grail-Tests - Slices' }
CPythonShimTestCase >> testSliceRoundtrip [
	"PySlice_New + PySlice_Unpack round-trip explicit values."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_slice_roundtrip'
		with: 1 with: 10 with: 2.
	self assert: result asArray equals: #(1 10 2).

]

{ #category : 'Grail-Tests - Slices' }
CPythonShimTestCase >> testSliceUnpackDefaults [
	"slice(None, None, None) unpacks to CPython defaults (0, MAX, 1)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_slice_defaults'.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - Dynamic Loading' }
CPythonShimTestCase >> testSpecialMethodsOfACType [
	"The special methods a C type keeps in its method table, where a proxy has
	no Smalltalk method to find: ``with'', round(), math.trunc() and bytes(),
	for the type and for Python classes over it (#4045, #2684).  Then the
	arithmetic and the hash of a type over complex (#2686), and bytes() of an
	object whose __index__ raises TypeError.  The expected text is what CPython
	3.14 prints for this extension."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import json, math, _grail_demo as d
def t(f, *a):
    try: return f(*a)
    except Exception as e: return type(e).__name__ + '': '' + str(e)
def w(g, e=None):
    with g as x:
        if e: raise e
    return x is g, [getattr(v, ''__name__'', type(v).__name__) for v in g.seen]
class Sub(d.Guard): pass
class Own(d.Guard):
    def __enter__(self): return super().__enter__()
    def __exit__(self, *a): return super().__exit__(*a)
    def __round__(self, n=None): return ''own'', n
    def __bytes__(self): return b''own''
class Arr:
    def __index__(self): raise TypeError(''no count'')
    def __iter__(self): return iter([1, 2])
class NoIter:
    def __index__(self): raise TypeError(''no count'')
class Bad:
    def __index__(self): raise ValueError(''bad'')
G = d.Guard
def rows():
    for k in (G, Sub, Own):
        g = k()
        yield k.__name__, k.__qualname__, t(w, g), t(w, g, KeyError(''k'')), t(w, g, ValueError(''v'')), t(round, g), t(round, g, 2), t(math.trunc, g), t(bytes, g), t(math.floor, g)[:9], g.__name__
    yield t(w, d.Cell(1)), t(w, G), t(w, d.Dual(1.5)), t(round, d.Cell(1)), t(math.trunc, d.Cell(1))
    class Box(d.Init): pass
    class Half(d.Init):
        def __enter__(self): return self
    for g in (G(), Sub(), Own(), d.Cell(1), Box(), Half()):
        yield type(g).__name__, hasattr(g, ''__enter__''), hasattr(g, ''__exit__''), str(t(lambda: g.__enter__() is g))[:14], str(t(w, g))[-26:]
    class Get(d.Init):
        def __getattr__(self, n): return ''got '' + n
    class Len(d.Init):
        def __len__(self): return 3
    for g in (Box(), Get(), Len()):
        yield type(g).__name__, [(n, hasattr(g, n), hasattr(type(g), n)) for n in (''__len__'', ''__iter__'', ''__getitem__'', ''__add__'', ''__int__'', ''__next__'', ''__bool__'', ''__eq__'', ''__hash__'', ''__repr__'', ''__init__'')]
        yield t(lambda: g.__len__())[:14] if type(g) is Box else t(lambda: g.__len__()), t(lambda: type(g).__add__), t(len, g), t(lambda: g + 1)
    f, c = d.Dual(2.5), d.Cplx(1+2j)
    yield t(round, f), t(round, d.Dual(1.25), 1), t(math.trunc, f), t(math.floor, f), t(math.ceil, f)
    yield hash(c) == hash(1+2j), {1+2j: 5}.get(c), len({c, 1+2j}), c == 1+2j, 1+2j == c, c != 1j, t(hash, d.make_nohash()), c + 1, 2 * c, -c, t(lambda: c < 1), t(int, c), bool(d.DualC(1j)), d.DualC(1j) == 1j, d.DualC(1j) + 1, bool(d.Cplx(0j))
    class SubGrid(d.Grid): pass
    for g in (d.Grid(), SubGrid()):
        yield t(bytes, g), t(bytearray, g), t(lambda: b''-''.join([g, b''x''])), t(bytes, d.Cell(1))
    class F(d.Dual): pass
    for x in (f, F(1.25), d.Dual(float(''inf'')), d.MyFloat(0.5)):
        yield t(json.dumps, x), t(json.dumps, [x, {x: x}]), t(float.__repr__, x), t(lambda: json.dumps(x, allow_nan=False))[:10], t(float.is_integer, x)
    yield t(json.dumps, c), t(json.dumps, {c: 1}), t(complex.__repr__, c), t(json.dumps, d.Cell(1))
    yield t(bytes, Arr()), t(bytearray, Arr()), t(bytes, NoIter()), t(bytearray, NoIter()), t(bytes, Bad()), t(bytearray, Bad())
repr(list(rows()))') equals: '[(''Guard'', ''Guard'', (True, [''NoneType'', ''NoneType'', ''NoneType'']), (True, [''KeyError'', ''KeyError'', ''traceback'']), ''ValueError: v'', (''round'', ()), (''round'', (2,)), ''trunc'', b''guard'', ''TypeError'', ''a guard''), (''Sub'', ''Sub'', (True, [''NoneType'', ''NoneType'', ''NoneType'']), (True, [''KeyError'', ''KeyError'', ''traceback'']), ''ValueError: v'', (''round'', ()), (''round'', (2,)), ''trunc'', b''guard'', ''TypeError'', ''a guard''), (''Own'', ''Own'', (True, [''NoneType'', ''NoneType'', ''NoneType'']), (True, [''KeyError'', ''KeyError'', ''traceback'']), ''ValueError: v'', (''own'', None), (''own'', 2), ''trunc'', b''own'', ''TypeError'', ''a guard''), ("TypeError: ''_grail_demo.Cell'' object does not support the context manager protocol (missed __exit__ method)", "TypeError: ''type'' object does not support the context manager protocol (missed __exit__ method)", "TypeError: ''_grail_demo.Dual'' object does not support the context manager protocol (missed __exit__ method)", "TypeError: type _grail_demo.Cell doesn''t define __round__ method", "TypeError: type _grail_demo.Cell doesn''t define __trunc__ method"), (''Guard'', True, True, ''True'', ", ''NoneType'', ''NoneType''])"), (''Sub'', True, True, ''True'', ", ''NoneType'', ''NoneType''])"), (''Own'', True, True, ''True'', ", ''NoneType'', ''NoneType''])"), (''Cell'', False, False, ''AttributeError'', ''l (missed __exit__ method)''), (''Box'', False, False, ''AttributeError'', ''l (missed __exit__ method)''), (''Half'', True, False, ''True'', ''l (missed __exit__ method)''), (''Box'', [(''__len__'', False, False), (''__iter__'', False, False), (''__getitem__'', False, False), (''__add__'', False, False), (''__int__'', False, False), (''__next__'', False, False), (''__bool__'', False, False), (''__eq__'', True, True), (''__hash__'', True, True), (''__repr__'', True, True), (''__init__'', True, True)]), (''AttributeError'', "AttributeError: type object ''Box'' has no attribute ''__add__''", "TypeError: object of type ''Box'' has no len()", "TypeError: unsupported operand type(s) for +: ''Box'' and ''int''"), (''Get'', [(''__len__'', True, False), (''__iter__'', True, False), (''__getitem__'', True, False), (''__add__'', True, False), (''__int__'', True, False), (''__next__'', True, False), (''__bool__'', True, False), (''__eq__'', True, True), (''__hash__'', True, True), (''__repr__'', True, True), (''__init__'', True, True)]), ("TypeError: ''str'' object is not callable", "AttributeError: type object ''Get'' has no attribute ''__add__''", "TypeError: object of type ''Get'' has no len()", "TypeError: unsupported operand type(s) for +: ''Get'' and ''int''"), (''Len'', [(''__len__'', True, True), (''__iter__'', False, False), (''__getitem__'', False, False), (''__add__'', False, False), (''__int__'', False, False), (''__next__'', False, False), (''__bool__'', False, False), (''__eq__'', True, True), (''__hash__'', True, True), (''__repr__'', True, True), (''__init__'', True, True)]), (3, "AttributeError: type object ''Len'' has no attribute ''__add__''", 3, "TypeError: unsupported operand type(s) for +: ''Len'' and ''int''"), (2, 1.2, 2, 2, 3), (True, 5, 1, True, True, True, "TypeError: unhashable type: ''_grail_demo.NoHash''", (2+2j), (2+4j), (-1-2j), "TypeError: ''<'' not supported between instances of ''complex'' and ''int''", "TypeError: int() argument must be a string, a bytes-like object or a real number, not ''_grail_demo.Cplx''", True, True, (1+1j), False), (b''\x01\x00\x03\x00\x05\x00\x02\x00\x04\x00\x06\x00'', bytearray(b''\x01\x00\x03\x00\x05\x00\x02\x00\x04\x00\x06\x00''), ''TypeError: sequence item 0: expected a bytes-like object, _grail_demo.Grid found'', "TypeError: cannot convert ''_grail_demo.Cell'' object to bytes"), (b''\x01\x00\x03\x00\x05\x00\x02\x00\x04\x00\x06\x00'', bytearray(b''\x01\x00\x03\x00\x05\x00\x02\x00\x04\x00\x06\x00''), ''TypeError: sequence item 0: expected a bytes-like object, SubGrid found'', "TypeError: cannot convert ''_grail_demo.Cell'' object to bytes"), (''2.5'', ''[2.5, {"2.5": 2.5}]'', ''2.5'', ''2.5'', False), (''1.25'', ''[1.25, {"1.25": 1.25}]'', ''1.25'', ''1.25'', False), (''Infinity'', ''[Infinity, {"Infinity": Infinity}]'', ''inf'', ''ValueError'', False), (''0.5'', ''[0.5, {"0.5": 0.5}]'', ''0.5'', ''0.5'', False), (''TypeError: Object of type Cplx is not JSON serializable'', ''TypeError: keys must be str, int, float, bool or None, not _grail_demo.Cplx'', ''(1+2j)'', ''TypeError: Object of type Cell is not JSON serializable''), (b''\x01\x02'', bytearray(b''\x01\x02''), "TypeError: cannot convert ''NoIter'' object to bytes", "TypeError: cannot convert ''NoIter'' object to bytearray", ''ValueError: bad'', ''ValueError: bad'')]'

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreAsciiIscasedDigit [
	"ascii_iscased('0') => 0 (digit is not cased)."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'ascii_iscased'
		with: 48.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreAsciiIscasedLowerA [
	"ascii_iscased('a') => 1 (lowercase letter is cased)."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'ascii_iscased'
		with: 97.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreAsciiIscasedUpperA [
	"ascii_iscased('A') => 1 (uppercase letter is cased)."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'ascii_iscased'
		with: 65.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreAsciiTolowerAlreadyLower [
	"ascii_tolower('a'=97) => 97 (already lowercase)."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'ascii_tolower'
		with: 97.
	self assert: result equals: 97.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreAsciiTolowerUpperA [
	"ascii_tolower('A'=65) => 'a'=97."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'ascii_tolower'
		with: 65.
	self assert: result equals: 97.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreGetcodesize [
	"getcodesize() returns sizeof(SRE_CODE), which is 4."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'getcodesize'.
	self assert: result equals: 4.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreUnicodeIscasedDigit [
	"unicode_iscased('0') => 0."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'unicode_iscased'
		with: 48.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreUnicodeIscasedUpperA [
	"unicode_iscased('A') => 1."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'unicode_iscased'
		with: 65.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - SRE' }
CPythonShimTestCase >> testSreUnicodeTolowerUpperA [
	"unicode_tolower('A'=65) => 'a'=97."

	| result |
	result := CPythonShim current
		callModule: '_sre' method: 'unicode_tolower'
		with: 65.
	self assert: result equals: 97.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testStrInteger [
	"test_str on an integer returns its string form."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_str'
		with: 42.
	self assert: result equals: '42'.

]

{ #category : 'Grail-Tests - Object Protocol' }
CPythonShimTestCase >> testStrString [
	"test_str on a string returns the string itself."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_str'
		with: 'hello'.
	self assert: result equals: 'hello'.

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testSubclassingAWheelTypeWithoutBaseTypeIsRefused [
	"A class statement or a type() call whose bases include a wheel's type
	without Py_TPFLAGS_BASETYPE raises CPython's best_base TypeError, naming
	the type's tp_name, wherever it stands among the bases.  A PyO3
	#[pyclass] has the flag only when declared with `subclass', so rpds-py's
	List is refused; Grail built a ShimForeignSubclass over it (#2315).  Box
	has the flag and is still a base.  The expected strings are CPython
	3.14's, from _grail_demo built against it."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def sub(*bases):
    try:
        class S(*bases): pass
        return S.__name__
    except TypeError as e:
        return str(e)
def typ(*bases):
    try:
        return type(''T'', bases, {}).__name__
    except TypeError as e:
        return str(e)
repr((sub(d.Row), sub(d.Pmap), sub(type(d.make_plain())), sub(object, d.Row), sub(d.Box), typ(d.Row), typ(d.Box)))')
		equals: '("type ''_grail_demo.Row'' is not an acceptable base type", "type ''_grail_demo.Pmap'' is not an acceptable base type", "type ''_grail_demo.Plain'' is not an acceptable base type", "type ''_grail_demo.Row'' is not an acceptable base type", ''S'', "type ''_grail_demo.Row'' is not an acceptable base type", ''T'')'

]

{ #category : 'Grail-Tests - Wrapper lifetime' }
CPythonShimTestCase >> testSweepDeferredWhileCallInFlight [
	"While a shim call is in flight (___duringCallDo:), crossing the
	1000-wrap sweep boundary must NOT reap a zero-refcount wrapper --
	server callbacks re-enter wrap: thousands of times during one C
	call, and the in-flight C code still holds raw pointers to such
	wrappers.  The same wrapper (identity) must come back."

	| shim v w result |
	shim := CPythonShim current.
	v := 'defer-probe' copy.
	w := shim wrap: v.
	w int64At: 0 put: 0.
	result := shim ___duringCallDo: [ | probe |
		probe := 'boundary-filler' copy.
		"Cross at least one 1000-wrap sweep boundary while 'in flight'."
		1001 timesRepeat: [shim wrap: probe].
		shim wrap: v].
	self assert: result == w.
	self assert: (w int64At: 0) equals: 1

]

{ #category : 'Grail-Tests - Wrapper lifetime' }
CPythonShimTestCase >> testSweepReapsIdleZeroRefcountWrappers [
	"sweep still reclaims wrappers whose refcount is <= 0 when no call is
	in flight: a re-wrap after the sweep builds a FRESH wrapper.  Only with
	GRAIL_SHIM_DEALLOC=off: while the shim frees C objects, the default, a
	freed container releases its items, and a wrapper's count is not yet
	honest, so the sweep leaves every wrapper alone until
	docs/Shim_Memory.md, Step 3."

	| shim v w w2 |
	shim := CPythonShim current.
	v := 'reap-probe' copy.
	w := shim wrap: v.
	w int64At: 0 put: 0.
	shim sweep.
	w2 := shim wrap: v.
	shim shimFreesCObjects ifTrue: [^ self assert: w == w2].
	self deny: w == w2.
	self assert: (w2 int64At: 0) equals: 1

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testSysFunctionsReadAsFunctions [
	"sys.getrefcount and sys.call_tracing read as the functions they are.  Their
	accessors read a module-dict key nobody had put, so even ``getattr(sys,
	'getrefcount', None)'' raised an uncatchable LookupError -- numpy.testing
	makes that read at import.  getrefcount's value is a refcount in CPython and
	is not compared."

	self assert: (self eval: 'import sys
repr((callable(getattr(sys, ''getrefcount'', None)), isinstance(sys.getrefcount(object()), int), sys.call_tracing(lambda a, b: a + b, (1, 2)), callable(sys.call_tracing)))') equals: '(True, True, 3, True)'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testTheFunctionsPopularWheelsImport [
	"Each C API function shim_wheels.cc has, called from C: results and errors
	are CPython's (tests/python/c_api_wheel_names.py, #4139)."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	importlib @env1:modules removeKey: #'c_api_wheel_names' ifAbsent: [].
	importlib
		loadModuleFromPath: (importlib grailDir, '/tests/python/c_api_wheel_names.py')
		name: 'c_api_wheel_names'.
	self assert: (self eval: 'import c_api_wheel_names as m
repr(m.mismatches())') equals: '[]'

]

{ #category : 'Grail-Tests - Shim Memory' }
CPythonShimTestCase >> testTheShimsSingletonsAndTypesAreImmortal [
	"The shim's singletons and types are immortal, as CPython 3.14's are: a
count whose low 32 bits read as negative is never changed, so it can never
reach _Py_Dealloc.  None, True, False, NotImplemented and Ellipsis were
pinned at 1 << 30 and the types started at 1 (PyType_Ready set 1 even on a
wheel's own static type, which 3.14's headers had made immortal), so a C
extension's increments and decrements moved them.  Harmless while the shim
frees nothing; not once it does (docs/Shim_Memory.md, Step 1).  Values are
CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.capi("immortal_statics"))') equals: '[True, True, True, True, True, True, True, True]'

]

{ #category : 'Grail-Tests - CPython Shim' }
CPythonShimTestCase >> testTheUTF8OfWhatIsNoStrIsAnError [
	"PyUnicode_AsUTF8 and PyUnicode_AsUTF8AndSize of an object that is not a str
	are CPython's TypeError.  They answered an empty string, so numpy took
	datetime_as_string(d, unit=5) for one with no unit."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
def p(v):
    try:
        return d.capi(''as_utf8'', v)
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
class S(str): pass
repr([p(v) for v in ('''', ''day'', ''caf\u00e9'', S(''sub''), 5, None, b''D'', [''D''], str, 1.5)])') equals: '[('''', 0), (''day'', 3), (''café'', 5), (''sub'', 3), ''TypeError: bad argument type for built-in operation'', ''TypeError: bad argument type for built-in operation'', ''TypeError: bad argument type for built-in operation'', ''TypeError: bad argument type for built-in operation'', ''TypeError: bad argument type for built-in operation'', ''TypeError: bad argument type for built-in operation'']'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testThreadStateNamesTheMainInterpreter [
	"PyThreadState_Get and PyInterpreterState_Main were stubs answering NULL; numpy's
	_reload_guard reads ``PyThreadState_Get()->interp''."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr(d.interp_matches())') equals: 'True'

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTpBaseNameBool [
	"Bool's base type is 'int' (bool subclasses int in Python)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tp_base_name'
		with: true.
	self assert: result equals: 'int'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTpBaseNameFloat [
	"Float's base type is 'object'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tp_base_name'
		with: 3.14.
	self assert: result equals: 'object'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTpFlagsDict [
	"Dict type has DICT_SUBCLASS and MAPPING flags."

	| flags |
	flags := CPythonShim current
		callModule: '_shimtest' method: 'test_tp_flags'
		with: (KeyValueDictionary new).
	"Py_TPFLAGS_DICT_SUBCLASS = 1<<29 = 536870912, MAPPING = 1<<6 = 64"
	self assert: (flags bitAnd: 536870912) equals: 536870912.
	self assert: (flags bitAnd: 64) equals: 64.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTpFlagsFloat [
	"Float type has BASETYPE and READY flags set."

	| flags |
	flags := CPythonShim current
		callModule: '_shimtest' method: 'test_tp_flags'
		with: 3.14.
	"Py_TPFLAGS_BASETYPE = 1<<10 = 1024, Py_TPFLAGS_READY = 1<<12 = 4096"
	self assert: (flags bitAnd: 1024) equals: 1024.
	self assert: (flags bitAnd: 4096) equals: 4096.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTpFlagsInt [
	"Int type has LONG_SUBCLASS, BASETYPE, and READY flags."

	| flags |
	flags := CPythonShim current
		callModule: '_shimtest' method: 'test_tp_flags'
		with: 42.
	"Py_TPFLAGS_LONG_SUBCLASS = 1<<24 = 16777216"
	self assert: (flags bitAnd: 16777216) equals: 16777216.
	self assert: (flags bitAnd: 1024) equals: 1024.
	self assert: (flags bitAnd: 4096) equals: 4096.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTpFlagsList [
	"List type has LIST_SUBCLASS, SEQUENCE, BASETYPE, and READY flags."

	| flags |
	flags := CPythonShim current
		callModule: '_shimtest' method: 'test_tp_flags'
		with: (OrderedCollection withAll: { 1 . 2 }).
	"Py_TPFLAGS_LIST_SUBCLASS = 1<<25 = 33554432, SEQUENCE = 1<<5 = 32"
	self assert: (flags bitAnd: 33554432) equals: 33554432.
	self assert: (flags bitAnd: 32) equals: 32.
	self assert: (flags bitAnd: 4096) equals: 4096.

]

{ #category : 'Grail-Tests - Tuple API' }
CPythonShimTestCase >> testTupleGetSlice [
	"PyTuple_GetSlice returns a clamped sub-tuple."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tuple_slice'
		with: { 10 . 20 . 30 } with: 0 with: 2.
	self assert: result asArray equals: #(10 20).

]

{ #category : 'Grail-Tests - Tuple API' }
CPythonShimTestCase >> testTupleRoundtrip [
	"test_tuple_roundtrip(a,b,c) -> b"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tuple_roundtrip'
		with: 10 with: 20 with: 30.
	self assert: result equals: 20.

]

{ #category : 'Grail-Tests - Tuple API' }
CPythonShimTestCase >> testTupleRoundtripStrings [
	"test_tuple_roundtrip works with strings."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tuple_roundtrip'
		with: 'a' with: 'b' with: 'c'.
	self assert: result equals: 'b'.

]

{ #category : 'Grail-Tests - Tuple API' }
CPythonShimTestCase >> testTupleSize [
	"test_tuple_size(n) -> n"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tuple_size'
		with: 5.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - Tuple API' }
CPythonShimTestCase >> testTupleSizeZero [
	"test_tuple_size(0) -> 0"

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_tuple_size'
		with: 0.
	self assert: result equals: 0.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksBytes [
	"test_type_checks on a ByteArray returns bit3 (8)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: #[1 2 3].
	self assert: (result bitAnd: 8) equals: 8.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksDict [
	"test_type_checks on a KeyValueDictionary returns bit5 (32)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: KeyValueDictionary new.
	self assert: (result bitAnd: 32) equals: 32.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksFloat [
	"test_type_checks on a float returns bit0 (1)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: 3.14.
	self assert: (result bitAnd: 1) equals: 1.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksInt [
	"test_type_checks on an integer returns bit1 (2)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: 42.
	self assert: (result bitAnd: 2) equals: 2.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksList [
	"test_type_checks on an OrderedCollection returns bit4 (16)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: (OrderedCollection withAll: { 1 . 2 . 3 }).
	self assert: (result bitAnd: 16) equals: 16.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksString [
	"test_type_checks on a string returns bit2 (4)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: 'hello'.
	self assert: (result bitAnd: 4) equals: 4.

]

{ #category : 'Grail-Tests - Type Checks' }
CPythonShimTestCase >> testTypeChecksTuple [
	"test_type_checks on an Array returns bit6 (64)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_checks'
		with: #(1 2 3).
	self assert: (result bitAnd: 64) equals: 64.

]

{ #category : 'Grail-Tests - Type Creation' }
CPythonShimTestCase >> testTypeGenericNew [
	"PyType_GenericNew allocates a zeroed instance with refcnt 1 and the type set."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_generic_new'.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeIdentityBool [
	"test_type_identity on true returns 3 (PyBool_Type)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_identity'
		with: true.
	self assert: result equals: 3.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeIdentityFloat [
	"test_type_identity on a float returns 1 (PyFloat_Type)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_identity'
		with: 3.14.
	self assert: result equals: 1.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeIdentityInt [
	"test_type_identity on an integer returns 2 (PyLong_Type)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_identity'
		with: 42.
	self assert: result equals: 2.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeIdentityList [
	"test_type_identity on an OrderedCollection returns 6 (PyList_Type)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_identity'
		with: (OrderedCollection withAll: { 1 . 2 }).
	self assert: result equals: 6.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeIdentityNone [
	"test_ob_type on nil (Py_None) returns 'NoneType'."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_ob_type'
		with: nil.
	self assert: result equals: 'NoneType'.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeIdentityString [
	"test_type_identity on a string returns 4 (PyUnicode_Type)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_identity'
		with: 'hello'.
	self assert: result equals: 4.

]

{ #category : 'Grail-Tests - PyTypeObject' }
CPythonShimTestCase >> testTypeReady [
	"PyType_Ready sets READY flag and assigns base type."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_type_ready'.
	self assert: result equals: 2.

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testUnicodeAsUTF8StringEncodes [
	"A stub answering NULL with no error set, which ended numpy's module exec
	with no pending error at all."

	| shim result |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	result := shim callModule: '_shimtest' method: 'test_utf8_string'
		with: (Character codePoint: 233) asString.
	self assert: (result @env1:__repr__) asString equals: 'b''\xc3\xa9'''

]

{ #category : 'Grail-Tests - NumPy Printing' }
CPythonShimTestCase >> testUnicodeCompareAndContainsFromC [
	"PyUnicode_Compare, PyUnicode_Contains and PyUnicode_CompareWithASCIIString were stubs
	answering equal and absent; numpy's dtype naming reached the first."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
repr([d.unicode_compare(a, b) for a, b in [(''abc'', ''abd''), (''abd'', ''abc''), (''ab'', ''ab''), (''ab'', ''abc''), (''h\u00e9llo'', ''\u00e9''), (''a\u20ac'', ''a''), (''xyz'', ''q''), ('''', '''')]])') equals: '[(-1, False, -1), (1, False, 1), (0, True, 0), (-1, False, -1), (-1, True, -1), (1, True, 1), (1, False, 1), (0, True, 0)]'

]

{ #category : 'Grail-Tests - String API' }
CPythonShimTestCase >> testUnicodeConcat [
	"PyUnicode_Concat joins two strings via the server."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_unicode_concat'
		with: 'foo' with: 'bar'.
	self assert: result equals: 'foobar'.

]

{ #category : 'Grail-Tests - NumPy Stage 1' }
CPythonShimTestCase >> testUnicodeFromObjectAcceptsOnlyAStr [

	| shim |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	self assert: (shim callModule: '_shimtest' method: 'test_unicode_from_object'
		with: 'abc') equals: 'abc'.
	self assert: (shim callModule: '_shimtest' method: 'test_unicode_from_object'
		with: 5) equals: 'TypeError'

]

{ #category : 'Grail-Tests - NumPy Test Suite' }
CPythonShimTestCase >> testUnittestCaseHasTheNamesCPythonDefinesThere [
	"unittest.case answers SkipTest, TestCase and the skip decorators, which
	CPython defines there and code imports from there: numpy.testing does
	``from unittest.case import SkipTest'' at module scope, so no numpy test
	module imported.  Values are CPython's."

	self assert: (self eval: 'import unittest, unittest.case
from unittest.case import SkipTest, TestCase, skip, skipIf, skipUnless, expectedFailure
repr((SkipTest is unittest.SkipTest, TestCase is unittest.TestCase, skip is unittest.skip, skipIf is unittest.skipIf, skipUnless is unittest.skipUnless, expectedFailure is unittest.expectedFailure, hasattr(unittest.case, ''no_such_name'')))') equals: '(True, True, True, True, True, True, False)'

]

{ #category : 'Grail-Tests - User Actions' }
CPythonShimTestCase >> testUserActionsNestSixtyFourDeep [
	"GemStone 4.0.0.a8, Grail's floor, lets 64 user actions be in flight at once.  Every
	call into C is one, and C calling back into Grail, which calls C again, puts a second
	in flight.  Up to 4.0.0.a5 the VM allowed two (INT_MAX_USER_ACTION; Kermit 52150), so
	a third -- str() of a numpy dtype, numpy.random, any Python that numpy calls back and
	that reaches C again -- failed with error 2138, seen as 2758 in the callback.

	Each capi('call_no_args', f) below is one user action, and f, called back from C,
	makes the next, so nest(n) puts n in flight.  On a kernel without the change, n = 3
	fails; install.sh refuses such a kernel, and this is what keeps that floor honest.

	The 65th is deliberately not tried.  The VM refuses it cleanly with 2138 on both
	platforms, but under native code (Linux x86_64, CI) Grail's handling of that refusal
	runs away -- a Smalltalk stack overflow (2502) in ./grail, and AlmostOutOfMemory that
	killed the whole shard under SUnit's deeper stack -- where on Darwin arm64 it is a
	clean RuntimeError.  That is a defect of its own; this test is about the limit."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	self assert: (GsFile existsOnServer: soPath)
		description: 'lib/_grail_demo.so is missing; install.sh builds it (make -C src/c/shim dynmods)'.
	self assert: (self eval: 'import _grail_demo as d
def nest(n):
    if n == 0:
        return 0
    return d.capi(''call_no_args'', lambda: nest(n - 1)) + 1
def depth(n):
    try:
        return nest(n)
    except BaseException as e:
        return (n, type(e).__name__, str(e))
repr([depth(n) for n in (1, 3, 64)])')
		equals: '[1, 3, 64]'

]

{ #category : 'Grail-Tests - String API' }
CPythonShimTestCase >> testUtf8AndSize [
	"PyUnicode_AsUTF8AndSize reports the BYTE length (é is 2 bytes)."

	| result |
	result := CPythonShim current
		callModule: '_shimtest' method: 'test_utf8_size'
		with: 'hello'.
	self assert: result equals: 5.

]

{ #category : 'Grail-Tests - CPython Slot Semantics' }
CPythonShimTestCase >> testVarsOfACExtensionAnswersItsFunctions [
	"vars(module)['f'] of a C extension called f and answered its result, and
	vars(module).items() called every function of the module.  Values are
	CPython's."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
import re
def t(f):
    try:
        return f()
    except Exception as e:
        return type(e).__name__ + '': '' + str(e)
v = vars(d)
repr((v[''add''](2, 3), t(lambda: v[''add'']()), v[''add''] is d.add, v.get(''add'').__name__, len(list(v.items())) == len(v), len(list(v.values())) == len(v), dict(v)[''add''](4, 5)))') equals: '(5, ''TypeError: add expected 2 arguments, got 0'', True, ''add'', True, True, 9)'

]

{ #category : 'Grail-Tests - Pydantic Phase 6' }
CPythonShimTestCase >> testVectorcallMethodCallsTheMethod [
	"PyObject_VectorcallMethod was a stub answering NULL with no error set:
	pydantic_core's call of model_post_init surfaced as ``SystemError:
	attempted to fetch exception but none was set''."

	| shim r |
	shim := CPythonShim current.
	shim loadModule: '_shimtest'.
	r := shim callModule: '_shimtest' method: 'test_vectorcall_method'
		with: 'a,b' with: 'split' with: ','.
	self assert: r asArray equals: #('a' 'b')

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testWheelObjectArithmeticUsesItsSlots [
	"Python's operators on a wheel's object are its C slots (ShimForeignObject's dunders,
	shimForeignOp): ``b + 4'' is nb_add, and ``4 + b'' reaches it reflected."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b3 = d.make_box(3)
repr((b3 + 4, 4 + b3, -b3, bool(d.make_box(0))))') equals: '(7, 7, -3, False)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testWheelObjectComparisonsUseItsSlots [
	"tp_richcompare, forward and reflected -- ``3 == b'' and ``3 < b'' ask the box once
	the int declines, as CPython does."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b3 = d.make_box(3)
repr((b3 == 3, b3 != 3, b3 < 4, 3 == b3, b3 == d.make_box(3), 3 < b3, 2 < b3, 3.0 == b3))') equals: '(True, False, True, True, True, False, True, True)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testWheelObjectContainerSlots [
	"mp_length, mp_subscript (negative index included), tp_iter and sq_contains."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
bl = d.make_box([10, 20, 30])
repr((len(bl), bl[1], bl[-1], list(bl), 20 in bl, 99 in bl))') equals: '(3, 20, 30, [10, 20, 30], True, False)'

]

{ #category : 'Grail-Tests - NumPy Stage 3' }
CPythonShimTestCase >> testWheelObjectHashUsesItsSlot [
	"tp_hash, so an equal box finds the dict entry."

	| soPath |
	soPath := importlib grailDir , '/lib/_grail_demo.so'.
	(GsFile existsOnServer: soPath) ifFalse: [^ self skip: 'lib/_grail_demo.so not built'].
	self assert: (self eval: 'import _grail_demo as d
b3 = d.make_box(3)
repr((hash(b3) == hash(3), {b3: ''x''}[d.make_box(3)]))') equals: '(True, ''x'')'

]

{ #category : 'Grail-Tests - Py_None Wrapping' }
CPythonShimTestCase >> testWrapNilAliasesNone [
	"wrap: nil returns the same wrapper as wrap: None — both map to Py_None
	at the bridge layer."

	| shim |
	shim := CPythonShim current.
	self assert: (shim wrap: nil) == (shim wrap: None).

]

{ #category : 'Grail-Tests - Py_None Wrapping' }
CPythonShimTestCase >> testWrapNoneReturnsNoneWrapper [
	"wrap: None returns the cached Py_None CByteArray."

	| shim w1 w2 |
	shim := CPythonShim current.
	w1 := shim wrap: None.
	w2 := shim wrap: None.
	self assert: w1 == w2.
	self assert: w1 class == CByteArray.

]

{ #category : 'Grail-Tests - Session-Local State' }
CPythonShimTestCase >> testWrapperMapSurvivesSingletonReplacement [
	"Replacing the singleton must NOT orphan the wrappers.

	The map is the only strong reference to each wrapper, and a wrapper's
	gcMalloc'd memory dies with its CByteArray -- while long-lived C
	structures hold raw pointers into it for the life of the process
	(_PyObject_New calloc's a PatternObject and _Py_Dealloc is a no-op, so a
	compiled regex never goes away).  When the map lived only on the instance,
	the reset in the test above dropped 106 of 108 wrappers; once a freed block
	was reused, the offset-24 sentinel stopped reading GRAILWP1 and
	is_foreign() called it foreign -- surfacing either as ``a
	ShimForeignObject does not understand #includesKey:'' or, reading tp_name
	off the stale ob_type, as a SIGSEGV in the whole-suite-in-one-session run
	(docs/Shim_Foreign_Proxy_Misattribution.md)."

	| shim1 value wrapper shim2 |
	shim1 := CPythonShim current.
	value := Array with: 17 with: 18.
	wrapper := shim1 wrap: value.
	self assert: (shim1 valueToPyObject at: value otherwise: nil) == wrapper.

	CPythonShim reset.
	shim2 := CPythonShim current.
	self deny: shim1 == shim2
		description: 'reset must actually replace the singleton'.
	self assert: (shim2 valueToPyObject at: value otherwise: nil) == wrapper
		description: 'a new singleton must inherit the session wrapper map'.
	self assert: (shim2 wrap: value) == wrapper
		description: 'wrap: must answer the SAME wrapper, not a fresh one whose '
			, 'predecessor C still points at'

]

{ #category : 'Grail-Tests - Wrapper lifetime' }
CPythonShimTestCase >> testWrapResurrectsZeroRefcountOnCacheHit [
	"A cached wrapper whose refcount the C side dropped to zero must be
	resurrected (refcnt := 1) when handed out again -- otherwise it is
	sweep-bait while in flight and pyobj_oop reads freed memory (the
	GC-geometry-sensitive test_em_dash HostCoreDump)."

	| shim v w w2 |
	shim := CPythonShim current.
	v := 'resurrect-probe' copy.
	w := shim wrap: v.
	self assert: (w int64At: 0) equals: 1.
	w int64At: 0 put: 0.
	w2 := shim wrap: v.
	self assert: w == w2.
	self assert: (w int64At: 0) equals: 1

]
