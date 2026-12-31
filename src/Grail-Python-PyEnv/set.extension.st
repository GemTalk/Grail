Extension { #name : 'set' }

{ #category : 'Grail-Initialization' }
set >> ___init__: positional kw: keywords [
	"Varargs set.__init__(*args, **kw).  VALIDATES ONLY -- never populates.
	It is reached by (a) an explicit ``set().__init__(a=1)'' (test_new_or_init:
	set takes NO keyword arguments, bpo-43413) and (b) the construction
	fallback for a set subclass with no own __init__.  Population is NOT done
	here: an explicit ``s.__init__(word)'' dispatches to the fixed-arity
	__init__: form, and during construction the positional was already consumed
	by ___pyBuiltinSubclassInit___ -- re-updating here would double-consume a
	one-shot iterator argument (test_setOfFrozensets: 0 != 3).  A subclass WITH
	its own __init__ dispatches to that instead and never reaches here."

	(keywords @env0:notNil @env0:and: [keywords @env0:notEmpty]) ifTrue: [
		TypeError ___signal___: (self @env0:class @env0:name @env0:asString
			@env0:, '() takes no keyword arguments')].
	positional @env0:size @env0:> 1 ifTrue: [
		TypeError ___signal___: (self @env0:class @env0:name @env0:asString
			@env0:, ' expected at most 1 argument, got ' @env0:, positional @env0:size @env0:printString)].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> ___pyUpdate___: other [
	"update: under a Grail-internal selector, for codegen: a set display's starred element ``{*it}''.
	Generated code must not send its own plumbing in env 1 under a selector
	that decodes as a Python name, or a sender search cannot tell it from a
	Python ``.update(...)'' call (issue #1155)."

	^ self update: other

]

{ #category : 'Grail-Generics' }
set >> __class_getitem__: item [
	"``set[int]'' -- a REAL types.GenericAlias.  PEP 560's own hook rather
	than the class-side ``__getitem__:'' list, tuple and dict override: a
	class-side method leaks into INSTANCE attribute lookup, so it would make
	``hasattr(set(), '__getitem__')'' true where CPython says false
	(TypeErrorTestCase testTheFallbackDoesNotInventAGetitemAttribute).  Those
	three have an instance __getitem__ anyway; a set does not.  And
	``set().__class_getitem__'' exists in CPython too.

	Metaclass3 >> ___grailClassGetitemDispatch___: runs this with the CLASS as
	receiver, so a subclass's alias has the subclass as its origin."

	"Late-bound: this file compiles before GenericAlias.gs defines the class."
	^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: item origin: self

]

{ #category : 'Grail-Introspection' }
set >> __dict__ [
	<grailSubclassInstanceDict>
	"``obj.__dict__'' for a set SUBCLASS instance -- the live dynamic-instVar
	view list and bytes publish.  Only a class PYTHON defined gets one: an EXACT
	set, and Grail's own Smalltalk subclasses of it (struct_time is a tuple),
	have no instance dict, as in CPython.  test_pickle's round trips compare
	subclass instances' __dict__."

	(self @env0:class @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
		environmentId: 1) @env0:isNil ifTrue: [
		^ AttributeError ___signal___:
			'''set'' object has no attribute ''__dict__'''].
	^ self ___grailInstanceDictView___

]

{ #category : 'Grail-Hashing' }
set >> __hash__ [
	"set is mutable and therefore not hashable."

	TypeError ___signal___: 'unhashable type: ''set'''

]

{ #category : 'Grail-In-Place Operators' }
set >> __iand__: other [
	"In-place intersection: self &= other. Returns self.  The OPERATOR
	requires a set operand (intersection_update accepts iterables)."

	(other isKindOf: Set) ifFalse: [
		^ self ___binOpFallback___: other op: '&=' reflected: #'__rand__:'].
	self intersection_update: other.
	^ self

]

{ #category : 'Grail-Initialization' }
set >> __init__ [
	"set().__init__() -- CPython set_init clears then adds nothing, so an
	explicit no-arg re-init empties the set.  (Only reached by an EXPLICIT
	``s.__init__()'' call; base/subclass construction populate through
	__new__ / ___pyBuiltinSubclassInit___, never this fixed-arity form.)"

	self clear.
	^ None

]

{ #category : 'Grail-Initialization' }
set >> __init__: iterable [
	"set.__init__(iterable) -- CLEAR then repopulate (CPython allows re-init;
	test_init calls it twice and expects replacement).  This fixed-arity form
	is what an explicit ``s.__init__(word)'' and a subclass's
	``super().__init__(arg)'' resolve to (test_keywords_in_subclass's
	subclass_with_init); the varargs ___init__:kw: construction fallback is
	deliberately NOT defined here so __new__-consumed args stay lenient."

	self clear.
	self update: iterable.
	^ None

]

{ #category : 'Grail-Initialization' }
set >> __init__: a _: b [
	"set.__init__ takes at most one positional argument (test_init:
	``s.__init__(s, 2)'' raises TypeError)."

	TypeError ___signal___: (self @env0:class @env0:name @env0:asString
		@env0:, ' expected at most 1 argument, got 2')

]

{ #category : 'Grail-In-Place Operators' }
set >> __ior__: other [
	"In-place union: self |= other. Returns self.  The OPERATOR requires a
	set operand (update accepts iterables)."

	(other isKindOf: Set) ifFalse: [
		^ self ___binOpFallback___: other op: '|=' reflected: #'__ror__:'].
	self update: other.
	^ self

]

{ #category : 'Grail-In-Place Operators' }
set >> __isub__: other [
	"In-place difference: self -= other. Returns self.  The OPERATOR requires
	a set operand (difference_update accepts iterables)."

	(other isKindOf: Set) ifFalse: [
		^ self ___binOpFallback___: other op: '-=' reflected: #'__rsub__:'].
	self difference_update: other.
	^ self

]

{ #category : 'Grail-In-Place Operators' }
set >> __ixor__: other [
	"In-place symmetric difference: self ^= other. Returns self.  The
	OPERATOR requires a set operand (symmetric_difference_update accepts
	iterables)."

	(other isKindOf: Set) ifFalse: [
		^ self ___binOpFallback___: other op: '^=' reflected: #'__rxor__:'].
	self symmetric_difference_update: other.
	^ self

]

{ #category : 'Grail-String Representation' }
set >> __repr__ [
	"CPython's set_repr (Objects/setobject.c:566): ``{a, b}'' for an exact
	set, and the type's name around it for a subclass -- ``set2({7})'', as
	test_pprint's test_set_reprs and test_same_as_repr read it.  An empty set
	is the name and ``()''.  Grail answered the exact form for every set."

	| elements |
	elements := self ___elementsRepr___.
	elements == nil ifTrue: [^ self ___pyTypeNameForError___ @env0:, '(...)'].
	elements @env0:isEmpty ifTrue: [^ self ___pyTypeNameForError___ @env0:, '()'].
	self @env0:class == set ifTrue: [^ '{' @env0:, elements @env0:, '}'].
	^ self ___pyTypeNameForError___ @env0:, '({' @env0:, elements @env0:, '})'

]

{ #category : 'Grail-Mutation Methods' }
set >> _difference_update: positional kw: kwargs [
	"Variadic set.difference_update(*others)."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: self @env0:___methodTypeName___ @env0:, '.difference_update'.
	positional @env0:do: [:each | self difference_update: each].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> _intersection_update: positional kw: kwargs [
	"Variadic set.intersection_update(*others)."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: self @env0:___methodTypeName___ @env0:, '.intersection_update'.
	positional @env0:do: [:each | self intersection_update: each].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> _update: positional kw: kwargs [
	"Variadic set.update(*others): apply update for each argument (0 args is
	a no-op).  BoundMethod routes a multi-/zero-arg call here."

	TypeError @env0:___refuseKeywordsIn___: kwargs for: self @env0:___methodTypeName___ @env0:, '.update'.
	positional @env0:do: [:each | self update: each].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> add: item [
	"Python set.add(x).  The facade @env0:add: performs the hashability check
	(set-element message) and the table store.

	Answers None, not the element the Smalltalk add: answers: the usual way to
	drop duplicates, ``[x for x in xs if not (x in seen or seen.add(x))]'',
	relies on it, and kept nothing while add answered a true value."

	self @env0:add: item.
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> clear [
	"Remove all elements from the set."

	self @env0:removeAll: self.
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> difference_update: other [
	"Update the set, removing elements found in other.  Accepts any iterable."

	| coerced toRemove |
	coerced := self ___asElementSet___: other.
	toRemove := list ___new___.

	self @env0:do: [:each |
		(coerced __contains__: each) ifTrue: [
			toRemove @env0:add: each
		]
	].

	toRemove @env0:do: [:each |
		self @env0:remove: each
	].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> discard: item [
	"Remove an element from the set if it is present.  A mutable-set argument
	is matched as the equivalent frozenset (CPython set-membership rule); a
	list/dict/bytearray argument raises TypeError."

	| probe |
	probe := (item isKindOf: set) ifTrue: [frozenset @env1:__new__: item] ifFalse: [item].
	probe ___requireHashableAsSetElement___.
	self @env0:do: [:each |
		"___pyRichEqBool___, not the raw dunder: __eq__ legitimately answers
		NotImplemented (a str element against a frozenset probe, say), and a
		Symbol in a Boolean position is an uncatchable ImproperOperation.  The
		helper does identity-first, then the full rich ==, then coerces."
		(each ___pyRichEqBool___: probe) ifTrue: [
			self @env0:remove: each.
			^ None
		]
	].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> intersection_update: other [
	"Update the set, keeping only elements found in it and other.  Accepts
	any iterable."

	| coerced toRemove |
	coerced := self ___asElementSet___: other.
	toRemove := list ___new___.

	self @env0:do: [:each |
		(coerced __contains__: each) ifFalse: [
			toRemove @env0:add: each
		]
	].

	toRemove @env0:do: [:each |
		self @env0:remove: each
	].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> pop [
	"Remove and return an arbitrary element from the set.
	Raises KeyError if the set is empty."

	| item |
	(self @env0:isEmpty) ifTrue: [
		KeyError ___signal___: 'pop from an empty set'
	].

	item := nil.
	self @env0:do: [:each |
		"@env0: required — isNil is a configurable optimized selector and
		compiles as a real (unimplemented) env-1 send on a host extent
		that deoptimized it."
		item @env0:isNil ifTrue: [
			item := each
		]
	].

	self @env0:remove: item.
	^ item

]

{ #category : 'Grail-Mutation Methods' }
set >> remove: item [
	"Remove an element from the set. Raises KeyError if not found.  A
	mutable-set argument is matched as the equivalent frozenset (CPython
	set-membership rule); a list/dict/bytearray argument raises TypeError."

	| probe |
	probe := (item isKindOf: set) ifTrue: [frozenset @env1:__new__: item] ifFalse: [item].
	probe ___requireHashableAsSetElement___.
	self @env0:do: [:each |
		"See discard: -- the raw dunder can answer NotImplemented."
		(each ___pyRichEqBool___: probe) ifTrue: [
			self @env0:remove: each.
			^ None
		]
	].
	^ KeyError ___signal___: item

]

{ #category : 'Grail-Mutation Methods' }
set >> symmetric_difference_update: other [
	"Update the set, keeping only elements found in either set, but not in
	both.  Accepts any iterable."

	| coerced toAdd toRemove |
	coerced := self ___asElementSet___: other.
	toAdd := list ___new___.
	toRemove := list ___new___.

	"Find elements in self that are also in other (to remove)"
	self @env0:do: [:each |
		(coerced __contains__: each) ifTrue: [
			toRemove @env0:add: each
		]
	].

	"Find elements in other that are not in self (to add)"
	coerced @env0:do: [:each |
		(self __contains__: each) ifFalse: [
			toAdd @env0:add: each
		]
	].

	"Remove common elements"
	toRemove @env0:do: [:each |
		self @env0:remove: each
	].

	"Add unique elements from other"
	toAdd @env0:do: [:each |
		self @env0:add: each
	].
	^ None

]

{ #category : 'Grail-Mutation Methods' }
set >> update: other [
	"Update the set, adding elements from any iterable."

	| coerced |
	coerced := self ___asElementSet___: other.
	coerced @env0:do: [:each |
		self @env0:add: each
	].
	^ None

]
