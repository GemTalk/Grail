Extension { #name : 'AbstractPyStr' }

{ #category : 'Grail-Attribute Access' }
AbstractPyStr class >> ___grailBoxedBuiltinRead___: aSym family: family [
	"str's own read of aSym, for a Python subclass of str whose instances box
	their value here: see Behavior >> ___grailBoxedBuiltinRead___:family:of:over:.
	``str'' is Unicode7 in builtins."

	^ self ___grailBoxedBuiltinRead___: aSym family: family of: self ___grailBoxedBuiltinType___ over: AbstractPyStr

]

{ #category : 'Grail-Attribute Access' }
AbstractPyStr class >> ___grailBoxedBuiltinType___ [
	"See Behavior >> ___grailBoxedBuiltinType___."

	^ Unicode7

]

{ #category : 'Grail-Instantiation' }
AbstractPyStr class >> __new__ [
	"str() with no argument -> an empty boxed string."

	| inst |
	inst := self @env0:basicNew.
	inst @env0:dynamicInstVarAt: #'___builtinValue___' put: Unicode7 @env0:new.
	^ inst

]

{ #category : 'Grail-Instantiation' }
AbstractPyStr class >> __new__: source [
	"``class MyStr(str): pass`` then ``MyStr(x)`` -> a boxed string whose
	text is ``str(x)'' (an already-string source is stored directly;
	anything else is stringified via __str__)."

	| inst |
	inst := self @env0:basicNew.
	inst @env0:dynamicInstVarAt: #'___builtinValue___' put: (source __str__).
	^ inst

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> ___isTruthy___ [
	"Non-empty string is truthy; empty is falsy (Python)."

	^ self @env0:___strValue___ @env0:isEmpty @env0:not

]

{ #category : 'Grail-Introspection' }
AbstractPyStr >> ___pyHiddenStateNames___ [
	"The dynamic instVars that are Grail's IMPLEMENTATION rather than Python
	attributes: a subclass instance of this root keeps its builtin value under
	#___builtinValue___, or #value (see value).  The __dict__ view and
	__getstate__ leave it out -- otherwise
	``vars(MyInt(7))'' answered {'value': 7} and a pickle of it carried that as
	instance state, which CPython would read back as a real attribute."

	^ (self @env0:dynamicInstVarAt: #'___builtinValue___') == nil
		ifTrue: [#( #value )]
		ifFalse: [#( #'___builtinValue___' )]

]

{ #category : 'Grail-Calling' }
AbstractPyStr >> ___unboundSelfFor: aClass [
	"The receiver as ``self'' for ``aClass.method(self, ...)'' (UnboundMethod >>
	value:value:): for one of str's methods, the string this object boxes,
	which is what str's methods read.  Run on the box itself they read an
	empty collection: ``str.__len__(S.A)'' was 0 for a StrEnum member,
	``str.__contains__'' False and ``str.__getitem__'' an IndexError.  int and
	float unbox in UnboundMethod >> ___callUnresolved___:rest:kw: instead."

	(aClass @env0:isBehavior and: [aClass @env0:isSubclassOf: CharacterCollection])
		ifFalse: [^ self].
	^ self @env0:value

]

{ #category : 'Grail-Introspection' }
AbstractPyStr >> __dict__ [
	<grailSubclassInstanceDict>
	"``obj.__dict__'' for a SUBCLASS instance (every instance of this root is
	one: an exact builtin value is a kernel object) -- the live dynamic-instVar
	view list and bytes publish, minus ___pyHiddenStateNames___.  test_pickle's
	newobj tests read it to compare a round-tripped object's attributes."

	^ self ___grailInstanceDictView___

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __eq__: other [
	| ov |
	ov := (other isKindOf: AbstractPyStr) ifTrue: [other @env0:___strValue___] ifFalse: [other].
	^ self @env0:___strValue___ __eq__: ov

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __format__: aSpec [
	"str.__format__ for a subclass's instance: its value formatted, its own
	class named in an error, and an empty spec answered with str() of the
	instance (Python/formatter_unicode.c:1540-1551, format_obj).  Formatting
	the value named it ``str''."

	| b |
	b := builtins instance.
	(b ___formatSpecArgument___: aSpec) @env0:isEmpty ifTrue: [^ self __str__].
	^ b ___formatValue___: self @env0:___strValue___ spec: aSpec
		typeName: (b ___pyTypeNameOf___: self)

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __ge__: other [
	| ov |
	ov := (other isKindOf: AbstractPyStr) ifTrue: [other @env0:___strValue___] ifFalse: [other].
	^ self @env0:___strValue___ __ge__: ov

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __getattr__: name [
	"Attribute access that misses the boxed class chain (a string METHOD:
	member.upper, member.startswith, ...) forwards to the wrapped value,
	yielding the str method bound to it.  ``member.upper()'' then calls
	it and returns a plain str -- the DNU forwarder only catches direct
	sends, but ``obj.method()'' compiles as attribute-load-then-call."

	^ self @env0:___strValue___ ___pyAttrLoad___: name @env0:asSymbol

]

{ #category : 'Grail-Pickle' }
AbstractPyStr >> __getnewargs__ [
	"CPython's str.__getnewargs__: the argument tuple that rebuilds this
	value through __new__.

	The wrapped string as a plain str, matching CPython's
	str.__getnewargs__().

	It exists for PICKLING an immutable builtin's subclass.  Such a subclass
	carries its value in the CONSTRUCTOR, not in instance state, so
	object.__reduce_ex__'s new-style reduction has to hand the value back as a
	__new__ argument -- ``str.__new__(MySub)'' alone rebuilds an empty one and
	the value is gone.  Grail's pickle used to reduce any str subclass to a
	plain str, losing the class outright."

	| tupleClass |
	tupleClass := Python @env0:at: #tuple otherwise: Array.
	^ tupleClass @env0:withAll: { self ___strValue___ }

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __gt__: other [
	| ov |
	ov := (other isKindOf: AbstractPyStr) ifTrue: [other @env0:___strValue___] ifFalse: [other].
	^ self @env0:___strValue___ __gt__: ov

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __hash__ [
	"Hash by value so a wrapper and its plain string collide -- a member
	used as a dict key matches its string value (CPython)."

	^ self @env0:___strValue___ __hash__

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __le__: other [
	| ov |
	ov := (other isKindOf: AbstractPyStr) ifTrue: [other @env0:___strValue___] ifFalse: [other].
	^ self @env0:___strValue___ __le__: ov

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __lt__: other [
	| ov |
	ov := (other isKindOf: AbstractPyStr) ifTrue: [other @env0:___strValue___] ifFalse: [other].
	^ self @env0:___strValue___ __lt__: ov

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __ne__: other [
	"str.__ne__: the values compared, as PyUnicode_RichCompare does, never
	through the receiver's own __eq__ (see AbstractPyInt >> __ne__:)."

	| ov |
	ov := (other isKindOf: AbstractPyStr) ifTrue: [other @env0:___strValue___] ifFalse: [other].
	^ self @env0:___strValue___ __ne__: ov

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __repr__ [
	"Default repr is the string's repr (``'hello'``).  Enum subclasses
	override with the ``<Cls.NAME: 'value'>`` form."

	^ self @env0:___strValue___ __repr__

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __sizeof__ [
	"``s.__sizeof__()'' for a str subclass instance -- a StrEnum member, a
	``class S(str)'' -- in CPython's str model: the two-block PyUnicodeObject
	over the wrapped string (CharacterCollection class >>
	___sizeofForLength___:maxCodePoint:exact:).  Not forwarded to the wrapped
	string, which would answer for the exact str it is; and not GemStone's
	physical size of the wrapper, which is what Object >> __sizeof__ answered."

	| value |
	value := self @env0:___strValue___.
	^ CharacterCollection
		___sizeofForLength___: value @env0:size
		maxCodePoint: value ___maxCodePoint___
		exact: false

]

{ #category : 'Grail-Python Protocol' }
AbstractPyStr >> __str__ [
	"str(x) is the wrapped string.  For a StrEnum member this is exactly
	the ReprEnum contract (str == value); subclasses that need a
	different repr override __repr__, not this."

	^ self @env0:___strValue___

]
