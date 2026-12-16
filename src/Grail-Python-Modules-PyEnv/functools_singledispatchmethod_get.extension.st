Extension { #name : 'functools_singledispatchmethod_get' }

{ #category : 'Grail-Instance Creation' }
functools_singledispatchmethod_get class >> ___on: aDescriptor obj: anObj cls: aCls [
	"Made on every read of the method, so it holds only what the call needs.  The
	metadata is read from the wrapped callable when asked for, as CPython does
	``to speed up creation'': copying it here was most of the cost of a call."

	| inst |
	inst := self ___new___.
	inst @env0:dynamicInstVarAt: #unbound put: aDescriptor.
	inst @env0:dynamicInstVarAt: #obj put: anObj.
	inst @env0:dynamicInstVarAt: #cls put: aCls.
	^ inst

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod_get class >> __module__ [
	"``type(a.m).__module__'' must be 'functools' -- asserted by
	test_method_wrapping_attributes for all six access paths.  A generic
	MethodBinding used to serve the bound plain-method case and reported
	'builtins'."

	^ 'functools'

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod_get class >> __name__ [
	^ '_singledispatchmethod_get'

]

{ #category : 'Grail-Reflection' }
functools_singledispatchmethod_get class >> __qualname__ [
	^ '_singledispatchmethod_get'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> ___boundInstance___ [
	"The instance this was read through, or nil/None for a class read."

	| obj |
	obj := self @env0:dynamicInstVarAt: #obj.
	^ (obj == nil or: [obj == None]) ifTrue: [nil] ifFalse: [obj]

]

{ #category : 'Grail-Python protocol' }
functools_singledispatchmethod_get >> ___call__: positional kw: kwargs [
	"``o.m.__call__(x)'' is ``o.m(x)'' -- see UnboundMethod >>
	___call__:kw:."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> ___forwardAttr___: aSym [
	"CPython's ``getattr(self._unbound.func, name)'', so a callable without the
	attribute raises its own AttributeError.

	Through the attribute protocol rather than by sending the descriptor's own
	__name__ / __qualname__ accessors: those send __name__ DIRECTLY to what they
	wrap, which is an uncatchable env-1 MessageNotUnderstood for a callable that
	has none (test_method_repr wraps one)."

	^ (self ___unbound___ @env0:dynamicInstVarAt: #func) ___pyAttrLoad___: aSym

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> ___forwardAttr___: aSym otherwise: aValue [
	"getattr(self._unbound.func, name, aValue)."

	^ [self ___forwardAttr___: aSym]
		@env0:on: AttributeError
		do: [:ex | ex @env0:return: aValue]

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod_get >> ___pyCallValue___: positional kw: kwargs [
	"CPython's

	    self._dispatch(args[0].__class__).__get__(self._obj, self._cls)(*args, **kwargs)

	The first argument the CALLER passed chooses, whichever way the method was
	read: ``A.m(a, x)'' dispatches on a.  Then the chosen implementation binds
	itself, so each kind gets what it would as a method of the class: a function
	the instance, if there is one; a classmethod the class the method was read
	through; a staticmethod nothing.  This used to decide both from the DEFAULT
	implementation: ``A.m(a, x)'' chose by x, and a staticmethod registered on an
	ordinary method was passed self.

	A function is called with the instance in front, which is what binding it and
	calling the result would do."

	| unbound impl obj bound |
	unbound := self ___unbound___.
	positional @env0:size @env0:= 0 ifTrue: [
		TypeError ___signal___: (unbound ___dispatchName___)
			@env0:, ' requires at least 1 positional argument'].
	impl := (unbound dispatcher) ___dispatchFor___: (positional @env0:at: 1).
	(unbound ___isBoundToItsClass___: impl)
		ifTrue: [^ impl ___pyCallValue___: positional kw: kwargs].
	obj := self ___boundInstance___.
	(unbound ___isFunction___: impl) ifTrue: [
		^ impl
			___pyCallValue___: (obj == nil
				ifTrue: [positional]
				ifFalse: [(Array @env0:with: obj) @env0:, positional])
			kw: kwargs].
	bound := (impl ___pyAttrLoad___: #'__get__') ___pyCallValue___: {
			obj == nil ifTrue: [None] ifFalse: [obj].
			self ___readThroughClass___ }
		kw: nil.
	^ bound ___pyCallValue___: positional kw: kwargs

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> ___readThroughClass___ [
	"The class __get__ was given, or None."

	^ (self @env0:dynamicInstVarAt: #cls) @env0:ifNil: [None]

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> ___unbound___ [
	"The singledispatchmethod descriptor this was read from."

	^ self @env0:dynamicInstVarAt: #unbound

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> ___wrappedCallable___ [
	"What CPython exposes as __wrapped__, and what inspect.signature follows to
	report the real parameter list.

	There it is the plain FUNCTION -- so the signature includes ``self'', and
	test_method_signatures asserts exactly that for both the class and the
	instance read.  Grail's closest analogue is the UNBOUND handle: the
	class-body decorator hands the descriptor a BoundMethod, whose spec is
	bound-shaped and therefore missing the receiver.  Answer the interned
	UnboundMethod for the same method instead, which reports the whole
	parameter list."

	| fn cls |
	fn := self ___unbound___ @env0:dynamicInstVarAt: #func.
	(fn @env0:isKindOf: BoundMethod) ifTrue: [
		cls := fn @env0:receiver.
		(cls @env0:isKindOf: Behavior) ifFalse: [cls := fn @env0:definingClass].
		(cls @env0:isKindOf: Behavior) ifTrue: [
			^ UnboundMethod definingClass: cls selector: fn @env0:selector]].
	^ fn

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __annotations__ [
	"Sent, because the method resolves them through the wrapper chain; the
	attribute protocol answers a dict missing the parameters.  A callable with no
	such method falls back to the protocol's refusal."

	^ [(self ___unbound___ @env0:dynamicInstVarAt: #func) __annotations__]
		@env0:on: AbstractException
		do: [:ex | ex @env0:return: (self ___forwardAttr___: #'__annotations__')]

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __call_signature__ [
	"What inspect.signature reports when it does not follow __wrapped__: CPython
	reads it from ``def __call__(self, /, *args, **kwargs)''."

	^ '(*args, **kwargs)'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __doc__ [

	^ self ___forwardAttr___: #'__doc__' otherwise: None

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __isabstractmethod__ [

	^ self ___forwardAttr___: #'__isabstractmethod__'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __module__ [
	"The class's own when the callable has none, as CPython leaves it."

	^ self ___forwardAttr___: #'__module__' otherwise: 'functools'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __name__ [

	^ self ___forwardAttr___: #'__name__'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __qualname__ [

	^ self ___forwardAttr___: #'__qualname__'

]

{ #category : 'Grail-Representation' }
functools_singledispatchmethod_get >> __repr__ [
	"Two of CPython's three forms live here, and test_method_repr asserts
	each verbatim: an unbound read is ``<single dispatch method NAME>'' and a
	bound read ``<bound single dispatch method NAME of OBJ>''.  The third,
	``<single dispatch method descriptor NAME>'', belongs to the descriptor
	itself (below)."

	| obj label |
	label := self ___unbound___ ___reprLabel___.
	obj := self ___boundInstance___.
	^ (obj == nil
		ifTrue: ['<single dispatch method ' @env0:, label @env0:, '>']
		ifFalse: ['<bound single dispatch method ' @env0:, label
			@env0:, ' of ' @env0:, (obj __repr__) @env0:asString @env0:, '>'])
				@env0:asUnicodeString

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __type_params__ [

	^ self ___forwardAttr___: #'__type_params__'

]

{ #category : 'Grail-Attribute Access' }
functools_singledispatchmethod_get >> __wrapped__ [

	^ self ___wrappedCallable___

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod_get >> _register: positional kw: kwargs [
	"Varargs companion of register, for the two-argument and keyword forms."

	^ self ___unbound___ _register: positional kw: kwargs

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod_get >> register: clsOrFunc [
	"CPython exposes ``register'' on the read object too, so
	``A.m.register(int)'' works and not only the same call reached through the
	class dict entry."

	^ self ___unbound___ register: clsOrFunc

]

{ #category : 'Grail-Single Dispatch' }
functools_singledispatchmethod_get >> value: positional value: kwargs [
	"Two-argument block protocol, as the descriptor also answers."

	^ self ___pyCallValue___: positional kw: kwargs

]
