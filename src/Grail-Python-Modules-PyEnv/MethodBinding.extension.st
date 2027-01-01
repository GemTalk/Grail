Extension { #name : 'MethodBinding' }

{ #category : 'Grail-Comparison' }
MethodBinding class >> ___callable: aCallable equals: another [
	"Do two bound methods wrap the same function?  CPython asks
	``a.__func__ == b.__func__''.  Grail's functions here are its own
	callables, whose equality is by value (an UnboundMethod by owning class
	and selector, a BoundMethod by receiver and selector), so only those are
	compared by value.  Anything else (a partial, a callable object) is
	compared by identity, so no user __eq__ runs inside a method comparison."

	aCallable == another ifTrue: [^ true].
	((aCallable isKindOf: UnboundMethod)
		or: [(aCallable isKindOf: BoundMethod)
		or: [aCallable isKindOf: MethodBinding]]) ifFalse: [^ false].
	^ (aCallable __eq__: another) == true

]

{ #category : 'Grail-Reflection' }
MethodBinding class >> __module__ [
	"``type(a.meth).__module__''.  CPython's bound-method type is
	``builtins.method'', so 'builtins' is the honest answer for Grail's generic
	binding.

	Class-side because the instance-side __module__ below forwards to the wrapped
	callable: reading __module__ on the CLASS found that instance method and
	wrapped it as an UnboundMethod, so ``type(a.meth).__module__'' answered a
	callable rather than any module name."

	^ 'builtins'

]

{ #category : 'Grail-Reflection' }
MethodBinding class >> __qualname__ [
	^ 'method'

]

{ #category : 'Grail-Instance Creation' }
MethodBinding class >> instance: anInstance callable: aCallable [
	"Create a MethodBinding that prepends ``anInstance'' to its
	positional arguments and forwards to ``aCallable''.  ``aCallable''
	is typically a BoundMethod (from a top-level def) or an ExecBlock
	(from a lambda or nested def closure)."

	| inst |
	inst := self @env0:new.
	inst @env0:_setInstance: anInstance callable: aCallable.
	^ inst

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> ___boundMeta___: aName [
	"Read aName off the bound callable through the Python attribute protocol,
	raising AttributeError when it has none -- the same answer an unbound read
	would give, so both access paths agree."

	^ (self @env0:callable) @env1:___pyAttrLoad___: aName

]

{ #category : 'Grail-Python protocol' }
MethodBinding >> ___call__: positional kw: keywords [
	"``f.__call__(*args, **kw)'' for every arity but one, and with keywords:
	the call itself, as __call__: is."

	^ self ___pyCallValue___: positional kw: keywords

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> ___lacksDescriptorGet___ [
	"True when CPython's object for this binding has no __get__: a binding of a
	built-in type's method, which is a method-wrapper or a
	builtin_function_or_method (___nativeTypeName___, #3105).  A bound method
	has one, which answers the method itself (__get__:_:).

	___pyAttrLoad___: refuses the attribute, __dir__ leaves it out, and enum
	takes the value for a member, as BoundMethod >> ___lacksDescriptorGet___
	has them do for its own builtins."

	^ self @env0:___nativeTypeName___ @env0:notNil

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> ___pyAttrLoad___: aSym [
	"No ``__get__'' for a binding whose CPython type has none
	(___lacksDescriptorGet___): ``hasattr(int.__add__.__get__(1), '__get__')''
	is False in CPython.  The Smalltalk descriptor paths that ask
	___respondsTo___: #'__get__:_:' still find the method, which answers the
	binding itself, the value they would hand back for a value without one.

	Nor ``__func__'': that is a method's.  And what such a binding does not have
	is its own type's miss, not the wrapped descriptor's (#2617)."

	| kind |

	kind := self @env0:___nativeTypeName___.
	kind == nil ifTrue: [^ super ___pyAttrLoad___: aSym].
	(#('__get__' '__func__') @env0:includes: aSym @env0:asString) ifFalse: [
		^ [super ___pyAttrLoad___: aSym]
			@env0:on: AttributeError do: [:ex |
				ex @env0:return: (self ___signalMissing___: aSym of: kind)]].
	^ self ___signalMissing___: aSym of: kind

]

{ #category : 'Grail-Callable' }
MethodBinding >> ___pyCallValue___: positional kw: kwargs [
	"Forward the Python ``f(args, **kw)'' call site to the
	descriptor-bound dispatch."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> ___refuseStore___: name [
	| sym kind |
	sym := name @env0:asSymbol.
	sym == #'__class__' ifTrue: [
		^ TypeError ___signal___:
			'__class__ assignment only supported for mutable types or ModuleType subclasses'].
	kind := self @env0:___nativeTypeName___.
	kind == nil ifFalse: [^ BoundMethod @env0:___refuseAttribute___: name of: kind].
	((BoundMethod @env0:___methodDescriptorNames___) @env0:includes: sym) ifTrue: [
		^ BoundMethod @env0:___signalUnwritable___: name].
	^ AttributeError ___signal___:
		('''method'' object has no attribute ''' @env0:, name @env0:asString
			@env0:, ''' and no __dict__ for setting new attributes')

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> ___signalMissing___: aSym of: aTypeName [
	^ AttributeError @env0:___signalAttr___: aSym @env0:asSymbol on: self
		message: '''' @env0:, aTypeName @env0:, ''' object has no attribute '''
			@env0:, aSym @env0:asString @env0:, ''''

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __annotations__ [
	^ self ___boundMeta___: #'__annotations__'

]

{ #category : 'Grail-Callable' }
MethodBinding >> __call__: anArgument [
	"``m.__call__(x)'' is ``m(x)'' -- see ExecBlock >> __call__:."

	^ self ___pyCallValue___: { anArgument } kw: nil

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __class__ [
	"``type(m)'' is types.MethodType, as __repr__ above already says and as
	BoundMethod >> __class__ answers for its own bound methods: CPython has one
	method type.  It answered the Smalltalk class, so ``type(B.f.__get__(b))''
	read <class 'MethodBinding'>, and so did ``object.__setattr__.__get__(o)''
	once that bound through here (#1418).

	Not for a built-in type's method, which CPython binds to a method-wrapper
	or a builtin_function_or_method (___nativeTypeName___):
	``int.__add__.__get__(1)'' was a method, so inspect.ismethod answered True
	and pydoc titled it one."

	^ (BoundMethod ___callableTypeNamed___:
		(self @env0:___nativeTypeName___ ifNil: ['method']))
			ifNil: [self @env0:class]

]

{ #category : 'Grail-Reflection' }
MethodBinding >> __defaults__ [
	"The callable's -- binding a first argument does not change which trailing
	parameters have defaults."

	^ [callable @env1:___pyAttrLoad___: #'__defaults__']
		@env0:on: AbstractException do: [:e | e @env0:return: ExecBlock @env0:___pyNone___]

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __delattr__: name [
	"Refused as a store is: see __setattr__:_:."

	name @env0:asSymbol == #'__class__' ifTrue: [
		^ TypeError ___signal___: 'can''t delete __class__ attribute'].
	^ self ___refuseStore___: name

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __dir__ [
	"Object's listing, less ``__get__'' for a binding whose CPython type has
	none (___lacksDescriptorGet___)."

	| names |
	names := super __dir__.
	self ___lacksDescriptorGet___ ifFalse: [^ names].
	^ names @env0:reject: [:n |
		(n @env0:isKindOf: CharacterCollection)
			@env0:and: [n @env0:asString @env0:= '__get__']]

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __doc__ [
	"The wrapped callable's docstring.  Without this the read fell through to
	Object's own __doc__ and a bound method claimed to be documented as ``The
	base class of the class hierarchy...''."

	^ self ___boundMeta___: #'__doc__'

]

{ #category : 'Grail-Comparison' }
MethodBinding >> __eq__: other [
	"CPython's method equality (#3122): two methods are equal when they are
	bound to the same object and wrap the same function, so
	``C.m.__get__(c) == c.m'', ``C.m.__get__(c) == C.m.__get__(c)'' and
	``int.__add__.__get__(1) == (1).__add__'' are all True.  This class
	defined no __eq__, so a binding was equal only to itself.  A copy of one,
	which reads the attribute again, was then not equal to the original.

	A BoundMethod is Grail's other spelling of a bound method, the one an
	attribute read answers.  It is compared by its receiver and its
	__func__, which is the UnboundMethod Grail has for the function, just as
	``Cls.method'' is."

	(other isKindOf: MethodBinding) ifTrue: [
		^ instance == (other @env0:instance)
			and: [MethodBinding ___callable: callable equals: (other @env0:callable)]].
	(other isKindOf: BoundMethod) ifTrue: [
		^ instance == (other @env0:receiver)
			and: [MethodBinding ___callable: callable equals: other __func__]].
	"super().m is a bound method too, and knows what it stands for."
	(other isKindOf: SuperBoundMethod) ifTrue: [^ other __eq__: self].
	^ NotImplemented

]

{ #category : 'Grail-Reflection' }
MethodBinding >> __func__ [
	"The underlying callable, the companion of __self__ on a bound method."

	^ callable

]

{ #category : 'Grail-Descriptor Protocol' }
MethodBinding >> __get__: obj [
	"One-argument form of the descriptor protocol."

	^ self __get__: obj _: None

]

{ #category : 'Grail-Descriptor Protocol' }
MethodBinding >> __get__: obj _: objtype [
	"A bound method is bound already: CPython's method.__get__ answers it
	unchanged, whatever it is asked to bind (Objects/classobject.c,
	method_descr_get), so ``C.m.__get__(c).__get__(e)()'' runs on c.  Without
	its own __get__ the binding forwarded the read to its function's, which
	bound e (#3160).

	The slot wrapper refuses only ``__get__(None, None)'', with CPython's
	message (Objects/typeobject.c, wrap_descr_get)."

	(obj == None and: [objtype == None]) ifTrue: [
		^ TypeError ___signal___: '__get__(None, None) is invalid'].
	^ self

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __getattr__: aName [
	"Forward any attribute the binding itself does not define to the wrapped
	callable.  A bound method in CPython exposes the underlying function's
	attributes, and code relies on it: an lru_cache-wrapped METHOD reached
	through an instance answers ``a.f.cache_info()'' / ``cache_clear()'' --
	django.utils.functional does the latter -- and those live on the wrapper,
	not on the binding.

	Raises AttributeError when the callable has none either, so a genuine typo
	still reports as one.

	``__get__'' never reaches here: the binding has its own (__get__:_:), and
	refuses it where CPython's type has none (___pyAttrLoad___:).  Forwarded,
	it answered the callable's, which bound again (#3160)."

	^ (self @env0:callable) @env1:___pyAttrLoad___: aName @env0:asString @env0:asSymbol

]

{ #category : 'Grail-Comparison' }
MethodBinding >> __hash__ [
	"Consistent with __eq__, including against a BoundMethod.  BoundMethod >>
	__hash__ is the receiver's identity hash combined with the selector's
	hash, and a binding equal to one wraps an UnboundMethod with that same
	selector, so the two combine the same parts.  Any other callable
	contributes its own hash if Grail compares it by value, and its identity
	otherwise."

	| part |
	part := (callable isKindOf: UnboundMethod)
		ifTrue: [callable @env0:selector @env0:hash]
		ifFalse: [((callable isKindOf: BoundMethod) or: [callable isKindOf: MethodBinding])
			ifTrue: [callable __hash__]
			ifFalse: [callable @env0:identityHash]].
	^ (instance @env0:identityHash) @env0:bitXor: part

]

{ #category : 'Grail-Reflection' }
MethodBinding >> __kwdefaults__ [
	^ [callable @env1:___pyAttrLoad___: #'__kwdefaults__']
		@env0:on: AbstractException do: [:e | e @env0:return: ExecBlock @env0:___pyNone___]

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __module__ [
	"The callable's -- except for a built-in type's method, which follows the
	type CPython binds it to (___nativeTypeName___): a method-wrapper has no
	__module__, and a builtin_function_or_method bound to an object answers
	None.  ``int.__add__.__get__(1).__module__'' answered 'builtins', and pydoc
	titled it ``... in module builtins''."

	| kind |
	kind := self @env0:___nativeTypeName___.
	kind @env0:= 'method-wrapper' ifTrue: [
		^ AttributeError @env0:___signalMissing___: '__module__' on: self].
	kind @env0:= 'builtin_function_or_method' ifTrue: [^ None].
	^ self ___boundMeta___: #'__module__'

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __name__ [
	^ self ___boundMeta___: #'__name__'

]

{ #category : 'Grail-Comparison' }
MethodBinding >> __ne__: other [
	| same |
	same := self __eq__: other.
	^ same == NotImplemented ifTrue: [same] ifFalse: [same @env0:not]

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __qualname__ [
	"A built-in type's method bound by its descriptor is qualified as CPython's
	builtin method is (meth_get__qualname__): by the class it is bound to, or by
	the type of the instance -- ``vars(dict)['fromkeys'].__get__(None, dict)''
	is ``dict.fromkeys'', where the method's own qualname named the Smalltalk
	``KeyValueDictionary class''."

	(self @env0:___nativeTypeName___ @env0:= 'builtin_function_or_method') ifTrue: [ | owner |
		owner := instance @env0:isBehavior
			ifTrue: [instance]
			ifFalse: [builtins @env1:instance @env1:type: instance].
		^ ((owner @env1:__qualname__) @env0:asString @env0:, '.'
			@env0:, self __name__ @env0:asString) @env0:asUnicodeString].
	^ self ___boundMeta___: #'__qualname__'

]

{ #category : 'Grail-Serialization' }
MethodBinding >> __reduce__ [
	"CPython's reduction for a bound method and a bound builtin alike
	(#3093): ``(getattr, (__self__, __name__))'', as BoundMethod >>
	__reduce__ answers.  ``int.__add__.__get__(1).__reduce__()'' is
	``(getattr, (1, '__add__'))'', and a function read through its
	descriptor, ``C.m.__get__(c)'', is ``(getattr, (c, 'm'))''.

	A callable with no __name__ (a partial bound by its __get__) answers
	NotImplemented, as before, where CPython's method.__reduce__ raises
	AttributeError."

	| name |
	name := [self __name__] @env0:on: AbstractException do: [:ex | ex @env0:return: nil].
	(name @env0:isKindOf: CharacterCollection) ifFalse: [^ NotImplemented].
	^ BoundMethod ___getattrReductionOf___: instance name: name

]

{ #category : 'Grail-Printing' }
MethodBinding >> __repr__ [
	"A callable ASSIGNED into a class body and then read off an instance --
	``repr_str = repr_string'' -- which Grail binds through this class rather
	than through BoundMethod.  CPython does not distinguish the two: both are
	type ``method'' and both print the bound-method form, so this prints it too.

	The instance''''s repr propagates if it raises, as BoundMethod''''s does and
	as CPython does.  The NAME reads do not: a callable with neither name is
	CPython''''s ``?''.  ``classmethod(1).__get__(1)'' binds an int, and its repr
	raised out of the __name__ fallback -- CPython''''s assertRaises takes str()
	of the callable it is handed (test_descr test_classmethods).

	A built-in type's method bound here prints as CPython's native forms,
	``<method-wrapper '__add__' of int object at 0x...>'' and ``<built-in method
	join of str object at 0x...>'', as its type says (__class__ above)."

	| q kind |
	kind := self @env0:___nativeTypeName___.
	kind @env0:isNil ifFalse: [
		^ BoundMethod ___nativeMethodRepr___: kind name: self __name__ receiver: instance].
	q := [(self __qualname__) @env0:asString]
		@env0:on: AbstractException do: [:ex |
			ex @env0:return: ([(self __name__) @env0:asString]
				@env0:on: AbstractException do: [:ex2 | ex2 @env0:return: '?'])].
	^ ('<bound method ' @env0:, q @env0:, ' of ' @env0:,
		(instance @env1:__repr__) @env0:asString
		@env0:, '>') @env0:asUnicodeString

]

{ #category : 'Grail-Reflection' }
MethodBinding >> __self__ [
	"Python's bound-method ``m.__self__'' -- the receiver this binding
	prepends.  A MethodBinding exists only where something WAS bound, so
	answering it is unconditional; the unbound cases never produce one.
	functools.partialmethod is the discriminator that makes that true: over a
	@staticmethod its __get__ answers the partialmethod itself rather than a
	binding, so ``A.static'' and ``a.static'' still have no __self__, and a
	plain partialmethod read off the CLASS is likewise handed back raw."

	^ instance

]

{ #category : 'Grail-Attribute Access' }
MethodBinding >> __setattr__: name _: value [
	"A bound method has no __dict__, so a store is an AttributeError, and so it
	is for a builtin's: see BoundMethod >> __setattr__:_:, whose messages these
	are.  ``C.m.__get__(c).x = 1'' was kept in the binding, which nobody reads
	twice, and lost (#2617)."

	^ self ___refuseStore___: name

]

{ #category : 'Grail-Reflection' }
MethodBinding >> __signature_spec__ [
	"The callable's def-time parameter spec WITHOUT its first positional
	parameter -- the one this binding supplies.  CPython's signature() of a
	bound method drops it; this forwarded the function's spec whole, so a
	classmethod bound through ``classmethod.__get__'' read as ``(cls, v)''
	rather than ``(v)''.  pydantic picks a validator's calling convention by
	counting those parameters, and so called every classmethod field
	validator with an extra info argument.

	A leading *args is not dropped: it absorbs the binding, as in CPython."

	| spec first |
	spec := [callable @env1:___pyAttrLoad___: #'__signature_spec__']
		@env0:on: AbstractException do: [:e | e @env0:return: nil].
	(spec == nil or: [spec == None or: [spec @env0:isEmpty]])
		ifTrue: [^ ExecBlock @env0:___pyNone___].
	first := spec @env0:at: 1.
	(((first @env0:at: 2) @env0:= 0) or: [(first @env0:at: 2) @env0:= 1])
		ifFalse: [^ spec].
	^ spec @env0:copyFrom: 2 to: spec @env0:size

]

{ #category : 'Grail-Calling' }
MethodBinding >> value: positional value: kwargs [
	"Prepend the bound instance to ``positional'' and forward the call
	to the underlying callable.  Mirrors CPython''s bound-method
	semantics: ``f = cls.method; f(c, x)'' is the same as
	``c.method(x)'' — the wrapper handles the latter by inserting c."

	| newPositional |
	newPositional := { instance } @env0:, positional.
	^ callable ___pyCallValue___: newPositional kw: kwargs

]
