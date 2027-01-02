Extension { #name : 'functools_singledispatchmethod' }

{ #category : 'Grail-Instance Creation' }
functools_singledispatchmethod class >> ___on: aFunc [

	| inst |
	inst := self ___new___.
	inst @env0:dynamicInstVarAt: #func put: aFunc.
	inst @env0:dynamicInstVarAt: #dispatcher
		put: (functools_singledispatch ___on: aFunc).
	^ inst

]

{ #category : 'Grail-Instance Creation' }
functools_singledispatchmethod class >> ___pyCallValue___: positional kw: kwargs [
	"How a class-body decorator calls the class."

	^ self value: (positional == nil ifTrue: [#()] ifFalse: [positional])
		value: kwargs

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod class >> __doc__ [
	^ 'Single-dispatch generic method descriptor.

Supports wrapping existing descriptors.
'

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod class >> __module__ [
	"``type(meth).__module__'', which is functools and not the module that defined
	the decorated method.  Same class-side pattern functools_partial uses."

	^ 'functools'

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod class >> __name__ [
	"Only this class's own: a Python subclass has its own name."

	^ self == functools_singledispatchmethod
		ifTrue: ['singledispatchmethod']
		ifFalse: [super __name__]

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod class >> __qualname__ [
	^ self == functools_singledispatchmethod
		ifTrue: ['singledispatchmethod']
		ifFalse: [super __qualname__]

]

{ #category : 'Grail-Instance Creation' }
functools_singledispatchmethod class >> value: positional value: keywords [
	"singledispatchmethod(func)."

	^ (self ___allocateInstance___: positional kw: keywords)
		___init__: positional kw: keywords;
		yourself

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> ___classSideOwner___ [
	"NOT CALLED any more: an implementation binds the class the method was read
	through, which __get__ is given, not the class that defined it.  Kept because an
	incremental install cannot remove an env-1 method (rowan/needs-newer-rowan.txt);
	remove it with that."

	^ nil

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> ___dispatchName___ [
	"The decorated method's name, for the arity error: CPython's
	``getattr(self._unbound.func, '__name__', 'singledispatchmethod method')''."

	^ [((self @env0:dynamicInstVarAt: #func) ___pyAttrLoad___: #'__name__') @env0:asString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: 'singledispatchmethod method']

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> ___functionQualname___ [
	"The decorated method's ``Cls.meth'', for the reprs.  An UnboundMethod already
	qualifies itself; a class-side BoundMethod answers the bare selector, so
	qualify it here from the receiver it is bound to -- which for these IS the
	defining class.

	That receiver's __qualname__, not its Smalltalk ``name'': a class defined in
	a function is ``TestSingleDispatch.test_method_repr.<locals>.A'', and
	test_method_repr builds its expected repr out of ``A.__qualname__'' -- so a
	label built from the bare name only agreed while Grail could not see lexical
	nesting on either side of the comparison."

	| fn cls owner |
	fn := self @env0:dynamicInstVarAt: #func.
	"A @classmethod / @staticmethod DESCRIPTOR -- what the class body now hands
	an outer decorator -- forwards __qualname__ to the function it wraps,
	which is already qualified."
	((fn @env0:isKindOf: BoundMethod)
		and: [fn @env0:receiver @env0:isKindOf: Behavior])
		ifFalse: [^ fn @env1:___pyAttrLoad___: #'__qualname__'].
	self ___wrapsClassSideMethod___ ifTrue: [
		cls := fn @env0:receiver.
		owner := [(cls __qualname__) @env0:asString]
			@env0:on: AbstractException
			do: [:ex | ex @env0:return: cls @env0:name @env0:asString].
		^ (owner @env0:, '.' @env0:, fn @env0:selector @env0:asString)
			@env0:asUnicodeString].
	^ fn __qualname__

]

{ #category : 'Grail-Instance Creation' }
functools_singledispatchmethod >> ___init__: positional kw: keywords [
	"CPython's __init__(self, func)."

	| arguments func |
	arguments := TypeError @env0:___argumentsOf___: positional keywords: keywords
		named: #('func') positionalOnly: 0 required: 1 for: 'singledispatchmethod.__init__'.
	func := arguments @env0:at: 1.
	(((builtins @env0:___instance___) callable: func)
		or: [(func ___respondsTo___: #'__get__:_:')
			or: [func ___respondsTo___: #'___get__:kw:']]) ifFalse: [
		TypeError ___signal___: (func __repr__) @env0:asString
			@env0:, ' is not callable or a descriptor'].
	self @env0:dynamicInstVarAt: #func put: func.
	self @env0:dynamicInstVarAt: #dispatcher
		put: (functools_singledispatch ___on: func).
	^ None

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> ___isBoundToItsClass___: anImpl [
	"Is anImpl a wrapper whose function already holds its class?

	For ``@classmethod @contextmanager def m(cls, x)'' under another decorator the
	class body hands over what contextmanager made, a closure over the class-side
	handle, where CPython hands over the classmethod.  It takes the arguments
	alone, and there is nothing left to bind."

	^ ((anImpl isKindOf: ExecBlock) or: [anImpl isKindOf: LruCacheWrapper])
		and: [self ___isClassSideHandle___: anImpl depth: 0]

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> ___isClassSideDescriptor___: anImpl [
	"Is anImpl a @classmethod / @staticmethod descriptor?"

	^ (anImpl isKindOf: PyClassMethod) or: [anImpl isKindOf: PyStaticMethod]

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> ___isClassSideHandle___: fn depth: aDepth [
	"Is fn a class-side handle, possibly behind wrappers?

	``@singledispatchmethod @classmethod @contextmanager def m(cls, arg)'' hands
	this class the contextmanager's factory, not the class-side handle -- so the
	direct test called it a plain method, expected an instance in front of the
	dispatch argument, and raised ``helper requires at least 1 positional
	argument'' for a call that had supplied everything.

	Follow ``__wrapped__'', which is what functools.wraps sets and what CPython's
	own contextmanager leaves behind.  Bounded depth, so a wrapper that somehow
	points at itself cannot spin."

	| wrapped |
	fn == nil ifTrue: [^ false].
	aDepth @env0:> 4 ifTrue: [^ false].
	((fn isKindOf: BoundMethod) and: [fn @env0:receiver isKindOf: Behavior])
		ifTrue: [^ true].
	"A @classmethod / @staticmethod DESCRIPTOR is class-side by definition, and a
	decorator that returns one puts it here directly rather than behind a
	__wrapped__ hop (``@singledispatchmethod @classmethod_friendly_decorator
	@classmethod def m'')."
	(self ___isClassSideDescriptor___: fn) ifTrue: [^ true].
	"A closure's attributes are read from their table: most have no
	``__wrapped__'', and a miss through the attribute protocol costs an
	AttributeError on every call."
	wrapped := (fn isKindOf: ExecBlock)
		ifTrue: [(ExecBlock @env0:___pyAttrsClass___) @env0:at: fn attr: '__wrapped__']
		ifFalse: [[fn @env1:___pyAttrLoad___: #'__wrapped__']
			@env0:on: AbstractException
			do: [:ex | ex @env0:return: nil]].
	(wrapped == nil or: [wrapped == fn]) ifTrue: [^ false].
	^ self ___isClassSideHandle___: wrapped depth: aDepth @env0:+ 1

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> ___isFunction___: anImpl [
	"Does anImpl bind an instance as its first argument, and stay as it is when
	read through a class -- CPython's function.__get__?  A BoundMethod on a module
	is a module-level def.  One of Grail's own module functions counts, though
	CPython may have written it in C, with no __get__ to bind it: there the call
	is an AttributeError."

	| receiver |
	(anImpl isKindOf: UnboundMethod) ifTrue: [^ true].
	(anImpl isKindOf: BoundMethod) ifTrue: [
		receiver := anImpl @env0:receiver.
		^ receiver == nil or: [receiver isKindOf: module]].
	^ self ___isDescriptorCallable___: anImpl

]

{ #category : 'Grail-Instance Creation' }
functools_singledispatchmethod >> ___new__: positional kw: keywords [
	"object's: __init__ is what reads the arguments.  self is the class."

	^ self @env0:new

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> ___pyBindsSelf___ [
	"Marker read by object >> ___isDescriptorCallable___:.  False: a read goes
	through __get__, which answers a functools_singledispatchmethod_get for
	``A.m'' and for ``a.m'', and that object binds the implementation it chooses."

	^ false

]

{ #category : 'Grail-Callable' }
functools_singledispatchmethod >> ___pyCallValue___: positional kw: kwargs [
	<grailProtocolRefusal>
	"The descriptor itself is not callable: ``A.__dict__['m'](a, 1)'' is a
	TypeError in CPython.  Calls reach functools_singledispatchmethod_get."

	^ super ___pyCallValue___: positional kw: kwargs

]

{ #category : 'Grail-Representation' }
functools_singledispatchmethod >> ___reprLabel___ [
	"``__qualname__'', else ``__name__'', else ``?'' -- the name CPython's
	singledispatchmethod repr uses for the wrapped callable.

	Both names are read through the Python ATTRIBUTE PROTOCOL rather than
	sent as messages.  A direct send only finds a compiled method, which is
	what an ExecBlock has, so it worked for an ordinary def and silently
	fell through to ``?'' for any other callable -- including the one the
	fallback exists for, an instance of a class that assigns ``__name__''
	in its body:

		class CallableWithName:
			__name__ = 'NOQUALNAME'
			def __call__(self, *args): pass

	That name lives in the class dictionary, reachable via ___pyAttrLoad___:
	and not by ``aReceiver __name__''."

	| func label |
	func := self @env0:dynamicInstVarAt: #func.
	"Not the wrapped callable's own __qualname__: this qualifies a
	class-side BoundMethod as ``Cls.meth'' from the receiver it is bound to,
	which is what the @classmethod / @staticmethod cases depend on."
	label := [self ___functionQualname___ @env0:asString]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: nil].
	label @env0:isNil ifTrue: [
		label := [(func @env1:___pyAttrLoad___: #'__name__') @env0:asString]
			@env0:on: AbstractException
			do: [:ex | ex @env0:return: '?']].
	^ label

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> ___wrapsClassSideMethod___ [
	"Is the decorated method a @classmethod / @staticmethod rather than a
	plain instance method?

	Grail compiles those onto the metaclass, and the class-body decorator
	hands this class a BoundMethod on the CLASS for them (see FunctionDefAst >>
	___decoratorBaseIsClassSide___) against an UnboundMethod for a plain
	method.  That is the same distinction CPython draws -- there the wrapped
	object is a classmethod/staticmethod descriptor instead of a plain
	function -- so the handle's kind is the honest signal, not a flag threaded
	down from the parser.

	The receiver must be a CLASS: a BoundMethod on a MODULE is a plain
	top-level function (``singledispatchmethod(some_function)''), which binds
	an instance like any other function would."

	| fn |
	fn := self @env0:dynamicInstVarAt: #func.
	^ self ___isClassSideHandle___: fn depth: 0

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __annotations__ [
	"See __name__."

	^ AttributeError @env0:___signalMissing___: '__annotations__' on: self

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __doc__ [
	"See __name__."

	^ self @env0:class __doc__

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __get__: obj [

	^ self __get__: obj _: None

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __get__: obj _: cls [
	"Python's descriptor read.  Both of Grail's hooks land here now:
	object >> ___classDescriptorGet___: passes (None, cls) for ``A.m'' and
	___descriptorGet___: passes (instance, class) for ``a.m''.  Answering a
	distinct object for each is what makes the three CPython access paths
	three different things -- the descriptor, the unbound read and the bound
	read -- which is the whole subject of test_method_repr."

	^ functools_singledispatchmethod_get ___on: self obj: obj cls: cls

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __isabstractmethod__ [
	"CPython: ``getattr(self.func, '__isabstractmethod__', False)'' -- so an
	abstract method stays abstract through the decorator and ABCMeta still
	refuses to instantiate the class."

	^ [((self @env0:dynamicInstVarAt: #func)
		___pyAttrLoad___: #'__isabstractmethod__') == true]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: false]

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __module__ [
	"See __name__."

	^ 'functools'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __name__ [
	"The descriptor is an object of its own, with no name: CPython's copies nothing
	from the method it decorates, so ``A.__dict__['m'].__doc__'' is this class's
	docstring.  It is what a READ answers, functools_singledispatchmethod_get,
	that reports the method's name, doc, module and annotations.

	Refused by a method because an incremental install cannot remove one
	(rowan/needs-newer-rowan.txt)."

	^ AttributeError @env0:___signalMissing___: '__name__' on: self

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod >> __qualname__ [
	"See __name__."

	^ AttributeError @env0:___signalMissing___: '__qualname__' on: self

]

{ #category : 'Grail-Representation' }
functools_singledispatchmethod >> __repr__ [
	"CPython: ``<single dispatch method descriptor Cls.meth>'', naming the
	wrapped callable by __qualname__, then __name__, then ``?'' when it
	carries neither."

	^ ('<single dispatch method descriptor ' @env0:, self ___reprLabel___ @env0:, '>')
		@env0:asUnicodeString

]

{ #category : 'Grail-Descriptor' }
functools_singledispatchmethod >> __set_name__: owner _: aName [
	"Does nothing, as CPython's descriptor has no __set_name__.  It recorded the
	owner for ___classSideOwner___, and a subclass overwrote it, so once ``class
	B(A)'' existed ``A.cm(1)'' called the classmethod with B.  Kept because an
	incremental install cannot remove an env-1 method (rowan/needs-newer-rowan.txt);
	remove it with that."

	^ None

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> _register: positional kw: kwargs [
	"``register(cls, method=None)'' -- the second parameter is ``func'' on the
	function singledispatch makes, so the keyword is bound here."

	| arguments |
	arguments := TypeError @env0:___argumentsOf___: positional keywords: kwargs
		named: #('cls' 'method') positionalOnly: 0 required: 1 for: 'register'.
	^ self register: (arguments @env0:at: 1)
		_: ((arguments @env0:at: 2) @env0:ifNil: [None])

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> dispatcher [
	^ self @env0:dynamicInstVarAt: #dispatcher

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> register: clsOrFunc [
	"``@t.register(int)'' and the annotation form ``@t.register'' -- both
	delegate to the underlying generic function, which owns the registry."

	^ (self @env0:dynamicInstVarAt: #dispatcher) register: clsOrFunc

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod >> register: cls _: aFunc [
	"``t.register(cls, impl)'' direct form."

	^ (self @env0:dynamicInstVarAt: #dispatcher) register: cls _: aFunc

]

{ #category : 'Grail-Callable' }
functools_singledispatchmethod >> value: positional value: kwargs [
	<grailProtocolRefusal>
	"See ___pyCallValue___:kw:."

	^ super value: positional value: kwargs

]
