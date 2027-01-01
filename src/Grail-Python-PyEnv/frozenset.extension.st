Extension { #name : 'frozenset' }

{ #category : 'Grail-Initialization' }
frozenset >> ___init__: positional kw: keywords [
	"Varargs frozenset.__init__(*args, **kw).  frozenset has NO __init__ of its
	own in CPython -- it inherits object.__init__, which rejects keyword/excess
	arguments UNLESS the class overrides __new__ (then the leftover args were
	__new__'s to consume, and object.__init__ stays lenient).  So reject keyword
	arguments only when the receiver's class does NOT define its own __new__:
	  - frozenset() or a plain frozenset subclass -> reject (test_new_or_init:
	    frozenset().__init__(a=1); test_keywords_in_subclass: subclass(seq=())).
	  - a subclass that overrides __new__ (a user def compiles to ___new__:kw:)
	    already consumed the kwarg there -> stay lenient
	    (test_keywords_in_subclass's frozenset subclass_with_new(arg, newarg=3);
	    the set case, by contrast, has a strict set.__init__ and still rejects).
	frozenset is immutable, so a positional iterable was already consumed by
	__new__ -- there is nothing to populate here.  A subclass WITH its own
	__init__ dispatches to that and never reaches here."

	((keywords @env0:notNil @env0:and: [keywords @env0:notEmpty])
		@env0:and: [(self @env0:class @env0:whichClassIncludesSelector: #'___new__:kw:' environmentId: 1) @env0:isNil]) ifTrue: [
		TypeError ___signal___: (self @env0:class @env0:name @env0:asString
			@env0:, '() takes no keyword arguments')].
	^ None

]

{ #category : 'Grail-Generics' }
frozenset >> __class_getitem__: item [
	"``frozenset[int]'' -- a REAL types.GenericAlias.  PEP 560's own hook rather
	than the class-side ``__getitem__:'' list, tuple and dict override: a
	class-side method leaks into INSTANCE attribute lookup, so it would make
	``hasattr(frozenset(), '__getitem__')'' true where CPython says false
	(TypeErrorTestCase testTheFallbackDoesNotInventAGetitemAttribute).  Those
	three have an instance __getitem__ anyway; a frozenset does not.  And
	``frozenset().__class_getitem__'' exists in CPython too.

	Metaclass3 >> ___grailClassGetitemDispatch___: runs this with the CLASS as
	receiver, so a subclass's alias has the subclass as its origin."

	"Late-bound: this file compiles before GenericAlias.gs defines the class."
	^ (Python @env0:at: #'PyGenericAlias') ___fromSubscript___: item origin: self

]

{ #category : 'Grail-Introspection' }
frozenset >> __dict__ [
	<grailSubclassInstanceDict>
	"``obj.__dict__'' for a frozenset SUBCLASS instance -- the live dynamic-instVar
	view list and bytes publish.  Only a class PYTHON defined gets one: an EXACT
	frozenset, and Grail's own Smalltalk subclasses of it (struct_time is a tuple),
	have no instance dict, as in CPython.  test_pickle's round trips compare
	subclass instances' __dict__."

	((self @env0:class @env0:whichClassIncludesSelector: #'___pyDefinedClass___'
		environmentId: 1) @env0:isNil
			and: [self @env0:class ___grailIsPythonClass___ @env0:not]) ifTrue: [
		^ AttributeError ___signal___:
			'''frozenset'' object has no attribute ''__dict__'''].
	^ self ___grailInstanceDictView___

]

{ #category : 'Grail-Hashing' }
frozenset >> __hash__ [
	"CPython's hash of a frozenset (Objects/setobject.c, frozenset_hash), which
	collections.abc's Set._hash computes too: a class that uses it can equal a
	frozenset, and then has to hash like one.  Each element's hash is spread over
	64 bits before it joins the others.  A plain bitXor: of the hashes gave the
	1,024 subsets of range(10) only 16 values between them (#3751)."

	| hash mask count |
	mask := 16rFFFFFFFFFFFFFFFF.
	hash := 0.
	count := 0.
	self @env0:___elementsAndHashesDo___: [:each :stored | | h |
		h := stored == true ifTrue: [each __hash__] ifFalse: [stored].
		count := count @env0:+ 1.
		hash := hash @env0:bitXor:
			((((h @env0:bitXor: (h @env0:bitShift: 16)) @env0:bitXor: 89869747)
				@env0:* 3644798167) @env0:bitAnd: mask)].
	hash := hash @env0:bitXor: (((count @env0:+ 1) @env0:* 1927868237) @env0:bitAnd: mask).
	hash := hash @env0:bitXor:
		((hash @env0:bitShift: -11) @env0:bitXor: (hash @env0:bitShift: -25)).
	hash := ((hash @env0:* 69069) @env0:+ 907133923) @env0:bitAnd: mask.
	hash @env0:> 16r7FFFFFFFFFFFFFFF ifTrue: [hash := hash @env0:- 16r10000000000000000].
	"-1 is CPython's error value, so no hash is."
	^ hash @env0:= -1 ifTrue: [590923713] ifFalse: [hash]

]

{ #category : 'Grail-String Representation' }
frozenset >> __repr__ [
	"CPython's set_repr (Objects/setobject.c:566), which always names a
	frozenset's type: ``frozenset({a, b})'', ``fs2({a, b})'' for a subclass,
	and the name and ``()'' when empty.  Grail spelled every one frozenset."

	| elements |
	elements := self ___elementsRepr___.
	elements == nil ifTrue: [^ self ___pyTypeNameForError___ @env0:, '(...)'].
	elements @env0:isEmpty ifTrue: [^ self ___pyTypeNameForError___ @env0:, '()'].
	^ self ___pyTypeNameForError___ @env0:, '({' @env0:, elements @env0:, '})'

]
