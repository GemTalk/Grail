"Side-table for ExecBlock dynamic-attribute storage.  GemStone primitive
closures have no varying instVars; this class brokers a
GrailFunctionTable keyed by ExecBlock identity so
``block.attr = value' / ``block.attr' round-trip through __setattr__
and __getattr__ overrides on ExecBlock.

There are TWO independent tables, matching CPython's split between a
function's getset SLOTS and its ``__dict__':

  * the DICT table (forBlock: / at:attr: / at:attr:put:) -- ordinary user
    attributes; this is what ``func.__dict__' hands back, live.
  * the SLOT table (slotsFor: / slotAt:attr: / slotAt:attr:put:) --
    __name__ __qualname__ __module__ __doc__ __annotations__
    __type_params__, which CPython keeps OUT of __dict__.

Keeping Grail's def-time __name__ / __annotations__ stamps in the slot
table is what stops functools.update_wrapper (which merges the wrapped
function's whole __dict__ into the wrapper) from treating them as user
attributes.

Both dictionaries are initialized lazily on first use, and both
auto-create their per-block sub-dictionary on demand.

"
Class {
	#name : 'ExecBlockAttrs',
	#superclass : 'Object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Annotations' }
ExecBlockAttrs class >> ___annotateCodeForMethod___: aBlockMethod [
	"The code object of the generated annotate function whose block aBlockMethod
	compiles, made on the first read from what the def site recorded (ExecBlock >>
	___pyAnnotateNamed___:code:filename:firstlineno:flags:); nil for any other
	block.  Its __code__ and its frames' f_code are then this one object."

	| holder spec code |
	holder := self staticSlotTable at: aBlockMethod ifAbsent: [nil].
	holder isNil ifTrue: [
		self ___mergeCommittedSlots___ ifFalse: [^ nil].
		holder := self staticSlotTable at: aBlockMethod ifAbsent: [^ nil]].
	spec := holder at: '___annotateCode___' ifAbsent: [nil].
	spec isNil ifTrue: [^ nil].
	code := holder at: '__code__' ifAbsent: [nil].
	code isNil ifTrue: [
		code := PyCode annotateQualname: (spec at: 1) filename: (spec at: 2)
			firstlineno: (spec at: 3) flags: (spec at: 4).
		holder at: '__code__' put: code].
	^ code

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___annotationsComputedBy___: anAnnotate [
	"What a closure's __annotations__ is when anAnnotate computes it -- the rule
	every kind of function shares (BoundMethod class >>
	___annotationsComputedBy___:), reached from here because ExecBlock's methods
	resolve Python classes through this one (ExecBlock class >>
	___pyAttrsClass___)."

	^ BoundMethod ___annotationsComputedBy___: anAnnotate

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___builtinsFor___: aBlock [
	"``func.__builtins__'' for a nested def, lambda or comprehension block --
	the builtins namespace it resolves free names against.

	READ OUT OF __globals__, exactly as CPython does: the value is the
	``__builtins__'' entry of the function's globals when there is one, and the
	inherited builtins namespace when there is not.  Going through the globals
	view rather than straight to the builtins module is what makes a module that
	binds its own ``__builtins__'' report that binding for the functions defined
	in it.

	NEVER NIL, unlike ___globalsFor___: beside it.  A block whose __module__ is
	still the ``<closure>'' placeholder has no globals to consult and gets an
	AttributeError for __globals__, but it still HAS builtins -- ``len'' resolves
	in it -- so answering the real namespace is the true answer rather than a
	stand-in.  This is also why the two differ: __globals__ names a place the
	function may genuinely be unable to identify; __builtins__ does not.

	The one memoised ``PyModuleDict on:'' view, so this is the identical object
	the defining module's bare ``__builtins__'' and BoundMethod >> __builtins__
	answer -- test_funcattrs compares them with assertIs."

	| view found |
	view := self ___globalsFor___: aBlock.
	view isNil ifFalse: [
		found := [view @env0:at: #'__builtins__' otherwise: nil]
			@env0:on: AbstractException do: [:ex | ex @env0:return: nil].
		found isNil ifFalse: [^ found]].
	^ (Python @env0:at: #'PyModuleDict') @env0:___forModuleNamed___: 'builtins'

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___capturesARunScope___: aValue [
	"Does aValue, a compiled __annotate__, refer to the locals of a scope that can
	run again?  A module's body, its initialize, runs once."

	| method |
	(aValue isKindOf: ExecBlock) ifFalse: [^ false].
	aValue staticLink == nil ifTrue: [^ false].
	method := aValue method homeMethod.
	^ (method selector == #'initialize'
		and: [method inClass ~~ nil
		and: [method inClass inheritsFrom: (Python at: #'module')]]) not

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___checkCodeWrite___: aBlock value: aValue [
	"``f.__code__ = g.__code__'' is refused when the two describe DIFFERENT
	NUMBERS OF FREE VARIABLES -- CPython raises

	    ValueError: b() requires a code object with 0 free vars, not 1

	and it is not a formality.  A function's cells and its code have to agree
	about how many free variables there are; installing code that expects a
	different number leaves the two describing different closures, and the
	damage shows up at the next call rather than at the assignment.

	The count comes from co_freevars, which FunctionDefAst stamps from the same
	free-variable set it builds __closure__ from -- so the check cannot disagree
	with the cells it protects.

	Silent when either side is not a code object: the TYPE check in
	___checkFunctionWrite___: owns that error, and reporting it twice with two
	different exceptions would be worse than reporting it once."

	"``fnName'' rather than ``name'': a class-side method already has ``name'' in
	scope (Behavior's), and redeclaring it is CompileError 1030."
	| c cur fnName |
	c := self ___pyClassNamed___: #'PyCode'.
	c isNil ifTrue: [^ self].
	(aValue isKindOf: c) ifFalse: [^ self].
	cur := self slotAt: aBlock attr: '__code__'.
	(cur notNil and: [cur isKindOf: c]) ifFalse: [^ self].
	(cur ___freevarCount___) == (aValue ___freevarCount___) ifTrue: [^ self].
	fnName := self slotAt: aBlock attr: '__name__'.
	^ (System myUserProfile symbolList objectNamed: #'ValueError')
		@env1:___signal___: ((fnName isNil ifTrue: ['function'] ifFalse: [fnName asString])
			, '() requires a code object with '
			, cur ___freevarCount___ printString
			, ' free vars, not '
			, aValue ___freevarCount___ printString)

]

{ #category : 'Grail-Write Guards' }
ExecBlockAttrs class >> ___checkFunctionDelete___: aName [
	"``delattr'' has its OWN rules, and they are not simply ``the same as
	setattr''.  test_funcattrs checks both directions for every guarded attribute
	(its cannot_set_attr helper fails unless setattr AND delattr each raise), and
	the answers differ:

	  * read-only     -> AttributeError, as for the write;
	  * __name__ / __qualname__ / __code__ -> TypeError, phrased as the SET
	    message, because CPython routes the delete through the same setter with a
	    NULL value;
	  * __defaults__  -> LEGAL, clearing them to None (handled by the caller, not
	    refused here).

	Answers true when the caller should carry on and clear the slot, false when
	the name is not one of these."

	| sym |
	sym := aName asSymbol.
	(self ___readOnlyFunctionAttrs___ includes: sym) ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'AttributeError')
			@env1:___signal___: 'readonly attribute'].
	((sym == #'__name__') or: [(sym == #'__qualname__')]) ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'TypeError')
			@env1:___signal___: (sym asString , ' must be set to a string object')].
	sym == #'__code__' ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'TypeError')
			@env1:___signal___: '__code__ must be set to a code object'].
	"``__type_params__'' refuses the delete for the reason this method's comment
	gives generally: CPython routes it through the setter with a NULL value, and
	func_set_type_params has no clearing path, so the SET message is what comes
	back.  It is NOT like __defaults__, whose delete is legal and clears to None.

	Before this branch the name was not in the table the caller searches -- it is
	a slot -- so the delete reported ``AttributeError: __type_params__'' for an
	attribute every function has."
	sym == #'__type_params__' ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'TypeError')
			@env1:___signal___: '__type_params__ must be set to a tuple'].
	"``del f.__annotate__'' is refused outright (function___annotate___set_impl);
	``del f.__annotations__'' is legal and is the caller's (ExecBlock >>
	__delattr__:)."
	sym == #'__annotate__' ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'TypeError')
			@env1:___signal___: '__annotate__ cannot be deleted'].
	^ false

]

{ #category : 'Grail-Write Guards' }
ExecBlockAttrs class >> ___checkFunctionWrite___: aName value: aValue [
	"CPython's func_set_* guards, which Grail had NONE of: every write to a
	function attribute was accepted, including the ones that leave the object
	incoherent.  ``f.__name__ = 7'' put an integer where every traceback, repr and
	pickle expects a string; ``f.__closure__ = ()'' discarded the cells the body
	reads; ``f.__defaults__ = 7'' left a non-tuple where the call path expects one.
	None of it raised, and the damage surfaced later, somewhere else -- which is
	the whole reason CPython checks at the point of assignment.

	TWO KINDS OF RULE, with a DIFFERENT exception each, so they are not
	interchangeable: read-only attributes raise AttributeError (there is no
	setter), type-checked ones raise TypeError (there is a setter and the VALUE is
	what is wrong).

	The rules mirror BoundMethod class>>___checkFunctionAttrWritable___:writing:,
	which has enforced them for methods all along; only the read-only wording
	differs, per CPython."

	| sym |
	sym := aName asSymbol.
	(self ___readOnlyFunctionAttrs___ includes: sym) ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'AttributeError')
			@env1:___signal___: 'readonly attribute'].
	(sym == #'__name__' or: [sym == #'__qualname__']) ifTrue: [
		(aValue isKindOf: CharacterCollection) ifFalse: [
			^ (System myUserProfile symbolList objectNamed: #'TypeError')
				@env1:___signal___: (sym asString , ' must be set to a string object')].
		^ self].
	sym == #'__code__' ifTrue: [
		| c |
		c := self ___pyClassNamed___: #'PyCode'.
		(c notNil and: [(aValue isKindOf: c) not]) ifTrue: [
			^ (System myUserProfile symbolList objectNamed: #'TypeError')
				@env1:___signal___: '__code__ must be set to a code object'].
		^ self].
	sym == #'__defaults__' ifTrue: [
		| t none |
		t := self ___pyClassNamed___: #'tuple'.
		none := System myUserProfile symbolList objectNamed: #'None'.
		(aValue == none or: [aValue isNil]) ifTrue: [^ self].
		(t notNil and: [(aValue isKindOf: t) not]) ifTrue: [
			^ (System myUserProfile symbolList objectNamed: #'TypeError')
				@env1:___signal___: '__defaults__ must be set to a tuple object'].
		^ self].
	"``__type_params__'' takes a tuple and, unlike __defaults__ beside it, NOT
	None: CPython's func_set_type_params has no NULL-clearing path, so ``del''
	fails the same tuple check a bad assignment does -- see
	___checkFunctionDelete___ for the delete half.

	The MESSAGE is deliberately not the __defaults__ wording one branch up:
	CPython says ``must be set to a tuple'' here and ``must be set to a tuple
	object'' there, and test_funcattrs reads the text.  Copying the neighbour
	would have been the natural mistake.

	Before this branch a write was simply ACCEPTED -- ``f.__type_params__ = 42''
	stored the integer, so a later read handed a non-iterable to code that
	unpacks it."
	"The two PEP 649 names follow the rule every kind of function shares."
	(sym == #'__annotate__' or: [sym == #'__annotations__']) ifTrue: [
		^ BoundMethod ___checkAnnotationWrite___: sym value: aValue].
	sym == #'__type_params__' ifTrue: [
		| t |
		t := self ___pyClassNamed___: #'tuple'.
		(t notNil and: [(aValue isKindOf: t) not]) ifTrue: [
			^ (System myUserProfile symbolList objectNamed: #'TypeError')
				@env1:___signal___: '__type_params__ must be set to a tuple'].
		^ self].
	^ self

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureBaseDepthFrom___: aBlock cells: cells [
	"How many ``VariableContext>>parent'' hops separate the FUNCTION's captured
	context from the one its READER blocks were created in.  Answers nil when
	it cannot be established, which makes the caller fall back to the stored
	cells.

	Usually zero, and it was assumed zero -- wrongly.  A def WITH DEFAULTS is
	emitted inside an extra block that holds the evaluated defaults,

	    f := ([:___defs___ | | ___default_a___ |
	             ___default_a___ := ___defs___ at: 1.
	             [:pos :kw | ... ] ] value: { 1 })
	           shallowCopy ... ___pyClosure___: { PyCell reader: [x] }

	-- and the ___pyClosure___: cascade is OUTSIDE that wrapper.  So the
	function's staticLink is the WRAPPER's context while the readers were
	created one level further out, and a walk starting at the function landed
	on the defaults: ``f.__closure__[0].cell_contents'' answered 1 (the default
	for ``a'') instead of the captured variable.  Silently, and with a value of
	an entirely unrelated kind.

	MEASURED, not inferred from the ``___default_'' naming convention: at the
	moment the def-time stamp runs, the function and its cells belong to one
	activation, so the reader's own context can simply be FOUND in the
	function's parent chain.  A structural property of the def site, so it is
	recorded once beside the cells."

	| target vc depth |
	(cells isNil or: [cells isEmpty]) ifTrue: [^ nil].
	target := [(cells at: 1) ___siteBlock___]
		on: AbstractException do: [:ex | ex return: nil].
	target isNil ifTrue: [^ nil].
	target := [target staticLink] on: Error do: [:ex | ex return: nil].
	target isNil ifTrue: [^ nil].
	vc := [aBlock staticLink] on: Error do: [:ex | ex return: nil].
	depth := 0.
	[vc notNil] whileTrue: [
		vc == target ifTrue: [^ depth].
		vc := vc parent.
		depth := depth + 1].
	^ nil

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureCellOfKind___: aKind context: aVariableContext slot: anIndex [
	"The cell over one binding, which aVariableContext has at anIndex; aKind is
	the third element of ___closureSlotForReader___:named:'s answer, or nil."

	aKind == #'class' ifTrue: [
		^ self ___ownClassCellOr___:
			(PyCell ___ownClassCellWhere___: [aVariableContext at: anIndex])].
	aKind == #'carried' ifTrue: [
		^ PyCell reader: [(aVariableContext at: anIndex) value]].
	^ PyCell ___overContext___: aVariableContext slot: anIndex

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureFor___: aBlock [
	"``func.__closure__'' -- built ON DEMAND over THIS function's own captured
	context.

	The bug this exists for: the def-time stamp goes through
	staticSlotAt:attr:put:, which is keyed by def SITE and skips a repeat
	write.  That is right for __name__ and __code__, which every evaluation of
	a def produces identically, and wrong for cells, which capture one
	particular activation -- so ``mk(20).__closure__[0].cell_contents''
	answered ``mk(10)'''s value.  Quietly: a plausible number, from a different
	call, with nothing raised, while ``mk(20)()'' itself was correct all along.

	The per-activation state does not have to be STORED, which was the wrong
	turn in the earlier analysis: ``aBlock staticLink'' IS the enclosing
	activation's VariableContext, already on the function object.  Walk the
	template's lexical levels up from it and the cells can be made fresh, so
	nothing is retained per activation and the def-site table gets SMALLER
	rather than larger.

	MEMOISED PER FUNCTION OBJECT, but only once ``__closure__'' has actually
	been read.  CPython's ``f.__closure__ is f.__closure__'' holds and
	test_scope compares cells with ``is'', so handing back a fresh tuple per
	read would break code that is currently correct.  The per-object table
	holds its keys strongly, so this does retain the function -- but only for
	functions somebody REFLECTED on, which is a vanishing fraction of the defs
	a session evaluates.  Contrast storing at def time, which would retain
	every closure ever created.

	Falls back to the stored cells whenever the site could not be decoded or
	the context walk does not reach a slot -- the old behaviour, rather than a
	guess or an error."

	| tmpl base cells depth |
	tmpl := self ___closureTemplateFor___: aBlock.
	tmpl isNil ifTrue: [^ self ___storedClosureOf___: aBlock].
	base := [aBlock staticLink] on: Error do: [:ex | ex return: nil].
	base isNil ifTrue: [^ self ___storedClosureOf___: aBlock].
	"Step out to the context the READERS were created in before applying each
	cell's own lexical level -- see ___closureBaseDepthFrom___:cells:.  A nil
	depth means it could not be established, so the stored cells stand."
	depth := self staticSlotAt: aBlock attr: '___closureBaseDepth___'.
	depth isNil ifTrue: [^ self ___storedClosureOf___: aBlock].
	depth timesRepeat: [
		base := base isNil ifTrue: [nil] ifFalse: [base parent]].
	base isNil ifTrue: [^ self ___storedClosureOf___: aBlock].
	cells := Array new: tmpl size.
	1 to: tmpl size do: [:i | | d vc slot |
		d := tmpl at: i.
		vc := base.
		(d at: 1) timesRepeat: [
			vc := vc isNil ifTrue: [nil] ifFalse: [vc parent]].
		slot := d at: 2.
		(vc isNil or: [slot < 1 or: [slot > vc size]]) ifTrue: [
			^ self ___storedClosureOf___: aBlock].
		cells at: i put: (self ___closureCellOfKind___: (d size > 2 ifTrue: [d at: 3] ifFalse: [nil])
			context: vc slot: slot)].
	^ self ___keepClosure___: cells for: aBlock

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureName___: anIndex in: names [
	"The name of the anIndex-th free variable in names, or nil when names
	does not reach it."

	(names isNil or: [anIndex > names size]) ifTrue: [^ nil].
	^ names at: anIndex

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureNamesOf___: aCode [
	"The free variable names aCode records (``co_freevars''), in cell order, or
	nil when it is not a code object or records none."

	aCode isNil ifTrue: [^ nil].
	^ [aCode dynamicInstVarAt: #'___freevars___']
		on: AbstractException do: [:ex | ex return: nil]

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureSlotForReader___: aCell named: aName [
	"Decode one def-site cell into { lexicalLevel. vcSlot }, or nil when it
	cannot be decoded.

	The def-time stamp emits ``PyCell reader: [x]'' -- a block whose ONLY temp
	is the free variable, so the block's own method names it and
	``_argsAndTempsOffsets'' says where it lives.  That encoding is documented
	on GsNMethod: the low 8 bits are the number of ``VariableContext>>parent''
	hops to the defining context, and the high bits are a signed offset*256,
	positive when the variable is in a context (rather than on the stack) and
	zero-based with respect to instVar 0.  GsProcess>>_frameContentsAt: is the
	kernel's own reader of the same encoding, and this walks it the same way.

	Answers nil rather than guessing whenever the shape is not the one the
	stamp emits -- no reader, more than one temp, a stack-allocated variable,
	or a temp that is not the free variable aName (nil when the code object
	names none).  The caller then falls back to the stored cells, which is the
	old behaviour: correct where we can prove it, unchanged where we cannot.

	THE NAME IS CHECKED because one temp is not proof that it is the variable.
	A lambda in a method of a function-local class reads an enclosing
	function's name through the class cell, ``[self ___classCell___: ... of:
	D]'', and that block's one entry is ``self'': decoded, its cell answered
	the method's receiver where CPython has the variable's value (#2822).  The
	temp is the name itself, or ``___name___'' for a name that is a Smalltalk
	pseudo-variable (NameAst class >> ___transportIdentifierFor___:).

	Two blocks read another temp on purpose, and the answer has a third
	element that says which.  #class: the cell of a class-body lambda's
	``__class__'' (PyCell class >> ___ownClassCellWhere___:) names the variable
	that holds the class.  #carried: in a class body built through IR, an
	enclosing function's variable is read by a block that the temp
	``___irCell_<i>___'' holds (ClassBuildIREmitter >> readOfCarriedLeaf:)."

	| r meth names offs o temp kind |
	aCell isNil ifTrue: [^ nil].
	r := aCell ___siteBlock___.
	r isNil ifTrue: [^ nil].
	meth := r method.
	meth isNil ifTrue: [^ nil].
	names := meth argsAndTemps.
	offs := meth _argsAndTempsOffsets.
	(names isNil or: [offs isNil]) ifTrue: [^ nil].
	(names size == 1 and: [offs size == 1]) ifFalse: [^ nil].
	temp := (names at: 1) asString.
	aCell ___classBlock___ notNil
		ifTrue: [kind := #'class']
		ifFalse: [
			(temp size > 10 and: [(temp copyFrom: 1 to: 10) = '___irCell_'])
				ifTrue: [kind := #'carried']
				ifFalse: [
					(aName isNil or: [temp = aName asString
						or: [temp = ('___' , aName asString , '___')]]) ifFalse: [^ nil]]].
	o := offs at: 1.
	(o isKindOf: Integer) ifFalse: [^ nil].
	o > 0 ifFalse: [^ nil].
	kind isNil ifFalse: [
		^ { o bitAnd: 16rFF. (o bitShift: -8) + 1 - VariableContext instSize. kind }].
	^ { o bitAnd: 16rFF. (o bitShift: -8) + 1 - VariableContext instSize }

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___closureTemplateFor___: aBlock [
	"The decoded { lexicalLevel. vcSlot } pairs for this DEF SITE, or nil when
	the site cannot be decoded.

	Def-site data, and stored as such: the slots a def's free variables occupy
	are a property of the compiled code, identical for every evaluation.  Only
	the CONTEXT they are read from varies, and that comes from the function
	object.  The failure answer is memoised too (as #none), so a site that
	cannot be decoded is not re-decoded on every attribute read."

	| cached cells tmpl names |
	cached := self staticSlotAt: aBlock attr: '___closureTemplate___'.
	cached isNil ifFalse: [^ cached == #none ifTrue: [nil] ifFalse: [cached]].
	cells := self staticSlotAt: aBlock attr: '__closure__'.
	(cells isNil or: [cells isEmpty]) ifTrue: [^ nil].
	names := self ___closureNamesOf___: (self staticSlotAt: aBlock attr: '__code__').
	tmpl := Array new: cells size.
	1 to: cells size do: [:i | | d |
		d := self ___closureSlotForReader___: (cells at: i)
			named: (self ___closureName___: i in: names).
		d isNil ifTrue: [
			self staticSlotAt: aBlock attr: '___closureTemplate___' put: #none.
			^ nil].
		tmpl at: i put: d].
	self staticSlotAt: aBlock attr: '___closureTemplate___' put: tmpl.
	^ tmpl

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___committedSlotsStale___ [
	"A module was bound from the repository (importlib class >>
	___restoreCanonicalFunctionSlots___): the committed function-slot records
	may now describe functions this session can reach, so the next read that
	misses merges them (___mergeCommittedSlots___).  Writes only this
	session's temps."

	SessionTemps current removeKey: #'GrailFunctionSlotsCurrent' ifAbsent: [].
	^ self

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___copyHolder___: aDictionary [
	"A new dictionary of aDictionary's class with its entries, so a committed
	record's entry can be put in a session table and written there without
	writing the record."

	| copy |
	copy := aDictionary class new.
	aDictionary keysAndValuesDo: [:k :v | copy at: k put: v].
	^ copy

]

{ #category : 'Grail-Defaults' }
ExecBlockAttrs class >> ___defaultedParamNamesFor___: aBlock [
	"The TRAILING positional parameters that have defaults, in declaration
	order, or nil when the signature spec is not available.

	Kinds 0 and 1 only (POSITIONAL_ONLY, POSITIONAL_OR_KEYWORD): CPython puts
	keyword-only defaults in __kwdefaults__, which Grail carries separately.  A
	parameter WITH a default is a three-element spec entry and one without is a
	two-element entry, so the third slot is the test -- see
	FunctionDefAst>>emitSignatureEntryFor:."

	| spec wanted |
	spec := self slotAt: aBlock attr: '__signature_spec__'.
	spec isNil ifTrue: [^ nil].
	wanted := OrderedCollection new.
	spec do: [:entry |
		(entry size >= 3 and: [(entry at: 2) <= 1]) ifTrue: [
			wanted add: (entry at: 1) asString]].
	^ wanted

]

{ #category : 'Grail-Defaults' }
ExecBlockAttrs class >> ___defaultsFor___: aBlock [
	"``func.__defaults__'' -- a tuple of the evaluated defaults of the TRAILING
	positional parameters, or None when the def declares none.  nil when it
	cannot be determined, which leaves the attribute missing as before rather
	than answering a value that might be wrong.

	It was missing outright: ``f.__defaults__'' was an AttributeError for every
	function, though it is an attribute every Python function has, and one that
	inspect and functools both read.

	SYNTHESISED, NOT STORED, and deliberately not faked.  Answering None
	unconditionally would have closed test_blank_func_defaults on the spot and
	made ``def f(a=1, b=2)'' report None as well -- trading a visible failure
	for a quiet lie in the far more common case.  What makes None honest here
	is that the same walk finds the real values when there are any.

	Only kinds 0 and 1 (POSITIONAL_ONLY, POSITIONAL_OR_KEYWORD) count: CPython
	puts keyword-only defaults in __kwdefaults__, which Grail already carries
	separately.  The signature spec records a parameter WITH a default as a
	three-element entry and one without as a two-element entry, so the presence
	of the third slot is the test -- see FunctionDefAst>>emitSignatureEntryFor:."

	| wanted base values |
	wanted := self ___defaultedParamNamesFor___: aBlock.
	wanted isNil ifTrue: [^ (System myUserProfile symbolList objectNamed: #'None')].
	wanted isEmpty ifTrue: [^ (System myUserProfile symbolList objectNamed: #'None')].
	base := [aBlock staticLink] on: Error do: [:ex | ex return: nil].
	base isNil ifTrue: [^ nil].
	values := Array new: wanted size.
	1 to: wanted size do: [:i | | d vc slot |
		d := self ___defaultSlotFor___: aBlock param: (wanted at: i).
		d isNil ifTrue: [^ nil].
		vc := base.
		(d at: 1) timesRepeat: [vc := vc isNil ifTrue: [nil] ifFalse: [vc parent]].
		slot := d at: 2.
		(vc isNil or: [slot < 1 or: [slot > vc size]]) ifTrue: [^ nil].
		values at: i put: (vc at: slot)].
	^ (ExecBlock ___pyTupleClass___) perform: #'withAll:' env: 0 withArguments: { values }

]

{ #category : 'Grail-Defaults' }
ExecBlockAttrs class >> ___defaultSlotFor___: aBlock name: aName [
	"Where the evaluated default named ``aName'' lives, as { hops. vcSlot }
	from aBlock's captured context, or nil when it cannot be located.

	A def with defaults is emitted inside a wrapper block that evaluates each
	one ONCE into a temp:

	    f := ([ | ___default_a___ |
	             ___default_a___ := 1.
	             [:pos :kw | ... ifFalse: [___default_a___] ] ] value)

	so the value is already computed and simply has to be found.  The function
	block references those temps, so they are in ITS OWN argsAndTemps with the
	documented offset encoding -- the same one GsProcess>>_frameContentsAt:
	reads, and the same one the closure cells are decoded with.

	The lexical level is taken as it comes and reduced by one rather than
	assumed to be 1: a name at level 0 would be the function's own runtime
	context, which does not exist for a function nobody is calling, and level N
	is N-1 hops from the captured context that IS reachable.  Answers nil below
	level 1, which is the honest answer for a temp this walk cannot see."

	| meth names offs idx o |
	meth := [aBlock method] on: Error do: [:ex | ex return: nil].
	meth isNil ifTrue: [^ nil].
	names := meth argsAndTemps.
	offs := meth _argsAndTempsOffsets.
	(names isNil or: [offs isNil]) ifTrue: [^ nil].
	idx := nil.
	1 to: names size do: [:i |
		(idx isNil and: [(names at: i) asString = aName]) ifTrue: [idx := i]].
	(idx isNil or: [idx > offs size]) ifTrue: [^ nil].
	o := offs at: idx.
	(o isKindOf: Integer) ifFalse: [^ nil].
	o > 0 ifFalse: [^ nil].
	"LEVEL 0 FROM THE IR ARM.  A text-compiled closure records the wrapper's
	temp one lexical level up (level 1, so zero hops); an IR-built closure
	records the SAME place as level 0, with the same slot.  A default temp
	only ever lives in the def's wrapper -- the closure's immediate
	staticLink -- on either arm, so level 0 here means zero hops too.  It used
	to mean nil, and every nested def under IR (the default since #1087) had
	no __defaults__: FastAPI read a nested endpoint's ``q: list[Item] =
	Query(...)'' as having no Query at all."
	(o bitAnd: 16rFF) < 1 ifTrue: [
		^ { 0. (o bitShift: -8) + 1 - VariableContext instSize }].
	^ { (o bitAnd: 16rFF) - 1. (o bitShift: -8) + 1 - VariableContext instSize }

]

{ #category : 'Grail-Defaults' }
ExecBlockAttrs class >> ___defaultSlotFor___: aBlock param: pname [
	"Where parameter pname's evaluated default lives (see
	___defaultSlotFor___:name:), under either spelling the compiler gives it: a
	def's ``___default_<name>___'', or a lambda's
	``___lamdef_<name>_<line>_<col>___'' -- the source position keeps two
	lambdas in one scope apart.  Lambdas had no __defaults__ at all because
	only the first spelling was looked for."

	| d meth prefix |
	d := self ___defaultSlotFor___: aBlock name: '___default_' , pname , '___'.
	d isNil ifFalse: [^ d].
	meth := [aBlock method] on: Error do: [:ex | ex return: nil].
	meth isNil ifTrue: [^ nil].
	prefix := '___lamdef_' , pname , '_'.
	(meth argsAndTemps ifNil: [#()]) do: [:n | | s rest |
		s := n asString.
		((s size > (prefix size + 3)) and: [(s copyFrom: 1 to: prefix size) = prefix
			and: [(s copyFrom: s size - 2 to: s size) = '___']]) ifTrue: [
				"the rest must be exactly <digits>_<digits>, or a parameter named
				like ``x_3'' would claim x's temp"
				rest := s copyFrom: prefix size + 1 to: s size - 3.
				((rest occurrencesOf: $_) = 1 and: [(rest reject: [:c | c isDigit or: [c = $_]]) isEmpty])
					ifTrue: [^ self ___defaultSlotFor___: aBlock name: s]]].
	^ nil

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___defSitesStampedBy___: aModuleName [
	"The def sites aModuleName's running body stamped first in this session
	(___noteDefSiteStamped___:), and forget them: their methods, or an empty
	collection when the body is not running or stamped none.  A note left by an
	earlier run of the body -- one that failed before it was recorded -- names
	another run's records and is dropped."

	| sites entry |
	sites := SessionTemps current at: #'GrailBodyDefSites' otherwise: nil.
	sites isNil ifTrue: [^ #()].
	entry := sites removeKey: aModuleName asString ifAbsent: [nil].
	entry isNil ifTrue: [^ #()].
	(entry at: 1) == (importlib ___pendingBodyRecordsOf___: aModuleName)
		ifFalse: [^ #()].
	^ entry at: 2

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___deployDefSite___: aMethod into: aRecord previous: aPrevious [
	"Add to aRecord's def-site half (___deployRecordOf___:into:previous:) the
	stamps this session wrote for the def site aMethod compiles, or, when it
	wrote none, what aPrevious -- the module's committed record, or nil -- has
	for it."

	| holder |
	((aRecord at: 1) includesKey: aMethod) ifTrue: [^ self].
	holder := self ___recordableCopyOf___: (self staticSlotTable at: aMethod ifAbsent: [nil])
		seeded: (SessionTemps current at: #'GrailFunctionSlotsSeeded' otherwise: nil)
		keep: [:k :v | (self ___deploySlotNames___ includes: k)
			and: [self ___isRecordableSlotValue___: v depth: 0 lenient: false]].
	(holder isNil and: [aPrevious notNil])
		ifTrue: [holder := (aPrevious at: 1) at: aMethod otherwise: nil].
	holder isNil ifFalse: [(aRecord at: 1) at: aMethod put: holder]

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___deployDefSitesOf___: aModuleName into: aRecord previous: aPrevious [
	"Add to aRecord's def-site half every def site aModuleName's body stamped in
	this run (___defSitesStampedBy___:), whether or not the walk of its globals
	and classes reached a function the def made: one held only in a dict, a
	list or a functools.partial has no other way in (#2936).  Only the def sites
	whose functions say they are aModuleName's (___holder___:namesModule:): the
	body also stamps other modules' defs, whose records are their own.

	And keep what aPrevious has for such a def site this run neither stamped
	nor reached, while its method is still installed
	(___isInstalledDefSite___:).  A def site's stamps are the same every time
	it runs, so such an entry is never wrong; a body run again over its
	committed globals need not make every function again.  A rebuild compiles
	new methods, and an old one's entry goes with it."

	(self ___defSitesStampedBy___: aModuleName) do: [:meth |
		(self ___holder___: (self staticSlotTable at: meth ifAbsent: [nil])
			namesModule: aModuleName)
				ifTrue: [self ___deployDefSite___: meth into: aRecord previous: aPrevious]].
	aPrevious isNil ifTrue: [^ self].
	(aPrevious at: 1) keysAndValuesDo: [:meth :slots |
		(((aRecord at: 1) includesKey: meth) not
			and: [(self ___holder___: slots namesModule: aModuleName)
				and: [self ___isInstalledDefSite___: meth]])
					ifTrue: [(aRecord at: 1) at: meth put: slots]]

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___deployRecordOf___: aBlock into: aRecord previous: aPrevious [
	"Add to aRecord -- { def-site method -> slots. function -> { slots. dict } },
	importlib class >> ___recordFunctionSlotsOf___:name: -- what this session's
	tables hold for aBlock that a later session binding the deployed module
	cannot make again: the stamps its def wrote (___deploySlotNames___), and its
	per-object entries -- the names and ``__wrapped__'' functools.wraps gave
	a wrapper.

	Only entries this session WROTE.  One ___mergeCommittedSlots___ brought in
	belongs to the record it came from, and copying it here would make this
	module's record hold another module's functions.  A function this session
	has no entry for keeps what aPrevious -- the module's committed record, or
	nil -- has for it: a body run again over its committed globals (an app's
	``__main__'') need not make every function again, and one it did not make
	still has the names it was deployed with.

	Plain values only (___isRecordableSlotValue___:depth:lenient:): the record
	commits with the deployment, and nothing a session keeps per function -- a
	closure's cells, a FunctionType's globals, a defaults cell -- belongs in a
	commit."

	| seeded slots dict before |
	seeded := SessionTemps current at: #'GrailFunctionSlotsSeeded' otherwise: nil.
	self ___deployDefSite___: aBlock method into: aRecord previous: aPrevious.
	((aRecord at: 2) includesKey: aBlock) ifTrue: [^ self].
	before := aPrevious isNil ifTrue: [nil] ifFalse: [(aPrevious at: 2) at: aBlock otherwise: nil].
	slots := self ___recordableCopyOf___: (self slotTable at: aBlock ifAbsent: [nil])
		seeded: seeded
		keep: [:k :v | (#('__closure__' '___grailGlobals___' '__kwdefaults__' '__defaults__') includes: k) not
			and: [self ___isRecordableSlotValue___: v depth: 0
				lenient: (k = '__type_params__')]].
	dict := self ___recordableCopyOf___: (self table at: aBlock ifAbsent: [nil])
		seeded: seeded
		keep: [:k :v | self ___isRecordableSlotValue___: v depth: 0
			lenient: (k = '__wrapped__')].
	before isNil ifFalse: [
		slots isNil ifTrue: [slots := before at: 1].
		dict isNil ifTrue: [dict := before at: 2]].
	(slots isNil and: [dict isNil]) ifTrue: [^ self].
	(aRecord at: 2) at: aBlock put: { slots. dict }

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___deploySlotNames___ [
	"The def-site stamps a deployed module's record keeps: what the def wrote
	and a later session reads (___deployRecordOf___:into:previous:).  Not
	``__closure__'' or ``__kwdefaults__'', which hold the FIRST activation's
	cells -- a later session builds a function's cells from its own context
	(___closureFor___:, from the template recorded here)."

	^ #('__name__' '__qualname__' '__module__' '__doc__' '__code__'
		'__signature_spec__' '___typeParamNames___' '__annotate__'
		'___generatedAnnotate___' '___annotateCode___'
		'___closureTemplate___' '___closureBaseDepth___')

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___globalsFor___: aBlock [
	"``func.__globals__'' -- the live module namespace the block was defined in,
	or nil when it cannot be identified.

	WHY HERE AND NOT ON ExecBlock.  ExecBlock is a kernel class, and ExecBlock.gs
	compiles with only Globals on the symbol list (see its header), so a method
	there cannot name a per-user Python global; ExecBlockAttrs is one of Grail's
	OWN classes, and ExecBlock >> __getattr__ already routes a miss through here.
	Same reason __defaults__ and __closure__ live here.  (While 3.7.x was
	supported the reason was stronger still: ExecBlock.gs was filed into the
	SHARED SystemUser base there, so a method on it belonged to every user of the
	extent at once.)

	RESOLVED THROUGH ``__module__'', which FunctionDefAst stamps unconditionally
	on every def and lambda for exactly this class of reason -- a block has no
	receiver to forward a module question to.  So the name is already on the
	object and this is a single sys.modules lookup, rather than the scan over
	every loaded module's __file__ that PyFrame >> f_globals has to do (it starts
	from a code object's co_filename and has no name to work with).

	THE VIEW, NOT A COPY.  ``PyModuleDict on:'' memoises one view per module per
	session precisely so that ``mod.__dict__'', ``globals()'' and this all answer
	the identical object -- which is what makes ``f.__globals__ is globals()''
	true rather than merely equal, and what lets a write through one be seen by
	the others.

	Answers nil -- an AttributeError to the caller -- for a block whose
	__module__ is still the ``<closure>'' placeholder or names no loaded module.
	A None would be worse: every real function HAS globals, so None would invite
	``f.__globals__.get(...)'' to fail with a TypeError far from the cause,
	whereas the AttributeError says the thing that is actually true -- this
	callable cannot say where it was defined."

	"THE DEF-TIME __module__, NOT THE CURRENT ONE.  __module__ is WRITABLE and
	functools.update_wrapper writes it: a wrapper takes the WRAPPED function's
	__module__, which is right for __module__ and wrong for __globals__ --
	CPython's func_globals is fixed when the def runs.  Reading the current
	slot made every wrapper of a function from another module report THAT
	module's namespace (``w.__globals__ is inner.__globals__'', measured) and
	resolve its own globals there; test_annotationlib's
	test_stock_annotations_on_wrapper asserts they differ.  The def-time stamp
	lives in the static slot, which a runtime setattr never touches; the
	per-object slot is the fallback for a block stamped only that way."

	| mod holder given cls |
	"A function ``types.FunctionType'' built has the globals it was GIVEN
	(___stampReusedFunction___:code:globals:spec:), as CPython's func_new records
	them -- not those of the module its own def is written in."
	holder := self slotTable at: aBlock ifAbsent: [nil].
	holder == nil ifFalse: [
		given := holder at: '___grailGlobals___' ifAbsent: [nil].
		given == nil ifFalse: [^ given]].
	"A function exec() or eval() made has the globals mapping that call was
	handed, stamped at its def site (ExecBlock >> ___pyDoitGlobals___:): its
	__module__ names whatever ``__name__'' that mapping held, which need not be
	a module at all (#2783)."
	given := self staticSlotAt: aBlock attr: '___grailGlobals___'.
	given == nil ifFalse: [
		^ ((Python at: #builtins) ___instance___) @env1:___doitGlobalsCurrent___: given].
	"A def nested in a method of a class exec() made is not stamped -- the
	method's source cannot name the doit's scope (AbstractNode >>
	___isInAClassMethod___) -- but the class records the mapping."
	cls := [aBlock method homeMethod inClass] on: AbstractException do: [:ex | ex return: nil].
	(cls notNil and: [cls isBehavior]) ifTrue: [
		cls isMeta ifTrue: [cls := cls thisClass].
		given := [cls @env1:___dynamicClassAttr___: #'___grailDoitGlobals___']
			on: AbstractException do: [:ex | ex return: nil].
		given == nil ifFalse: [
			^ ((Python at: #builtins) ___instance___) @env1:___doitGlobalsCurrent___: given]].
	mod := self staticSlotAt: aBlock attr: '__module__'.
	mod == nil ifTrue: [mod := self slotAt: aBlock attr: '__module__'].
	^ (Python @env0:at: #'PyModuleDict') @env0:___forModuleNamed___: mod

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___holder___: aHolder namesModule: aModuleName [
	"Does aHolder -- a def site's stamps -- say its functions belong to
	aModuleName: is the ``__module__'' it was stamped with that name?

	A body runs other modules' code, and their defs are stamped while it runs:
	_typing's lazy-value ``evaluate'' for every PEP 695 bound typing's body
	writes, a decorator's wrapper, a dataclass helper.  Their def sites belong
	in their own modules' records, not in this one's (#2936).  Recorded under
	typing, _typing's evaluate was seeded into later sessions before they had
	stamped it, and its frame -- which _typing hides by its __code__ -- showed
	in tracebacks again."

	| mod |
	aHolder isNil ifTrue: [^ false].
	mod := aHolder at: '__module__' ifAbsent: [nil].
	^ (mod isKindOf: CharacterCollection) and: [mod asString = aModuleName asString]

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___isInstalledDefSite___: aMethod [
	"Is aMethod's home method -- aMethod itself, or the method aMethod is a
	block of -- still the one its class has under its selector?  Not once a
	rebuild has compiled a new one (___deployDefSitesOf___:into:previous:).

	The class's persistent methods are asked too: a def whose name was bound
	again has this session's dispatcher under its selector (#4044)."

	| home cls installed |
	home := aMethod homeMethod.
	cls := home inClass.
	cls == nil ifTrue: [^ false].
	(cls compiledMethodAt: home selector environmentId: home environmentId otherwise: nil)
		== home ifTrue: [^ true].
	installed := cls persistentMethodDictForEnv: home environmentId.
	^ installed ~~ nil and: [(installed at: home selector otherwise: nil) == home]

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___isRecordableSlotValue___: aValue depth: aDepth lenient: lenient [
	"May aValue go into a deployed module's committed function-slot record?
	None, booleans, numbers, strings, classes, functions, code objects, and
	arrays and tuples of those.  lenient also admits a Python object whose class
	can be committed -- for ``__wrapped__'' and ``__type_params__'', which hold
	the wrapped function and the TypeVars, both already reachable from what the
	deployment commits.  Bounded depth for a tuple that contains itself."

	| tuple code pyObject |
	aDepth > 8 ifTrue: [^ false].
	(aValue isNil or: [aValue == true or: [aValue == false
		or: [aValue == (System myUserProfile symbolList objectNamed: #'None')]]])
			ifTrue: [^ true].
	((aValue isKindOf: Number) or: [(aValue isKindOf: CharacterCollection)
		or: [(aValue isKindOf: Behavior) or: [aValue isKindOf: ExecBlock]]])
			ifTrue: [^ true].
	code := self ___pyClassNamed___: #'PyCode'.
	(code notNil and: [aValue isKindOf: code]) ifTrue: [^ true].
	tuple := self ___pyClassNamed___: #'tuple'.
	((aValue class == Array) or: [tuple notNil and: [aValue isKindOf: tuple]]) ifTrue: [
		^ aValue allSatisfy: [:each |
			self ___isRecordableSlotValue___: each depth: aDepth + 1 lenient: lenient]].
	lenient ifFalse: [^ false].
	pyObject := self ___pyClassNamed___: #'object'.
	^ pyObject notNil
		and: [(aValue isKindOf: pyObject)
		and: [aValue class instancesNonPersistent not]]

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___keepClosure___: cells for: aBlock [
	"Answer the tuple of cells that is aBlock's __closure__ from now on, so
	that a second read answers the same object, as CPython's does."

	| closure |
	closure := (ExecBlock ___pyTupleClass___) perform: #'withAll:' env: 0 withArguments: { cells }.
	(self slotsFor: aBlock) at: '__closure__' put: closure.
	^ closure

]

{ #category : 'Grail-Defaults' }
ExecBlockAttrs class >> ___kwDefaultsCellFor___: aBlock [
	"THIS function's keyword-only-defaults cell -- the one-slot holder its body
	binds keyword-only parameters from -- or nil when it has none.
	``func.__kwdefaults__'' reads the cell's contents, and assigning or deleting
	it mutates the cell, so the next call binds what was written.

	The bug this exists for: the cell was found through the DEF-SITE stamp
	(ExecBlock >> ___pyKwDefaults___:), which staticSlotAt:attr:put: records
	once per def site and never again.  But the wrapper builds a NEW cell every
	time the def runs, so every later function made by that def read the FIRST
	one's defaults, and writing them changed the first function's calls rather
	than its own:

	    def outer(v):
	        def f(*, k=v): return k
	        return f
	    f1, f2 = outer(1), outer(2)
	    f2.__kwdefaults__               # {'k': 1}, where CPython says {'k': 2}
	    f2.__kwdefaults__ = {'k': 20}   # then f1() answered 20, f2() still 2

	Found the way __defaults__ finds its values (___defaultsFor___:): the cell is
	the wrapper's temp ``___kwdefaults___'', the function body reads it, so the
	block's own method says where it lives, and ``aBlock staticLink'' is the
	wrapper activation that holds THIS function's cell.  Nothing is stored per
	function, so the def-site table stays the bound on what defs retain.

	A per-object cell comes first: one the setter made for a function with no
	keyword-only parameters, which has no wrapper cell to write.  The def-site
	stamp is the last resort, for a block whose method does not decode -- the old
	answer, rather than a guess."

	| holder cell d vc slot |
	holder := self slotTable at: aBlock ifAbsent: [nil].
	holder isNil ifFalse: [
		cell := holder at: '__kwdefaults__' ifAbsent: [nil].
		cell isNil ifFalse: [^ cell]].
	d := self ___defaultSlotFor___: aBlock name: '___kwdefaults___'.
	d isNil ifFalse: [
		vc := [aBlock staticLink] on: Error do: [:ex | ex return: nil].
		(d at: 1) timesRepeat: [vc := vc isNil ifTrue: [nil] ifFalse: [vc parent]].
		slot := d at: 2.
		(vc notNil and: [slot >= 1 and: [slot <= vc size]]) ifTrue: [
			cell := vc at: slot.
			((cell isKindOf: Array) and: [cell size = 1]) ifTrue: [^ cell]]].
	^ self staticSlotAt: aBlock attr: '__kwdefaults__'

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___mergeCommittedSlots___ [
	"Bring the deployed modules' committed function-slot records into this
	session's tables (importlib class >> ___mergeCommittedFunctionSlots___),
	unless that has been done since the last bind.  Answers whether anything
	new came in, so a reader that missed knows a second look can find it.

	Called where a read MISSES, never at a bind: a bind only marks the merge
	due (___committedSlotsStale___), and a session that binds a deployed module
	and never asks one of its functions a question pays nothing more.  When it
	is current this costs one SessionTemps lookup.  It writes only this
	session's tables, never the records (#2407)."

	| temps |
	temps := SessionTemps current.
	(temps at: #'GrailFunctionSlotsCurrent' otherwise: nil) == true ifTrue: [^ false].
	temps at: #'GrailFunctionSlotsCurrent' put: true.
	^ importlib ___mergeCommittedFunctionSlots___

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___noteDefSiteStamped___: aMethod [
	"aMethod's def site is getting its first stamp in this session
	(staticSlotsFor:).  While a module body that records is running, note it
	for that module's record (___defSitesStampedBy___:), which keeps its stamps
	even when no function the def made is reachable from the module's globals
	or classes -- one held only in a dict, a list, a SimpleNamespace or a
	functools.partial read ``<closure>'' in every session that bound the module
	(#2936).

	Only a def site a class owns (GrailMethodTable >> isOwned:).  One exec() or
	eval() compiled dies with its doit, and recording it would commit the doit
	and every global its literals bind."

	| modName pending sites entry |
	aMethod inClass == nil ifTrue: [^ self].
	modName := importlib ___initializingModuleName___.
	modName isNil ifTrue: [^ self].
	pending := importlib ___pendingBodyRecordsOf___: modName.
	pending isNil ifTrue: [^ self].
	sites := SessionTemps current at: #'GrailBodyDefSites' otherwise: nil.
	sites isNil ifTrue: [
		sites := KeyValueDictionary new.
		SessionTemps current at: #'GrailBodyDefSites' put: sites].
	entry := sites at: modName otherwise: nil.
	(entry isNil or: [(entry at: 1) ~~ pending]) ifTrue: [
		entry := { pending. IdentitySet new }.
		sites at: modName put: entry].
	(entry at: 2) add: aMethod

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___ownClassCellOr___: aCell [
	"The class's own ``__class__'' cell, which its methods share, when aCell
	stands for it (PyCell class >> ___ownClassCellWhere___:) and the class has
	it by now; else aCell."

	| blk |
	blk := aCell ___classBlock___.
	blk isNil ifTrue: [^ aCell].
	^ (PyCell ___ownClassCellOf___: blk value) ifNil: [aCell]

]

{ #category : 'Grail-Write Guards' }
ExecBlockAttrs class >> ___pyClassNamed___: aSymbol [
	"A Python type class by name, or nil.  Looked up at RUNTIME rather than named
	as a compile-time global: ExecBlockAttrs.gs is filed before Tuple.gs / PyDict.gs
	/ PyCode.gs, so naming them directly is an ``undefined symbol'' at install
	time.  A class that cannot be resolved skips its check rather than failing the
	write."

	^ Python at: aSymbol otherwise: nil

]

{ #category : 'Grail-Write Guards' }
ExecBlockAttrs class >> ___readOnlyFunctionAttrs___ [
	"The function attributes with NO setter at all.  CPython answers
	``AttributeError: readonly attribute'' for these -- note that is the FUNCTION
	wording; BoundMethod's twin says ``attribute 'x' of 'method' objects is not
	writable'', because CPython words the two object kinds differently and
	test_funcattrs reads both."

	^ #( #'__closure__' #'__globals__' #'__builtins__' )

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___recordableCopyOf___: aHolder seeded: seeded keep: aBlock [
	"A new dictionary of aHolder's entries that aBlock keeps, or nil when there
	are none -- or when aHolder came from a committed record
	(___mergeCommittedSlots___), whose entries are already recorded where they
	belong."

	| copy |
	aHolder isNil ifTrue: [^ nil].
	(seeded notNil and: [seeded includes: aHolder]) ifTrue: [^ nil].
	copy := aHolder class new.
	aHolder keysAndValuesDo: [:k :v |
		(aBlock value: k value: v) ifTrue: [copy at: k put: v]].
	^ copy isEmpty ifTrue: [nil] ifFalse: [copy]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___recordFunction___: aBlock forCode: aCode [
	"Record aBlock as the function aCode was compiled for, so that
	``types.FunctionType(aCode, globals)'' can call its compiled body
	(PyCode >> ___noteGrailFunction___:).  ExecBlock >> __code__ calls this,
	and that read is how a nested def's code object reaches Python at all, so
	a function is recorded only once its code has been asked for.

	Only when all of these hold, because each is a way the record could be
	wrong or costly:

	  * aCode is aBlock's OWN def-site code.  ``f.__code__ = g.__code__'' gives
	    f g's code object, and f's body is not g's;
	  * the def reads nothing but its arguments (PyCode >>
	    ___readsOnlyItsArguments___), the one case where reusing a nested
	    def's body is right whatever the globals;
	  * a class owns aBlock's def site.  The record is strong, and a def site
	    exec() or eval() compiled is new on every call: held, it would keep
	    its doit alive, and every global the doit bound -- the leak
	    GrailMethodTable exists to prevent.  An owned def site lives as long as
	    its class, so the record adds only the one activation aBlock belongs
	    to."

	(aCode isKindOf: (self ___pyClassNamed___: #'PyCode')) ifFalse: [^ self].
	aCode ___readsOnlyItsArguments___ ifFalse: [^ self].
	aBlock method inClass == nil ifTrue: [^ self].
	(self staticSlotAt: aBlock attr: '__code__') == aCode ifFalse: [^ self].
	aCode ___noteGrailFunction___: aBlock

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___seedHolder___: aHolder into: aTable key: aKey seeded: seeded [
	"Put a committed record's entry for aKey into the session table aTable: a
	copy when the table has none, noted in seeded; otherwise only the names the
	session's own entry lacks, so what this session wrote wins."

	| current |
	aHolder isNil ifTrue: [^ self].
	current := aTable at: aKey ifAbsent: [nil].
	current isNil ifTrue: [
		current := self ___copyHolder___: aHolder.
		aTable at: aKey put: current.
		seeded add: current.
		^ self].
	aHolder keysAndValuesDo: [:k :v |
		(current includesKey: k) ifFalse: [current at: k put: v]]

]

{ #category : 'Grail-Deployed Slots' }
ExecBlockAttrs class >> ___seedRecord___: aRecord seeded: seeded [
	"Merge one deployed module's committed record (importlib class >>
	___recordFunctionSlotsOf___:name:) into this session's tables: def-site
	stamps by method, per-object slots and ``__dict__'' entries by function.
	A def site this session already stamped keeps its own stamps."

	| defSites |
	defSites := self staticSlotTable.
	(aRecord at: 1) keysAndValuesDo: [:meth :holder |
		(defSites at: meth ifAbsent: [nil]) isNil ifTrue: [
			| copy |
			copy := self ___copyHolder___: holder.
			defSites at: meth put: copy.
			seeded add: copy]].
	(aRecord at: 2) keysAndValuesDo: [:aBlock :pair |
		self ___seedHolder___: (pair at: 1) into: self slotTable key: aBlock seeded: seeded.
		self ___seedHolder___: (pair at: 2) into: self table key: aBlock seeded: seeded]

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___stampClosure___: aBlock cells: cells in: holder [
	"The def-site half of ``__closure__'': the slot TEMPLATE and the base depth,
	decoded from the first evaluation's cells -- and then the cells DROPPED.

	The cells' reader/setter blocks hold that first activation's
	VariableContext, so keeping them in this session-lifetime table kept every
	local of that activation alive for the session: the first evaluation of
	each nested def leaked its enclosing frame (weakref never cleared; test_ssl
	test_sni_callback_context_released_before_second_client_hello).
	___closureFor___: rebuilds cells from the FUNCTION's own staticLink, so the
	stored cells are only the undecodable-site fallback, and only then kept."

	| tmpl |
	(holder includesKey: '___closureTemplate___') ifTrue: [^ cells].
	holder
		at: '___closureBaseDepth___'
		put: (self ___closureBaseDepthFrom___: aBlock cells: cells).
	tmpl := (cells isNil or: [cells isEmpty]) ifTrue: [nil] ifFalse: [
		| t names |
		names := self ___closureNamesOf___: (holder at: '__code__' otherwise: nil).
		t := Array new: cells size.
		1 to: cells size do: [:i | | d |
			d := self ___closureSlotForReader___: (cells at: i)
				named: (self ___closureName___: i in: names).
			d isNil ifTrue: [t := nil] ifFalse: [t isNil ifFalse: [t at: i put: d]]].
		t].
	(tmpl isNil or: [(holder at: '___closureBaseDepth___' otherwise: nil) isNil])
		ifTrue: [
			holder at: '___closureTemplate___' put: #none.
			holder at: '__closure__' put: cells]
		ifFalse: [holder at: '___closureTemplate___' put: tmpl].
	^ cells

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___stampReusedFunction___: aBlock code: aCode globals: aDict spec: aSpec [
	"Make aBlock -- the function ``types.FunctionType(aCode, aDict)'' answers,
	which calls the body aCode was compiled for -- report what CPython's
	function would: aCode as its __code__, aDict as its __globals__ (and so,
	through ___builtinsFor___:, its __builtins__), no closure, and aCode's
	parameters as its signature.

	Written straight into the PER-OBJECT slots, past slotAt:attr:put:'s
	guards: CPython's func_new sets these, and two are read-only to Python
	code afterwards.  Per object because aBlock's def site -- the one def in
	_types.py every such function comes from -- is shared by all of them:

	  * the closure is an EMPTY one, which ExecBlock >> __closure__ answers
	    as None.  aBlock does close over the function it calls, but that is
	    how Grail spells the call; CPython's function has no free variables,
	    and a copy made by ``FunctionType(f.__code__, f.__globals__, ...,
	    f.__closure__)'' has to pass func_new's closure-length check;
	  * the signature spec is aSpec, built from aCode's parameters, where
	    the def site's would describe the ``(*args, **kwargs)'' of aBlock.

	Its keyword defaults need nothing here: the ``__kwdefaults__'' assignment
	types.FunctionType makes next gives aBlock a cell of its own, per object
	(ExecBlock >> ___setKwDefaults___:), since aBlock declares no keyword-only
	parameters of its own."

	| slots |
	slots := self slotsFor: aBlock.
	slots at: '__code__' put: aCode.
	slots at: '__closure__' put: #().
	slots at: '__signature_spec__' put: aSpec.
	slots at: '___grailGlobals___' put: aDict.
	^ aBlock

]

{ #category : 'Grail-Closures' }
ExecBlockAttrs class >> ___storedClosureOf___: aBlock [
	"The cells the def site recorded, for a function ___closureFor___: cannot
	build cells for, with the class's own cell in place of one that stands for
	it."

	| cells |
	cells := self staticSlotAt: aBlock attr: '__closure__'.
	(cells isNil or: [cells isEmpty]) ifTrue: [^ cells].
	^ self ___keepClosure___: (cells collect: [:c | self ___ownClassCellOr___: c]) for: aBlock

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> ___warnCodeKindMismatch___: aBlock value: aValue [
	"``f.__code__ = g.__code__'' across a change of KIND is a DeprecationWarning
	in CPython:

	    Assigning a code object of non-matching type is deprecated
	    (e.g., from a generator to a plain function)

	and it is a warning rather than a refusal because the assignment still
	happens.  What makes it worth warning about is that a function's calling
	protocol is fixed at definition -- a generator's caller expects an iterator
	back, a coroutine's expects an awaitable -- so installing code of another
	kind leaves the two disagreeing, and the failure appears at the next call
	rather than here.

	Only the three KIND bits are compared (see PyCode>>___codeKindBits___).  The
	parameter-shape flags beside them legitimately differ between two functions,
	and comparing whole flag words would warn on almost every assignment.

	The ``warnings'' module is reached through sys.modules rather than named:
	this is an env-0 classmethod with no compile-time handle on the module
	object, the same lookup datetime_module and Float already use.  A session
	that has not imported warnings simply does not warn, which is better than
	failing the assignment over its absence."

	| c cur warningsMod dep |
	c := self ___pyClassNamed___: #'PyCode'.
	c isNil ifTrue: [^ self].
	(aValue isKindOf: c) ifFalse: [^ self].
	cur := self slotAt: aBlock attr: '__code__'.
	(cur notNil and: [cur isKindOf: c]) ifFalse: [^ self].
	(cur ___codeKindBits___) == (aValue ___codeKindBits___) ifTrue: [^ self].
	warningsMod := (importlib @env1:modules) at: #warnings ifAbsent: [nil].
	warningsMod isNil ifTrue: [^ self].
	dep := self ___pyClassNamed___: #'DeprecationWarning'.
	dep isNil ifTrue: [^ self].
	warningsMod
		@env1:warn: 'Assigning a code object of non-matching type is deprecated (e.g., from a generator to a plain function)'
		_: dep.
	^ self

]

{ #category : 'Grail-Defaults' }
ExecBlockAttrs class >> ___writeDefaultsFor___: aBlock value: aValue [
	"``f.__defaults__ = (9,)'' written THROUGH to the temps the call path
	actually binds from, so the assignment changes what the next call does --
	which is the whole point of the attribute being writable.

	Answers true when it took effect and false when it could not, leaving the
	caller to store the value in the table as before.

	WHY IT MATTERS THAT THIS EXISTS AT ALL.  Making __defaults__ merely
	READABLE turned a write-only attribute into a lying one: the assignment
	landed in the side table, the read answered it, and the call went on
	binding the def-time value.  Reporting a default that is not in effect is
	worse than reporting none, so the read and the write had to land together.

	ONLY WHEN THE COUNT MATCHES.  Each default is a temp the def-time wrapper
	block evaluated once, so there are exactly as many slots as the def
	declared defaults, and Grail cannot create more.  A tuple of a different
	length -- CPython re-pairs it with the trailing parameters, and giving
	defaults to a function that declared none is legal there -- has nowhere to
	go; see FunctionDefaultsTestCase for what that costs."

	| wanted base seq |
	(aValue isKindOf: SequenceableCollection) ifFalse: [
		((self ___pyClassNamed___: #'tuple') notNil
			and: [aValue isKindOf: (self ___pyClassNamed___: #'tuple')]) ifFalse: [^ false]].
	seq := aValue.
	wanted := self ___defaultedParamNamesFor___: aBlock.
	(wanted isNil or: [wanted isEmpty]) ifTrue: [^ false].
	wanted size == seq size ifFalse: [^ false].
	base := [aBlock staticLink] on: Error do: [:ex | ex return: nil].
	base isNil ifTrue: [^ false].
	1 to: wanted size do: [:i | | d vc slot |
		d := self ___defaultSlotFor___: aBlock param: (wanted at: i).
		d isNil ifTrue: [^ false].
		vc := base.
		(d at: 1) timesRepeat: [vc := vc isNil ifTrue: [nil] ifFalse: [vc parent]].
		slot := d at: 2.
		(vc isNil or: [slot < 1 or: [slot > vc size]]) ifTrue: [^ false].
		vc _at: slot put: (seq at: i)].
	^ true

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> annotateSlotAt: aBlock attr: aName put: aValue [
	"Store ``__annotate__'', which is neither purely def-site nor purely
	per-object, and picks its table by OBSERVING which it is.

	An annotate function is a CLOSURE over the scope enclosing the def, so
	unlike __name__ / __code__ / __signature_spec__ it is not guaranteed to be
	the same value for every execution.  When the annotations name only globals
	(``def f(x: int)'' -- the common case) the emitted block captures nothing,
	so GemStone answers the same clean-block literal every time and the value
	IS def-site data.  When they name an enclosing local (``def make(t): def
	f(x: t)'') a fresh block arrives per execution and storing it per DEF SITE
	would report the first execution's captures for every function built there.

	The two are told apart by whether the block captures anything:

	  * nothing stored yet, and it captures nothing -> store at the def site.
	    Costs one entry per def.
	  * the same object arrives again -> a clean block, shared by construction.
	    Nothing to do, and nothing per-object ever accumulates.
	  * it captures -> this execution needs its own.  Write per-object.  The
	    first execution's too: at the def site it kept that execution's scope
	    for the session, and a class being built there with it (#3936).  Except
	    in a module's body, which runs once.

	So the unbounded per-object growth is confined to defs whose annotations
	actually close over enclosing state, which genuinely cannot share.  Writing
	every annotate per-object instead was measured at one table entry per
	annotated def execution -- 200k entries for 200k executions."

	| existing |
	existing := self staticSlotAt: aBlock attr: aName.
	existing == aValue ifTrue: [^ aValue].
	(existing == nil and: [(self ___capturesARunScope___: aValue) not])
		ifTrue: [^ self staticSlotAt: aBlock attr: aName put: aValue].
	^ self slotAt: aBlock attr: aName put: aValue

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> at: aBlock attr: aName [
	"Look up the value stored for ``aName'' on ``aBlock''.  Returns
	nil when the slot has never been written — callers detect a
	miss via the nil = absent invariant.  Direct lookup that skips
	the auto-create branch in ``forBlock:'' so a pure read doesn't
	pin the block in the side-table by accident."

	| holder v |
	holder := self table at: aBlock ifAbsent: [nil].
	"A function a DEPLOYED module's body made has its entries -- a
	functools.wraps wrapper's ``__wrapped__'' -- in the module's committed
	record, not here (___mergeCommittedSlots___)."
	(holder isNil and: [self ___mergeCommittedSlots___]) ifTrue: [
		holder := self table at: aBlock ifAbsent: [nil]].
	holder ifNotNil: [
		v := holder at: aName asString ifAbsent: [nil].
		v ifNotNil: [^ v]].
	"``__defaults__'' is COMPUTED on a miss rather than stored -- see
	___defaultsFor___:.  After the table, so that an explicit ``f.__defaults__
	= X'' (and ``del f.__defaults__'', which writes None) still wins: the stamp
	is the function's initial value, exactly as CPython has it."
	(aName asString = '__defaults__') ifTrue: [
		"One the def could not take as its own is kept with the slots
		(at:attr:put:)."
		holder := self slotTable at: aBlock ifAbsent: [nil].
		holder ifNotNil: [
			v := holder at: '__defaults__' ifAbsent: [nil].
			v ifNotNil: [^ v]].
		^ self ___defaultsFor___: aBlock].
	"``__globals__'' is COMPUTED too, and for a stronger reason than
	__defaults__: it must be the SAME OBJECT ``globals()'' answers in the
	defining module (test_funcattrs asserts identity, not equality), so storing a
	copy at def time would be wrong the moment either side changed.  Never
	written, so this needs no after-the-table ordering argument -- the write
	guard refuses it (___readOnlyFunctionAttrs___)."
	(aName asString = '__globals__') ifTrue: [^ self ___globalsFor___: aBlock].
	"``__builtins__'' is COMPUTED for the same reason __globals__ above it is,
	and from it: CPython reads a function's builtins out of its globals, so the
	two must agree, and a stored copy would stop tracking a module that rebinds
	the name.  Also never written -- the write guard refuses it."
	(aName asString = '__builtins__') ifTrue: [^ self ___builtinsFor___: aBlock].
	^ nil

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> at: aBlock attr: aName put: aValue [
	"Store ``aValue'' under ``aName'' on ``aBlock''.  Auto-creates
	the per-block sub-dictionary on first write."

	"``func.__defaults__ = t'' is written THROUGH to the temps the call path
	binds from, so the assignment changes what the next call does -- see
	___writeDefaultsFor___:value:.  When it takes effect nothing is stored
	here, so the read recomputes the live values; when the shape cannot carry
	it, the value falls through to the table as before."
	"Type-checked FIRST: a Python list is a SequenceableCollection, so the
	write-through accepted ``f.__defaults__ = [1]'' that CPython refuses."
	(aName asString = '__defaults__') ifTrue: [
		self ___checkFunctionWrite___: aName value: aValue.
		(self ___writeDefaultsFor___: aBlock value: aValue) ifTrue: [^ aValue].
		"Kept with the slots, not in the __dict__ table: CPython's __defaults__
		is a getset, never a __dict__ entry, and functools.update_wrapper
		copies a wrapped function's whole __dict__ onto its wrapper."
		(self slotsFor: aBlock) at: '__defaults__' put: aValue.
		^ aValue].
	"``func.__dict__ = d'' REPLACES the mapping; every other name is an entry IN
	it.  Intercepted here rather than in ExecBlock>>__setattr__ (which is where
	the routing arguably belongs) for a reason worth recording: on a legacy 3.7
	kernel ExecBlock.gs is filed ONCE as SHARED SystemUser methods by
	install_base.sh, so changing it means writing unmerged kernel code into an
	extent other users are working in.  ExecBlockAttrs is per-user on both
	kernels, and the shared ExecBlock already delegates every attribute store
	here, so this placement needs no shared-base change and behaves identically
	on 3.7 and 4.0."
	(aName asString = '__dict__') ifTrue: [
		^ self replaceDictFor: aBlock withChecked: aValue].
	"CPython's func_set_* guards.  Reached here as well as from the slot path
	because the guarded names are split across the two namespaces -- __name__ and
	__qualname__ are slots, __closure__ and __globals__ are not."
	self ___checkFunctionWrite___: aName value: aValue.
	(self forBlock: aBlock) at: aName asString put: aValue.
	^ aValue

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> forBlock: aBlock [
	"Return the per-block attribute dictionary, creating it on first
	access.  The inner dictionary maps attribute-name Strings to
	values."

	"Not before the deployed module's committed entries for it are in
	(___mergeCommittedSlots___): ``vars(f)'' is this dictionary, and creating it
	empty first would leave a deployed wrapper without its ``__wrapped__''."
	(self table includesKey: aBlock) ifFalse: [self ___mergeCommittedSlots___].
	^ self table at: aBlock ifAbsentPut: [KeyValueDictionary new]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> removeAt: aBlock attr: aName [
	"Remove ``aName'' from ``aBlock'''s __dict__ table.  Answers true when
	an entry was actually removed, false when the slot was never written —
	``del block.attr'' has to tell those apart so a missing attribute
	raises AttributeError rather than silently succeeding."

	| holder |
	"``del f.__dict__'' is a TypeError in CPython, not an AttributeError: the
	attribute exists and is writable, so what is refused is the DELETION.  Before,
	this fell through to the ``never written'' branch and reported the attribute
	missing -- a different error, and one that reads as though functions have no
	__dict__ at all."
	(aName asString = '__dict__') ifTrue: [
		^ (System myUserProfile symbolList objectNamed: #'TypeError')
			@env1:___signal___: 'cannot delete __dict__'].
	"``del f.__doc__'' RESETS the docstring to None rather than removing an
	attribute -- CPython's func_set_doc(NULL).  __doc__ lives in the SLOT
	namespace, so it was never in the table this method searches and the read
	below reported it missing: ``AttributeError: __doc__'' for an attribute every
	function has."
	"Read-only names and the string-typed ones refuse the delete outright; this
	raises rather than answering when it applies."
	self ___checkFunctionDelete___: aName.
	"``del f.__defaults__'' is LEGAL and clears them to None."
	(aName asString = '__defaults__') ifTrue: [
		"The DICT table, not the slot table: __defaults__ is not one of the six
		slot names, so that is where a ``f.__defaults__ = ...'' write landed and
		where the reader looks for it."
		self at: aBlock attr: '__defaults__'
			put: (System myUserProfile symbolList objectNamed: #'None').
		^ true].
	(aName asString = '__doc__') ifTrue: [
		self slotAt: aBlock attr: '__doc__'
			put: (System myUserProfile symbolList objectNamed: #'None').
		^ true].
	"``del f.__module__'' is legal too, and the attribute then reads None: in
	CPython it is a plain member, which a delete sets to NULL and a read of NULL
	answers as None.  pickle's whichmodule treats a None module as ``search
	sys.modules'', and test_pickle's test_local_lookup_error takes that path by
	deleting it.  The def-time stamp stays, so __globals__ -- resolved from the
	stamp, not the current value -- still finds the defining module."
	(aName asString = '__module__') ifTrue: [
		self slotAt: aBlock attr: '__module__'
			put: (System myUserProfile symbolList objectNamed: #'None').
		^ true].
	holder := self table at: aBlock ifAbsent: [^ false].
	(holder includesKey: aName asString) ifFalse: [^ false].
	holder removeKey: aName asString.
	^ true

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> removeSlotAt: aBlock attr: aName [
	"Remove ``aBlock'''s PER-OBJECT slot ``aName'', answering whether there was
	one.  The def-site stamp, if any, is what a read finds afterwards."

	| holder |
	holder := self slotTable at: aBlock ifAbsent: [^ false].
	(holder includesKey: aName asString) ifFalse: [^ false].
	holder removeKey: aName asString.
	^ true

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> replaceDictFor: aBlock with: aDictionary [
	"Make ``aDictionary'' BE this block's __dict__, rather than copying its
	entries into the existing one.

	CPython's ``f.__dict__ = d'' is an identity assignment -- ``f.__dict__ is d''
	is true afterwards, and later mutations of d show through f.  Storing the
	caller's object here is what gives that; merging would leave two mappings
	that agree once and then drift."

	self table at: aBlock put: aDictionary.
	^ aDictionary

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> replaceDictFor: aBlock withChecked: aValue [
	"``func.__dict__ = d'' with CPython's type check.

	Without it ``f.__dict__ = None'' was accepted in silence -- and so was any
	other non-mapping -- leaving the function with a __dict__ that could not be
	read back as one.  CPython names the offending type in the message, so this
	does too."

	(aValue isKindOf: KeyValueDictionary) ifFalse: [
		^ (System myUserProfile symbolList objectNamed: #'TypeError')
			@env1:___signal___: '__dict__ must be set to a dictionary, not a '''
				, ((System myUserProfile symbolList objectNamed: #'bytes')
					@env1:___pyTypeNameOf___: aValue) , ''''].
	^ self replaceDictFor: aBlock with: aValue

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> slotAt: aBlock attr: aName [
	"Read ``aBlock'''s slot ``aName'', nil when unset.  Direct lookup that
	skips the auto-create branch so a pure read doesn't pin the block.

	PER-OBJECT first, then the DEF SITE.  A runtime write (``setattr'', and
	functools.update_wrapper, which assigns __name__/__doc__/__annotate__ onto
	a wrapper) lands in the per-object table and so shadows what the compiler
	stamped for that def -- which is the ordering CPython has, where the
	stamp is just the function's initial value."

	| holder v |
	holder := self slotTable at: aBlock ifAbsent: [nil].
	"A deployed functools.wraps wrapper's per-object names are in its module's
	committed record (___mergeCommittedSlots___)."
	(holder isNil and: [self ___mergeCommittedSlots___]) ifTrue: [
		holder := self slotTable at: aBlock ifAbsent: [nil]].
	holder ifNotNil: [
		v := holder at: aName asString ifAbsent: [nil].
		v ifNotNil: [^ v]].
	"``__closure__'' is not served from the def-site stamp: those cells belong to
	whichever activation happened to run the def FIRST.  See ___closureFor___:,
	which builds them over this function's own captured context and memoises the
	result in the per-object table the read above consults."
	(aName asString = '__closure__') ifTrue: [^ self ___closureFor___: aBlock].
	^ self staticSlotAt: aBlock attr: aName

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> slotAt: aBlock attr: aName put: aValue [
	"Write ``aBlock'''s slot ``aName'' PER OBJECT -- the runtime path.  The
	def-time stamps use staticSlotAt:attr:put: instead, so they do not create
	a per-object entry for every function ever evaluated.

	Guarded, and only HERE rather than in staticSlotAt:attr:put:, which is the
	point: the def-time stamps write values the compiler produced and must not be
	type-checked against Python's rules, while this is the runtime
	``f.__name__ = ...'' path CPython guards."

	self ___checkFunctionWrite___: aName value: aValue.
	"After the type check, not before: a non-code value is a TypeError about its
	type, not a ValueError about its free variables."
	(aName asString = '__code__') ifTrue: [
		self ___checkCodeWrite___: aBlock value: aValue.
		"After the free-variable REFUSAL: a write that is about to raise should
		not also warn about the kind it was never going to install."
		self ___warnCodeKindMismatch___: aBlock value: aValue].
	(self slotsFor: aBlock) at: aName asString put: aValue.
	^ aValue

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> slotsFor: aBlock [
	"Return the per-block SLOT dictionary, creating it on first access."

	^ self slotTable at: aBlock ifAbsentPut: [KeyValueDictionary new]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> slotTable [
	"The per-session GrailFunctionTable holding SLOT values —
	__name__ / __qualname__ / __module__ / __doc__ / __annotations__ /
	__type_params__.  Separate from ``table'' (the __dict__ store) because
	CPython implements these as getset descriptors that are NOT dict
	entries, and functools.update_wrapper merges the wrapped function's
	whole __dict__ into the wrapper — with one shared table, Grail's
	def-time __name__ stamp would ride along as a user attribute.

	Same session-local storage rationale as ``table''."

	^ SessionTemps current
		at: #'___ExecBlockSlotsTable___'
		ifAbsentPut: [GrailFunctionTable new]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> staticSlotAt: aBlock attr: aName [
	"Read a DEF-SITE slot directly, nil when unset.

	A def site this session never ran may be one a DEPLOYED module's body ran
	when it was built: its stamps are then in the module's committed record,
	which ___mergeCommittedSlots___ brings into this session's table the first
	time a read misses after a bind (#2407)."

	| holder |
	holder := self staticSlotTable at: aBlock method ifAbsent: [nil].
	holder isNil ifTrue: [
		self ___mergeCommittedSlots___ ifFalse: [^ nil].
		holder := self staticSlotTable at: aBlock method ifAbsent: [^ nil]].
	^ holder at: aName asString ifAbsent: [nil]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> staticSlotAt: aBlock attr: aName put: aValue [
	"Write a DEF-SITE slot -- what the def-time stamps use.

	Idempotent by construction: every evaluation of the def writes the same
	value under the same key, so a repeat write is skipped rather than
	re-storing it."

	| holder key |
	holder := self staticSlotsFor: aBlock.
	key := aName asString.
	key = '__closure__' ifTrue: [^ self ___stampClosure___: aBlock cells: aValue in: holder].
	(holder includesKey: key) ifTrue: [^ aValue].
	holder at: key put: aValue.
	^ aValue

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> staticSlotsFor: aBlock [
	"The def-site slot dictionary for aBlock, creating it on first access.

	Every def-time stamp comes through here, so this is also where a function
	anchors its method (GrailMethodTable >> atMethodOf:ifAbsentPut:, and class
	>> keepMethodOf: for why).  Without it, under native code, the VM mourned
	a live exec()-defined function's method and its entry here went, taking
	__name__ and __code__ with it.

	And where a def site's first stamp is noted for the record of the module
	whose body is running (___noteDefSiteStamped___:)."

	^ self staticSlotTable atMethodOf: aBlock ifAbsentPut: [
		self ___noteDefSiteStamped___: aBlock method.
		KeyValueDictionary new]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> staticSlotTable [
	"Slot values that belong to the DEF SITE rather than to one function
	object: ``__name__'', ``__code__'', ``__signature_spec__'' and
	``__annotate__'' as the compiler stamps them.  Every evaluation of the
	same ``def'' produces the same values, so they are keyed by the def site
	instead of by the function object.

	Keyed by ``aBlock method''.  Each block literal gets its OWN GsNMethod,
	so that method is a stable per-def-site identity: two evaluations of one
	def share it, two different defs never do (verified).

	Why this split exists.  A def-time stamp in the per-object slotTable
	writes one entry per function OBJECT, and each ``def'' evaluation makes a
	fresh object, as CPython semantics require.  That table held its keys
	strongly until #3614, so every function ever created was immortal for the
	session; the measured result was ``VM temporary object memory is full''
	at ~100k def evaluations.  Keyed by def site, the same data is bounded by
	the number of defs in the image, and a def evaluation stores nothing.

	...but only for a def site some class owns.  One that exec() or eval()
	compiled is new on every call, and held strongly it kept the doit it
	belongs to alive -- and through the doit's literals, every global that
	exec() bound.  So this is a GrailMethodTable: such a def site's entry lasts
	as long as its method does, and nothing that can still read it (a live
	function object holds its block, and so its method) outlives it.

	Same session-local storage rationale as ``table''."

	^ SessionTemps current
		at: #'___ExecBlockStaticSlotsTable___'
		ifAbsentPut: [GrailMethodTable new]

]

{ #category : 'Grail-Access' }
ExecBlockAttrs class >> table [
	"The GrailFunctionTable keyed by ExecBlock identity: an entry lasts
	as long as its function (#3614).
	Stored in ``SessionTemps current'' so the dictionary is
	per-session and mutable without security-policy gymnastics —
	committed mutable storage (class-side instVars on a class
	whose policy is owned by SystemUser) raises SecurityError when
	an ordinary (non-SystemUser) user's session tries to write.  ExecBlocks
	themselves are transient (not committable), so per-session
	storage matches the lifetime of the values being indexed."

	^ SessionTemps current
		at: #'___ExecBlockAttrsTable___'
		ifAbsentPut: [GrailFunctionTable new]

]
