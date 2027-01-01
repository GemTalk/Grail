Extension { #name : 'PyStruct' }

{ #category : 'Grail-Instance Creation' }
PyStruct class >> ___clsFirstTypeFor___: cls [
	"See Object class >> ___clsFirstTypeFor___:."

	^ PyStruct

]

{ #category : 'Grail-Instance Creation' }
PyStruct class >> ___newOf___: cls args: args kw: kwargs [
	"A Struct with no format yet: __init__ stores it."

	^ cls @env0:new

]

{ #category : 'Grail-Initialization' }
PyStruct class >> __new__: fmt [
	"Struct(format) - precompile a struct format string.  Phase B+1:
	stores the format into dynamic-instVar storage."

	| inst |
	inst := self @env0:new.
	"``Struct.__new__(Struct)'' spelled out in Python arrives HERE, with the CLASS
	as its argument -- the explicit-cls convention -- while ``Struct(fmt)''
	arrives with the format.  The explicit form allocates a Struct that
	__init__ has not run on, which CPython keeps as a distinct state: every
	operation refuses it (PyStruct >> format) and its size is -1.  Treating the
	class as a format string reported ``bad char in struct format'' instead
	(test_struct test_operations_on_half_initialized_Struct)."
	((fmt isKindOf: Behavior) and: [fmt == self or: [fmt @env0:inheritsFrom: PyStruct]])
		ifTrue: [^ fmt == self ifTrue: [inst] ifFalse: [fmt @env0:new]].
	^ inst ___format___: (struct instance _validatedFormat: fmt)

]

{ #category : 'Grail-Accessors' }
PyStruct >> ___format___: aFormat [
	"Store the format.  A Struct of an earlier Grail's has it under _format,
	which is the program's from now on."

	((self @env0:dynamicInstVarAt: #'___format___') == nil and: [self @env0:isCommitted])
		ifTrue: [self @env0:removeDynamicInstVar: #_format].
	self @env0:dynamicInstVarAt: #'___format___' put: aFormat.
	^ self

]

{ #category : 'Grail-Accessors' }
PyStruct >> ___formatOrNil___ [
	"The stored format, or nil for a Struct that __init__ never ran on --
	``Struct.__new__(Struct)'' allocates one.  An earlier Grail kept it as
	_format (Object >> ___valueField___:), so a committed Struct may have it
	there.  In one that is not, _format is an attribute of the program's, which
	a subclass's __init__ may store before it calls this one's; a Struct can be
	neither copied nor pickled, so no old one is without its commit."

	| fmt |
	fmt := self @env0:dynamicInstVarAt: #'___format___'.
	fmt == nil ifFalse: [^ fmt].
	^ self @env0:isCommitted
		ifTrue: [self @env0:dynamicInstVarAt: #_format]
		ifFalse: [nil]

]

{ #category : 'Grail-Initialization' }
PyStruct >> ___init__: positional kw: kwargs [
	"Struct.__init__ as a subclass inherits it: building the instance sends only
	this spelling, so ``class S(struct.Struct): pass'' never got its format and
	S('i').size was -1.  The format is stored here and not by a send of __init__:,
	which would run a subclass's own."

	| given fmt |
	given := positional @env0:size @env0:+ (kwargs == nil ifTrue: [0] ifFalse: [kwargs @env0:size]).
	given @env0:> 1 ifTrue: [
		^ TypeError ___signal___: 'Struct() takes at most 1 argument ('
			@env0:, given @env0:printString @env0:, ' given)'].
	fmt := positional @env0:isEmpty
		ifFalse: [positional @env0:at: 1]
		ifTrue: [kwargs == nil ifTrue: [nil] ifFalse: [kwargs @env0:at: 'format' otherwise: nil]].
	fmt == nil ifTrue: [
		^ TypeError ___signal___: 'Struct() missing required argument ''format'' (pos 1)'].
	self ___format___: (struct instance _validatedFormat: fmt).
	^ None

]

{ #category : 'Grail-Introspection' }
PyStruct >> ___pyHiddenStateNames___ [
	"The Struct's format, which CPython keeps in C fields: a subclass's
	instance does not list them in its __dict__ (#3892)."

	^ (self @env0:isCommitted and: [(self @env0:dynamicInstVarAt: #'___format___') == nil])
		ifTrue: [#( #'___format___' #_format )]
		ifFalse: [#( #'___format___' )]

]

{ #category : 'Grail-Initialization' }
PyStruct >> __init__: fmt [
	"Struct.__init__ is RE-CALLABLE: CPython lets ``s.__init__('>hh')''
	repoint an existing Struct at a new format, which
	test_Struct_reinitialization exercises directly.  Without it the
	instance kept the format __new__ gave it and silently ignored the
	second call.

	The format is VALIDATED before it is stored, so a rejected
	re-initialization leaves the previous format in place -- CPython's
	test_Struct_reinitialization packs with the OLD format after
	``s.__init__('$')'' raises.  Storing first would leave the instance
	holding a format it can neither pack nor unpack with."

	| normalized |
	normalized := struct instance _validatedFormat: fmt.
	self ___format___: normalized.
	^ None

]

{ #category : 'Grail-String Representation' }
PyStruct >> __repr__ [
	"CPython prints Struct('=i2H') -- the format REPR, quotes included."

	^ 'Struct(' @env0:, (builtins instance repr: self format) @env0:asString @env0:, ')'

]

{ #category : 'Grail-Accessors' }
PyStruct >> __sizeof__ [
	"Refuses a half-initialized Struct like every other operation, and is
	otherwise object's answer (object >> __sizeof__)."

	self format.
	^ self @env0:physicalSize

]

{ #category : 'Grail-Public' }
PyStruct >> _pack_into: positional kw: kwargs [
	"Struct.pack_into(buffer, offset, *values)."

	| values |
	positional @env0:size @env0:< 2 ifTrue: [
		^ TypeError ___signal___: 'pack_into() takes at least 2 arguments ('
			@env0:, positional @env0:size @env0:printString @env0:, ' given)'
	].
	values := positional @env0:copyFrom: 3 to: positional @env0:size.
	^ struct instance
		pack_into: self format
		_: (positional @env0:at: 1)
		_: (positional @env0:at: 2)
		args: values

]

{ #category : 'Grail-Public' }
PyStruct >> _pack: positional kw: kwargs [
	"Struct.pack(*values) - forward to struct.pack with our format."

	| args |
	args := { self format }.
	positional @env0:do: [:v | args := args @env0:, (Array @env0:with: v)].
	^ struct instance _pack: args kw: kwargs

]

{ #category : 'Grail-Public' }
PyStruct >> _unpack_from: positional kw: kwargs [
	"Struct.unpack_from(buffer, offset=0) - offset by position or keyword."

	| offset buf |
	buf := positional @env0:size @env0:>= 1
		ifTrue: [positional @env0:at: 1]
		ifFalse: [struct instance _kwAt: 'buffer' in: kwargs].
	buf == nil ifTrue: [
		^ TypeError ___signal___: 'unpack_from() missing required argument ''buffer'' (pos 1)'
	].
	offset := positional @env0:size @env0:>= 2
		ifTrue: [positional @env0:at: 2]
		ifFalse: [struct instance _kwOffsetIn: kwargs].
	^ struct instance unpack_from: self format _: buf _: offset

]

{ #category : 'Grail-Accessors' }
PyStruct >> format [
	"Phase B+1: read from dynamic-instVar storage.

	Every operation reads the format through here, so this is also where a
	HALF-INITIALIZED Struct refuses: CPython raises ``RuntimeError: Struct
	object is not initialized'' from pack, unpack, iter_unpack, pack_into,
	format, __sizeof__ and repr alike.  Grail had no such state -- the missing
	format read as nil and reached the parser, which reported ``bad char in
	struct format'' (test_struct test_operations_on_half_initialized_Struct)."

	| fmt |
	fmt := self ___formatOrNil___.
	fmt == nil ifTrue: [
		^ RuntimeError ___signal___: 'Struct object is not initialized'].
	^ fmt

]

{ #category : 'Grail-Public' }
PyStruct >> iter_unpack: buffer [
	^ struct instance iter_unpack: self format _: buffer

]

{ #category : 'Grail-Accessors' }
PyStruct >> size [
	"-1 for a half-initialized Struct, as CPython reports -- the one read that
	does not refuse."

	self ___formatOrNil___ == nil ifTrue: [^ -1].
	^ struct instance calcsize: self format

]

{ #category : 'Grail-Public' }
PyStruct >> unpack_from: buffer [
	^ struct instance unpack_from: self format _: buffer _: 0

]

{ #category : 'Grail-Public' }
PyStruct >> unpack_from: buffer _: offset [
	^ struct instance unpack_from: self format _: buffer _: offset

]

{ #category : 'Grail-Public' }
PyStruct >> unpack: buffer [
	^ struct instance unpack: self format _: buffer

]
