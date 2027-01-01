"The Smalltalk superclass of a Python class whose base is a C extension's
own type -- ``class memmap(ndarray)' -- built by ShimForeignObject>>
___subclass___:instVarNames:classInstVarNames:.

An instance is two halves (docs/Shim_Foreign_Subclassing.md, option A, and
its section 8): a C body in the base's layout, allocated through the
class's subtype mirror (CPythonShim>>___buildSubtypeMirrorFor:), and an
instance of the Python class -- this one's subclass -- which holds the body
in grailForeignBody.  A name the Python classes do not define is the C
base's, read through the body.  The Python-visible bases name the foreign
type, not this class."
Class {
	#name : 'ShimForeignSubclass',
	#superclass : 'PythonInstance',
	#instVars : [
		'grailForeignBody',
		'grailBodyProxy'
	]
}

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___foreignBaseOf: aClass [
	"The proxy of the C type aClass descends from, or nil -- aClass itself is
	recorded when built directly on it, a subclass of that class is not."

	| c map |
	map := SessionTemps current at: #'GrailForeignSubclassBases' otherwise: nil.
	map isNil ifTrue: [^ nil].
	c := aClass.
	[c notNil and: [c ~~ ShimForeignSubclass]] whileTrue: [ | p |
		p := map at: c otherwise: nil.
		p notNil ifTrue: [^ p].
		c := c superclass].
	^ nil

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___foreignBases [
	"Each class built directly on a foreign type, to the type's proxy.
	Session state: the proxy's pointer dies with the gem."

	^ SessionTemps current
		at: #'GrailForeignSubclassBases'
		ifAbsentPut: [ IdentityKeyValueDictionary new ]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___foreignMroOf: aClass [
	"The MRO of the C type aClass descends from, as C has it: the type, then
	every class it inherits -- proxies for C types, Grail's own for the
	built-ins among them, as numpy.float64's ends with float and object.  Empty
	when aClass has no C type in this session."

	| base |
	base := self ___foreignBaseOf: aClass.
	base isNil ifTrue: [^ #()].
	^ [base @env1:___pyAttrLoad___: #'__mro__']
		on: AbstractException do: [:ex | ex return: {base. Object}]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___grailForeignBaseProxy___ [
	"The proxy of the C type this class descends from (see ___foreignBaseOf:)."

	^ ShimForeignSubclass ___foreignBaseOf: self

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass class >> ___grailNoFallbackFor: anObject name: aSym [
	"Is the fall back to the C base turned off for this read, because C is
	asking and reads the base's part itself (CPythonShim>>
	foreignSubclassGetAttr:name:)?"

	| key |
	key := SessionTemps current at: #'GrailForeignNoFallback' otherwise: nil.
	^ key notNil and: [key key == anObject and: [key value == aSym]]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___foreignBufferProxy___ [
	"The C half, whose type has the buffer: ``bytes(m)'' of a numpy.matrix."

	^ grailForeignBody isNil ifTrue: [nil] ifFalse: [self ___grailBodyProxy___]

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___grailBodyProxy___ [
	"A ShimForeignObject over the body: what the base type does -- its
	attributes, operators and C protocol -- is asked of it.  Its pointer is the
	body's, so whatever it hands C is the body again, and whatever C answers
	that is a body of a subclass instance comes back as its Grail half."

	grailBodyProxy isNil ifTrue: [
		grailBodyProxy := ShimForeignObject new
			setCPtr: grailForeignBody memoryAddress
			typeName: self class name asString].
	^ grailBodyProxy

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___grailForeignBody___ [
	"The C body of this instance: a gcMalloc'd block in the foreign base's
	layout whose ob_type is the class's subtype mirror and whose last word is
	this object's OOP (CPythonShim>>PyType_AllocForeignSubclass:type:basicSize:).
	nil for an instance no allocator made."

	^ grailForeignBody

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___grailForeignBody___: aCByteArray [
	grailForeignBody := aCByteArray

]

{ #category : 'Grail-Foreign Subclassing' }
ShimForeignSubclass >> ___grailForeignInit___: positional kw: kwargs [
	"Run the C base's __init__ on this instance -- its tp_init, which a CPython
	subtype inherits -- and answer what it answers (None).  nil, having run
	nothing, when the base has no tp_init of its own (ndarray: object's, a
	no-op here), or when this instance has no body or its class no C base
	this session.

	ShimForeignSubclass>>___init__:kw: and __init__ call this rather than each
	other: a Python ``def __init__(self, *a, **k)'' below compiles to
	``___init__:kw:'', so ``super().__init__()'' reaching the zero-argument
	one and sending that came back into the subclass's own __init__, and
	recursed."

	| base init |
	grailForeignBody isNil ifTrue: [^ nil].
	base := self class ___grailForeignBaseProxy___.
	base isNil ifTrue: [^ nil].
	init := base @env1:___pyAttrLoad___: #'__init__'.
	(init isKindOf: ShimForeignObject) ifFalse: [^ nil].
	^ init
		@env1:value: ((Array with: self) , (positional ifNil: [#()]))
		value: kwargs

]
