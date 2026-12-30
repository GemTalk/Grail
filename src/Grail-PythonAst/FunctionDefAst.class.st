"FunctionDef(identifier name, arguments args,
                       stmt* body, expr* decorator_list, expr? returns,
                       string? type_comment)"
Class {
	#name : 'FunctionDefAst',
	#superclass : 'StatementAst',
	#instVars : [
		'name',
		'args',
		'body',
		'decorator_list',
		'returns',
		'type_comment',
		'type_params',
		'isGeneratorCache',
		'deletedNamesCache',
		'isAsyncFlag',
		'nonlocalNamesCache'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
FunctionDefAst class >> enabledTestResources [
	"The CPython test resources a Grail run enables, as regrtest's ``-u''
	would: the ones whose ``@requires_resource'' tests compile with their
	real bodies (isSkippedForItsResource).  test.support's
	_ENABLED_RESOURCES is the same list, for its runtime checks
	(requires(), is_resource_enabled()), and
	CPythonHarnessTestCase >> testCodegenAndTestSupportEnableTheSameResources
	keeps the two equal.  ``network'' is on: a test that needs a host it
	cannot reach is skipped by CPython's own socket_helper.transient_internet."

	^ #('decimal' 'network')

]

{ #category : 'Module Method Compilation' }
FunctionDefAst class >> isSmalltalkReservedIdentifier: aString [
	"Smalltalk pseudo-variables and other identifiers that can't be
	used as method-argument names without ambiguity.  When a Python
	parameter has one of these names, fall back to the ``___N``
	positional placeholder + block-temp copy."

	^ #(#'self' #'super' #'thisContext' #'nil' #'true' #'false')
		includes: aString asSymbol

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> ___allKeywordOnlyNames___ [
	"Every keyword-only parameter, in order.  Used by the generator whose
	defaults live in a runtime cell, where which of them are required is not a
	compile-time fact."

	^ (args kwonlyargs ifNil: [#()]) collect: [:each | each pythonName]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___annotatedArgs___ [
	"Every ArgAst that carries an annotation, in the order CPython's
	__annotate__ lists them (Python/codegen.c:1086-1104): the regular
	parameters, THEN the positional-only ones, then *vararg, the keyword-only
	ones and **kwarg -- so ``def f(a: int, /, b: str, *r: float, c: bytes)''
	has __annotations__ keys b, a, r, c.  Used to build __annotations__
	(CPython includes only annotated params).  The keyword-only parameters
	used to come before *vararg."

	| result |
	result := OrderedCollection new.
	args ifNil: [^ result].
	(args args , args posonlyargs) do: [:a |
		a annotation ifNotNil: [result add: a]].
	(args vararg notNil and: [args vararg annotation notNil])
		ifTrue: [result add: args vararg].
	args kwonlyargs do: [:a |
		a annotation ifNotNil: [result add: a]].
	(args kwarg notNil and: [args kwarg annotation notNil])
		ifTrue: [result add: args kwarg].
	^ result

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___annotationEnclosingNamesIn___: aNode [
	"The NameAsts -- one per name -- that the annotation aNode reads and a
	FUNCTION enclosing this def binds: what CPython's annotate function reads
	from closure cells.  Under FORWARDREF an annotation that fails is partially
	evaluated from its source, where those names were invisible, so
	``Annotated[DummyUser | None, Depends(get_current_user)]'' in a test body
	made the local get_current_user a ForwardRef too, and FastAPI called it
	(test_stringified_annotation_dependency_py314).  Globals are left out on
	purpose: CPython's fake globals turn them into stringifiers, and the
	partial evaluation resolves them afterwards as it already does."

	| seen out |
	seen := Set new.
	out := OrderedCollection new.
	aNode ___anyDescendantSatisfies___: [:n |
		((n isKindOf: NameAst)
				and: [(seen includes: n id asSymbol) not
				and: [self ___enclosingFunctionBinds___: n id asSymbol]]) ifTrue: [
			seen add: n id asSymbol.
			out add: n].
		false].
	^ out

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___applicableLocalDecorators___ [
	"The decorators a function-local def's emit applies: every one the
	parser's re-classing did not already realise."

	^ (decorator_list ifNil: [#()]) reject: [:deco |
		self ___decoratorRealisedByReclass___: deco]

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___arityReceiverOffset___: nPos [
	"How many declared positional parameters an arity check's ``nPos'' leaves
	out: 1 when the receiver (self, or cls) was stripped because it is the
	Smalltalk receiver, 0 for a module def or a @staticmethod.  CPython counts
	that parameter in ``takes N positional arguments but M were given'', on
	both sides, so the messages add it back (#1472)."

	^ (self allParameterNames size - nPos) max: 0

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___bindsOwnParameterNamed___: aSymbol [
	"True when this def declares aSymbol as one of its OWN parameters that
	is not a plain positional -- a keyword-only, the *vararg, or the
	**kwarg.

	Asked by ClassDefAst for a def with NO plain positional parameter at
	all.  Such a def has no self parameter, so the class-wide self name is
	carried over for its body; when that name is one of these, every
	reference to the def's own parameter compiles to the RECEIVER."

	args @env0:kwonlyargs @env0:do: [:each |
		each name @env0:asSymbol == aSymbol ifTrue: [^ true]].
	(args @env0:vararg notNil
		and: [args @env0:vararg name @env0:asSymbol == aSymbol]) ifTrue: [^ true].
	(args @env0:kwarg notNil
		and: [args @env0:kwarg name @env0:asSymbol == aSymbol]) ifTrue: [^ true].
	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___bindsThroughClassCell___ [
	"Does this function-local def bind its name through a method-local class's
	setter cell -- ``nonlocal f; def f(): ...'' in a method of a class defined
	in a function, or in a def nested in one (#2332) -- and is it not already
	being emitted inside the wrapper that does (___printClassCellBoundDefOn___:)?
	Not for a def whose name the MODULE takes (``global f''), which is asked
	first, as every store asks it."

	(CallAst ___compileContext___ at: #'grailClassCellBoundDef' otherwise: nil) == self
		ifTrue: [^ false].
	self isModuleScopeNestedDefTarget ifTrue: [^ false].
	^ self ___nameStoreRoutesToClassCell___: self ___mangledName___ asSymbol

]

{ #category : 'Grail-scoping' }
FunctionDefAst >> ___bodyHolds___: aNode [

	"Whether aNode is one of this def's own body statements: the node a parent
	walk comes up from when it leaves the function's scope, rather than from
	its decorators, defaults or annotation, which the enclosing scope
	evaluates."

	^ body == aNode
		or: [(body isKindOf: SequenceableCollection) and: [body includesIdentical: aNode]]

]

{ #category : 'Grail-Class Body' }
FunctionDefAst >> ___boundTargetNames___ [
	"A ``def'' binds its own name.  It contributes no
	classBodyAttributePairs, though -- the body compiles to a real method,
	not to a class attribute -- so it makes the name visible to later
	siblings without claiming an attribute value.

	Private-name mangled, matching ___mangledName___ (which is what the
	compiled method is actually called) and the class-body name sets."

	^ Array with: self ___mangledName___ asSymbol

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___classBodyCallsFrameMapping___ [
	"Does the class body this def belongs to call, in its OWN scope, a
	zero-argument locals() or vars(), or a one-argument eval() or exec() --
	the calls through which a class body can bind a name no statement names?
	A call in a method, a lambda or a nested class is another scope's and is
	not counted; one in a comprehension of the body is (it runs in the body's
	frame).  See ___readsDecoratorThroughProbe___:."

	| cls |
	cls := self ___frameScope___.
	(cls isKindOf: ClassDefAst) ifFalse: [^ false].
	cls body ifNil: [^ false].
	cls body ___descendantsDo___: [:n |
		((n isKindOf: CallAst)
			and: [(n function isKindOf: NameAst)
			and: [n keywords isEmpty
			and: [(((#(#'locals' #'vars') includes: n function id asSymbol)
					and: [n arguments isEmpty])
				or: [(#(#'eval' #'exec') includes: n function id asSymbol)
					and: [n arguments size = 1]])
			and: [n ___frameScope___ == cls]]]])
				ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___classBodyNamesAProperty___: aSymbol [
	"Whether the binding of aSymbol that this def's decorators see -- the last
	EARLIER top-level binding in the enclosing class body -- is one Grail
	compiles as a declarative property.  True whenever that cannot be told (no
	enclosing class, not a top-level def, no earlier binding), which keeps the
	long-standing reading.

	An ASSIGNMENT is not -- ``x = property(doc='hello')'', ``spam =
	Base.__dict__['spam']'', ``spam = DynamicClassAttribute(g)'': nothing
	compiles the assigned value as this class's accessor pair, so an @x.setter
	or @x.getter over it is an ordinary decorator, evaluated at the def as
	CPython evaluates ``x.setter(f)'' on the namespace's raw value (object
	class >> ___classBodyNamespaceValue___:).  Read as declarative, the
	accessor was compiled beside the assigned descriptor and never reached
	it: ``has no setter'' over a bare property (test_descr
	test_properties_plus), and over a property copied from a base the base's
	setter kept running (test_dynamicclassattribute
	test_property_setter_copies_getter_docstring).

	Only a property call used to qualify, because a DynamicClassAttribute
	copied from a base's __dict__ was its getter FUNCTION there, which has no
	``getter''.  The base's __dict__ now holds the descriptor
	(UnboundMethod >> ___grailPropertyOrSelf___), so every assignment does."

	| cls stmts idx prior |
	cls := parent.
	[cls notNil and: [(cls isKindOf: ClassDefAst) not]] whileTrue: [cls := cls parent].
	cls isNil ifTrue: [^ true].
	cls body isNil ifTrue: [^ true].
	stmts := cls body body.
	stmts isNil ifTrue: [^ true].
	idx := (1 to: stmts size) detect: [:i | (stmts at: i) == self] ifNone: [0].
	idx = 0 ifTrue: [^ true].
	prior := nil.
	1 to: idx - 1 do: [:i | | st |
		st := stmts at: i.
		((st isKindOf: FunctionDefAst) and: [st ___mangledName___ asSymbol == aSymbol])
			ifTrue: [prior := st].
		((st isKindOf: AssignAst)
				and: [st targets anySatisfy: [:t | (t isKindOf: NameAst) and: [t id asSymbol == aSymbol]]])
			ifTrue: [prior := st]].
	prior isNil ifTrue: [^ true].
	(prior isKindOf: AssignAst) ifTrue: [^ false].
	^ prior ___declaresPropertyBinding___

]

{ #category : 'Grail-Class Body' }
FunctionDefAst >> ___classBodyValueStoreWrapper___ [
	"The descriptor class the walk wraps a class-body def built as a VALUE in
	as it stores it on the class, or nil.

	Only an IMPLICIT one (___classBodyValueWrapper___): CPython's type.__new__
	makes a plain-function ``__new__'' a staticmethod and ``__init_subclass__''
	/ ``__class_getitem__'' classmethods after the body has run, so after
	every decorator.  An explicit @staticmethod or @classmethod -- the def the
	parser re-classed -- is a decorator like any other on a value def, applied
	at its own place in the chain (___decoratorRealisedByReclass___:), so
	there is nothing left to wrap (#2987)."

	((self isKindOf: StaticFunctionDefAst) or: [self isKindOf: ClassFunctionDefAst])
		ifTrue: [^ nil].
	^ self ___classBodyValueWrapper___

]

{ #category : 'Grail-Class Body' }
FunctionDefAst >> ___classBodyValueWrapper___ [
	"The descriptor class a class-body def is held under, or nil for a plain
	function.

	@staticmethod / @classmethod reach here re-classed by the parser rather than
	carrying a runtime decorator; a def built as a VALUE applies them in its
	decorator chain (#2987), and its store wraps only for the three IMPLICIT
	ones (___classBodyValueStoreWrapper___): CPython's type.__new__ turns a plain-function
	``__new__'' into a staticmethod and ``__init_subclass__'' /
	``__class_getitem__'' into classmethods, wherever in the body the def was
	written.  An unconditional def gets that from its method compile; a def in
	a class-body ``if'' / ``for'' / ``try'' / ``with'' did not, so ``A[int]''
	called ``__class_getitem__(int)'' and raised a missing-argument TypeError."

	(self isKindOf: StaticFunctionDefAst) ifTrue: [^ 'PyStaticMethod'].
	(self isKindOf: ClassFunctionDefAst) ifTrue: [^ 'PyClassMethod'].
	self ___mangledName___ asString = '__new__' ifTrue: [^ 'PyStaticMethod'].
	(#('__init_subclass__' '__class_getitem__') includes: self ___mangledName___ asString)
		ifTrue: [^ 'PyClassMethod'].
	^ nil

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___classDefaultKeyFor___: aParamName className: aClassName [
	"The side-table key a class-body method's def-time default is stored under.

	QUALIFIED WITH THE DEFINING CLASS'S NAME, which is the whole reason this is a
	method and not a string concatenation at each site.  The lookup walks outward
	from the receiver, so an unqualified key would let a parent's method -- reached
	through super() on a child that also gives that parameter a default -- find the
	CHILD's default object.  Both halves have to agree on the spelling or the read
	simply misses and the default is recomputed, which looks like nothing wrong."

	^ '___default_' , aClassName , '__' , self ___mangledName___ asString ,
		'__' , aParamName asString , '___'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___classMethodIsOutermost___ [
	"Is ``@classmethod'' the OUTERMOST decorator on this def?

	decorator_list is written outermost-first, and applied bottom-up, so
	``@classmethod @deco def m'' is classmethod(deco(m)) -- classmethod wraps
	LAST and the descriptor belongs on the outside.  But
	``@singledispatchmethod @classmethod def m'' is the other order: the
	classmethod applies FIRST and singledispatchmethod's descriptor is what
	the class must hold.  Re-wrapping that in a classmethod broke
	functools' TestSingleDispatch (a PyClassMethod is not callable and
	reprs as ``<classmethod object>'').

	Only the outermost case gets the rewritten base and the descriptor; any
	other position keeps the pre-existing emit."

	| first |
	decorator_list isNil ifTrue: [^ false].
	decorator_list isEmpty ifTrue: [^ false].
	first := decorator_list at: 1.
	^ (first isKindOf: Symbol) and: [first asSymbol == #'classmethod']

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___coCellvars___ [
	"The names ``co_cellvars'' reports for this def, as Strings
	(___coCellvarsFrom___:)."

	body isNil ifTrue: [^ #()].
	^ self ___coCellvarsFrom___: body cellNames

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___coCellvarsFrom___: aSetOrNil [
	"The cell variables in aSetOrNil as ``co_cellvars'' reports them, as Strings:
	first the ones that are parameters, in ___coParameterNames___'s order, then the
	rest by code point -- Python's string order, where GemStone's own compares
	by collation.  That is CPython's order: a cell that is a parameter keeps
	its slot among the parameters, and the others come after them sorted
	(Python/compile.c, dictbytype).  Measured: ``def f(zz, aa): yy = 1; bb = 2;
	def g(): return bb, yy, zz'' has co_cellvars ('zz', 'bb', 'yy')."

	| out rest |
	(aSetOrNil isNil or: [aSetOrNil isEmpty]) ifTrue: [^ #()].
	out := OrderedCollection new.
	self ___coParameterNames___ do: [:p |
		(aSetOrNil includes: p asSymbol) ifTrue: [out add: p]].
	rest := (aSetOrNil asArray collect: [:each | each asString])
		reject: [:each | out includes: each].
	(rest asSortedCollection: [:a :b | (a @env1:___codePointCompare___: b) <= 0])
		do: [:each | out add: each].
	^ out asArray

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___codeConstScopes___ [
	"The nested scopes this def contributes to its own co_consts, in source
	order.  Capped at four: ``Array with:...'' has no five-argument form, and a
	function with five genexps in it is not what the count is asked about."

	| found |
	found := OrderedCollection new.
	body ifNotNil: [body ___collectCodeConstScopesInto___: found].
	found size > 4 ifTrue: [^ found copyFrom: 1 to: 4].
	^ found

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___coFlags___ [
	"``code.co_flags'' -- CPython's flag word, restricted to the bits that are a
	property of the SOURCE and so knowable at compile time.

	    1  CO_OPTIMIZED        64   CO_NOFREE (deprecated, not emitted)
	    2  CO_NEWLOCALS       128   CO_COROUTINE
	    4  CO_VARARGS         256   CO_ITERABLE_COROUTINE (a decorator's doing)
	    8  CO_VARKEYWORDS     512   CO_ASYNC_GENERATOR
	   16  CO_NESTED
	   32  CO_GENERATOR       16r8000000  CO_METHOD

	OPTIMIZED and NEWLOCALS are set on every function code object in CPython --
	they distinguish a function's namespace from a module's or a class body's,
	and every def has both.

	The three KIND bits are what conformance actually turns on: they are how
	CPython tells a plain function, a generator, a coroutine and an async
	generator apart, and ``f.__code__ = g.__code__'' is deprecated across a
	mismatch precisely because the function's calling protocol and its code
	would then disagree.  Grail knows all three from the AST -- isAsync from the
	``async'' keyword, isGenerator from a ``yield'' in the body -- so the answer
	is exact rather than approximated.

	CO_ITERABLE_COROUTINE is not emitted because it is set by
	``types.coroutine'' at runtime, not by the compiler, and CO_NOFREE is
	deprecated in CPython and always clear.

	CO_NESTED marks a def in a function-like scope (___scopeIsNested___): a
	def, a lambda or a comprehension around it, a class defined in one, or its
	own PEP 695 type parameters.  It is where the def stands in the source,
	not the form it compiles to: the closure form also serves a module-level
	def in an ``if'' or a ``try'', and the method form a method of a class
	defined in a function (#2909).

	CO_METHOD (3.14) marks a def whose scope is a class body
	(___scopeIsAClassBody___); a PEP 695 generic def's scope is its annotation
	scope, so it has none (#2876)."

	| flags |
	flags := 3.
	args notNil ifTrue: [
		args vararg notNil ifTrue: [flags := flags + 4].
		args kwarg notNil ifTrue: [flags := flags + 8]].
	((type_params notNil and: [type_params notEmpty]) or: [self ___scopeIsNested___])
		ifTrue: [flags := flags + 16].
	self isAsync
		ifTrue: [
			flags := flags + (self isGenerator ifTrue: [512] ifFalse: [128])]
		ifFalse: [
			self isGenerator ifTrue: [flags := flags + 32]].
	((type_params isNil or: [type_params isEmpty])
		and: [self ___scopeIsAClassBody___])
			ifTrue: [flags := flags + 16r8000000].
	^ flags

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___coParameterNames___ [
	"The PARAMETERS ``co_varnames'' starts with, as Strings, in CPython's
	order -- positional-only and positional (the receiver included), then
	keyword-only, then *args, then **kwargs.  ``inspect.getargs'' and
	pytest's failure report through it read these (#1460)."

	| out |
	out := OrderedCollection new.
	self allParameterNames do: [:p | out add: p asString].
	args isNil ifTrue: [^ out asArray].
	(args kwonlyargs ifNil: [#()]) do: [:a | out add: a name asString].
	args vararg ifNotNil: [:v | out add: v name asString].
	args kwarg ifNotNil: [:k | out add: k name asString].
	^ out asArray

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___coVarnames___ [
	"The names ``co_varnames'' reports, as Strings: the parameters
	(___coParameterNames___), then the body's other locals in the order
	CPython's code generation first uses each (CompileOrderLocals), less the
	cell variables, which co_cellvars reports.  co_nlocals is its length.

	The locals were left off until #1698: the parser keeps a scope's names
	unordered, and CPython's order is compile order, which has to be
	replayed from the tree."

	^ self ___coParameterNames___ , (CompileOrderLocals localsOf: self)

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___declaresPropertyBinding___ [
	"Whether this def, as decorated, leaves a declarative property bound to its
	name: @property outermost, or an accessor of a property declared earlier
	(which recurses to that earlier def)."

	| first |
	decorator_list isNil ifTrue: [^ false].
	decorator_list isEmpty ifTrue: [^ false].
	first := decorator_list at: 1.
	(first isKindOf: Symbol)
		ifTrue: [^ first asSymbol == #'property'].
	"``@Base.spam.getter'' -- an accessor form over an EXPRESSION -- leaves a
	property bound too, and the @spam.setter / @spam.deleter after it are its
	halves (test_property test_property_decorator_subclass).  Reading those as
	foreign compiled the deleter as a plain unary ``spam'' over the getter.
	Only a GETTER over an expression, though: ``@Base.spam.deleter def spam''
	is a deleter, and taken for a declared property its unary def became the
	compiled getter, answering every read of the subclass with the deleter's
	result (test_descr test_properties_plus).  Over an expression, a setter or
	deleter is an ordinary decorator."
	((first isKindOf: AttributeAst)
		and: [(first value isKindOf: NameAst) not
		and: [first attr asString = 'getter']])
			ifTrue: [^ true].
	^ self isPropertyAccessorDecorator: first

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorBaseIsClassMethod___ [
	"Is this def a @classmethod?  False here; ClassFunctionDefAst overrides.

	Separate from ___decoratorBaseIsClassSide___, which a @staticmethod also
	answers true to.  The two need DIFFERENT decorator bases: a staticmethod
	ignores its receiver, so a BoundMethod on the class is harmless, while a
	classmethod's receiver IS ``cls'' and must reach the decorator."

	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorBaseIsClassSide___ [
	"Does this def compile onto the metaclass rather than the instance side?
	False here; ClassFunctionDefAst (@classmethod) and StaticFunctionDefAst
	(@staticmethod) override.  Decides which callable a class-body decorator
	receives as the base of its chain -- see
	printMethodDecoratorChainOn:decorators:index:className:."

	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorBaseName___ [
	"The selector this def's method compiles under, which is what its decorator
	chain must name as the base: the plain name, except for a property DELETER
	or SETTER, or a getter that compiles packed (___isPackedPropertyGetter___),
	whose plain name is a stub that runs it.  ClassDefAst compiles every ``@x.deleter'' def under
	``___propDeleter_x'' (isDeleterDecorated) and every ``@x.setter'' one under
	``___propSetter_x'' (isSetterDecorated), so the plain name is the getter's,
	or nothing.

	With no @property getter declared before it -- ``x = property()'' in the
	body -- ``x.deleter(f)'' is an ordinary decorator, and f was a handle on
	the plain name: the property's fdel named a method that did not exist.
	``fdel.__code__'' raised (dataclasses' slots rebuild reads it, test_
	dataclasses test_slots_dunder_class_property_deleter), and calling fdel
	recursed through the property it belongs to.  ``del obj.x'' worked
	throughout, because the delete path sends ``___propDeleter_x'' itself."

	self isDeleterDecorated ifTrue: [^ '___propDeleter_' , self ___mangledName___ asString].
	self isSetterDecorated ifTrue: [^ '___propSetter_' , self ___mangledName___ asString].
	self ___isPackedPropertyGetter___ ifTrue: [^ '___propGetter_' , self ___mangledName___ asString].
	^ self ___mangledName___

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorLineFor___: decoList index: anIndex [
	"The source line of decoList's anIndex-th decorator, or nil.  decoList is
	decorator_list or an order-preserving selection of it (the method
	decorators drop the ones Grail realises some other way), so its entries
	are found in decorator_list in order, by identity -- a repeated ``@name''
	is the same Symbol, and the order tells the occurrences apart."

	| node |
	node := self ___decoratorNodeFor___: decoList index: anIndex.
	(node isNil or: [(node respondsTo: #beginLine) not]) ifTrue: [^ nil].
	^ node beginLine

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorNameIsModuleGlobal___: aSymbol [
	"Does the bare decorator name aSymbol mean the MODULE's binding -- to be
	read through the module instance -- rather than a local?  Only when the
	module body binds it AND no local shadows it: a local of an enclosing
	function, or, from a class nested in a function, a local of a function
	beyond that class.  CPython resolves those before the global; testing
	only the module's names applied the global decorator wherever a local
	reused its name, silently (#1605)."

	| sym |
	sym := aSymbol asSymbol.
	(CallAst moduleVariableNames notNil
		and: [CallAst moduleVariableNames includes: sym]) ifFalse: [^ false].
	(self ___pythonLocalInEnclosingFunctions___: sym) ifTrue: [^ false].
	(CallAst classBeingCompiled notNil
		and: [self ___headerLocalBeyondClass___: sym]) ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorNameIsUnboundInModule___: aSymbol [
	"Outside a doit, would a bare identifier for this decorator name fail to
	compile, because nothing static binds it: no enclosing function's local,
	no module-body variable or def, no class attribute of the class being
	built, no resolvable global?  False whenever any of those might, and
	outside module code, so a working decorator keeps its bare identifier;
	the doit case is ___decoratorNameNeedsRuntimeLookup___:'s."

	| sym |
	ModuleAst compilingDoitScope notNil ifTrue: [^ false].
	CallAst moduleClassBeingCompiled isNil ifTrue: [^ false].
	sym := aSymbol asSymbol.
	(self ___pythonLocalInEnclosingFunctions___: sym) ifTrue: [^ false].
	(CallAst moduleVariableNames notNil
		and: [CallAst moduleVariableNames includes: sym]) ifTrue: [^ false].
	(CallAst moduleFunctionNames notNil
		and: [CallAst moduleFunctionNames includes: sym]) ifTrue: [^ false].
	"A class attribute binds the name only where the CLASS BODY evaluates the
	decorator.  A def nested in a method has its decorator evaluated in the
	method, which cannot see the class namespace: CPython raises NameError
	there.  Keeping the bare identifier for it compiled ``undefined symbol''
	and stubbed the whole method (#2232)."
	(CallAst classAttrNames notNil
		and: [(CallAst classAttrNames includes: sym)
		and: [self ___decoratorRunsInFunctionScope___ not]]) ifTrue: [^ false].
	(NameAst isResolvableSymbol: sym) ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorNameNeedsRuntimeLookup___: aSymbol [
	"Would a bare Smalltalk identifier for this decorator name fail to
	COMPILE?  Mirrors the four things NameAst's doit fallback accepts as
	resolvable, and answers false for anything it cannot be sure about.

	GATED ON DOIT CONTEXT ON PURPOSE.  Outside a doit the enclosing method's
	temps are not enumerable from here, so ``I could not find it'' does not
	mean ``it is not there'' -- and every ordinary decorator in the corpus goes
	through this emit, so guessing wrong would convert working code into a
	NameError raise.  Inside a doit the question is answerable: the scope is a
	symbol list with a pre-created slot per module-body variable of the source
	being compiled (ModuleAst >> ensureModuleScope:), which is what
	``moduleVariableNames'' records."

	| sym scope |
	scope := ModuleAst compilingDoitScope.
	scope isNil ifTrue: [^ false].
	sym := aSymbol asSymbol.
	"ASK THE SYMBOL LIST FIRST, which is the only test that sees names the
	CALLER supplied.  exec()/eval() seed their globals and locals into the
	doit's scope (builtins >> ___seedDoitScope___:from:), so ``@nullval'' with
	``nullval'' in the passed-in globals resolves perfectly well -- while none
	of the static records below know anything about it: moduleVariableNames
	holds the module-body variables of the SOURCE, not the caller's namespace.
	Consulting only those reported every context-supplied decorator as
	undefined, turning test_errors' expected TypeError from ``@nullval'' into a
	NameError.  This is the same advice ModuleAst >> compilingDoitScope gives
	for NameAst's fallback: asking the symbol list is asking exactly the
	question the Smalltalk compiler is about to ask."
	([(scope resolveSymbol: sym) notNil
		or: [(scope resolveSymbol: (NameAst doitScopeNameFor: sym) asSymbol) notNil]]
			on: AbstractException do: [:ex | ex return: true]) ifTrue: [^ false].
	(CallAst moduleVariableNames notNil
		and: [CallAst moduleVariableNames includes: sym]) ifTrue: [^ false].
	(CallAst moduleFunctionNames notNil
		and: [CallAst moduleFunctionNames includes: sym]) ifTrue: [^ false].
	(self ___pythonLocalInEnclosingFunctions___: sym) ifTrue: [^ false].
	(NameAst isResolvableSymbol: sym) ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorNodeFor___: decoList index: anIndex [
	"___decoratorLineFor___:index:'s node rather than its line, for the IR arm."

	| j |
	decorator_list isNil ifTrue: [^ nil].
	j := 0.
	1 to: anIndex do: [:k | | target |
		target := decoList at: k.
		j := j + 1.
		[j <= decorator_list size and: [(decorator_list at: j) ~~ target]]
			whileTrue: [j := j + 1]].
	j > decorator_list size ifTrue: [^ nil].
	^ self ___decoratorNodeAt___: j

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorRealisedByReclass___: deco [
	"Whether the parser's re-classing already realised decorator deco, so that
	a local-def emit must not apply it again.

	Only @staticmethod and @classmethod are realised that way -- the def
	BECOMES a StaticFunctionDefAst / ClassFunctionDefAst.  @property is not:
	it re-classes the def only to InstanceFunctionDefAst, which means no more
	than ``defined in a class'', and the property itself is made by
	ClassDefAst's method compile -- which a def inside an ``if'' in a class
	body never gets.  So that def lost its @property outright and stayed a
	plain method: ``@y.setter'' then raised ``no attribute 'setter''', which
	is how CPython's ssl.py, whose SSLContext defines minimum_version under
	``if hasattr(_SSLContext, 'minimum_version'):'', failed to import.
	Applying it at runtime, as ``y := property(y)'', is what CPython does.

	Nor, on a def the class body builds as a VALUE (CallAst
	classBodyValueDefNode: one in a class-body ``if'', loop, ``try'' or
	``with'', or of a name the body declares ``global'' or ``nonlocal''), are
	@staticmethod and @classmethod: there they are applied at their own place
	in the chain, as CPython applies them, so ``@deco @classmethod def f''
	hands deco the classmethod (#2987).  The walk used to wrap the def after
	every decorator instead, so deco was handed the bare function,
	``@m.register(int) @classmethod def f'' registered a function that was then
	called without its class, and ``@singledispatchmethod @classmethod def m''
	stored a classmethod over the singledispatchmethod.  Its store now wraps
	only for an IMPLICIT descriptor (___classBodyValueStoreWrapper___)."

	(self isClassDeclarativeDecorator: deco) ifFalse: [^ false].
	CallAst classBodyValueDefNode == self ifTrue: [^ false].
	deco asSymbol == #'staticmethod' ifTrue: [^ self isKindOf: StaticFunctionDefAst].
	deco asSymbol == #'classmethod' ifTrue: [^ self isKindOf: ClassFunctionDefAst].
	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorRootName___: deco [
	"The name an attribute / call chain decorator starts from -- ``foo'' for
	``@foo.setter'', ``@foo.classlevel'', ``@foo.register(int)'' -- or nil.

	Any decorator rooted at the def's own name READS the earlier binding, not
	only the three accessor spellings: SQLAlchemy's rw_hybridproperty is
	``@__doc__.setter'' then ``@__doc__.classlevel'', and its hybridmethod is
	``@m.classlevel''.  Counted as a rebind, the first def's decorator was
	deferred past the body, so ``__doc__.classlevel'' read the bare function
	(InstrumentedAttribute, at sqlalchemy.orm import)."

	| node |
	node := deco.
	[node notNil] whileTrue: [
		(node isKindOf: NameAst) ifTrue: [^ node id asSymbol].
		(node isKindOf: AttributeAst)
			ifTrue: [node := node value]
			ifFalse: [
				(node isKindOf: CallAst)
					ifTrue: [node := node function]
					ifFalse: [^ nil]]].
	^ nil

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___decoratorRunsInFunctionScope___ [
	"Is this def's decorator list evaluated in a FUNCTION's scope -- the def is
	nested in a def, a method or a lambda's body -- rather than in a class body
	or at module level?  The nearest enclosing scope decides: a class body
	reached first means the decorator runs there, and sees its names."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ false].
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___defaultedKeywordOnlyParams___ [
	"{ paramName . defaultNode } for each KEYWORD-ONLY parameter that has a
	default, in declaration order.  Empty when the def has none.

	kw_defaults pairs POSITIONALLY with kwonlyargs -- one slot per keyword-only
	parameter, nil in the slots whose parameter is required.  That is a DIFFERENT
	rule from ``args defaults'', which right-aligns against the combined
	posonly+regular list, and the two must not be indexed alike; keeping each in
	its own accessor is what stops the arithmetic being copied to the wrong one."

	| kwonly defaults out |
	args isNil ifTrue: [^ #()].
	kwonly := args kwonlyargs ifNil: [#()].
	defaults := args kw_defaults ifNil: [#()].
	out := OrderedCollection new.
	kwonly doWithIndex: [:each :i |
		(defaults at: i ifAbsent: [nil]) ifNotNil: [:def |
			out add: { each name. def }]].
	^ out

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___defaultedPositionalParams___ [
	"{ paramName . defaultNode } for each positional parameter that has a default,
	in declaration order.  Empty when the def has none.

	The defaults sequence covers ``posonlyargs , args'' as ONE list and attaches to
	its TRAILING entries, which is the arithmetic that went wrong once already --
	indexing ``args args'' alone runs off the front for ``def f(a=1, /, b=2)''."

	| positionals defaults firstWithDefault out |
	args isNil ifTrue: [^ #()].
	defaults := args defaults ifNil: [#()].
	defaults isEmpty ifTrue: [^ #()].
	positionals := (args posonlyargs ifNil: [#()]) , (args args ifNil: [#()]).
	firstWithDefault := positionals size - defaults size + 1.
	out := OrderedCollection new.
	1 to: defaults size do: [:i |
		| idx |
		idx := firstWithDefault + i - 1.
		(idx >= 1 and: [idx <= positionals size]) ifTrue: [
			out add: { (positionals at: idx) name. (defaults at: i) }]].
	^ out

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___defaultOwnerClassName___ [
	"The class this def is being compiled INTO, or nil when there is none.  It
	qualifies the side-table key a class-body method's def-time default is stored
	under, so it has to be the same name ClassDefAst used when it emitted the
	store.  Nil for a module-level def, which has its own module-keyed memo.

	A @staticmethod has an owner too.  It compiles onto the METACLASS, so its
	Smalltalk receiver is the class it was reached through, and the lookup walks
	out from there like a @classmethod's.  It used to answer nil here and keep
	the default inline, which re-evaluated it on every call -- so
	``def f(acc=[])'' got a new list each time -- and left __defaults__ None,
	because the key table had no entry to read (#1575).

	Read through classBeingCompiled rather than from a scope stack because this
	runs while the class's OWN methods are emitted, one at a time, which is
	exactly the single-value case that slot is right for.

	ONE method rather than the same three lines at each site: the store and the
	read have to agree on the spelling or the read simply misses and the default
	is recomputed, which looks like nothing wrong."

	^ CallAst classBeingCompiled ifNotNil: [:c | c asString]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___docString___ [
	"The def's docstring — the value of a leading bare string-literal
	statement — or nil when the body doesn't open with one.  CPython's
	compiler lifts exactly that expression into ``__doc__''.

	Without this, every Grail function inherited ``object''`s own docstring
	via Object>>__doc__ and claimed to be documented as ``The base class of
	the class hierarchy...''; ExecBlock>>__doc__ now answers None instead,
	and this supplies the real text when there is one.

	Gated on CharacterCollection rather than String so a docstring holding
	non-Latin-1 text (a Unicode16/32 literal) is still recognised.

	Cleaned as CPython 3.13's compiler cleans it (AbstractNode class >>
	___cleanDoc___:)."

	| stmts first inner |
	body isNil ifTrue: [^ nil].
	stmts := body body.
	(stmts isNil or: [stmts isEmpty]) ifTrue: [^ nil].
	first := stmts at: 1.
	(first isKindOf: ExprAst) ifFalse: [^ nil].
	inner := first value.
	(inner isKindOf: ConstantAst) ifFalse: [^ nil].
	^ inner ___isDocStringLiteral___
		ifTrue: [AbstractNode ___cleanDoc___: inner value]
		ifFalse: [nil]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitBoundMethodOf___: aClassName selector: aSelector on: e [
	"``(BoundMethod receiver: <class> selector: #'<aSelector>')'' -- a
	class-side method bound to its class, the base of a @staticmethod's
	decorator chain."

	e paren: [
		e send: #'receiver:selector:' env: nil to: [e var: 'BoundMethod']
			with: {[e var: aClassName]. [e symbol: aSelector]}]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitClassBodyDecoratorProbe___: deco with: e read: readBlock [
	"A BARE-NAME decorator (the parser records those as Symbols) in a class body
	that calls locals() or vars() (___readsDecoratorThroughProbe___:), written
	once against a ClassBuildEmitter for the text class build
	(printDecoratorReceiverWith:deco:) and the IR-built method-local class
	helper (___emitIRDecoratorValue___:on:):

	    ((<cls> @env1:___classBodyDynamicRead___: #'deco') @env0:ifNil: [<read>])

	CPython reads the decorator with LOAD_NAME, which asks the class namespace
	first, so ``locals()['deco'] = staticmethod'' followed by ``@deco'' finds
	it.  The name has no statement, so every static read of it missed and
	raised NameError (#2323).  This is the probe NameAst >>
	___emitClassBodyDynamicReadWith___: writes for every other class-body read
	in such a body, which an expression decorator (``@ns['deco']'') already
	took.  readBlock writes the read the decorator had without the probe, and
	runs with the probe off so it does not write this again."

	^ e paren: [
		e send: #'ifNil:' env: 0
			to: [e paren: [
				e send: #'___classBodyDynamicRead___:' env: 1
					to: [e var: CallAst ___classBeingCompiledVar___]
					with: {[e symbol: deco asString]}]]
			with: {[e block: [
				CallAst classBodyDynamicLocals: false.
				readBlock ensure: [CallAst classBodyDynamicLocals: true]]]}]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitClassBodyDecoratorRead___: deco with: e [
	"The class-body half of a BARE-NAME decorator (the parser records those as
	Symbols) on a def the class body builds as a VALUE -- a def in a class-body
	``if'', loop, ``try'' or ``with'' (#2350).  CPython evaluates the decorator
	in the class body, so the name is looked up in the class namespace first,
	then the enclosing scopes.  Written once against a ClassBuildEmitter, so
	the text class build (printDecoratorReceiverWith:deco:) and the IR-built
	method-local class helper (___emitIRDecoratorValue___:on:) share it.

	A name some statement BEFORE this one binds is read off the class being
	built, ``(cls ___pyAttrLoad___: #d)'', as plan P3.7 has the IR helper do.
	A name bound only conditionally -- in this ``if'' itself, say, ahead of the
	def -- may or may not be in the namespace, which is a runtime fact, so it
	is read the way NameAst reads every conditional class-body name: the
	class's dynamic slot, else the module's globals then builtins, NameError on
	a miss.  Not an enclosing function's local of the same name: a name the
	class body binds is LOAD_NAME in CPython, which never looks there."

	| clsVar |
	clsVar := CallAst ___classBeingCompiledVar___.
	(CallAst classBodyBoundNames notNil
		and: [CallAst classBodyBoundNames includes: deco asSymbol]) ifTrue: [
			^ e paren: [
				e send: #'___pyAttrLoad___:' env: 1 to: [e var: clsVar]
					with: {[e symbol: (NameAst ___bindingKeyFor___: deco) asString]}]].
	^ e paren: [
		e send: #'ifNil:' env: 0
			to: [e paren: [
				e send: #'___dynamicClassAttr___:' env: 1 to: [e var: clsVar]
					with: {[e symbol: (NameAst ___bindingKeyFor___: deco) asString]}]]
			with: {[e block: [
				CallAst moduleClassBeingCompiled isNil
					ifTrue: [self ___printDecoratorNameWith___: e name: deco]
					ifFalse: [
						e send: #'___moduleAttrLoad___:' env: 1
							to: [e paren: [
								CallAst ___emitModuleInstanceOn___: e]]
							with: {[e symbol: (NameAst ___bindingKeyFor___: deco) asString]}]]]}]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitDefSiteDefaultFor___: aParamName node: aDefaultNode on: aStream [
	"One default of a module-level def as its def statement evaluates it
	(___emitModuleDefaultsBlockOn___:): ``(self @env0:___moduleDefaultAt:
	#'<key>' compute: [expr])''.  Written in the module body, where none of
	the def's own names is a temp."

	aStream
		nextPutAll: '(self @env0:___moduleDefaultAt: #''';
		nextPutAll: (self ___moduleDefaultKeyFor___: aParamName);
		nextPutAll: ''' compute: ['.
	aDefaultNode printSmalltalkOn: aStream.
	aStream nextPutAll: '])'

]

{ #category : 'Grail-Annotations' }
FunctionDefAst >> ___emitExecutionRecordOf___: anAnnotation on: e [
	"Nothing records a def's own annotations: an annotation on a local
	variable is never evaluated."

	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRAnnotateBlockOn___: aBuilder [
	"emitAnnotateBlockOn:'s PEP 649 ``__annotate__'' block, send for send:

	    [:___annArgs___ :___annKw___ | ((PyDict @env0:new)
	        @env0:at: 'a' put: (PyAnnotate @env1:___annotationValue___: [<expr>]
	            source: '<text>' format: (___annArgs___ @env0:at: 1));
	        @env0:at: 'return' put: (...);
	        @env0:yourself)]

	Two block arguments -- Grail's shape for a block callable from Python.
	Built at the DEF SITE, outside the closure's local bindings, so the
	expressions resolve in the enclosing scope as the text's
	annotationOwnerDefNode makes them; each is wrapped in a thunk and not
	evaluated until __annotations__ is read.

	Opened by the text's prologue and stamped as it is, ``(PyAnnotate
	@env1:___annotateFormat___: ___annArgs___ kw: ___annKw___ name: '<q>')''
	and ``@env0:___pyAnnotateNamed___: '<q>''' -- see emitAnnotateBlockOn:."

	| savedOwner qualname blk |
	qualname := (self ___qualifiedNameFor___: name) , '.__annotate__'.
	savedOwner := CallAst annotationOwnerDefNode.
	CallAst annotationOwnerDefNode: self.
	blk := self ___withValueDefAnnotationScope___: aBuilder classBuildEmitter notNil do: [[aBuilder blockWithArgs: #(#'___annArgs___' #'___annKw___') temps: #() do: [:argLeaves :tempLeaves |
		| specs entry |
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			send: #'___annotateFormat___:kw:name:'
			to: (aBuilder globalNamed: #PyAnnotate)
			with: { aBuilder var: (argLeaves at: 1). aBuilder var: (argLeaves at: 2). aBuilder obj: qualname }
			env: 1).
		specs := OrderedCollection new.
		entry := [:key :node |
			| thunk args names |
			"The future import's twin of emitOneAnnotation:on: -- the source string
			 itself, with no thunk to build."
			CallAst futureAnnotations ifTrue: [
				specs add: { #'at:put:'.
					{ aBuilder obj: key. aBuilder obj: (node ___unparse___: 4) }.
					0 }]
			ifFalse: [
			"nestedFunctionDo: for the duration of the EXPRESSION: the thunk is a
			deferred function, so a read of an enclosing local in it must carry
			the text's free-read guard (``(x ifNil: [UnboundLocalError
			___signalUnbound___: #x])'', NameAst>>___irFreeReadNeedsGuard___).
			The enclosing flow proof does not cover the annotate block -- PEP
			649 exists so an annotation naming a not-yet-bound local can be
			built and read LATER -- and without the guard the read answered nil
			where CPython raises: Pep649AnnotationsTestCase>>
			testUpdateWrapperDefersAnUnresolvedAnnotation reported ``NO RAISE''
			for a forward reference bound after the def."
			"PEP 646's ``*args: *Ts'' is a STARRED annotation, evaluated as
			``(*Ts,)[0]'' -- emitOneAnnotation:on:'s
			``((Ts ___pyStarToArray___) at: 1)'', send for send.  StarredAst
			has no value emit of its own (a bare starred value means nothing
			anywhere else), so without this the build raised and the
			enclosing method fell back to text (#2234)."
			thunk := aBuilder inBlockDo: [
				aBuilder nestedFunctionDo: [
					aBuilder add: ((node isKindOf: StarredAst)
						ifTrue: [
							aBuilder send: #at:
								to: (aBuilder send: #'___pyStarToArray___'
									to: (node value ___emitIRValueOn___: aBuilder)
									with: { } env: 0)
								with: { aBuilder obj: 1 } env: 0]
						ifFalse: [node ___emitIRValueOn___: aBuilder])]].
			aBuilder atNode: self.
			args := { thunk.
				aBuilder obj: node ___annotationSourceString___.
				aBuilder send: #at: to: (aBuilder var: (argLeaves at: 1))
					with: { aBuilder obj: 1 } env: 0 }.
			"The enclosing functions' names it reads, each as a thunk -- the
			text's emitOneAnnotation:on: twin."
			names := self ___annotationEnclosingNamesIn___: node.
			names isEmpty ifFalse: [
				args := args , { aBuilder arrayOf: (names inject: OrderedCollection new into: [:acc :n |
					acc add: (aBuilder obj: n id asString).
					acc add: (aBuilder inBlockDo: [
						aBuilder nestedFunctionDo: [
							aBuilder add: (n ___emitIRValueOn___: aBuilder)]]).
					acc]) }].
			specs add: { #'at:put:'.
				{ aBuilder obj: key.
				  aBuilder
					send: (names isEmpty
						ifTrue: [#'___annotationValue___:source:format:']
						ifFalse: [#'___annotationValue___:source:format:names:'])
					to: (aBuilder globalNamed: #PyAnnotate)
					with: args
					env: 1 }.
				0 }]].
		self ___annotatedArgs___ do: [:a | entry value: a pythonName value: a annotation].
		returns ifNotNil: [:r | entry value: 'return' value: r].
		specs add: { #yourself. { }. 0 }.
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			cascade: (aBuilder send: #new to: (aBuilder globalNamed: #PyDict) with: { } env: 0)
			specs: specs)]]
		ensure: [CallAst annotationOwnerDefNode: savedOwner]].
	aBuilder atNode: self.
	^ aBuilder send: #'___pyAnnotateNamed___:' to: blk with: { aBuilder obj: qualname } env: 0

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRArgCountChecksOn___: aBuilder pos: posLeaf kw: kwLeaf nPositional: nPos [
	"printArgCountChecksOn:positionalName:kwargsName:nPositional:'s guards.

	0. the keywords, in call order (when the call passed any):
	   ``(kwargs isNil) ifFalse: [TypeError ___grailCheckKeywords___: kwargs
	   pos: positional names: #('a' 'b') skip: 0 accepted: #('a' 'b')
	   posonly: #() name: 'f']'' -- printKeywordChecksOn:...'s send.
	1. too many positional (absent with *args): ``((positional size) > nPos)
	   ifTrue: [TypeError ___signal___: ('f() takes from 1 to 2 positional
	   arguments but ' , positional size printString , (positional size > 1
	   ifTrue: [' were given'] ifFalse: [' was given']))]''.

	With keyword-only parameters the second guard's body is
	___emitIRTooManyWithKeywordOnlyOn___:'s runtime-counted variant."

	| qname spec |
	qname := self ___qualifiedNameFor___: name.
	"0. The keyword check, as the text emits it."
	spec := self ___keywordCheckSpec___: nPos.
	spec ifNotNil: [
		aBuilder
			unless: (aBuilder send: #isNil to: (aBuilder var: kwLeaf) with: { } env: 0)
			then: [
				aBuilder add: (aBuilder
					send: #'___grailCheckKeywords___:pos:names:skip:accepted:posonly:name:'
					to: (aBuilder globalNamed: #TypeError)
					with: {
						aBuilder var: kwLeaf.
						aBuilder var: posLeaf.
						aBuilder obj: (spec at: 1).
						aBuilder obj: (spec at: 2).
						(spec at: 3) ifNil: [aBuilder nilLit] ifNotNil: [:a | aBuilder obj: a].
						aBuilder obj: (spec at: 4).
						aBuilder obj: qname asString }
					env: 0)]].
	args vararg isNil ifTrue: [
		| defcount sig plural prefix cond off total given |
		"A method counts its receiver on both sides, as the text's
		printArgCountChecksOn: explains (#1472)."
		off := self ___arityReceiverOffset___: nPos.
		total := nPos + off.
		given := [self ___irGivenCount___: posLeaf offset: off on: aBuilder].
		defcount := (args defaults ifNil: [#()]) size.
		defcount > 0
			ifTrue: [
				sig := 'from ' , ((total - defcount) max: 0) printString , ' to ' , total printString.
				plural := 's']
			ifFalse: [
				sig := total printString.
				plural := total = 1 ifTrue: [''] ifFalse: ['s']].
		prefix := qname , '() takes ' , sig , ' positional argument' , plural , ' but '.
		cond := aBuilder send: #> to: (self ___irPosSize___: posLeaf on: aBuilder)
			with: { aBuilder obj: nPos } env: 0.
		aBuilder if: cond then: [
			(args kwonlyargs ifNil: [#()]) isEmpty
				ifFalse: [
					self ___emitIRTooManyWithKeywordOnlyOn___: aBuilder
						pos: posLeaf kw: kwLeaf prefix: prefix given: given]
				ifTrue: [
					| suffix |
					suffix := aBuilder
						ifValue: (aBuilder send: #> to: given value
							with: { aBuilder obj: 1 } env: 0)
						then: [aBuilder add: (aBuilder obj: ' were given')]
						else: [aBuilder add: (aBuilder obj: ' was given')].
					aBuilder add: (self ___irSignalTypeError___: (self ___irConcat___: {
							aBuilder obj: prefix.
							aBuilder send: #printString
								to: given value with: { } env: 0.
							suffix } on: aBuilder)
						on: aBuilder)]]]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRClassBodyRuntimeDefOn___: aBuilder [
	"printSmalltalkClassBodyRuntimeDefOn:'s shape for a def a class-body loop,
	``try'' or ``with'' binds, in a method-local class helper built through IR
	(plan P3.7): the def is built as a VALUE into a block temp of its name and
	stored on the class through the definitional store, with the wrapper a
	re-classed def takes -- exactly what the class-body ``if'' does, so this
	hands the def to that emit (ClassDefAst >> emitClassBodyIfDef:on:) through
	the helper's class build emitter, with the runtime class cleared as the
	text clears it around the def."

	| saved |
	saved := CallAst classBodyRuntimeClass.
	CallAst classBodyRuntimeClass: nil.
	[self ___enclosingClassDefForRuntimeDef___
		emitClassBodyIfDef: self on: aBuilder classBuildEmitter]
		ensure: [CallAst classBodyRuntimeClass: saved].
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRClosureCellsOn___: aBuilder names: freeNames [
	"emitClosureCellsOn:'s ``{ (PyCell reader: [x]) ... }'': one cell per free
	variable, its reader a block over the def-site read of the name -- the
	method's receiver for a captured ``self'', else the enclosing leaf -- and a
	``setter: [:___cv___ | x := ___cv___]'' exactly when the text emits one:
	the text's read source is the bare name AND the binding scope assigns it
	(a reassigned parameter, whose temp is writable).  Both predicates are the
	text's own, so the two paths agree by construction; the text's guarded
	read of a body local disqualifies its cell from a setter on both."

	| cells |
	cells := freeNames collect: [:each |
		| readSrc reader |
		readSrc := [CallAst ___freeVariableReadSource___: each asSymbol parent: self parent]
			on: Error do: [:ex | nil].
		reader := aBuilder inBlockDo: [
			aBuilder add: (self ___emitIRFreeVariableRead___: each on: aBuilder)].
		((readSrc = each asString)
			and: [CallAst ___freeVariableIsAssignable___: each asSymbol for: self])
			ifTrue: [
				| setter |
				setter := aBuilder blockWithArg: #'___cv___' do: [:cv |
					aBuilder add: (aBuilder assign: (aBuilder leafFor: each asSymbol)
						from: (aBuilder var: cv))].
				aBuilder send: #reader:setter: to: (aBuilder globalNamed: #PyCell)
					with: { reader. setter } env: 0]
			ifFalse: [
				aBuilder send: #reader: to: (aBuilder globalNamed: #PyCell)
					with: { reader } env: 0]].
	^ aBuilder arrayOf: cells asArray

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRCodeExtrasOn___: aBuilder code: codeNode [
	"emitCodeExtrasOn: as IR, send for send: the setters chained onto a
	finished PyCode, each answering the code object --

	    ((((code ___setFlags___: n)
	        ___markReadsOnlyItsArguments___                 when ___readsOnlyItsArguments___
	        ___setFreevars___: #(...))                      when free variables
	        ___setNames___: #(#(...) #(...)))               when co_names
	        ___setConsts___: (tuple withAll: (Array with: (PyCode name:filename:
	            firstlineno:) ...)))                        when nested scopes
	        ___setBodySource___: '...')                     when ___emitsBodySource___

	-- all env 0, as the text qualifies them.

	ONE MIRROR FOR BOTH IR EMITTERS, because two hand copies are how this went
	wrong.  ___emitIRPyCodeExprOn___ and ___emitIRNestedPyCodeOn___ each
	copied the text's first two setters when they were written; the text
	then gained co_consts and the body text, and neither copy followed.  The
	body text is what ``exec(f.__code__, g, closure=cells)'' re-runs, so under
	IR that call refused every def with ``cannot run this code object with a
	closure'' -- and the text path, being right, could not show it.

	The conditions are the text's own predicates, not restatements of them:
	___codeConstScopes___ and ___emitsBodySource___ decide here exactly as
	they decide there."

	| code freeNames varNames cellNames scopes consts text |
	code := aBuilder send: #'___setFlags___:' to: codeNode
		with: { aBuilder obj: self ___coFlags___ } env: 0.
	self ___readsOnlyItsArguments___ ifTrue: [
		code := aBuilder send: #'___markReadsOnlyItsArguments___' to: code
			with: { } env: 0].
	freeNames := CallAst ___freeVariableNamesFor___: self.
	freeNames isEmpty ifFalse: [
		code := aBuilder send: #'___setFreevars___:' to: code
			with: { aBuilder obj: (freeNames collect: [:each | NameAst ___writtenSpellingOf___: each]) asArray }
			env: 0].
	varNames := self ___coVarnames___.
	varNames isEmpty ifFalse: [
		code := aBuilder send: #'___setVarnames___:' to: code
			with: { aBuilder obj: (varNames collect: [:each | NameAst ___writtenSpellingOf___: each]) } env: 0].
	cellNames := self ___coCellvars___.
	cellNames isEmpty ifFalse: [
		code := aBuilder send: #'___setCellvars___:' to: code
			with: { aBuilder obj: (cellNames collect: [:each | NameAst ___writtenSpellingOf___: each]) } env: 0].
	(CompileOrderNames stampFor: self) ifNotNil: [:pair |
		code := aBuilder send: #'___setNames___:' to: code
			with: { aBuilder obj: pair } env: 0].
	scopes := self ___codeConstScopes___.
	scopes isEmpty ifFalse: [
		"PyCode objects are built at RUN time, as the text builds them -- a code
		object is not a method literal -- and gathered by ``Array with:...'',
		which ___codeConstScopes___ caps at four for exactly that reason."
		consts := scopes collect: [:node |
			aBuilder
				send: #'name:filename:firstlineno:'
				to: (aBuilder globalNamed: #PyCode)
				with: {
					aBuilder obj: node ___codeConstNameFor___ asString.
					aBuilder obj: self ___irFileName___ asString.
					aBuilder obj: node beginLine }
				env: 0].
		code := aBuilder send: #'___setConsts___:' to: code
			with: { aBuilder
				send: #withAll: to: (aBuilder globalNamed: #tuple)
				with: { aBuilder
					send: (#(#'with:' #'with:with:' #'with:with:with:' #'with:with:with:with:')
						at: consts size)
					to: (aBuilder globalNamed: #Array)
					with: consts asArray
					env: 0 }
				env: 0 }
			env: 0].
	self ___emitsBodySource___ ifTrue: [
		text := self ___grailBodySourceText___.
		code := aBuilder send: #'___setBodySource___:' to: code
			with: { aBuilder obj: text } env: 0].
	self ___decoratedFirstLine___ ifNotNil: [:___l |
		code := aBuilder send: #'___setDecoratedLine___:' to: code
			with: { aBuilder obj: ___l } env: 0].
	^ code

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRDecoratorApply___: i count: n fns: fnsLeaf base: baseBlock on: aBuilder applicable: applicable [
	"emitOrderedLocalDecoratorApplicationOn:index:count:lines:: ``((fns at: i)
	value: { <apply i+1> } value: nil)'', the undecorated function at the base
	-- read by baseBlock, the enclosing temp for a local def, the module slot
	for a module-scope one (emitOrderedLocalDecoratorBaseOn:'s two reads).
	The inner application is built FIRST so that this call can be positioned
	at its own decorator afterwards (#1406)."

	| inner |
	i > n ifTrue: [^ baseBlock value].
	inner := self ___emitIRDecoratorApply___: i + 1 count: n fns: fnsLeaf base: baseBlock
		on: aBuilder applicable: applicable.
	aBuilder atNode: ((self ___decoratorNodeFor___: applicable index: i) ifNil: [self]).
	^ aBuilder
		send: #'value:value:'
		to: (aBuilder send: #at: to: (aBuilder var: fnsLeaf) with: { aBuilder obj: i } env: 0)
		with: { aBuilder arrayOf: { inner }. aBuilder nilLit }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRDecoratorValue___: deco on: aBuilder [
	"printDecoratorReceiverOn:deco:, in its order: a bare-name (Symbol)
	decorator that is a module variable loads through the module instance,
	``((<Mod> ___instance___) ___moduleAttrLoad___: #d)''; otherwise the bare
	identifier -- an enclosing local's leaf, else the resolvable global.  An
	expression decorator is emitted as a value."

	(deco isKindOf: Symbol) ifFalse: [^ deco ___emitIRValueOn___: aBuilder].
	"In a class body that calls locals() or vars(), the class first, as the
	text asks it (printDecoratorReceiverWith:deco:, #2323)."
	(aBuilder classBuildEmitter notNil
		and: [self ___readsDecoratorThroughProbe___: deco]) ifTrue: [
			^ aBuilder classBuildEmitter valueOf: [
				self ___emitClassBodyDecoratorProbe___: deco
					with: aBuilder classBuildEmitter
					read: [aBuilder classBuildEmitter node:
						(self ___emitIRDecoratorValue___: deco on: aBuilder)]]].
	"A bare name the class body binds, decorating a def the class body builds
	as a value (a def in a class-body ``if'', loop, ``try'' or ``with''): read
	from the class namespace first -- the text's read
	(printDecoratorReceiverWith:deco:), one description for both, plan P3.7
	and #2350."
	(aBuilder classBuildEmitter notNil
		and: [self ___readsDecoratorFromClassBody___: deco]) ifTrue: [
			^ aBuilder classBuildEmitter valueOf: [
				self ___emitClassBodyDecoratorRead___: deco with: aBuilder classBuildEmitter]].
	"A late-bound module name (___decoratorNameIsUnboundInModule___:) takes the
	same module-instance load as a module variable: the text's
	``(<Mod> ___instance___ ___moduleAttrLoad___: #d)'', NameError on a miss."
	((self ___decoratorNameIsModuleGlobal___: deco)
		or: [self ___decoratorNameIsUnboundInModule___: deco]) ifTrue: [
			^ aBuilder
				send: #'___moduleAttrLoad___:'
				to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
				with: { aBuilder obj: (NameAst ___bindingKeyFor___: deco) } env: 1].
	"In a DOIT, a name nothing can bind is read at run time, builtins then
	NameError, as ___printDecoratorNameWith___:name: emits it (plan P5.1).
	Tested after the module routes, as the IR does, which answer false in a
	doit; the text tests it first, and the two agree because nothing before it
	here fires in one."
	(self ___decoratorNameNeedsRuntimeLookup___: deco) ifTrue: [
		^ aBuilder
			send: #'___resolveBuiltinOrSignal___:' to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: deco) asString } env: 0].
	(aBuilder leafFor: deco asSymbol) ifNotNil: [:l | ^ aBuilder var: l].
	^ aBuilder globalNamed: deco asSymbol

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRFreeVariableRead___: aName on: aBuilder [
	"A free variable read at the DEF SITE: the enclosing method's receiver when
	the name is its receiver parameter (method mode; the text's ``[self]''),
	else the enclosing local's leaf -- a parameter, temp or, for a deeper
	nesting, the enclosing closure's block temp bound by withLocals:do:.

	A ``global''-DECLARED NAME HAS NO LEAF AND IS NOT AN ERROR.  An enclosing
	scope that declares ``global g'' makes g a module binding for itself and
	for every scope nested inside it, so a def nested inside THAT one lists g
	among its free variables -- the text does, emitting
	``___setFreevars___: #('g')'' and a cell whose reader is
	``(self ___moduleAttrLoad___: #'g')'' rather than a temp read.  This path
	had only the two cases above, so the cell build raised and the whole
	enclosing method fell back to text: a right answer with no IR behind it,
	and one the fixture's values could not have shown.

	Resolved through the shared NameAst route rather than by spelling the
	module read again here, so the two paths cannot drift on it.

	EVERY OTHER LEAFLESS NAME TAKES THAT ROUTE TOO, because that is all the
	text ever does: ___emitFreeVariableRead___:parent:on: builds a NameAst at
	the def site whatever the name.  Testing only the NEAREST enclosing
	function missed a declaration made further out -- ``global x'' in g, a
	plain i inside it, and h inside i reading x: i binds nothing, so there is
	no leaf, and i declares nothing, so the test answered false and this
	raised.  NameAst's own walk (___pythonLocalInEnclosingFunctions___:) stops
	at the innermost scope that binds OR declares the name, which is the rule
	GlobalDeclarationScopeTestCase pins.  While importlib caught emit errors
	the raise was a quiet text fallback; without that seam it failed the
	module load."

	(aBuilder leafFor: aName asSymbol) ifNotNil: [:l |
		"A carried capture of a method-local class helper: through its reader
		block (ClassBuildIREmitter >> carriedLeaf:cell:setter:)."
		aBuilder classBuildEmitter ifNotNil: [:cbe |
			(cbe readOfCarriedLeaf: l) ifNotNil: [:read | ^ read]].
		^ aBuilder var: l].
	(self ___irMethodMode___ and: [CallAst isSelfReference: aName asSymbol])
		ifTrue: [^ aBuilder selfNode].
	^ self ___emitIRFreeVariableRead___: aName asSymbol
		parent: self parent on: aBuilder

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRKeywordOnlyBindingOn___: aBuilder kw: kwLeaf [
	"printMissingKeywordOnlyCheckOn:... then emitCompiledMethodKeywordOnlyBindingOn:...:

	    TypeError ___checkMissingKeywordOnly___: kwargs defaults: nil names: #( 'k' )
	        qualifiedName: 'f'.                        (only with a REQUIRED keyword-only)
	    k := kwargs ifNil: [<default or raise>]
	        ifNotNil: [kwargs at: 'k' ifAbsent: [<default or raise>]].

	The default is the def-time memo (___irDefTimeDefault___:node:on:), the raise
	the single-name ``keyword-only'' TypeError; either is emitted twice, once per
	arm of the were-any-keywords-passed probe, as fresh nodes.  Absent without
	keyword-only parameters."

	| kwonly required |
	kwonly := args kwonlyargs ifNil: [#()].
	kwonly isEmpty ifTrue: [^ self].
	required := self ___requiredKeywordOnlyNames___.
	required isEmpty ifFalse: [
		aBuilder add: (aBuilder
			send: #'___checkMissingKeywordOnly___:defaults:names:qualifiedName:'
			to: (aBuilder globalNamed: #TypeError)
			with: {
				aBuilder var: kwLeaf.
				aBuilder nilLit.
				aBuilder obj: required asArray.
				aBuilder obj: (self ___qualifiedNameFor___: name) })].
	kwonly doWithIndex: [:each :i |
		| def pname fallback |
		pname := each name asString.
		def := (args kw_defaults ifNil: [#()]) at: i ifAbsent: [nil].
		fallback := [def isNil
			ifTrue: [self ___irSingleMissingArgument___: pname kind: 'keyword-only' on: aBuilder]
			ifFalse: [self ___irDefTimeDefault___: pname node: def on: aBuilder]].
		aBuilder add: (aBuilder
			assign: (aBuilder leafFor: pname asSymbol)
			from: (aBuilder
				ifNilValue: (aBuilder var: kwLeaf)
				then: [aBuilder add: fallback value]
				else: [aBuilder add: (aBuilder send: #at:ifAbsent: to: (aBuilder var: kwLeaf)
					with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname).
						aBuilder inBlockDo: [aBuilder add: fallback value] } env: 0)]))]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRKwargBindingOn___: aBuilder kw: kwLeaf [
	"``kwargs := (kw ifNil: [(PyDict perform: #new env: 0)]) copy'' and then one
	``kwargs removeKey: 'name' ifAbsent: []'' per keyword-only parameter and per
	regular positional parameter -- generateModuleMethodSourceOn:'s **kwarg
	binding: a COPY of the caller's dict (never mutated) with every name the
	prologue already bound dropped.  Positional-only names stay: a keyword
	spelled like one legitimately lands in **kwargs.  Absent without a **kwarg."

	| leaf fresh |
	args kwarg isNil ifTrue: [^ self].
	leaf := aBuilder leafFor: args kwarg name asString asSymbol.
	fresh := aBuilder ifNilValue: (aBuilder var: kwLeaf) then: [
		aBuilder add: (aBuilder send: #new to: (aBuilder globalNamed: #PyDict)
			with: { } env: 0)].
	aBuilder add: (aBuilder assign: leaf
		from: (aBuilder send: #copy to: fresh with: { } env: 0)).
	(args kwonlyargs ifNil: [#()]) do: [:each |
		aBuilder add: (aBuilder send: #removeKey:ifAbsent: to: (aBuilder var: leaf)
			with: { aBuilder obj: each pythonName. aBuilder inBlockDo: [] } env: 0)].
	args args do: [:each |
		aBuilder add: (aBuilder send: #removeKey:ifAbsent: to: (aBuilder var: leaf)
			with: { aBuilder obj: each pythonName. aBuilder inBlockDo: [] } env: 0)]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRKwDefaultLookupOn___: aBuilder name: pname cell: cellLeaf [
	"emitKwDefaultLookupFor:on: -- ``consult the LIVE cell, else raise'':

	    (___kwdefaults___ @env0:at: 1)
	        ifNil: [TypeError ___signalMissingArguments___: #( 'k' ) ...]
	        ifNotNil: [:___d___ | ___d___ @env0:at: 'k' ifAbsent: [ ...same raise... ]]

	The same shape for a parameter WITH a default and one without: the cell is
	what decides, at call time, which it currently is.

	ONE DELIBERATE DEVIATION from the text.  The builder's inlined
	``ifNil:ifNotNil:'' is the ZERO-argument ifNotNil: form (COMPAR_IF_NIL_IF_
	NOTNIL), so the non-nil arm cannot name the receiver and re-reads
	``___kwdefaults___ at: 1'' instead of binding it to ``___d___''.  That is an
	extra ``at: 1'' send on an Array slot -- a pure read, with nothing running
	between the two -- so the value cannot differ; it is spelled out here rather
	than left for a reader to notice."

	| contents |
	contents := [aBuilder send: #at: to: (aBuilder var: cellLeaf)
		with: { aBuilder obj: 1 } env: 0].
	^ aBuilder
		ifNilValue: contents value
		then: [aBuilder add: (self ___irSingleMissingArgument___: pname
			kind: 'keyword-only' on: aBuilder)]
		else: [aBuilder add: (aBuilder
			send: #at:ifAbsent:
			to: contents value
			with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname).
				aBuilder inBlockDo: [aBuilder add: (self ___irSingleMissingArgument___: pname
					kind: 'keyword-only' on: aBuilder)] }
			env: 0)]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRKwDefaultsCellOn___: aBuilder into: cellLeaf [
	"The closure form's keyword-only defaults CELL, built in the def-time
	wrapper (printSmalltalkOn:'s emitKwDefaultsCellOn:):

	    ___kwdefaults___ := { nil }.                       (no default at all)
	    ___kwdefaults___ := { (PyDict perform: #new env: 0) }.
	    (___kwdefaults___ @env0:at: 1) @env0:at: 'j' put: <expr>.

	A ONE-SLOT ARRAY, not the dict itself, so ``func.__kwdefaults__ = {...}''
	can replace the whole mapping and every later call sees the new one.
	``{ nil }'' when no keyword-only parameter has a default: nil is what makes
	them all required, and it is distinguishable from an empty dict, which is
	what ``del f.__kwdefaults__['k']'' leaves behind.

	The default expressions are evaluated HERE, once per def evaluation, in the
	enclosing scope -- not per call, and not in the closure's scope."

	| kwDefaults any |
	kwDefaults := args kw_defaults ifNil: [#()].
	any := kwDefaults anySatisfy: [:d | d notNil].
	aBuilder atNode: self.
	aBuilder add: (aBuilder assign: cellLeaf from: (aBuilder arrayOf: {
		any
			ifTrue: [aBuilder send: #new to: (aBuilder globalNamed: #PyDict) with: { } env: 0]
			ifFalse: [aBuilder nilLit] })).
	any ifFalse: [^ self].
	(args kwonlyargs ifNil: [#()]) doWithIndex: [:each :i |
		| d v |
		d := kwDefaults at: i ifAbsent: [nil].
		d ifNotNil: [
			v := d ___emitIRValueOn___: aBuilder.
			aBuilder atNode: self.
			aBuilder add: (aBuilder
				send: #at:put:
				to: (aBuilder send: #at: to: (aBuilder var: cellLeaf)
					with: { aBuilder obj: 1 } env: 0)
				with: { aBuilder obj: each pythonName. v }
				env: 0)]]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRMissingPositionalCheckOn___: aBuilder pos: posLeaf kw: kwLeaf names: paramNames [
	"printMissingPositionalCheckOn:...'s all-at-once report: ``((positional size)
	< nRequired) ifTrue: [TypeError ___checkMissingPositional___: positional
	kwargs: kwargs names: #( 'a' 'b' ) posonly: N qualifiedName: 'f']''.  Absent
	when every parameter has a default.  N counts the leading positional-only
	parameters among the required ones -- not fillable by keyword, so the
	runtime check must not credit a keyword of that name."

	| nRequired posonlyCount posonlyNames cond |
	nRequired := paramNames size - (args defaults ifNil: [#()]) size.
	nRequired <= 0 ifTrue: [^ self].
	"Count the CONSECUTIVE leading positional-only names among the required
	prefix, as the text does -- a method's paramNames omit the receiver, so a
	positional-only ``self'' must not be counted."
	posonlyNames := (args posonlyargs ifNil: [#()]) collect: [:a | a name asString].
	posonlyCount := 0.
	[posonlyCount < nRequired
		and: [posonlyNames includes: (paramNames at: posonlyCount + 1) asString]]
			whileTrue: [posonlyCount := posonlyCount + 1].
	cond := aBuilder send: #< to: (self ___irPosSize___: posLeaf on: aBuilder)
		with: { aBuilder obj: nRequired } env: 0.
	aBuilder if: cond then: [
		aBuilder add: (aBuilder
			send: #'___checkMissingPositional___:kwargs:names:posonly:qualifiedName:'
			to: (aBuilder globalNamed: #TypeError)
			with: {
				aBuilder var: posLeaf.
				aBuilder var: kwLeaf.
				aBuilder obj: ((paramNames copyFrom: 1 to: nRequired) collect: [:n | NameAst ___writtenSpellingOf___: n]) asArray.
				aBuilder obj: posonlyCount.
				aBuilder obj: (self ___qualifiedNameFor___: name) })]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRModuleDecoratorChain___: decoList index: i pre: preLeaf on: aBuilder [
	"printDecoratorChainOn:decorators:index:, send for send: ``(deco
	___pyCallValue___: { <inner> } kw: nil)'' for the i-th decorator, nearest
	the def innermost, and at the base the function the def compiled to, read
	as a BoundMethod from the module instance.  Each decorator is the i-th
	element of preLeaf, the array the statement evaluated them into first
	(___emitIRModuleDefStatementOn___:), as the text's receiver is
	(printDecoratorReceiverWith:deco:).  Each call is stamped at its OWN
	decorator's node (#1406), after its receiver and argument have been
	built, since their emits stamp the builder too."

	| node recv inner |
	i > decoList size ifTrue: [
		^ aBuilder
			send: #'___moduleAttrLoad___:'
			to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
			with: { aBuilder obj: name asSymbol } env: 1].
	node := (self ___decoratorNodeFor___: decoList index: i) ifNil: [self].
	aBuilder atNode: node.
	recv := aBuilder send: #at: to: (aBuilder var: preLeaf) with: { aBuilder obj: i } env: 0.
	inner := self ___emitIRModuleDecoratorChain___: decoList index: i + 1 pre: preLeaf on: aBuilder.
	aBuilder atNode: node.
	^ aBuilder
		send: #'___pyCallValue___:kw:'
		to: recv
		with: { aBuilder arrayOf: { inner }. aBuilder nilLit }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRModuleDefaultsOn___: aBuilder [
	"___emitModuleDefaultsBlockOn___:, send for send:

	    self ___setFunctionDefaults___: 'f' keys: #( #( posKey ... ) #( 'k' kwKey ... ) )
	        block: [{ { posDefault ... } . { 'k'. kwDefault ... } }]

	each default the module-keyed memo read (___irDefTimeDefault___:node:on:,
	the IR method's own binding of it), keyed by the transport name for a
	positional parameter and the Python name for a keyword-only one, as the
	text keys them.  The keys go in as ONE invariant literal, as the text's
	literal array is."

	| pos kw keys blk |
	pos := self ___defaultedPositionalParams___.
	kw := self ___defaultedKeywordOnlyParams___.
	(pos isEmpty and: [kw isEmpty]) ifTrue: [^ self].
	keys := {
		(pos collect: [:pair |
			(self ___moduleDefaultKeyFor___: (self transportParamName: (pair at: 1))) asSymbol])
				asArray immediateInvariant.
		(kw inject: OrderedCollection new into: [:acc :pair |
			acc add: (NameAst ___writtenSpellingOf___: (pair at: 1)) copy immediateInvariant;
				add: (self ___moduleDefaultKeyFor___: (pair at: 1)) asSymbol.
			acc]) asArray immediateInvariant } immediateInvariant.
	blk := aBuilder inBlockDo: [
		| posVals kwVals |
		posVals := pos collect: [:pair |
			self ___irDefTimeDefault___: (self transportParamName: (pair at: 1))
				node: (pair at: 2) on: aBuilder].
		kwVals := OrderedCollection new.
		kw do: [:pair |
			kwVals add: (aBuilder obj: (NameAst ___writtenSpellingOf___: (pair at: 1))).
			kwVals add: (self ___irDefTimeDefault___: (pair at: 1) node: (pair at: 2) on: aBuilder)].
		aBuilder add: (aBuilder arrayOf: {
			aBuilder arrayOf: posVals asArray.
			aBuilder arrayOf: kwVals asArray })].
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		send: #'___setFunctionDefaults___:keys:block:'
		to: aBuilder selfNode
		with: { aBuilder obj: name asString. aBuilder obj: keys. blk }
		env: 0)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRModuleDefStatementOn___: aBuilder [
	"A top-level def's STATEMENT, built through IR at module scope (plan P4.3a):
	printSmalltalkOn:'s module-level branch, send for send.  The function itself
	is the module class's method, compiled before the body runs (importlib's
	topLevelDefs pass); what the statement does is record what that method
	cannot carry -- the PEP 649 annotate function, the inspect.signature spec,
	the default values -- clear a slot an earlier statement stored over the
	name, and apply the decorators, storing their result in the slot.

	The statement also BINDS the name (#2166): the body's first act marked it
	unbound, and the statement removes that marker -- or clears the slot, when
	it has to anyway -- as on the text arm.

	A DECORATED def evaluates its decorator expressions FIRST, as CPython does
	and as the text's wrapper does (___printWithPreEvaluatedDecoratorsOn___:):
	the rest of the statement runs in a one-argument block over the array they
	were evaluated into --

	    [:___grailPreDeco___ | <defaults>. <clear>.
	        self ___storeDecoratedDef___: #f value: ((___grailPreDeco___ at: 1)
	            ___pyCallValue___: { <the method> } kw: nil)] value: { <decorator 1>. ... }

	-- so a default sees what a decorator expression did (#2933), and a
	decorator reads the binding the def is about to replace, not the new
	function the clear exposes (#2943)."

	| decos blk vals |
	decos := self applicableModuleDecorators.
	decos isEmpty ifTrue: [^ self ___emitIRModuleDefStatementOn___: aBuilder pre: nil].
	aBuilder atNode: self.
	blk := aBuilder blockWithArg: #'___grailPreDeco___' do: [:fl |
		self ___emitIRModuleDefStatementOn___: aBuilder pre: fl].
	vals := (1 to: decos size) collect: [:i |
		aBuilder atNode: ((self ___decoratorNodeFor___: decos index: i) ifNil: [self]).
		self ___emitIRDecoratorValue___: (decos at: i) on: aBuilder].
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		send: #'value:' to: blk with: { aBuilder arrayOf: vals asArray } env: 0)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRModuleDefStatementOn___: aBuilder pre: preLeaf [
	"___emitIRModuleDefStatementOn___:'s statement, after the decorator
	expressions: record the annotate function, the signature spec and the
	defaults, clear or bind the slot, and apply the decorators -- the elements
	of preLeaf, nil for an undecorated def -- storing their result in it."

	| decos |
	self hasAnnotations ifTrue: [
		| blk |
		blk := self ___emitIRAnnotateBlockOn___: aBuilder.
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			send: #'___setFunctionAnnotations___:annotate:'
			to: aBuilder selfNode
			with: { aBuilder obj: name asString. blk }
			env: 0)].
	self hasSignatureSpec ifTrue: [
		| spec |
		spec := self ___emitIRSignatureSpecOn___: aBuilder.
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			send: #'___setFunctionSignature___:spec:'
			to: aBuilder selfNode
			with: { aBuilder obj: name asString. spec }
			env: 0)].
	self ___emitIRModuleDefaultsOn___: aBuilder.
	decos := self applicableModuleDecorators.
	"The clear, or else the binding itself: the statement removes the marker
	that kept the name unbound until now (#2166, module >> ___bindModuleDef___:)."
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		send: ((decos notEmpty or: [self ___rebindsAnEarlierModuleBinding___])
			ifTrue: [#'removeDynamicInstVar:']
			ifFalse: [#'___bindModuleDef___:'])
		to: aBuilder selfNode
		with: { aBuilder obj: name asSymbol }
		env: 0).
	decos isEmpty ifTrue: [^ self].
	[:chain |
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			send: #'___storeDecoratedDef___:value:'
			to: aBuilder selfNode
			with: { aBuilder obj: name asSymbol. chain }
			env: 0)]
		value: (self ___emitIRModuleDecoratorChain___: decos index: 1 pre: preLeaf on: aBuilder)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedBlockOn___: aBuilder [
	"The closure block itself: ``[:___positional___ :___kwargs___ | | params
	locals | prologue. body]''.  Every parameter and body local is a block temp
	bound into the local table for the block's duration (withLocals:do:), so
	reads and stores inside resolve to the temps and shadow the enclosing
	locals; the prologue is the varargs form's own emitters over the two block
	arguments (cuts 40-43), with the defaults read from the wrapper temps and
	the **kwarg the closure form's plain alias.  functionBeingCompiled and the
	lexical scope stack are switched to this def for the window, as the text
	does around its body emit, so a def or genexp inside reads the right
	qualname prefix; genLeaf is cleared (a ``yield'' here belongs to this def's
	own wrapper, if any); nestedFunctionDo: makes ``return'' signal and gives
	the closure its own helper temps (the loop iterators, the unpack holder),
	as the text's per-block temps do -- a shared method temp would be
	clobbered when the closure runs inside the enclosing loop."

	| paramNames tempNames tempLeafNames savedFn savedDepth savedGen blk |
	paramNames := ((args posonlyargs ifNil: [#()]) , (args args ifNil: [#()]))
		collect: [:a | a name asString].
	"Two parallel lists: the PYTHON names the local table is keyed by, and the
	SMALLTALK names the block declares its temps under -- the same for every
	binding but one spelled like a pseudo-variable, which travels under the
	text's transport identifier (cut 74, ___irNestedOwnLeafNames___)."
	tempNames := (self ___irNestedOwnNames___ collect: [:n | n asSymbol]) asOrderedCollection.
	tempLeafNames := (self ___irNestedOwnLeafNames___ collect: [:n | n asSymbol]) asOrderedCollection.
	(args vararg isNil and: [(args kwonlyargs ifNil: [#()]) notEmpty])
		ifTrue: [tempNames add: #'___kg___'. tempLeafNames add: #'___kg___'].
	"The frame marker, for the same reason the METHOD carries one
	(PyMethodIRBuilder>>___emitPythonIdentityMarker___) and with the same cost:
	a temp the generator would drop unless it is stored.

	A NESTED DEF NEEDS ITS OWN.  Every runtime walk that looks for ``the
	innermost generated-Python frame'' stops at the first frame whose temp names
	include a marker (PyFrame>>___namesIncludeCodegenMarker___:), and the text
	path puts ``___curPos___'' in each nested def's body block, so the walk stops
	there.  The IR path's closure block carried nothing, so the walk ran PAST it
	to the enclosing method -- and ``eval(src, None)'' inside a nested def then
	evaluated against the ENCLOSING def's locals.  Measured on a def whose outer
	frame binds ``y'': CPython and the text raise NameError, the IR path answered
	8."
	tempNames add: #'___grailPython___'.
	tempLeafNames add: #'___grailPython___'.
	savedFn := CallAst functionBeingCompiled.
	savedGen := aBuilder genLeaf.
	savedDepth := CallAst ___pushScope___: self kind: #function name: name.
	[
		CallAst functionBeingCompiled: self.
		aBuilder genLeaf: nil.
		blk := aBuilder blockWithArgs: #(#'___positional___' #'___kwargs___') temps: tempLeafNames asArray
			do: [:argLeaves :tempLeaves |
				aBuilder nestedFunctionDo: [
					aBuilder withLocals: ((1 to: tempNames size) collect: [:i | (tempNames at: i) -> (tempLeaves at: i)]) do: [
						| posLeaf kwLeaf |
						posLeaf := argLeaves at: 1.
						kwLeaf := argLeaves at: 2.
						aBuilder atNode: self.
						"...stored, or the generator drops the declaration."
						aBuilder add: (aBuilder
							assign: (tempLeaves at: tempNames size)
							from: aBuilder trueLit).
						self ___emitIRArgCountChecksOn___: aBuilder pos: posLeaf kw: kwLeaf
							nPositional: paramNames size.
						self ___emitIRMissingPositionalCheckOn___: aBuilder pos: posLeaf kw: kwLeaf
							names: paramNames.
						self ___emitIRPositionalBindingOn___: aBuilder pos: posLeaf kw: kwLeaf
							names: paramNames.
						"A closure takes every parameter as a block argument; it has
						no receiver to contribute, whatever the enclosing build is
						doing (___irMethodMode___ is true for a nested def inside a
						class-body method too)."
						self ___emitIRVarargBindingOn___: aBuilder pos: posLeaf
							names: paramNames receiverFirst: false.
						self ___emitIRNestedKwargBindingOn___: aBuilder kw: kwLeaf.
						"Keyword-only parameters bind AFTER **kwargs, from the live
						cell the wrapper built and captured."
						(aBuilder leafFor: #'___kwdefaults___') ifNotNil: [:cellLeaf |
							self ___emitIRNestedKeywordOnlyBindingOn___: aBuilder
								kw: kwLeaf cell: cellLeaf].
						"EVERY body-local read in a closure carries the text's unbound
						guard, unconditionally -- which is what printSmalltalkOn:
						emits for every such read, with no flow analysis involved.

						NOT gated on ___irNestedFlowSafe___:, on purpose.  That walk
						answers SAFE for a closure whose body is ``if False: x = 0''
						then ``return x'', where CPython raises UnboundLocalError and
						a bare read answers nil -- a silently wrong VALUE.  The SAME
						body in a module-level def is correctly judged unsafe, so the
						discrepancy is in how the nested case is seeded; it is NOT
						explained here and is left as a separate question.  Guarding
						unconditionally makes this emit independent of it.  The guard
						costs one inlined ifNil: per read and can fire only on a
						genuinely unbound temp, since Python's None is an object and
						never Smalltalk nil.

						Scoped to this block: the enclosing def's guards stay in force
						inside it, and this closure's do not leak back out to
						statements emitted after the def."
						"``global x'' inside the closure (cut: nestedDef:global).
						The declaration has no runtime effect of its own -- both
						paths emit nothing for the statement -- but it decides where
						every read and store of x in this body goes, and the IR
						path's two halves disagreed about that until the leaf was
						taken away.  AssignAst's store branch asks only whether the
						builder has a leaf for the name; NameAst's read consults the
						declaration.  In a top-level def or a method that can never
						diverge, because the PARSER strips a declared global from
						the declaring scope's variables and no leaf exists.  A
						nested def compiles to a BLOCK, so the leaf that must not
						win is the ENCLOSING scope's and is still registered:
						measured on a def whose enclosing scope also binds ``tag'',
						the store went to the enclosing temp and the read to the
						module, so the nested def saw a stale global and the
						enclosing local was overwritten -- two wrong answers from
						one missing removal.
						Scoped to the body, and restored after: the enclosing def's
						own reads of the same name, emitted after the closure, must
						still find its temp."
						aBuilder withoutLocalsNamed: (body globalNames ifNil: [#()]) do: [
							aBuilder
								withGuardedLocals: self ___irNestedGuardedLocalNames___
								do: [self ___emitIRNestedBodyOn___: aBuilder]]]]]
	] ensure: [
		CallAst functionBeingCompiled: savedFn.
		CallAst ___restoreScopeDepth___: savedDepth.
		aBuilder genLeaf: savedGen].
	^ blk

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedBodyOn___: aBuilder [
	"The closure block's body statement: ``[ [ stmts ] value. None ] on:
	PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue]'' -- the text's
	#exception return mode, ReturnAst signalling inside (inNestedFunction) --
	or, for a generator / coroutine def, that same shape inside the lazy
	wrapper, ``<PythonGenerator> withBlock: [:___gen___ | ...] name:qualname:
	code:'', the block's value (not a return: the closure answers it)."

	| stmts emitBody handler gLeafOrNil |
	stmts := self ___reachableStatements___: body body.
	emitBody := [
		| bodyBlk |
		bodyBlk := aBuilder inBlockDo: [
			| inner |
			gLeafOrNil ifNotNil: [:g | self ___emitIRParameterCaptureOn___: aBuilder gen: g].
			inner := aBuilder inBlockDo: [
				stmts do: [:stmt | stmt ___emitIRStatementOn___: aBuilder]].
			aBuilder atNode: self.
			aBuilder add: (aBuilder send: #value to: inner with: { } env: 0).
			aBuilder add: (aBuilder globalNamed: #None)].
		handler := aBuilder blockWithArg: #'___ex___' do: [:exLeaf |
			aBuilder add: (aBuilder send: #returnValue to: (aBuilder var: exLeaf) with: { } env: 0)].
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			send: #on:do: to: bodyBlk
			with: { aBuilder globalNamed: #PythonReturn. handler } env: 0)].
	self ___wrapsBody___ ifFalse: [emitBody value. ^ self].
	[
		| qual genBlk codeThunk |
		qual := self ___qualifiedNameFor___: name.
		genBlk := aBuilder blockWithArg: #'___gen___' do: [:gLeaf |
			aBuilder genLeaf: gLeaf.
			gLeafOrNil := gLeaf.
			emitBody value].
		codeThunk := aBuilder inBlockDo: [
			aBuilder add: (self ___emitIRPyCodeExprOn___: aBuilder qualname: qual)].
		aBuilder atNode: self.
		aBuilder add: (aBuilder
			send: #withBlock:name:qualname:nestedCode:
			to: (aBuilder globalNamed: self ___lazyWrapperClass___ asSymbol)
			with: { genBlk. aBuilder obj: self ___pythonName___. aBuilder obj: qual asString. codeThunk }
			env: 1)
	] ensure: [aBuilder genLeaf: nil].
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedDecoratorsOn___: aBuilder read: readBlock store: storeBlock [
	"printSmalltalkOn:'s decorator tail for a function-local def.  One
	decorator: ``name := deco value: { name } value: nil''.  A chain: the
	ordered one-statement form (emitOrderedLocalDecoratorsOn:) --
	``name := [:___grailDecoFns___ | ((fns at: 1) value: { ((fns at: 2)
	value: { name } value: nil) } value: nil)] value: { d1. d2 }'' -- every
	decorator expression evaluated in source order before any is applied.

	readBlock answers a read of the binding and storeBlock the statement
	storing its argument there: the enclosing temp for a local def, the module
	instance's slot for ``global g; @deco def g()'' -- the text's
	``dynamicInstVarAt:put:'' / ``dynamicInstVarAt:ifAbsent:'' pair, which
	re-stores the binding after each step exactly as the leaf form does."

	| applicable |
	applicable := (decorator_list ifNil: [#()]) reject: [:deco |
		self ___decoratorRealisedByReclass___: deco].
	applicable isEmpty ifTrue: [^ self].
	"Each decorator is made and called at its OWN node (#1406), as CPython
	reports it; the def's node was used for all of them."
	applicable size = 1 ifTrue: [
		| dv |
		aBuilder atNode: ((self ___decoratorNodeFor___: applicable index: 1) ifNil: [self]).
		dv := self ___emitIRDecoratorValue___: applicable first on: aBuilder.
		aBuilder add: (storeBlock value: (aBuilder
			send: #'value:value:' to: dv
			with: { aBuilder arrayOf: { readBlock value }. aBuilder nilLit } env: 1)).
		^ self].
	[
		| blk vals |
		blk := aBuilder blockWithArg: #'___grailDecoFns___' do: [:fl |
			aBuilder add: (self ___emitIRDecoratorApply___: 1 count: applicable size
				fns: fl base: readBlock on: aBuilder applicable: applicable)].
		vals := (1 to: applicable size) collect: [:i |
			aBuilder atNode: ((self ___decoratorNodeFor___: applicable index: i) ifNil: [self]).
			self ___emitIRDecoratorValue___: (applicable at: i) on: aBuilder].
		aBuilder atNode: self.
		aBuilder add: (storeBlock value: (aBuilder
			send: #'value:' to: blk with: { aBuilder arrayOf: vals asArray } env: 0))
	] value.
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedFunctionValueOn___: aBuilder [
	"The function object a nested def evaluates to: the closure block (inside
	the def-time defaults wrapper when there are defaults), shallowCopy'd so
	every execution of the def yields a distinct object, then the text's
	cascade of def-site stamps -- name (+ docstring), module, qualname, code,
	signature spec, closure cells.  Each stamp answers the receiver, so the
	cascade's value is the copied block."

	| hasDefaults hasKwonly inner fn specs doc qual freeNames |
	hasDefaults := args defaults notNil and: [args defaults notEmpty].
	"KEYWORD-ONLY PARAMETERS NEED THE WRAPPER TOO, and for a different reason
	than defaults do.  The closure form reads each keyword-only default from a
	LIVE one-slot cell (``___kwdefaults___'') rather than from an inlined
	expression, because ``func.__kwdefaults__ = {...}'' must change what the
	NEXT call binds -- and ``del f.__kwdefaults__['k']'' must make a defaulted
	parameter required again.  The cell is built once per def evaluation, in the
	wrapper, and stamped onto the function object (``___pyKwDefaults___:'')
	INSIDE it, so the closure captures the same cell the attribute writes.
	``def f(*, q)'' with no defaults at all still needs the wrapper: the cell is
	then ``{ nil }'', which is what makes every keyword-only name required."
	hasKwonly := args kwonlyargs notNil and: [args kwonlyargs notEmpty].
	aBuilder atNode: self.
	(hasDefaults or: [hasKwonly])
		ifTrue: [
			| positionals numDefaults first names outer |
			positionals := (args posonlyargs ifNil: [#()]) , (args args ifNil: [#()]).
			numDefaults := hasDefaults ifTrue: [args defaults size] ifFalse: [0].
			first := positionals size - numDefaults + 1.
			names := (1 to: numDefaults) collect: [:i |
				('___default_' , (positionals at: first + i - 1) name asString , '___') asSymbol].
			hasKwonly ifTrue: [names := names asArray copyWith: #'___kwdefaults___'].
			outer := aBuilder blockWithTemps: names do: [:leaves |
				aBuilder withLocals: ((1 to: names size) collect: [:i | (names at: i) -> (leaves at: i)]) do: [
					1 to: numDefaults do: [:i |
						| v |
						v := (args defaults at: i) ___emitIRValueOn___: aBuilder.
						aBuilder atNode: self.
						aBuilder add: (aBuilder assign: (leaves at: i) from: v)].
					hasKwonly ifTrue: [
						self ___emitIRKwDefaultsCellOn___: aBuilder into: (leaves at: names size)].
					"WITH KEYWORD-ONLY PARAMETERS THE shallowCopy MOVES INSIDE, because
					the cell has to be stamped on the copy the wrapper answers and the
					cell name is only in scope here:
					    ([:pos :kw | ...]) shallowCopy ___pyKwDefaults___: ___kwdefaults___
					There is then NO second shallowCopy outside -- the wrapper's value
					IS the function object the def-site cascade stamps."
					aBuilder add: (hasKwonly
						ifTrue: [
							| blk |
							blk := self ___emitIRNestedBlockOn___: aBuilder.
							aBuilder atNode: self.
							aBuilder
								send: #'___pyKwDefaults___:'
								to: (aBuilder send: #shallowCopy to: blk with: { } env: 0)
								with: { aBuilder var: (leaves at: names size) }
								env: 0]
						ifFalse: [self ___emitIRNestedBlockOn___: aBuilder])]].
			aBuilder atNode: self.
			inner := aBuilder send: #value to: outer with: { } env: 0]
		ifFalse: [inner := self ___emitIRNestedBlockOn___: aBuilder].
	aBuilder atNode: self.
	fn := hasKwonly
		ifTrue: [inner]
		ifFalse: [aBuilder send: #shallowCopy to: inner with: { } env: 0].
	specs := OrderedCollection new.
	doc := self ___docString___.
	"The name stamp is ONE keyword send with the optional annotate: and doc:
	parts -- ``___pyNamed___:'' / ``:annotate:'' / ``:doc:'' / ``:annotate:doc:''
	-- as printSmalltalkOn: emits it."
	[
		| sel argsList |
		sel := '___pyNamed___:'.
		argsList := OrderedCollection with: (aBuilder obj: self ___pythonName___).
		self hasAnnotations ifTrue: [
			sel := sel , 'annotate:'.
			argsList add: (self ___emitIRAnnotateBlockOn___: aBuilder)].
		doc isNil ifFalse: [
			sel := sel , 'doc:'.
			argsList add: (aBuilder obj: doc)].
		specs add: { sel asSymbol. argsList asArray. 0 }
	] value.
	"A COPY per closure (P4.6b): ``asString'' answers the same object for every
	closure when the load's module name is a String, which the literal frame then
	shares, and a new one each when it is a Unicode string.  A rebuild by id
	(always a String) and a load by a Smalltalk-literal name (Unicode7) then
	generated methods differing by literal slots; one copy each makes them
	identical, whatever the caller's name class."
	self ___definingModuleName___ ifNotNil: [:modName |
		specs add: { #'___pyModuleNamed___:'. { aBuilder obj: modName asString copy }. 0 }].
	self ___emitIRDoitGlobalsStampOn___: aBuilder into: specs.
	qual := self ___qualifiedNameFor___: name.
	qual = name asString ifFalse: [
		specs add: { #'___pyQualname___:'. { aBuilder obj: qual asString }. 0 }].
	"PEP 695 type parameters, as printSmalltalkOn: cascades them: the NAMES
	only, as an env-0 Array of Strings.  A closure is the one def shape that
	can carry them -- ``___pyTypeParams___:'' is an ExecBlock method -- which is
	why a top-level def and a method emit nothing for them here: theirs ride
	the class-side ___methodTypeParamsTable___ instead."
	(type_params notNil and: [type_params notEmpty]) ifTrue: [
		specs add: { #'___pyTypeParams___:'.
			{ aBuilder arrayOf: ((type_params collect: [:n | aBuilder obj: n asString])
				asArray) }. 0 }].
	specs add: { #'___pyCode___:'. { self ___emitIRNestedPyCodeOn___: aBuilder }. 0 }.
	self hasSignatureSpec ifTrue: [
		specs add: { #'___pySig___:'. { self ___emitIRSignatureSpecOn___: aBuilder }. 0 }].
	freeNames := CallAst ___freeVariableNamesFor___: self.
	freeNames isEmpty ifFalse: [
		specs add: { #'___pyClosure___:'. { self ___emitIRClosureCellsOn___: aBuilder names: freeNames }. 0 }].
	aBuilder atNode: self.
	^ aBuilder cascade: fn specs: specs

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedKeywordOnlyBindingOn___: aBuilder kw: kwLeaf cell: cellLeaf [
	"emitKeywordOnlyBindingOn: -- the CLOSURE form's keyword-only binding.

	    TypeError ___checkMissingKeywordOnly___: ___kwargs___
	        defaults: (___kwdefaults___ @env0:at: 1) names: #( 'k' 'j' )
	        qualifiedName: 'outer.<locals>.inner'.
	    k := ___kwargs___ ifNil: [<cell lookup>]
	        ifNotNil: [___kwargs___ @env0:at: 'k' ifAbsent: [<cell lookup>]].

	TWO DIFFERENCES FROM THE METHOD FORM (___emitIRKeywordOnlyBindingOn___:kw:),
	both because this form reads a LIVE cell rather than a def-time memo:

	  * ``defaults:'' is the cell's contents, not nil; and
	  * ``names:'' is EVERY keyword-only name, not just the ones declared
	    without a default -- ``del f.__kwdefaults__['k']'' makes a defaulted
	    parameter required, and CPython reports that here."

	| kwonly |
	kwonly := args kwonlyargs ifNil: [#()].
	kwonly isEmpty ifTrue: [^ self].
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		send: #'___checkMissingKeywordOnly___:defaults:names:qualifiedName:'
		to: (aBuilder globalNamed: #TypeError)
		with: {
			aBuilder var: kwLeaf.
			aBuilder send: #at: to: (aBuilder var: cellLeaf)
				with: { aBuilder obj: 1 } env: 0.
			aBuilder obj: self ___allKeywordOnlyNames___ asArray.
			aBuilder obj: (self ___qualifiedNameFor___: name) }).
	kwonly do: [:each |
		| pname |
		pname := each name asString.
		aBuilder add: (aBuilder
			assign: (aBuilder leafFor: pname asSymbol)
			from: (aBuilder
				ifNilValue: (aBuilder var: kwLeaf)
				then: [aBuilder add: (self ___emitIRKwDefaultLookupOn___: aBuilder
					name: pname cell: cellLeaf)]
				else: [aBuilder add: (aBuilder
					send: #at:ifAbsent:
					to: (aBuilder var: kwLeaf)
					with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname).
						aBuilder inBlockDo: [aBuilder add: (self ___emitIRKwDefaultLookupOn___: aBuilder
							name: pname cell: cellLeaf)] }
					env: 0)]))]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedKwargBindingOn___: aBuilder kw: kwLeaf [
	"The closure form's **kwarg (printSmalltalkOn:'s kwarg branch), in its two
	shapes.

	WITHOUT keyword-only or regular named parameters, the plain alias -- no
	copy, nothing removed:

	    kw := ___kwargs___ ifNil: [(PyDict perform: #new env: 0)].

	WITH them, a COPY with each such name dropped, so those bind to their own
	parameters instead of arriving in **kwargs as well:

	    kw := (___kwargs___ ifNil: [(PyDict perform: #new env: 0)]) @env0:copy.
	    kw @env0:removeKey: 'k' ifAbsent: [].

	Regular named params are dropped as well as keyword-only ones -- see the
	text twin's comment for the bug that omission was.  Positional-only names
	stay.  The copy is what keeps the CALLER's dict unmutated, and it is why
	this is not simply the method form with a different receiver."

	| leaf base dropped |
	args kwarg isNil ifTrue: [^ self].
	dropped := (args kwonlyargs ifNil: [#()]) , args args.
	leaf := aBuilder leafFor: args kwarg name asString asSymbol.
	base := aBuilder ifNilValue: (aBuilder var: kwLeaf) then: [
		aBuilder add: (aBuilder send: #new to: (aBuilder globalNamed: #PyDict) with: { } env: 0)].
	dropped isEmpty ifTrue: [^ aBuilder add: (aBuilder assign: leaf from: base)].
	aBuilder add: (aBuilder assign: leaf
		from: (aBuilder send: #copy to: base with: { } env: 0)).
	dropped do: [:each |
		aBuilder add: (aBuilder send: #removeKey:ifAbsent: to: (aBuilder var: leaf)
			with: { aBuilder obj: each pythonName. aBuilder inBlockDo: [] } env: 0)]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRNestedPyCodeOn___: aBuilder [
	"The def-site ``___pyCode___:'' argument of the closure form: ``((PyCode
	name:qualname:filename:firstlineno:argcount:posonlyargcount:kwonlyargcount:)
	___setFlags___: n) [___setFreevars___: #(...)]'' -- printSmalltalkOn:'s
	cascade.  The setters after the constructor are
	___emitIRCodeExtrasOn___:code:, shared with the generator code thunk.

	co_qualname is the def's qualified name, the same string as the
	``___pyQualname___:'' stamp beside it (``f.<locals>.g''): it was the bare
	name, so ``g.__code__.co_qualname'' and a nested generator's
	``gi_code.co_qualname'' read 'g' (#2329)."

	| poCount regCount kwoCount code |
	poCount := (args posonlyargs ifNil: [#()]) size.
	regCount := (args args ifNil: [#()]) size.
	kwoCount := (args kwonlyargs ifNil: [#()]) size.
	code := aBuilder
		send: #'name:qualname:filename:firstlineno:argcount:posonlyargcount:kwonlyargcount:'
		to: (aBuilder globalNamed: #PyCode)
		with: {
			aBuilder obj: self ___pythonName___.
			aBuilder obj: (self ___qualifiedNameFor___: name) asString.
			aBuilder obj: self ___irFileName___ asString.
			aBuilder obj: self beginLine.
			aBuilder obj: poCount + regCount.
			aBuilder obj: poCount.
			aBuilder obj: kwoCount }
		env: 0.
	^ self ___emitIRCodeExtrasOn___: aBuilder code: code

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRParameterCaptureOn___: aBuilder gen: aGenLeaf [
	"The IR twin of ___printParameterCaptureOn___:, emitted first inside the
	lazy wrapper's block: ``___gen___ ifNil: [{ p1 . p2 . ... } yourself]''."

	| loads |
	loads := self ___parameterLoadNodes___.
	loads isEmpty ifTrue: [^ self].
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		ifNilValue: (aBuilder var: aGenLeaf)
		then: [aBuilder add: (aBuilder
			send: #yourself
			to: (aBuilder arrayOf:
				(loads collect: [:each | each ___emitIRValueOn___: aBuilder]))
			with: { }
			env: 0)])

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRPositionalBindingOn___: aBuilder pos: posLeaf kw: kwLeaf names: paramNames [
	"printPositionalUnpackingOn:...'s per-parameter binding, one assignment per
	positional parameter in declaration order:

	    p := ((positional size) >= i) ifTrue: [positional at: i]
	        ifFalse: [(kwargs isNil not and: [kwargs includesKey: 'p'])
	            ifTrue: [kwargs at: 'p']
	            ifFalse: [<the default memo, or the missing-argument TypeError>]]

	A POSITIONAL-ONLY parameter has no kwargs gate (PEP 570: a keyword of its
	name belongs to **kwargs), so its ifFalse: arm is the default / raise alone.

	The default is the text's ``(self ___moduleDefaultAt: #'___default_f__p___'
	compute: [expr])'' -- evaluated once per module and shared across calls, so
	a mutable default behaves as CPython's def-time value.  The missing branch
	is unreachable after the pre-pass check but compiles to the same single-name
	raise the text keeps."

	| numDefaults firstWithDefault posonlyNames |
	numDefaults := (args defaults ifNil: [#()]) size.
	firstWithDefault := paramNames size - numDefaults + 1.
	posonlyNames := (args posonlyargs ifNil: [#()]) collect: [:a | a name asString].
	paramNames doWithIndex: [:pname :i |
		| posGate fallback |
		fallback := [i >= firstWithDefault
			ifTrue: [self ___irDefTimeDefault___: pname
				node: (args defaults at: i - firstWithDefault + 1) on: aBuilder]
			ifFalse: [self ___irSingleMissingArgument___: pname
				kind: 'positional' on: aBuilder]].
		posGate := aBuilder
			ifValue: (aBuilder send: #>= to: (self ___irPosSize___: posLeaf on: aBuilder)
				with: { aBuilder obj: i } env: 0)
			then: [aBuilder add: (aBuilder send: #at: to: (aBuilder var: posLeaf)
				with: { aBuilder obj: i } env: 0)]
			else: [
				| kwCond |
				(posonlyNames includes: pname) ifTrue: [aBuilder add: fallback value] ifFalse: [
				kwCond := aBuilder
					andValue: (aBuilder send: #not
						to: (aBuilder send: #isNil to: (aBuilder var: kwLeaf) with: { } env: 0)
						with: { } env: 0)
					then: [aBuilder add: (aBuilder send: #includesKey: to: (aBuilder var: kwLeaf)
						with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname) } env: 0)].
				aBuilder add: (aBuilder
					ifValue: kwCond
					then: [aBuilder add: (aBuilder send: #at: to: (aBuilder var: kwLeaf)
						with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname) } env: 0)]
					else: [aBuilder add: fallback value])]].
		aBuilder add: (aBuilder assign: (aBuilder leafFor: pname asSymbol) from: posGate)]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRPreEvaluatedDecoratedOn___: aBuilder leaf: leaf [
	"___emitIRPreEvaluatedDecoratedStatementOn___:'s emit, binding leaf: the
	def's own local, or (plan P3.7) the value-block temp a class-body ``if'',
	loop, ``try'' or ``with'' builds the def into
	(ClassBuildIREmitter >> ___valueDef___:)."

	^ self ___emitIRPreEvaluatedDecoratedOn___: aBuilder
		read: [aBuilder var: leaf]
		store: [:v | aBuilder assign: leaf from: v]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRPreEvaluatedDecoratedOn___: aBuilder read: readBlock store: storeBlock [
	"___emitIRPreEvaluatedDecoratedStatementOn___:'s emit, over the binding
	readBlock answers a read of and storeBlock: a store into: a local's leaf
	(___emitIRPreEvaluatedDecoratedOn___:leaf:), or the module slot of a def
	that binds a module name (___emitIRStatementOn___:)."

	| applicable blk vals |
	applicable := self ___applicableLocalDecorators___.
	aBuilder atNode: self.
	blk := aBuilder blockWithArg: #'___grailPreDeco___' do: [:fl |
		| fn |
		fn := self ___emitIRNestedFunctionValueOn___: aBuilder.
		aBuilder atNode: self.
		aBuilder add: (storeBlock value: fn).
		aBuilder add: (storeBlock value: (self ___emitIRDecoratorApply___: 1
			count: applicable size fns: fl base: readBlock on: aBuilder
			applicable: applicable))].
	vals := (1 to: applicable size) collect: [:i |
		aBuilder atNode: ((self ___decoratorNodeFor___: applicable index: i) ifNil: [self]).
		self ___emitIRDecoratorValue___: (applicable at: i) on: aBuilder].
	aBuilder atNode: self.
	aBuilder add: (aBuilder
		send: #'value:' to: blk with: { aBuilder arrayOf: vals asArray } env: 0).
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRPreEvaluatedDecoratedStatementOn___: aBuilder [
	"___printWithPreEvaluatedDecoratorsOn___:'s shape, for a nested def whose
	decorator READS THE DEF'S OWN NAME (``@g.register def g'', ``@lambda f:
	null(f) def f'' in test_grammar test_funcdef): every decorator expression
	is evaluated FIRST, into the argument of a one-argument block, and only
	then is the function made, bound and decorated --

	    [:___grailPreDeco___ |
	        g := <the function>.
	        g := ((___grailPreDeco___ at: 1) value: { g } value: nil) ...
	    ] value: { <decorator 1>. ... }

	so ``g.register'' reads the binding as it stood before the def (an unbound
	local raises, as CPython's UnboundLocalError) rather than the new plain
	function.  The application chain is ___emitIRDecoratorApply___:'s, over the
	block argument instead of an array built after the bind."

	^ self ___emitIRPreEvaluatedDecoratedOn___: aBuilder
		leaf: (aBuilder leafFor: self ___mangledName___ asSymbol)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRPyCodeExprOn___: aBuilder qualname: aQualname [
	"emitPyCodeExprOn:qualname: as an IR value node -- the PyCode a
	generator / coroutine answers for gi_code / cr_code, field for field the
	text's: name, qualname, the module's real path (___irFileName___, the same
	answer emitSourceFilenameLiteralOn: spells), the def's line, the three
	parameter counts, then ___setFlags___: (___coFlags___) and, when the def
	has free variables, ___setFreevars___:, and then co_consts and the body
	text -- all four through ___emitIRCodeExtrasOn___:code:, the one mirror
	of the text's emitCodeExtrasOn:."

	| poCount regCount kwoCount code |
	poCount := args isNil ifTrue: [0] ifFalse: [(args posonlyargs ifNil: [#()]) size].
	regCount := args isNil ifTrue: [0] ifFalse: [(args args ifNil: [#()]) size].
	kwoCount := args isNil ifTrue: [0] ifFalse: [(args kwonlyargs ifNil: [#()]) size].
	code := aBuilder
		send: #'name:qualname:filename:firstlineno:argcount:posonlyargcount:kwonlyargcount:'
		to: (aBuilder globalNamed: #PyCode)
		with: {
			aBuilder obj: self ___pythonName___.
			aBuilder obj: aQualname asString.
			aBuilder obj: self ___irFileName___ asString.
			aBuilder obj: self beginLine.
			aBuilder obj: poCount + regCount.
			aBuilder obj: poCount.
			aBuilder obj: kwoCount }
		env: 0.
	^ self ___emitIRCodeExtrasOn___: aBuilder code: code

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRReceiverRefusalOn___: aBuilder pos: posLeaf kw: kwLeaf [
	"___printReceiverRefusalOn___:positional:kw:, as IR.  posLeaf and kwLeaf
	are nil for the unary form."

	aBuilder add: (aBuilder
		send: #'___refuseReceiver___:positional:kw:kwonly:qualifiedName:'
		to: (aBuilder globalNamed: #UnboundMethod)
		with: {
			aBuilder selfNode.
			posLeaf isNil ifTrue: [aBuilder nilLit] ifFalse: [aBuilder var: posLeaf].
			kwLeaf isNil ifTrue: [aBuilder nilLit] ifFalse: [aBuilder var: kwLeaf].
			aBuilder obj: self ___kwonlyParamNameStrings___.
			aBuilder obj: (self ___qualifiedNameFor___: name) }
		env: 0)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRSelfTransportOn___: aBuilder name: selfName [
	"``<transport> := self.'' -- generateMethodSourceOn:'s selfRebound prologue
	line, and the temp it assigns into.

	The temp carries the text's transport identifier: ``_self'' for the
	pseudo-variable ``self'', which cannot be declared as a temp, and the
	parameter's OWN name otherwise (jinja2's ``Context.call(__self, ...)''
	rebinds ``__self'').  Registered under the PYTHON name so every read and
	store in the body resolves to it through leafFor:, which is cut 70's rule
	one level up."

	aBuilder tempNamed: selfName asSymbol
		leafName: (self ___irLeafNameFor___: selfName asString).
	aBuilder add: (aBuilder
		assign: (aBuilder leafFor: selfName asSymbol)
		from: aBuilder selfNode)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRSignatureSpecOn___: aBuilder [
	"emitSignatureSpecOn:skipReceiver: false as fresh brace arrays: one
	``{ name. kind [. default-source-text] }'' per parameter in declaration
	order, kinds 0-4 as inspect._KINDS, the default as SOURCE TEXT
	(___defaultSourceString___) and absent for a parameter without one."

	| posonly regular allPos defaults firstDefaulted entries entry |
	posonly := args posonlyargs ifNil: [#()].
	regular := args args ifNil: [#()].
	allPos := posonly , regular.
	defaults := args defaults ifNil: [#()].
	firstDefaulted := allPos size - defaults size + 1.
	entries := OrderedCollection new.
	entry := [:anArg :kind :def |
		| parts |
		parts := OrderedCollection with: (aBuilder obj: anArg pythonName) with: (aBuilder obj: kind).
		(def isNil or: [def isNone]) ifFalse: [parts add: (aBuilder obj: def ___defaultSourceString___)].
		aBuilder arrayOf: parts asArray].
	allPos doWithIndex: [:a :i |
		entries add: (entry value: a
			value: (i <= posonly size ifTrue: [0] ifFalse: [1])
			value: (i >= firstDefaulted ifTrue: [defaults at: i - firstDefaulted + 1] ifFalse: [nil]))].
	args vararg ifNotNil: [:v | entries add: (entry value: v value: 2 value: nil)].
	(args kwonlyargs ifNil: [#()]) doWithIndex: [:k :i |
		entries add: (entry value: k value: 3
			value: ((args kw_defaults ifNil: [#()]) at: i ifAbsent: [nil]))].
	args kwarg ifNotNil: [:k | entries add: (entry value: k value: 4 value: nil)].
	^ aBuilder arrayOf: entries asArray

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRSmalltalkForwarderOn___: aBuilder [
	"generateSmalltalkForwarderSourceOn:argCount:'s body as IR:

	    ___stResult___ := self perform: #'<target>' env: 0 withArguments: { a. b }.
	    ^ ___stResult___ == nil ifTrue: [None] ifFalse: [___stResult___]

	the result's nil test spelled as the builder's inlined ``ifNil:'', which
	answers the same object in both arms.  The target selector and the
	argument count are the text generator's own (smalltalkForwarderTargetSelector:,
	the forwarded parameters), so the two cannot disagree about what is sent."

	| argLeaves sent |
	argLeaves := self ___irBuildParamNames___ collect: [:p |
		aBuilder var: (aBuilder leafFor: p asSymbol)].
	aBuilder atNode: self.
	sent := aBuilder
		send: #'perform:env:withArguments:'
		to: aBuilder selfNode
		with: {
			aBuilder obj: (self smalltalkForwarderTargetSelector: argLeaves size) asSymbol.
			aBuilder obj: 0.
			aBuilder arrayOf: argLeaves asArray }
		env: 0.
	aBuilder add: (aBuilder return: (aBuilder ifNilValue: sent
		then: [aBuilder add: (aBuilder globalNamed: #None)]))

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRStatementOn___: aBuilder [
	"A nested def as a statement (cut 64): bind the closure to the enclosing
	local of its name, then apply the decorators as the text does --
	``<name> := <deco> value: { <name> } value: nil'' each, nearest first, or
	the one-statement ordered form for a chain."

	| leaf fn moduleRead moduleStore |
	"A def a class-body loop, ``try'' or ``with'' binds (plan P3.7): built as
	the class-body ``if'' builds one, and stored on the class."
	self ___inClassBodyRuntimeScope___
		ifTrue: [^ self ___emitIRClassBodyRuntimeDefOn___: aBuilder].
	"A TOP-LEVEL def, as a statement of the module body's IR helper (plan
	P4.3a): its function is the module class's method, and the statement
	records the rest -- printSmalltalkOn:'s module-level branch."
	(CallAst moduleClassBeingCompiled notNil and: [self isModuleLevelDef])
		ifTrue: [^ self ___emitIRModuleDefStatementOn___: aBuilder].
	"``global f; def f(): ...'' binds the MODULE, not an enclosing temp: there
	is no leaf to assign, because the parser declared the name in the module
	body's variables rather than this scope's.  The text's store, send for send
	-- and the receiver is the shared one, so a def and an assignment to the
	same global cannot reach different objects.  A decorated one reads the slot
	back between steps, as emitOrderedLocalDecoratorsOn: does for this shape.
	The read goes to the same module receiver as the store -- the text reads
	``self'', which is the module only for a module-level enclosing def."
	moduleStore := [:v |
		aBuilder
			send: #dynamicInstVarAt:put:
			to: (self ___emitIRModuleReceiverOn___: aBuilder)
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: self ___mangledName___). v }
			env: 0].
	moduleRead := [aBuilder
		send: #dynamicInstVarAt:ifAbsent:
		to: (self ___emitIRModuleReceiverOn___: aBuilder)
		with: { aBuilder obj: (NameAst ___bindingKeyFor___: self ___mangledName___).
			aBuilder inBlockDo: [aBuilder add: aBuilder nilLit] }
		env: 0].
	"A def whose decorators must be evaluated before the def exists -- one
	reads the def's own name, a default is an expression, or the def binds a
	module name (___needsPreEvaluatedDecorators___): the text's pre-evaluated
	wrapper, binding the def's local or the module slot
	(nestedDef:decoratorReadsOwnName and nestedDef:moduleScopeTargetDecorated
	are retired)."
	self ___needsPreEvaluatedDecorators___ ifTrue: [
		^ self isModuleScopeNestedDefTarget
			ifTrue: [self ___emitIRPreEvaluatedDecoratedOn___: aBuilder
				read: moduleRead store: moduleStore]
			ifFalse: [self ___emitIRPreEvaluatedDecoratedStatementOn___: aBuilder]].
	fn := self ___emitIRNestedFunctionValueOn___: aBuilder.
	self isModuleScopeNestedDefTarget ifTrue: [
		aBuilder atNode: self.
		aBuilder add: (moduleStore value: fn).
		self ___emitIRNestedDecoratorsOn___: aBuilder read: moduleRead store: moduleStore.
		^ self].
	"``nonlocal f; def f(): ...'' in a method of a function-local class: f is
	no temp of this method.  The function and its decorators are bound in a
	temp of the def's own, and the result is written to the enclosing
	function's f through the class's setter cell (#2332), once -- as the text
	does (___printClassCellBoundDefOn___:).  After the module route, which a
	``global f'' takes."
	(self ___nameStoreRoutesToClassCell___: self ___mangledName___ asSymbol) ifTrue: [
		| sym |
		sym := ('___irCellDef_' , self ___mangledName___ , '___') asSymbol.
		leaf := (aBuilder leafFor: sym) ifNil: [aBuilder tempNamed: sym].
		aBuilder atNode: self.
		aBuilder add: (aBuilder assign: leaf from: fn).
		self ___emitIRNestedDecoratorsOn___: aBuilder
			read: [aBuilder var: leaf]
			store: [:v | aBuilder assign: leaf from: v].
		aBuilder atNode: self.
		aBuilder add: (self ___emitIRClassCellStoreOf___: self ___mangledName___
			from: (aBuilder var: leaf) on: aBuilder).
		aBuilder add: (aBuilder assign: leaf from: aBuilder nilLit).
		^ self].
	leaf := aBuilder leafFor: self ___mangledName___ asSymbol.
	aBuilder atNode: self.
	aBuilder add: (aBuilder assign: leaf from: fn).
	self ___emitIRNestedDecoratorsOn___: aBuilder
		read: [aBuilder var: leaf]
		store: [:v | aBuilder assign: leaf from: v].
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRTooManyWithKeywordOnlyOn___: aBuilder pos: posLeaf kw: kwLeaf prefix: prefix given: given [
	"printArgCountChecksOn:'s too-many-positional body when the def declares
	keyword-only parameters (and no *vararg): CPython's too_many_positional()
	appends ``(and N keyword-only arguments)'' when the call also bound some, so
	the count is made at runtime over the kw dict's keys that name one, and the
	plain message is the fall-through:

	    | ___kg___ | ___kg___ := 0.
	    (kwargs isNil) ifFalse: [{ 'k'. 'j' } do: [:___n___ | kwargs keysDo: [:___k___ |
	        (___k___ asString) = ___n___ ifTrue: [___kg___ := ___kg___ + 1]]]].
	    ___kg___ > 0 ifTrue: [TypeError ___signal___: (prefix , positional size printString
	        , ' positional argument' , (positional size > 1 ifTrue: ['s'] ifFalse: [''])
	        , ' (and ' , ___kg___ printString , ' keyword-only argument'
	        , (___kg___ > 1 ifTrue: ['s'] ifFalse: ['']) , ') were given')].
	    TypeError ___signal___: (prefix , positional size printString
	        , (positional size > 1 ifTrue: [' were given'] ifFalse: [' was given']))

	Emitted inside the caller's ``ifTrue:'' block; ``___kg___'' is the text's
	inlined-block temp, declared as a method temp by the prologue.  ``given''
	is a block answering a fresh node for the positional count the message
	reports -- the receiver included for a method (#1472)."

	| kg plural |
	kg := aBuilder leafFor: #'___kg___'.
	plural := [:countNode |
		aBuilder ifValue: (aBuilder send: #> to: countNode with: { aBuilder obj: 1 } env: 0)
			then: [aBuilder add: (aBuilder obj: 's')]
			else: [aBuilder add: (aBuilder obj: '')]].
	aBuilder add: (aBuilder assign: kg from: (aBuilder obj: 0)).
	aBuilder unless: (aBuilder send: #isNil to: (aBuilder var: kwLeaf) with: { } env: 0) then: [
		| outer |
		outer := aBuilder blockWithArg: #'___n___' do: [:nLeaf |
			| inner |
			inner := aBuilder blockWithArg: #'___k___' do: [:kLeaf |
				aBuilder
					if: (aBuilder send: #=
						to: (aBuilder send: #asString to: (aBuilder var: kLeaf) with: { } env: 0)
						with: { aBuilder var: nLeaf } env: 0)
					then: [aBuilder add: (aBuilder assign: kg
						from: (aBuilder send: #+ to: (aBuilder var: kg) with: { aBuilder obj: 1 } env: 0))]].
			aBuilder add: (aBuilder send: #keysDo: to: (aBuilder var: kwLeaf) with: { inner } env: 0)].
		aBuilder add: (aBuilder send: #do:
			to: (aBuilder arrayOf: (args kwonlyargs collect: [:a | aBuilder obj: a pythonName]))
			with: { outer } env: 0)].
	aBuilder if: (aBuilder send: #> to: (aBuilder var: kg) with: { aBuilder obj: 0 } env: 0) then: [
		aBuilder add: (self ___irSignalTypeError___: (self ___irConcat___: {
				aBuilder obj: prefix.
				aBuilder send: #printString to: given value with: { } env: 0.
				aBuilder obj: ' positional argument'.
				plural value: given value.
				aBuilder obj: ' (and '.
				aBuilder send: #printString to: (aBuilder var: kg) with: { } env: 0.
				aBuilder obj: ' keyword-only argument'.
				plural value: (aBuilder var: kg).
				aBuilder obj: ') were given' } on: aBuilder)
			on: aBuilder)].
	aBuilder add: (self ___irSignalTypeError___: (self ___irConcat___: {
			aBuilder obj: prefix.
			aBuilder send: #printString to: given value with: { } env: 0.
			aBuilder ifValue: (aBuilder send: #> to: given value
					with: { aBuilder obj: 1 } env: 0)
				then: [aBuilder add: (aBuilder obj: ' were given')]
				else: [aBuilder add: (aBuilder obj: ' was given')] } on: aBuilder)
		on: aBuilder)

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRVarargBindingOn___: aBuilder pos: posLeaf names: paramNames receiverFirst: receiverFirst [
	"``args := tuple perform: #withAll: env: 0 withArguments: { positional
	copyFrom: n + 1 to: positional size }'' -- the *vararg bound to the tail of
	the positional Array as a tuple (TupleAst's env-0 withAll: shape).  Absent
	without a *vararg.

	NO DECLARED PARAMETER AT ALL takes the text's other branch, and the
	difference is not cosmetic: this generator strips the first declared
	parameter and carries it as the Smalltalk receiver, so with nothing
	declared there was nothing to strip and the receiver would simply be
	DROPPED.  CPython binds it as args[0] -- ``def m(*args)'' called as
	``c.m(1)'' sees ``(c, 1)'' and ``c.m()'' sees ``(c,)'' -- so the receiver is
	prepended:

	    args := tuple perform: #withAll: env: 0 withArguments: {
	        (Array @env0:with: self) @env0:, (positional copyFrom: 1 to: size) }

	Correct on the class side too, which shares this shape: a ``@classmethod
	def m(*args)'' gets the class as args[0] and there the Smalltalk receiver IS
	the class.  A @staticmethod never reaches here -- it has no receiver to
	contribute, and ___irStripsReceiver___ is false for it.

	``Cls.m(1, 2)'' has no receiver at all: UnboundMethod runs it against its
	___noReceiver___ object with every argument in positional, and that object
	is left out of args, as the text path does."

	| tail |
	args vararg isNil ifTrue: [^ self].
	tail := receiverFirst
		ifTrue: [
			aBuilder
				send: #','
				to: (aBuilder
					ifValue: (aBuilder send: #== to: aBuilder selfNode
						with: { aBuilder send: #'___noReceiver___'
							to: (aBuilder globalNamed: #UnboundMethod) with: { } env: 0 }
						env: 0)
					then: [aBuilder add: (aBuilder arrayOf: #())]
					else: [aBuilder add: (aBuilder send: #with: to: (aBuilder globalNamed: #Array)
						with: { aBuilder selfNode } env: 0)])
				with: { aBuilder send: #copyFrom:to: to: (aBuilder var: posLeaf)
					with: { aBuilder obj: 1.
						self ___irPosSize___: posLeaf on: aBuilder } env: 0 }
				env: 0]
		ifFalse: [
			aBuilder send: #copyFrom:to: to: (aBuilder var: posLeaf)
				with: { aBuilder obj: paramNames size + 1.
					self ___irPosSize___: posLeaf on: aBuilder } env: 0].
	aBuilder add: (aBuilder
		assign: (aBuilder leafFor: args vararg name asString asSymbol)
		from: (aBuilder send: #withAll: to: (aBuilder globalNamed: #tuple)
			with: { tail } env: 0))

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRVarargsPrologueOn___: aBuilder [
	"Declare the varargs method frame and emit the argument-binding prologue --
	generateModuleMethodSourceOn:'s non-simple branch, statement for statement:

	    _name: positional kw: kwargs
	    | <every parameter> <body locals> |
	    <arg-count checks>            printArgCountChecksOn:...
	    <missing-positional check>    printMissingPositionalCheckOn:...
	    <p := positional[i] / kwargs['p'] / default / TypeError>   per parameter
	    <args := tuple of the positional tail>                     *vararg
	    <missing-keyword-only check; k := kwargs['k'] / default>   keyword-only
	    <kwargs := a copy of the dict minus the bound names>       **kwarg

	The prologue's step points carry the def's own position: a TypeError raised
	while binding is reported at the ``def'' line, before any body statement."

	| names posLeaf kwLeaf paramNames |
	names := self ___irVarargsMethodParamNames___.
	posLeaf := aBuilder argNamed: (names at: 1) asSymbol.
	kwLeaf := aBuilder argNamed: (names at: 2) asSymbol.
	"Locals spelled like a Smalltalk pseudo-variable get the text's transport
	identifier as their leaf name (cut 70; ___irLeafNameFor___:)."
	"Every bound parameter but a method's receiver: ``self'' is the Smalltalk
	receiver, never a temp (___irLocalParamNames___)."
	self ___irLocalParamNames___ do: [:p |
		aBuilder tempNamed: p asSymbol leafName: (self ___irLeafNameFor___: p)].
	self ___irBodyLocalNames___ do: [:v |
		aBuilder tempNamed: v asSymbol leafName: (self ___irLeafNameFor___: v)].
	"The too-many-positional guard's keyword-only counter -- the text's inlined
	block temp, a method temp here (see ___emitIRTooManyWithKeywordOnlyOn___:)."
	(args vararg isNil and: [(args kwonlyargs ifNil: [#()]) notEmpty])
		ifTrue: [aBuilder tempNamed: #'___kg___'].
	aBuilder atNode: self.
	"The positional parameters the prologue binds from ``positional'': all of
	them for a module def, all but the receiver for a method -- the text's
	instanceMethodParameterNames, so ``positional at: 1'' is the first
	parameter AFTER self and the arity messages count as the text's do."
	paramNames := self ___irBuildParamNames___ collect: [:p | p asString].
	"``def ko(*, x=3)'': the receiver is an argument it does not take, and the
	arity check below counts only ``positional'' (#1434)."
	(self ___irStripsReceiver___ and: [self ___refusesReceiver___]) ifTrue: [
		self ___emitIRReceiverRefusalOn___: aBuilder pos: posLeaf kw: kwLeaf].
	self ___emitIRArgCountChecksOn___: aBuilder pos: posLeaf kw: kwLeaf
		nPositional: paramNames size.
	self ___emitIRMissingPositionalCheckOn___: aBuilder pos: posLeaf kw: kwLeaf
		names: paramNames.
	self ___emitIRPositionalBindingOn___: aBuilder pos: posLeaf kw: kwLeaf
		names: paramNames.
	self ___emitIRVarargBindingOn___: aBuilder pos: posLeaf names: paramNames
		receiverFirst: (self ___irStripsReceiver___
			and: [self allParameterNames isEmpty]).
	self ___emitIRKeywordOnlyBindingOn___: aBuilder kw: kwLeaf.
	self ___emitIRKwargBindingOn___: aBuilder kw: kwLeaf

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___emitIRWrappedBodyOn___: aBuilder [
	"The body of a def whose call must answer a LAZY object -- a generator
	(``yield'' in the body), and from cut 54 a coroutine / async generator --
	as printBodyOn: emits it under ___wrapsBody___, send for send:

	    ^ <PythonGenerator | PythonCoroutine | PythonAsyncGenerator>
	        @env1:withBlock: [:___gen___ |
	            [ stmt. stmt. ... None ]
	                @env0:on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue]]
	        name: 'f' qualname: 'C.f'
	        code: [((PyCode @env0:name:qualname:filename:firstlineno:argcount:
	                    posonlyargcount:kwonlyargcount:) @env0:___setFlags___: n)]

	The text keeps its locals in an outer ``^ [| temps | ...] value'' block;
	here they are the method's temps and arguments, which the wrapper block
	closes over exactly as any IR loop or handler block does.  Inside the
	block ``return'' cannot be a home return -- the home method has already
	answered the wrapper when the body runs, on the generator's own process --
	so ReturnAst signals PythonReturn for the on:do: to catch (the text's
	#exception return mode), and ``yield'' / ``yield from'' / ``await'' send
	to the ``___gen___'' leaf the builder exposes while the body emits
	(PyMethodIRBuilder>>genLeaf).  The trailing None is the block's value
	when the body falls off its end, as in the text.

	The statement list is the text's ___reachableStatements___: -- everything
	up to the first top-level return; the tail after it is dead in Python and
	the text cannot compile it after a ``^'', so both paths drop it.  The name
	and qualname are the def-time stamps' literals; the code thunk is the
	text's, a block over literals only, so GemStone reuses it as a constant."

	| qual genBlk codeThunk wrapper |
	qual := self ___qualifiedNameFor___: name.
	aBuilder atNode: self.
	genBlk := aBuilder blockWithArg: #'___gen___' do: [:gLeaf |
		| bodyBlk handler |
		aBuilder genLeaf: gLeaf.
		[
			bodyBlk := aBuilder inBlockDo: [
				self ___emitIRParameterCaptureOn___: aBuilder gen: gLeaf.
				(self ___reachableStatements___: body body) do: [:stmt |
					stmt ___emitIRStatementOn___: aBuilder].
				aBuilder atNode: self.
				aBuilder add: (aBuilder globalNamed: #None)].
			handler := aBuilder blockWithArg: #'___ex___' do: [:exLeaf |
				aBuilder add: (aBuilder
					send: #returnValue to: (aBuilder var: exLeaf) with: { } env: 0)].
			aBuilder atNode: self.
			aBuilder add: (aBuilder
				send: #on:do: to: bodyBlk
				with: { aBuilder globalNamed: #PythonReturn. handler } env: 0)
		] ensure: [aBuilder genLeaf: nil]].
	codeThunk := aBuilder inBlockDo: [
		aBuilder add: (self ___emitIRPyCodeExprOn___: aBuilder qualname: qual)].
	aBuilder atNode: self.
	wrapper := aBuilder
		send: #withBlock:name:qualname:code:
		to: (aBuilder globalNamed: self ___lazyWrapperClass___ asSymbol)
		with: { genBlk. aBuilder obj: self ___pythonName___. aBuilder obj: qual asString. codeThunk }
		env: 1.
	aBuilder add: (aBuilder return: wrapper).
	^ self

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitLazyWrapperTailOn___: aStream nested: isNested [
	"Close the ``withBlock: [:___gen___ | ...'' wrapper a generator /
	coroutine / async-generator body was opened with, continuing the keyword
	message into withBlock:name:qualname:code: -- the identity CPython stamps
	on the object at call time (see PythonGenerator class side).

	The name and qualname are compile-time literals, the same answers the
	def-time stamps put on the function, so the per-call cost is three pointer
	stores.  The code expression is wrapped in a niladic block and evaluated
	only if gi_code / cr_code / ag_code is ever read; every element of it is a
	literal, so the block is CLEAN and captures nothing -- which also means
	GemStone reuses it as a compile-time constant, costing nothing per call.

	isNested names the form the def compiles to.  The closure form (true)
	sends nestedCode: instead, which takes the names and code from the
	function block itself at call time -- see PyGeneratorBase class >>
	withBlock:name:qualname:nestedCode:.  The code expression is the one the
	def-time stamp gives the function's own __code__, whose flags follow the
	def's place in the source and not its form (___coFlags___): CPython's
	cr_code IS f.__code__, so the closest Grail can come is two code objects
	that agree field for field, and test_func_1 masks cr_code.co_flags
	directly."

	| qual |
	qual := self ___qualifiedNameFor___: name.
	aStream
		nextPutAll: '] name: '''; nextPutAll: self ___pythonName___;
		nextPutAll: ''' qualname: '''; nextPutAll: qual;
		nextPutAll: (isNested ifTrue: [''' nestedCode: ['] ifFalse: [''' code: [']).
	self emitPyCodeExprOn: aStream qualname: qual.
	aStream nextPutAll: ']'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitModuleDefaultsBlockOn___: aStream [
	"For a module-level def with defaults: record, at the def statement, a block
	answering its default VALUES -- ``{ { pos ... } . { 'k' . kw ... } }'' --
	for ``f.__defaults__'' / ``f.__kwdefaults__'' and inspect.signature (module
	>> ___setFunctionDefaults___:block:).

	Each value is ___emitDefSiteDefaultFor___:node:on:'s, keyed exactly as the
	method's own binding (emitDefTimeDefaultFor:node:on:) keys it -- the TRANSPORT name for a positional
	parameter, the Python name for a keyword-only one, as the two bindings
	spell them -- so the block and a call share one memo entry and see one
	object.  A module function compiles to a method, so it has no def-time
	temps for a stamp to read, which is why it is a block over the memo."

	| pos kw |
	pos := self ___defaultedPositionalParams___.
	kw := self ___defaultedKeywordOnlyParams___.
	(pos isEmpty and: [kw isEmpty]) ifTrue: [^ self].
	aStream
		lf;
		nextPutAll: 'self @env0:___setFunctionDefaults___: ''';
		nextPutAll: name;
		nextPutAll: ''' keys: #( #('.
	"The memo KEYS too, in ___methodDefaultKeysTable___'s shape, so that
	``f.__defaults__ = t'' can write THROUGH to what a call binds (module >>
	___writeFunctionDefaults___:value:kw:) instead of landing in an attribute
	the call never reads (#1228)."
	pos do: [:pair |
		aStream nextPutAll: ' #'''; nextPutAll: (self ___moduleDefaultKeyFor___:
			(self transportParamName: (pair at: 1))); nextPut: $'].
	aStream nextPutAll: ' ) #('.
	kw do: [:pair |
		aStream nextPutAll: ' '''; nextPutAll: (NameAst ___writtenSpellingOf___: (pair at: 1));
			nextPutAll: ''' #'''; nextPutAll: (self ___moduleDefaultKeyFor___: (pair at: 1));
			nextPut: $'].
	aStream nextPutAll: ' ) ) block: [{ {'.
	pos doWithIndex: [:pair :i |
		i > 1 ifTrue: [aStream nextPut: $.].
		aStream space.
		self ___emitDefSiteDefaultFor___: (self transportParamName: (pair at: 1))
			node: (pair at: 2) on: aStream].
	aStream nextPutAll: ' } . {'.
	kw doWithIndex: [:pair :i |
		i > 1 ifTrue: [aStream nextPut: $.].
		aStream nextPutAll: ' '''; nextPutAll: (NameAst ___writtenSpellingOf___: (pair at: 1)); nextPutAll: '''. '.
		self ___emitDefSiteDefaultFor___: (pair at: 1) node: (pair at: 2) on: aStream].
	aStream nextPutAll: ' } }].'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitQualnameOn___: aStream name: aName [
	"Emit ``; ___pyQualname___: '<dotted path>''' when this def is nested.

	The prefix comes from the emission context: CallAst functionBeingCompiled is
	the ENCLOSING def while a nested one is emitted, and classBeingCompiled names
	the class around it, so a def in a method of class A reads
	``A.meth.<locals>.inner''.  CPython puts ``<locals>'' between an enclosing
	FUNCTION and the names inside it.

	Nothing is emitted when there is no enclosing def: a bare name is already the
	right answer at module and class level, and ExecBlock >> __qualname__ falls
	back to __name__.  Deeper nesting reports from the nearest enclosing def --
	still closer than the bare name, and one level is what the corpus asks for."

	| qualified |
	"__module__ first, and unconditionally: a closure otherwise answers the
	``<closure>'' placeholder, because a module-level def gets its module by
	forwarding to the receiving module and a block has no receiver to forward
	to.  Pickling a callable by reference needs it alongside the qualname."
	self ___emitModuleStampOn___: aStream.
	qualified := self ___qualifiedNameFor___: aName.
	qualified = aName asString ifTrue: [^ self].
	aStream
		nextPutAll: '; @env0:___pyQualname___: ''';
		nextPutAll: qualified;
		nextPutAll: ''''

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitsBodySource___ [
	"Whether this def will carry its body text on its code object.

	ONE predicate, asked by both the paren-opener and the emitter.  They were
	two conditions that looked equivalent and were not -- the opener asked only
	whether the text exists and the emitter also required free variables -- so
	a def with a body and no free variables opened a parenthesis nothing
	closed, and the whole module failed to compile."

	(CallAst ___freeVariableNamesFor___: self) isEmpty ifTrue: [^ false].
	^ self ___grailBodySourceText___ notNil

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___emitUnboundMethodOf___: aClassBlock selector: aSelector on: e [
	"``(UnboundMethod definingClass: <class> selector: #'<aSelector>')'' -- the
	plain function a decorator chain's base hands its innermost decorator;
	aClassBlock writes the class (the metaclass, for a class-side method)."

	e paren: [
		e send: #'definingClass:selector:' env: nil to: [e var: 'UnboundMethod']
			with: {aClassBlock. [e symbol: aSelector]}]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___enclosingClassDefForRuntimeDef___ [
	"The class whose body holds the loop, ``try'' or ``with'' this def is in
	(___inClassBodyRuntimeScope___ answered true, so there is one)."

	| node |
	node := parent.
	[node isKindOf: ClassDefAst] whileFalse: [node := node parent].
	^ node

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___enclosingDefDeclares___: funcAst named: aSymbol [
	"True iff funcAst (a FunctionDef/Lambda) declares aSymbol as a
	parameter or body local.  Mirrors NameAst's __functionDeclaresLocal:."

	| ivars idx argsNode bodyNode |
	ivars := funcAst class allInstVarNames.
	idx := ivars indexOf: #body.
	bodyNode := idx > 0 ifTrue: [funcAst instVarAt: idx] ifFalse: [nil].
	((bodyNode isKindOf: BlockAst) and: [bodyNode variables includes: aSymbol])
		ifTrue: [^ true].
	idx := ivars indexOf: #args.
	argsNode := idx > 0 ifTrue: [funcAst instVarAt: idx] ifFalse: [nil].
	argsNode ifNil: [^ false].
	#(#args #posonlyargs #kwonlyargs) do: [:fld |
		| fldIdx list |
		fldIdx := argsNode class allInstVarNames indexOf: fld.
		fldIdx > 0 ifTrue: [
			list := argsNode instVarAt: fldIdx.
			list ifNotNil: [
				(list anySatisfy: [:a | a name asSymbol == aSymbol])
					ifTrue: [^ true]
			]
		]
	].
	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___enclosingFunctionBinds___: aSymbol [
	"Does a def, lambda or method ENCLOSING this one bind aSymbol as a Python
	local?  Class bodies are passed over, as LEGB passes over them."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [
			(self ___functionBindsPythonLocal___: node named: aSymbol) ifTrue: [^ true]].
		node := node parent].
	^ false

]

{ #category : 'Grail-compile warnings' }
FunctionDefAst >> ___finallyContextFor___: anInstVarName in: aContext [
	"A function body is a context of its own: a ``return'' in it leaves the
	function, whatever finally block the definition sits in."

	^ anInstVarName == #'body' ifTrue: [#function] ifFalse: [aContext]

]

{ #category : 'Grail-scoping' }
FunctionDefAst >> ___functionBodyHolds___: aNode [
	"See AbstractNode >> ___functionBodyHolds___:.  A def's scope is its
	body; its decorators, defaults and annotations are the enclosing scope's."

	^ self ___bodyHolds___: aNode

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___grailBodySourceText___ [
	"This def's body as source text, DEDENTED to column zero and with its
	``nonlocal'' declarations removed.

	Dedented because the body is indented inside the def and has to compile on
	its own.  The nonlocal lines go because the names they declare are supplied
	by the closure instead -- and because ``nonlocal'' at module level, which is
	what exec()ing the body makes it, is a SyntaxError."

	| text first |
	"THE BODY HAS NO POSITION OF ITS OWN -- a Block descends from AbstractNode,
	not AbstractLocationNode -- so the span runs from the first STATEMENT's
	line to this def's last.  Using the def's own first line instead would
	include the ``def'' header, which does not compile on its own."
	(body isNil or: [body body isNil or: [body body isEmpty]]) ifTrue: [^ nil].
	first := [body body first beginLine]
		on: AbstractException do: [:ex | ex return: nil].
	text := self ___grailSourceLinesFrom___: first to:
		([self endLine] on: AbstractException do: [:ex | ex return: nil]).
	text isNil ifTrue: [^ nil].
	^ self ___grailDedentAndStripNonlocal___: text

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___grailDedentAndStripNonlocal___: aString [
	"Remove the common leading indentation, and drop ``nonlocal'' lines."

	| lines kept indent out lf |
	lf := Character lf.
	lines := aString subStrings: (String with: lf).
	kept := OrderedCollection new.
	lines do: [:each |
		| trimmed |
		trimmed := each trimSeparators.
		((trimmed size >= 8) and: [(trimmed copyFrom: 1 to: 8) = 'nonlocal'])
			ifFalse: [kept add: each]].
	indent := nil.
	kept do: [:each |
		| n |
		each trimSeparators isEmpty ifFalse: [
			n := 0.
			[(n < each size) and: [(each at: n + 1) = $ ]] whileTrue: [n := n + 1].
			(indent isNil or: [n < indent]) ifTrue: [indent := n]]].
	indent isNil ifTrue: [^ ''].
	out := WriteStream on: String new.
	kept do: [:each |
		out nextPutAll: (each size > indent
			ifTrue: [each copyFrom: indent + 1 to: each size]
			ifFalse: ['']).
		out nextPut: lf].
	^ out contents

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___hasEvaluatedDefault___ [
	"Does a parameter default, positional or keyword-only, run code when the
	def statement evaluates it -- anything but a literal constant?  Such a
	default can observe a decorator expression, or be observed by one, so
	the decorators have to be evaluated first, as CPython does (#2933).  A
	keyword-only parameter without a default has nil in kw_defaults."

	args isNil ifTrue: [^ false].
	^ ((args defaults ifNil: [#()]) , (args kw_defaults ifNil: [#()])) anySatisfy: [:d |
		d notNil and: [(d isKindOf: ConstantAst) not]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___hasWrappingDecorator___ [
	"True when this def carries a decorator that REPLACES the function with
	something else at runtime -- @contextlib.contextmanager, @functools.wraps,
	any user decorator -- as opposed to the STRUCTURAL ones Grail handles by
	putting the def in a different bucket (@property and its setter/getter/
	deleter, @staticmethod, @classmethod) or by interpreting them itself.

	Such a def has TWO distinct entities: the compiled Smalltalk method (the
	RAW, undecorated function) and the class-dict entry (the decorator's
	RESULT).  A ``self.m()'' fast-path send reaches the former, which is why
	it must be suppressed -- see CallAst>>classSelfSendSelector."

	| structural |
	decorator_list isNil ifTrue: [^ false].
	"decorator_list holds SYMBOLS (PythonParser builds decoratorNames), not
	AST nodes.  Testing for NameAst/AttributeAst therefore matched nothing
	and fell through to the ``unrecognized => wrapping'' default for EVERY
	entry -- so even a bare @classmethod counted as wrapped.  That was
	merely wasteful before (the fast path was suppressed and the attribute
	path answered the same method), but it now decides whether a classmethod
	is re-wrapped in a descriptor, where it has to be right."
	structural := #(#'property' #'staticmethod' #'classmethod' #'setter'
		#'getter' #'deleter' #'abstractmethod' #'abstractproperty').
	^ decorator_list anySatisfy: [:deco |
		(deco isKindOf: Symbol)
			ifTrue: [(structural includes: deco asSymbol) not]
			ifFalse: ["a non-symbol entry is a call form such as @deco(arg)"
				true]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___innermostDeclarativeWrapper___ [
	"The runtime class of the descriptor an OUTER decorator must receive --
	#PyClassMethod, #PyStaticMethod or #PropertyDescriptor -- when
	@classmethod / @staticmethod / @property is this def's INNERMOST decorator
	and every decorator outside it is an ordinary one; nil otherwise.

	``@deco @classmethod def m'' is deco(classmethod(m)): CPython hands deco the
	classmethod OBJECT, and whatever deco does to it stays on that object.
	Grail compiles the declarative form itself (the def is re-classed or paired
	at parse time), so the chain used to hand deco the compiled method's handle
	instead -- and an attribute store landed on the FUNCTION.  ``@override
	@classmethod'' then marked the method itself, which test_typing's
	OverrideDecoratorTests asserts it must not; over @property, where CPython's
	store fails silently (a property has no __dict__), it marked the getter.

	Only the innermost position: a declarative form in the MIDDLE of a chain
	(``@a @classmethod @b'') keeps the pre-existing emit, and the outermost
	@classmethod has its own re-wrap (___classMethodIsOutermost___)."

	| last |
	decorator_list isNil ifTrue: [^ nil].
	decorator_list size < 2 ifTrue: [^ nil].
	last := decorator_list last.
	(self isClassDeclarativeDecorator: last) ifFalse: [^ nil].
	1 to: decorator_list size - 1 do: [:i |
		(self isClassDeclarativeDecorator: (decorator_list at: i)) ifTrue: [^ nil]].
	last asSymbol == #'classmethod' ifTrue: [^ #'PyClassMethod'].
	last asSymbol == #'staticmethod' ifTrue: [^ #'PyStaticMethod'].
	"The parser reads @enum.property and @DynamicClassAttribute as #property
	too, but the object is not the builtin: CPython's DynamicClassAttribute is
	a plain class with a __dict__, so ``@abstractmethod @DynamicClassAttribute''
	marks it, where over the builtin the store is refused
	(test_dynamicclassattribute, at import)."
	^ self ___isBuiltinPropertyDef___
		ifTrue: [#'PropertyDescriptor']
		ifFalse: [#'DynamicClassAttribute']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___installIRMethodBodyOn___: aClass [
	^ self ___irMethodBodyOn___: aClass install: true

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___installIRMethodOn___: aClass [
	"Build this def as a method through GsNMethod's generateFromIR: and install
	it in aClass's env-1 method dictionary, replacing the pre-registered arity
	stub.  Answer the GsNMethod.  Caller (___buildModuleClassBody:name:) guards
	this with a handler that falls back to text compilation on any error, so a
	gap in ___irEligible___ costs correctness nothing.

	functionBeingCompiled is set around the emit exactly as the text path sets
	it around its own -- node emitters consult it (TryAst's catch-site PyCode,
	for one), and the ensure restores whatever was there, since the seam's
	error handler must find the context it had."

	| savedFunction savedScopeDepth |
	savedFunction := CallAst functionBeingCompiled.
	CallAst functionBeingCompiled: self.
	"...and the def's own frame on the LEXICAL SCOPE STACK for the same window,
	as printBodyOn: pushes it: a ``<genexpr>'' inside the body reads its
	__qualname__ prefix (``f.<locals>'') off the stack (cut 59).  The def's own
	qualname is unaffected -- ___qualnamePrefixBefore___: stops at its frame."
	savedScopeDepth := CallAst ___pushScope___: self kind: #function name: name.
	^ [self ___installIRMethodBodyOn___: aClass]
		ensure: [
			CallAst functionBeingCompiled: savedFunction.
			CallAst ___restoreScopeDepth___: savedScopeDepth]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___installIRMethodOn___: aClass category: aCategory [
	"___installIRMethodOn___: plus the method category, which the module seam
	inherits from the pre-registered arity stub but a class method has to be
	given: the runtime tells a def from a class-body VALUE by category
	('Grail-Class Methods' vs 'Grail-Class Attrs' -- object>>___setNameOn___:
	and the property-pair test), so an uncategorised method would be misread."

	| meth |
	meth := self ___installIRMethodOn___: aClass.
	[aClass addCategory: aCategory environmentId: 1] on: Error do: [:ex | ex return: nil].
	aClass moveMethod: self ___irSelector___ toCategory: aCategory environmentId: 1.
	^ meth

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irAllBoundParamNames___ [
	"Every parameter this def binds, as Strings in declaration order: the
	positional ones (posonly + regular), then *vararg, the keyword-only ones,
	and **kwarg.  The parser registers all of them in body.variables, so this
	is what the body-local derivation excludes and what the flow analysis seeds
	as bound.  In the varargs method form every one of them is a temp the
	binding prologue fills; in the fixed-arity form only the positional ones
	exist."

	| out |
	out := OrderedCollection new.
	self allParameterNames do: [:p | out add: p asString].
	args vararg ifNotNil: [:v | out add: v name asString].
	(args kwonlyargs ifNil: [#()]) do: [:a | out add: a name asString].
	args kwarg ifNotNil: [:k | out add: k name asString].
	^ out

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irAllParamsAreReadOnlyArgs___ [
	"True when every parameter can be carried by the method: not a Smalltalk
	pseudo-variable (``self''/``super''/``nil''/``true''/``false''/
	``thisContext'').  A REASSIGNED or DELETED parameter is fine since cuts 29
	and 32: it arrives as a transport argument and lives in a writable temp
	(___irReassignedParamNames___), exactly the text's ``_x'' / ``x := _x''
	shadow.  A pseudo-variable param stays on text: it cannot be declared as a
	temp, and the text renames its reads instead."

	^ (self ___irLocalParamNames___ anySatisfy: [:p |
		self isSmalltalkReservedIdentifier: p]) not

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irAnnotationsEligible___: localNames [
	"Every parameter / return annotation of this nested def is an emittable
	value of the ENCLOSING scope, and its source text (the ``source:'' of the
	stamp) can be spelled."

	| exprs |
	exprs := OrderedCollection new.
	self ___annotatedArgs___ do: [:a | exprs add: a annotation].
	returns ifNotNil: [:r | exprs add: r].
	^ exprs allSatisfy: [:e |
		(e ___irEligibleValueLocals___: localNames)
			and: [([e ___annotationSourceString___] on: Error do: [:ex | nil]) notNil]]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irAnyParamAnnotated___ [
	"True if any parameter -- positional, *vararg, keyword-only or **kwarg --
	carries a type annotation."

	(args posonlyargs anySatisfy: [:a | a annotation notNil]) ifTrue: [^ true].
	(args args anySatisfy: [:a | a annotation notNil]) ifTrue: [^ true].
	(args vararg notNil and: [args vararg annotation notNil]) ifTrue: [^ true].
	((args kwonlyargs ifNil: [#()]) anySatisfy: [:a | a annotation notNil]) ifTrue: [^ true].
	(args kwarg notNil and: [args kwarg annotation notNil]) ifTrue: [^ true].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irAssignFlowSafe___: localSet [
	"Prove every body-local is bound before it is read on every path, so the IR
	path can emit bare reads with no unbound guard.  A def that fails stays on
	the text path, which emits the UnboundLocalError guard.

	The walk is ___irFlowBound___:locals:, statement by statement through the
	body and RECURSIVELY through the statement containers: a binding inside an
	if branch is in force for the rest of that branch and after the statement
	only if the other branch binds it too; a loop body's bindings hold within
	the iteration and not after the loop (it may run zero times); a try body's
	hold in its else; a branch that returns or raises constrains nothing after
	it.  Until cut 31 this was a flat top-level walk that refused any FIRST
	binding below the top level, so ``if c: x = 1; return x'' inside a branch,
	or a loop body that bound a name and then used it, kept the whole def on
	text.  The read collectors are complete for every IR-ELIGIBLE statement
	shape, and eligibility is established before this analysis runs."

	| bound |
	bound := Set new.
	self ___irLocalParamNames___ do: [:p | bound add: p].
	^ (body ___irFlowBound___: bound locals: localSet) notNil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irBodyEligibleWithLocals___: localNames [
	"True when every top-level body statement is one the IR emitter handles."

	^ body body allSatisfy: [:stmt |
		stmt ___irEligibleStatementLocals___: localNames]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irBodyLocalNames___ [
	"The function's body-local names (Strings): everything the parser recorded in
	body.variables that is not a parameter OF ANY KIND (the *vararg, keyword-only
	and **kwarg names are registered there too).  These become Smalltalk method
	temps."

	| params result |
	params := Set new.
	self ___irAllBoundParamNames___ do: [:p | params add: p].
	result := OrderedCollection new.
	body sortedVariables do: [:v |
		(params includes: v asString) ifFalse: [result add: v asString]].
	^ result

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irBodyReason___: localSet [
	"The first refusing node in the body, named by ___irRefusalIn___:locals:.
	Guarded: a census probe must never break a compile.  Both fallbacks are
	INVARIANTS (P1.3): a body the predicate refused with no refusing node is
	the predicate and the walk drifting apart, and a raise is a Grail bug."

	^ [(self ___irFirstRefusedIn___: body body locals: localSet)
		ifNil: [#'invariant:body-unexplained']]
		on: Error do: [:ex | #'invariant:body-probeRaised']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irBuilderFor___: aClass [
	"___installIRMethodOn___: stopped one step short: build the IR and answer the
	BUILDER, leaving every method dictionary alone (cut 79).  The caller keeps it
	and asks ___irRegenerateOn___: for a method per class.

	A method-local class's method is built HERE, while the compile context is the
	one the text would have generated it under, because the class it will live on
	does not exist yet -- the helper makes a new one on every call of the
	enclosing def.  aClass is therefore a STAND-IN, and only ONE thing in the
	build reads it: a named-instVar leaf for a ``__slots__'' entry, whose offset
	is therefore DEFERRED -- ___irMethodBodyOn___:install: puts the builder in
	PyMethodIRBuilder>>deferInstVars mode and ___irRegenerateOn___: rewrites each
	leaf for the class the method is really installed on.  What the
	stand-in must NOT be relied on for is the generated method's inClass -- see
	___irRegenerateOn___: for the property pair that broke when it was.  The same context push as ___installIRMethodOn___:,
	for the same reasons."

	| savedFunction savedScopeDepth |
	savedFunction := CallAst functionBeingCompiled.
	CallAst functionBeingCompiled: self.
	savedScopeDepth := CallAst ___pushScope___: self kind: #function name: name.
	^ [self ___irMethodBodyOn___: aClass install: false]
		ensure: [
			CallAst functionBeingCompiled: savedFunction.
			CallAst ___restoreScopeDepth___: savedScopeDepth]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irBuildParamNames___ [
	"The parameters the built method takes as Smalltalk arguments: all of them
	for a module def; for a method, all but the receiver (``self''), which the
	Smalltalk receiver carries -- instanceMethodParameterNames, the text's
	convention."

	^ self ___irStripsReceiver___
		ifTrue: [self instanceMethodParameterNames]
		ifFalse: [self allParameterNames]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irCellCapturedLocalNames___ [
	"This def's own locals that a nested def or lambda CLOSES OVER, and which
	therefore live in a PyCell rather than in a plain temp.

	Their reads must keep the unbound guard EVEN WHEN the flow analysis proves
	them bound, which is the one case ___irAssignFlowSafe___: cannot speak to.
	A cell is reachable from outside the frame -- `f.__closure__[0]` -- and
	`del c[0].cell_contents` empties it, so `bound before read` stops implying
	`bound now`:

	    a = 12
	    def f(): return a
	    del f.__closure__[0].cell_contents
	    a                      # CPython: UnboundLocalError

	The names come from CallAst>>___freeVariableNamesFor___:, the same set that
	decides which cells a def gets (emitClosureCellsOn: and its IR twin), so
	this cannot drift from what is actually celled.

	Intersected with this def's own locals: a deeper def's free variables name
	whatever scope they come from, and only ours are ours to guard."

	| names mine |
	names := IdentitySet new.
	self collectCellCapturedNamesFrom: body into: names.
	mine := self ___irLocalNameSet___.
	^ names select: [:n | mine includes: n asString]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irChildLocals___: localSet [
	"For the census walk: the children of a nested def are judged against the
	nested scope (cut 64), as a comprehension's are against its own."

	^ self ___irNestedLocals___: localSet

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irClassBodyRuntimeDefReason___: localNames [
	"___irNestedDefReason___: for a def a class-body loop, ``try'' or ``with''
	binds: the value def ___emitIRClassBodyRuntimeDefOn___: builds, judged as
	ClassBuildIREmitter >> ___valueDef___: judges it -- with the runtime class
	cleared, as the value def's emit clears it, and the def's own name a local
	(its value block's temp).  Asked only while a method-local class helper
	is built through IR: the class walk sets the runtime class, and only the
	IR helper asks IR eligibility inside it."

	| saved savedNode locals |
	locals := localNames copy.
	locals add: self ___mangledName___ asString; add: name asString.
	saved := CallAst classBodyRuntimeClass.
	savedNode := CallAst classBodyValueDefNode.
	CallAst classBodyRuntimeClass: nil.
	CallAst classBodyValueDefNode: self.
	^ [self ___irNestedDefReason___: locals] ensure: [
		CallAst classBodyRuntimeClass: saved.
		CallAst classBodyValueDefNode: savedNode]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irCollectNonlocalsIn___: node into: aSet [
	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self ___irCollectNonlocalsIn___: each into: aSet].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	((node isKindOf: FunctionDefAst) and: [node ~~ self]) ifTrue: [
		(node body notNil and: [node body nonlocalNames notNil])
			ifTrue: [node body nonlocalNames do: [:n | aSet add: n asString]]].
	"A CLASS BODY's ``nonlocal'' writes the enclosing binding too, through the
	setter block a method-local class helper is handed (ClassDefAst >>
	___emitCarriedNonlocalWriteBack___:on:), so a parameter it names needs a
	writable temp as much as a nested def's does.  As a bare argument the
	setter's store did not reach the method's reads: ``def f(x): class c:
	nonlocal x; x += 1'' left f's x at its old value (plan P3.5)."
	(node isKindOf: ClassDefAst) ifTrue: [
		(node ___irNonlocalNamesBelow___: node body) do: [:n | aSet add: n asString]].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self ___irCollectNonlocalsIn___: (node instVarAt: i) into: aSet]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irConcat___: nodes on: aBuilder [
	"``a @env0:, b @env0:, c'' -- the left-folded String concatenation the
	TypeError messages are assembled with."

	| acc |
	acc := nodes first.
	2 to: nodes size do: [:i |
		acc := aBuilder send: #, to: acc with: { nodes at: i } env: 0].
	^ acc

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irCountNestedDefsIn___: node [
	| n |
	node isNil ifTrue: [^ 0].
	node isString ifTrue: [^ 0].
	(node isKindOf: SequenceableCollection) ifTrue: [
		^ node inject: 0 into: [:acc :each | acc + (self ___irCountNestedDefsIn___: each)]].
	(node isKindOf: AbstractNode) ifFalse: [^ 0].
	n := ((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [1] ifFalse: [0].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			n := n + (self ___irCountNestedDefsIn___: (node instVarAt: i))]].
	^ n

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irDefaultScopeIsModule___ [
	"Does this def's DEF-TIME scope reach module scope without passing through
	a def or lambda?

	True for a module-level def and for a method of a module-level class -- the
	positions where a default expression's names are module / builtins globals,
	which is what both paths emit.  False inside any enclosing function,
	including a method of a METHOD-LOCAL class: there the def-time scope is that
	function's locals and a global read would be a different program, so a
	default that shadows one of this def's own names keeps refusing."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [^ false].
		node := node parent].
	^ true

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irDefaultsReason___ [
	"Why the positional defaults refuse the varargs form, or nil.  Each default
	expression is emitted inside the text's ``___moduleDefaultAt:compute:''
	memo block in the METHOD body, where the text resolves its names as module
	globals; so a default must be an emittable value with NO local in scope
	(``x=LIMIT'' loads the module attribute; ``x=[]'', ``x=None'', a call are
	fine), and one that names a parameter or body local at all is refused
	rather than emitted differently from the text."

	| localSet shadowable judge |
	"Every local AND every bound parameter, the receiver included: a method's
	``self'' is not in ___irLocalNameSet___ (it is the Smalltalk receiver), but
	a default naming it must still be refused -- it is a NameError at def time
	in CPython, and the text would emit a receiver read."
	localSet := self ___irLocalNameSet___ copy.
	self ___irAllBoundParamNames___ do: [:p | localSet add: p asString].
	"The names a default MAY shadow: everything in localSet except the receiver,
	and only when the enclosing scope is the module.  A default is evaluated at
	def time in the scope enclosing the def, so such a name is a module /
	builtins global and never the local it collides with -- the codecs idiom
	``def __getattr__(self, name, getattr=getattr)'' pins the builtin, four
	times in one module.  ___irDefTimeDefault___:node:on: emits the expression
	with the local table suppressed so it resolves that way, which is what the
	text already generates.
	The receiver stays out because the text does emit a receiver read for it,
	and an ENCLOSING FUNCTION keeps the whole refusal: there the def-time scope
	is that function's locals, not the module, so the global read would be a
	different program.  Nothing in the corpus is in that position -- all five
	rows are module-level defs and methods of module-level classes -- so the
	narrowing is measured, not hopeful."
	shadowable := self ___irDefaultScopeIsModule___
		ifTrue: [ | rcvr |
			rcvr := self ___irReceiverParamName___.
			(localSet select: [:n | n ~= rcvr]) asSet]
		ifFalse: [Set new].
	"A METHOD's default may read the RECEIVER'S NAME after all.  The value the
	call binds is the class-side table's (``___grailClassDefault___:of:''), which
	ClassDefAst filled by evaluating the expression where the class statement
	stands -- for test_descr's ``def __getattr__(self, attr, test=self)'' in a
	method-local Checker, the ENCLOSING method's self, which is CPython's
	answer.  The inline expression is only the miss arm, and there both paths
	read the name the same way, as the receiver (isSelfReference: in the text,
	___irIsSelfReceiver___ here), so emitting it agrees with the oracle
	whichever arm runs.  At module level the shape cannot run at all: the
	class body raises NameError before the method exists.  A REBOUND receiver
	is not the Smalltalk receiver in either path and keeps the refusal."
	(self ___irMethodMode___ and: [self ___defaultOwnerClassName___ notNil
		and: [self ___irSelfReboundName___ isNil]]) ifTrue: [
			self ___irReceiverParamName___ ifNotNil: [:rcvr |
				shadowable := shadowable copy.
				shadowable add: rcvr]].
	judge := [:d |
		| reads |
		(d ___irEligibleValueLocals___: Set new) ifFalse: [^ #'signature:defaultExpr'].
		reads := Set new.
		d ___irReadLocalNamesInto___: reads locals: localSet.
		(reads allSatisfy: [:n | shadowable includes: n])
			ifFalse: [^ #'signature:defaultReadsLocal']].
	(args defaults ifNil: [#()]) do: judge.
	"kw_defaults pairs positionally with kwonlyargs, nil where required."
	(args kw_defaults ifNil: [#()]) do: [:d | d ifNotNil: judge].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irDefCheck___ [
	"The per-def check value of P4.6 (decision D8): a SmallInteger digest of this
	def's Python source -- the slice of the module's source from the def's
	first character to its last, exactly what a build attaches to its method
	before the line trailer -- or nil when there is no source to slice.

	The def id names a def by position (``<module>|<classOffset>|<defOffset>|
	<name>|<side>''), so in a module whose staleness cannot be judged (an
	untracked one: ___sourceIsAsBuiltOf___: answers true) a rebuild by id alone
	could find a DIFFERENT def at the same offsets.  Carried beside the id, this
	value lets the rebuild refuse that (importlib
	___irBuilderForId___:check:ifRefused:).  sha1Sum digests the characters,
	not the String's representation, so it is the same in every session; the
	low 60 bits keep it a SmallInteger literal."

	| moduleSrc defBegin defEnd |
	moduleSrc := [self module source] on: Error do: [:ex | ex return: nil].
	defBegin := self beginPosition.
	(moduleSrc isNil or: [defBegin isNil]) ifTrue: [^ nil].
	defEnd := (self endPosition ifNil: [moduleSrc size]) min: moduleSrc size.
	(defBegin >= 1 and: [defBegin <= defEnd]) ifFalse: [^ nil].
	^ (moduleSrc copyFrom: defBegin to: defEnd) sha1Sum \\ 1152921504606846976

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irDefTimeDefault___: pname node: aDefaultNode on: aBuilder [
	"emitDefTimeDefaultFor:node:on:'s two method forms.  A module-level def:
	``(self @env0:___moduleDefaultAt: #'___default_<f>__<p>___' compute:
	[expr])''.  A class-body method (cut 44): ``((self @env0:___grailClassDefault___:
	#'___default_<Cls>__<f>__<p>___' of: <the class>) ifNil: [expr])'' -- the class-side table
	ClassDefAst filled while the class body ran, the inline expression the
	fallback.  The keys are the text's (___classDefaultKeyFor___:className: for
	the class form), so a class whose methods are split between the two paths
	shares one stored default per parameter."

	| key blk owner |
	"A NESTED def (cut 64) has no memo: the text's closure form evaluates each
	default ONCE, at the def site, into a ``___default_<p>___'' temp of the
	immediately-evaluated wrapper block, and the binding reads that temp.  The
	emit binds those temps into the local table for the inner block's duration
	(___emitIRNestedFunctionValueOn___:), so their presence IS the nested case;
	no Python name can be spelled that way."
	(aBuilder leafFor: ('___default_' , pname asString , '___') asSymbol)
		ifNotNil: [:l | ^ aBuilder var: l].
	"A @staticmethod (cut 67) reads the class side table like a method: its
	receiver is the class it was reached through, and the text's module-form
	generator emits the same probe (___defaultOwnerClassName___, #1575)."
	"EVERY default expression below is emitted with the method's local table
	suppressed, because a default is evaluated at def time in the scope ENCLOSING
	the def: a name in it resolves as a module / builtins global even when this
	def binds the same name.  That is what the text generates -- it runs the
	default through module name resolution, not the method's -- and without the
	suppression the emit would answer the very temp the binding is about to
	fill (`def __getattr__(self, name, getattr=getattr)', the codecs idiom).
	...and with the def's own frame off the lexical scope stack, for the same
	reason (___outsideOwnScopeFrameDo___:): a lambda or genexpr in the default
	is named from the scope around the def (#2930)."
	owner := self ___irMethodMode___ ifTrue: [self ___defaultOwnerClassName___] ifFalse: [nil].
	owner notNil ifTrue: [
		| probe privateName |
		key := (self ___classDefaultKeyFor___: pname className: owner) asSymbol.
		privateName := self ___privateClassBodyNameIn___: aDefaultNode owner: owner.
		aBuilder atNode: self.
		probe := privateName isNil
			ifTrue: [aBuilder send: #'___grailClassDefault___:of:' to: aBuilder selfNode
				with: { aBuilder obj: key. aBuilder definingClassNode } env: 0]
			ifFalse: [aBuilder send: #'___grailClassDefault___:orClassBodyName:of:'
				to: aBuilder selfNode
				with: { aBuilder obj: key. aBuilder obj: privateName asSymbol.
					aBuilder definingClassNode } env: 0].
		^ aBuilder ifNilValue: probe
			then: [aBuilder add: (aBuilder withoutLocalsDo: [
				self ___outsideOwnScopeFrameDo___: [
					aDefaultNode ___emitIRValueOn___: aBuilder]])]].
	key := (self ___moduleDefaultKeyFor___: pname) asSymbol.
	blk := aBuilder inBlockDo: [
		aBuilder add: (aBuilder withoutLocalsDo: [
			self ___outsideOwnScopeFrameDo___: [
				aDefaultNode ___emitIRValueOn___: aBuilder]])].
	aBuilder atNode: self.
	^ aBuilder send: #'___moduleDefaultAt:compute:' to: aBuilder selfNode
		with: { aBuilder obj: key. blk } env: 0

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irEligible___ [
	"True when this top-level def is in the subset the direct-to-IR codegen path
	(GRAIL_IR_CODEGEN) can build.  CONSERVATIVE by construction:
	___buildModuleClassBody:name: falls back to text compilation on a false
	answer OR on any error during the IR build, so this need only admit defs
	the emitter can build -- never be exhaustive.  The tests, in order, are
	___irIneligibilityReason___'s; this is its nil case.  See MIGRATION.md."

	^ self ___irIneligibilityReason___ isNil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irEligibleStatementLocals___: localNames [
	"A ``def'' STATEMENT inside an IR-built def or method (cut 64): emittable
	as the text's closure form when ___irNestedDefReason___: finds nothing to
	refuse.  Not consulted for a top-level def or a class-body method, which
	the seams judge through ___irIneligibilityReason___."

	^ (self ___irNestedDefReason___: localNames) isNil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irEnclosingClassChainIsStatic___ [
	"Does this def's enclosing class chain reach MODULE scope without passing
	through a def or lambda?

	True for a class nested in class bodies all the way up.  THE POINT IS THE
	LIFETIME, which is what cut 79 turned on: such a class is built ONCE, when
	the enclosing class body runs, exactly like a module-level class -- not once
	per CALL, which is the lifetime cut 79's shared build and its memoised node
	tree exist for.  So these methods need neither that machinery nor a
	transport helper; the ordinary class-method seam of cut 36 already serves
	them, and the refusal was simply wider than its reason.

	Measured on the suite manifest: `method:classInClassBody' 69 -> 1, of which
	66 became eligible and 2 fell to the next refusal
	(`CallAst:super-methodLocalClass').  The surviving 1 is a class in a class
	body that is itself inside a def, where the chain is not static and the
	per-call lifetime does apply."

	| node cls |
	node := parent.
	cls := nil.
	[node notNil and: [cls isNil]] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [cls := node] ifFalse: [node := node parent]].
	cls isNil ifTrue: [^ false].
	node := cls parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [^ false].
		node := node parent].
	^ true

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irEnclosingClassChainReachesADef___ [
	"Does this def's enclosing class chain reach a DEF or LAMBDA, passing
	through class bodies on the way?

	The two tests beside this one are the ends of a range and leave a gap
	in the middle.  ___irEnclosingClassIsMethodLocal___ answers false at
	the FIRST enclosing class, so it sees only a class written DIRECTLY in
	a def; ___irEnclosingClassChainIsStatic___ answers false at the first
	def, so it sees only a chain that reaches module scope.  A class in a
	class body that is itself inside a def is NEITHER, and that is the one
	row `method:classInClassBody' had left -- the comment on
	___irEnclosingClassChainIsStatic___ names it exactly (69 -> 1, ``the
	surviving 1 is a class in a class body that is itself inside a def'').
	It is test_traceback's A.B.X.__str__.

	ITS LIFETIME IS THE METHOD-LOCAL ONE, which is what settles which of
	the two neighbours it should join.  The outer class is built once per
	CALL and its body builds the inner ones, so every class on the chain
	shares that lifetime -- the property cut 79's machinery turns on."

	| node cls |
	node := parent.
	cls := nil.
	[node notNil and: [cls isNil]] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [cls := node] ifFalse: [node := node parent]].
	cls isNil ifTrue: [^ false].
	node := cls parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irEnclosingClassIsMethodLocal___ [
	"Is the class body this def belongs to a METHOD-LOCAL class -- a ``class''
	statement whose nearest enclosing SCOPE is a def or lambda?

	Read from the PARENT CHAIN rather than from the compile context, because
	classDefIsModuleScope answers false for three different shapes and only one of
	them is this one (isModuleScopeClassDef: no module class, nested in a class
	body, nested in a function).  The walk is the mirror of that method's: up to
	the nearest ClassDefAst -- the class whose body holds this def -- and then up
	again, answering true at the first FunctionDefAst / LambdaAst and false at the
	first ClassDefAst."

	| node cls |
	node := parent.
	cls := nil.
	[node notNil and: [cls isNil]] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [cls := node] ifFalse: [node := node parent]].
	cls isNil ifTrue: [^ false].
	node := cls parent.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ false].
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irFileName___ [
	"The co_filename the IR method carries for tracebacks: the module's real
	path when known (CallAst>>sourcePath, set for the compile), else the
	``<grail>'' placeholder -- matching AbstractNode>>emitSourceFilenameLiteralOn:
	so an IR frame and a text frame name the same file."

	^ CallAst sourcePath ifNil: ['<grail>']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irFirstRefusedChildOf___: node locals: localSet [
	"Depth-first over node's instVars (skipping the parent back-pointer): the
	first refusing statement or load-context expression beneath it, or nil.
	The children are judged against node's ___irChildLocals___: -- the same
	set for every node but a comprehension, whose clause targets are locals
	of its own scope (cut 57)."

	| childLocals |
	"A node that carries its whole subtree by some OTHER transport -- a class
	statement, whose emit travels as compiled text (cut 76) -- answers false:
	nothing beneath it is judged as IR, so no node beneath it can be why it
	refused, and its own ___irRefusalDetail___: is the only useful answer."
	node ___irWalksChildrenForRefusal___ ifFalse: [^ nil].
	childLocals := node ___irChildLocals___: localSet.
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irRefusalInValue___: (node instVarAt: i) locals: childLocals)
				ifNotNil: [:r | ^ r]]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irFirstRefusedIn___: statements locals: localSet [
	statements do: [:stmt |
		(stmt ___irEligibleStatementLocals___: localSet) ifFalse: [
			^ self ___irRefusalIn___: stmt locals: localSet]].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irFlowBound___: boundIn locals: localSet [
	"The simple-statement rule, with one refinement: an UNDECORATED def may
	read its own name (recursion -- ``def fact(k): ... fact(k - 1)''), since
	the closure cannot run before the assignment that binds it completes; a
	decorated one keeps the plain rule, as the decorator call runs first and
	CPython raises NameError for a self-read there."

	| reads writes out |
	reads := Set new.
	self ___irReadLocalNamesInto___: reads locals: localSet.
	(decorator_list isNil or: [decorator_list isEmpty])
		ifTrue: [reads remove: name asString ifAbsent: []].
	(reads allSatisfy: [:r | boundIn includes: r]) ifFalse: [^ nil].
	writes := Set new.
	self ___irWriteLocalNamesInto___: writes locals: localSet.
	(writes allSatisfy: [:w | boundIn includes: w]) ifFalse: [^ nil].
	out := boundIn copy.
	(self ___irTopLevelWriteNames___: localSet) do: [:n | out add: n].
	^ out

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irGivenCount___: posLeaf offset: off on: aBuilder [
	"A fresh node for the positional count an arity message reports: the
	positional Array's size, plus the stripped receiver for a method (#1472).
	Plain ___irPosSize___:on: when there is no receiver to add back."

	off = 0 ifTrue: [^ self ___irPosSize___: posLeaf on: aBuilder].
	^ aBuilder send: #+ to: (self ___irPosSize___: posLeaf on: aBuilder)
		with: { aBuilder obj: off } env: 0

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irGuardedLocalNames___ [
	"The locals whose reads carry the unbound guard when the flow analysis fails
	(cut 72): every body local, plus a parameter the body deletes -- the text's
	___guardedLocalNeedsCheck___: skips only a parameter no ``del'' can unbind."

	| names deleted |
	names := OrderedCollection new.
	self ___irBodyLocalNames___ do: [:v | names add: v asSymbol].
	deleted := self deletedNamesInSubtree.
	self ___irLocalParamNames___ do: [:p |
		(deleted includes: p asSymbol) ifTrue: [names add: p asSymbol]].
	^ names

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irIneligibilityReason___ [
	"Why this def is NOT IR-eligible -- the first refusing test, as a Symbol --
	or nil when it is eligible.  ___irEligible___ is ``isNil'' of this; the
	census (importlib ___irCensus___) tallies the Symbols so the missing shapes
	can be ranked by the number of real defs they block.  A body refusal names
	the first refusing node (___irBodyReason___:): the refusing node's own
	detail for a handled class refusing one particular form
	(#'nestedDef:leafNameCollision', #'TryAst-asTargetNotLocal'), the
	default #'shape:<Class>' where a class names no detail.  A reason under
	the ``invariant:'' prefix is one only a broken parser or compile-context
	invariant, or a raising predicate, can produce (P1.3; AbstractNode class
	>> ___irIsInvariantReason___:)."

	| localSet |
	"Module-level defs only: compiled onto moduleClassBeingCompiled, not a
	Python class's metaclass (classBeingCompiled), so private-name mangling is a
	no-op and moduleMethodSelector matches the pre-registered arity stub."
	"...or a method of a class a DOIT defines, built while the doit is built
	through IR (plan P5.4): no module class, and the doit's names are its
	leaves (PyMethodIRBuilder >> leafFor:)."
	(CallAst moduleClassBeingCompiled isNil
		and: [CallAst classBeingCompiled isNil or: [ModuleAst ___irBuildingDoit___ not]])
			ifTrue: [^ #notModuleLevel].
	"A class-body method (classBeingCompiled set): the same rules below, plus
	the method-mode conditions -- see ___irMethodModeReason___ (which also
	keeps methods on the simple-positional selector for now)."
	CallAst classBeingCompiled notNil ifTrue: [
		(self ___irMethodModeReason___) ifNotNil: [:r | ^ r]].
	"A fixed-arity signature, or a non-simple one whose varargs ``_name:kw:''
	form the emitter builds (___irSignatureReason___ names the part it cannot)."
	self ___irUsesVarargsForm___ ifTrue: [
		self ___irSignatureReason___ ifNotNil: [:r | ^ r]].
	"A GENERATOR body no longer refuses (cut 53): it is emitted as the text's
	wrapper -- ``PythonGenerator withBlock: [:___gen___ | [body. None] on:
	PythonReturn do: [...]] name:qualname:code:'' -- with every ``yield'' the
	same ___gen___ send and every ``return'' the PythonReturn signal
	(___emitIRWrappedBodyOn___:).  An ASYNC def is the same wrapper over
	PythonCoroutine / PythonAsyncGenerator (___lazyWrapperClass___), with
	``await'' / ``async for'' / ``async with'' the text's ___gen___ sends
	(cut 54; AwaitAst, AsyncForAst, AsyncWithAst).
	hasReturnBlocking is deliberately NOT consulted for a plain body: it is a
	TEXT-SYNTAX constraint -- GemStone's parser rejects statements after ``^'',
	so a return inside try/finally must compile to a PythonReturn signal THERE.
	IR has no parser: returnFromHome unwinds directly and ensure-family blocks
	run on any unwind, so a return through an IR try/finally or with runs the
	finally / __exit__ natively."
	"No decorators yet -- they emit runtime statements the IR path does not
	produce.  PEP 695 TYPE PARAMS NO LONGER REFUSE (this cut): a def that
	compiles to a METHOD emits nothing at all for them, because the cascade
	that carries them is an ExecBlock method and only the closure form can
	take it.  ANNOTATIONS DO NOT REFUSE (cut 47): the
	method body never sees them.  A module def's ``__annotate__'' is stamped
	on the module instance by the def STATEMENT (printSmalltalkOn:'s
	``___setFunctionAnnotations___:annotate:''), a class method's by
	ClassDefAst's stamp loop, both as text statements emitted around the
	compiled method whichever path built it, and neither
	generateModuleMethodSourceOn: nor generateMethodSourceOn: reads
	``returns'' or a parameter's annotation.  Refusing them kept 1140 stdlib
	class methods and 258 top-level defs on text for nothing.

	DECORATORS DO NOT REFUSE EITHER (cut 48), for the same reason: Grail
	compiles the def to a real method FIRST and applies the decorators over
	it afterwards, as text statements -- a module def's by its statement
	(printModuleDecoratorsOn:, storing A(B(f)) in the module slot that every
	bare call probes first), a class method's by ClassDefAst's decorator loop
	(printMethodDecoratorsOn:..., ``Cls.m := A(B(Cls.m))'' over the compiled
	method, the base an UnboundMethod resolved by selector).  The method
	source is the same decorated or not; the decorator-specific SOURCES
	(requires_resource / cpython_only skip bodies, the property deleter
	redirect) are separate ClassDefAst branches this predicate is never asked
	about, a @property getter is the plain unary method plus a synthesized
	text setter, and a self-send to a decorated sibling already takes the
	attribute path (classSelfSendSelector).  353 stdlib methods + 70 defs.

	``@bigmemtest'' and its family USED TO BE REFUSED here, and the reason was
	a defect rather than a shape.  applyBigmemtestDefaultIfNeeded rewrites the
	def before codegen, injecting a synthetic ``size'' default; that node had
	no source position, and PyMethodIRBuilder>>atNode: computes
	``beginPosition - sourceBase + 1'', so the IR build raised ``nil does not
	understand #-'' and fell back to text -- four fallbacks in the test-corpus
	census, turned into a refusal to keep the census honest.  The synthetic
	node now carries the def's own extent, which is what CPython would blame
	for a default evaluated at definition time, so there is nothing left to
	refuse."
	"PEP 695 TYPE PARAMETERS NO LONGER REFUSE HERE (this cut).  For a def that
	compiles to a METHOD -- a top-level def or a class-body one -- the text
	emits NOTHING for them: ``___pyTypeParams___:'' is an ExecBlock method, so
	the only shape that can carry it is the closure form, and
	printSmalltalkOn:'s cascade for it sits in that branch alone.  Measured on
	``def identity[T](obj: T) -> T'' at module scope and on a method: the
	generated text mentions the parameter names nowhere.

	So there was nothing for the IR path to reproduce, and refusing was
	conservatism rather than a gap.  Neither path carries the names IN THE
	METHOD: they ride a class-side ___methodTypeParamsTable___ that the module
	and class compiles emit for both paths alike (BoundMethod / UnboundMethod >>
	__type_params__ read it).

	The NESTED form DOES carry them, and that emit is in
	___emitIRNestedSpecsOn___-land; see ___irNestedDefReasonUnguarded___."
	"A parameter spelled like a Smalltalk pseudo-variable (``def NoReturn(self,
	parameters)'' at module level, typing's 23) is carried under the text's
	transport identifier since cut 70 (___irLeafNameFor___:), so it no longer
	refuses; a reassigned or deleted one is a transport argument and a temp
	(cuts 29 / 32)."

	"A ``global x'' declaration (cut 69) is fine: the parser removes the name
	from the body's variables and registers it in the module scope, so a read
	takes the module load kind and a store the module-store branch
	(AssignAst>>___irModuleStoreTarget___:), both the text's routes.  A
	``nonlocal'' declaration is an enclosing-cell reference and still refuses
	(through the name's own predicates)."

	"Body statements + the values they carry must all be emittable.  localSet =
	parameters + body-locals (names the function assigns); a bare-name read
	resolves to a local iff it is in localSet, else the def is ineligible."
	localSet := self ___irLocalNameSet___.
	(self ___irBodyEligibleWithLocals___: localSet)
		ifFalse: [^ self ___irBodyReason___: localSet].
	"The bound-before-read analysis (___irAssignFlowSafe___:) no longer gates
	eligibility (cut 72): a def it cannot prove is built with the text's
	unbound guard on every body-local read instead (___irGuardedLocalNames___,
	PyMethodIRBuilder>>guardLocals:), which is what the text emits for EVERY
	such read; a proven def keeps its bare reads."
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irLambdaBelowHoldsBareSuper___: node [
	"Is there a zero-argument ``super()'' inside the body of a LAMBDA anywhere
	under node?  See ___irNestedDefReasonUnguarded___: for why a lambda is the
	one nested scope whose bare super() this def must refuse."

	node isNil ifTrue: [^ false].
	node isString ifTrue: [^ false].
	(node isKindOf: SequenceableCollection) ifTrue: [
		^ node anySatisfy: [:each | self ___irLambdaBelowHoldsBareSuper___: each]].
	(node isKindOf: AbstractNode) ifFalse: [^ false].
	((node isKindOf: LambdaAst) and: [self ___irNestedBodyBareSuperCall___: node body])
		ifTrue: [^ true].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irLambdaBelowHoldsBareSuper___: (node instVarAt: i)) ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irLeafNameFor___: aName [
	"The Smalltalk leaf name for the Python local aName: the text's transport
	identifier -- an underscore prefix for the six pseudo-variables, the name
	itself otherwise (NameAst class>>___transportIdentifierFor___:)."

	^ (self isSmalltalkReservedIdentifier: aName asString)
		ifTrue: [(NameAst ___transportIdentifierFor___: aName) asSymbol]
		ifFalse: [aName asSymbol]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irLeafNamesCollide___: aCollectionOfNames [
	"True when two distinct Python names in aCollectionOfNames would want the
	SAME Smalltalk temp -- a def binding both ``self'' and ``_self'', whose
	transport identifiers are both ``_self''.  The text aliases them onto one
	temp (printSmalltalkOn: dedups body variables against the transport
	spelling); the IR refuses instead, so the two names cannot silently share
	a binding."

	| seen |
	seen := Set new.
	aCollectionOfNames do: [:n |
		| leaf |
		leaf := (self ___irLeafNameFor___: n) asString.
		(seen includes: leaf) ifTrue: [^ true].
		seen add: leaf].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irLocalNameSet___ [
	"Parameters + body-locals, as a Set of Strings."

	| set |
	set := Set new.
	self ___irLocalParamNames___ do: [:p | set add: p].
	self ___irBodyLocalNames___ do: [:v | set add: v].
	^ set

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irLocalParamNames___ [
	"Every bound parameter name that is a LOCAL of the built method -- all of
	them for a module def (___irAllBoundParamNames___: positional, *vararg,
	keyword-only, **kwarg), all but the receiver for a method, which the
	Smalltalk receiver carries and which must not be judged as a local (it is
	a reserved identifier and is never a temp).  As Strings."

	| names |
	names := self ___irAllBoundParamNames___ collect: [:p | p asString].
	self ___irStripsReceiver___ ifFalse: [^ names].
	self allParameterNames isEmpty ifTrue: [^ names].
	"A REBOUND receiver IS a local: the method carries it in a transport temp
	rather than as the Smalltalk receiver, so ``self = None'' is an ordinary
	store to a local and the statement rules must see it as one.  Without this
	the eligibility ran with the name absent and every such method refused one
	step later, as AssignAst:target-NameAst rather than method:selfRebound --
	the census moving a row instead of closing it is what showed this up."
	self ___irSelfReboundName___ ifNotNil: [^ names].
	^ names reject: [:p | p = self allParameterNames first asString]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irMethodBodyCoreOn___: aClass install: installBool [
	"The method build itself.  installBool true generates the method and installs
	it in aClass's env-1 dictionary, answering the GsNMethod, as every seam has;
	false stops with the IR built and answers the BUILDER, whose
	___irRegenerateOn___: then generates a method per class -- cut 79's REUSABLE
	build, for a method-local class that does not exist yet and will exist many
	times."

	| builder lastStmt moduleSrc defBegin defEnd module reassigned transports |
	builder := PyMethodIRBuilder
		class: aClass selector: self ___irSelector___ env: 1.
	"install:false is cut 79's SHARED build, whose aClass is importlib's stand-in
	-- the real class is made afresh by the enclosing def's helper on every call.
	A ``__slots__'' read is the one leaf in the tree that names its class (by
	offset), so those offsets wait for ___irRegenerateOn___:."
	installBool ifFalse: [builder deferInstVars].
	"Attach the def's Python source + node offsets so step points and tracebacks
	speak Python natively (no ___curPos___ text; see
	BaseException>>___derivePythonLineForMethod___:ip:).  The source is the def's
	slice VERBATIM.  sourceBase rebases each node's absolute beginPosition into
	that slice, so it is defBegin.

	It is NOT prefixed with (beginLine - 1) newlines, which an earlier reader of
	this comment will remember; padding used to be what made a line count come
	out absolute, at the cost of copying the whole prefix per def.  Nothing
	replaces it at THIS end: lineNumber is set below for the method's debug info
	but does not reach the generated method, so both the VM's _lineNumberForIp:
	and a line count over the attached source answer the DEF-RELATIVE line.  The
	absolute line is recovered downstream from the position map, which stores
	each node's own beginLine -- BaseException>>___irPythonLineForMethod___:ip:."

  module := self module .
	moduleSrc := module source .
	defBegin := self beginPosition.
	defEnd := (self endPosition ifNil: [moduleSrc size]) min: moduleSrc size.
	(moduleSrc notNil and: [defBegin notNil and: [defBegin >= 1 and: [defBegin <= defEnd]]])
		ifTrue: [ | fctSource |
      fctSource := moduleSrc copyFrom: defBegin to: defEnd .
      fctSource last == Character lf ifFalse:[ fctSource lf ].
      "Maglev's file and line instVars within GsNMethod debugInfo were removed, so append..."
      "A DOIT's module has no path: its file is the compile's (plan P5.4)."
      fctSource add:'# line '; add: beginLine asString; add: ' file ';
        add: (module path ifNil: [AbstractNode ___sourceFilename___]) asString ; lf  .
      builder sourceString: fctSource fileName: (self ___irFileName___) line: beginLine .
			builder sourceBase: defBegin. ].
	"A reassigned parameter cannot be the method argument (Smalltalk args are
	read-only; comgen refuses the store outright), so it arrives under a
	TRANSPORT name and is copied into a temp of its own name before the body
	runs -- the text's ``_x'' argument and ``x := _x'' opener.  The transport is
	``_x'' unless that collides with another parameter, a body local or a module
	instVar, else ``___<i>''; reads of ``x'' in the body resolve to the temp
	because it is what leafFor: answers for #x."
	self ___irUsesVarargsForm___ not
		ifTrue: [
			reassigned := self ___irReassignedParamNames___.
			transports := OrderedCollection new.
			self ___irBuildParamNames___ doWithIndex: [:p :i |
				(reassigned includes: p asString)
					ifTrue: [
						| tname |
						tname := self ___irTransportNameFor___: p index: i.
						builder argNamed: tname asSymbol.
						transports add: p asString -> tname]
					ifFalse: [builder argNamed: p asSymbol leafName: (self ___irLeafNameFor___: p)]].
			transports do: [:assoc |
				builder tempNamed: assoc key asSymbol leafName: (self ___irLeafNameFor___: assoc key)].
			"Body-locals become method temps (registered by Python name so a Name
			load / Assign target resolves to the leaf); a local spelled like a
			pseudo-variable carries the text's transport identifier (cut 70)."
			self ___irBodyLocalNames___ do: [:v |
				builder tempNamed: v asSymbol leafName: (self ___irLeafNameFor___: v)].
			transports do: [:assoc |
				builder add: (builder
					assign: (builder leafFor: assoc key asSymbol)
					from: (builder localVar: assoc value asSymbol))].
			"``def h()'': the receiver is an argument it does not take (#1434)."
			(self ___irStripsReceiver___ and: [self ___refusesReceiver___]) ifTrue: [
				builder atNode: self.
				self ___emitIRReceiverRefusalOn___: builder pos: nil kw: nil]]
		ifFalse: [
			"The varargs ``_name:kw:'' form (defaults, *args, **kwargs, keyword-only
			parameters): the method's two arguments are the positional Array and
			the keyword dict, EVERY parameter is a temp the binding prologue fills
			from them, so none is a method argument and none needs a transport.
			A class-body method takes this form under compilesAsVarargs -- which
			also routes a simple-positional ``__init__'' here, as the text does
			(cut 44; ___irUsesVarargsForm___)."
			self ___emitIRVarargsPrologueOn___: builder].
	"A ``@smalltalk'' forwarder has no Python body to build: the arguments are
	declared above (a forwarder is fixed-arity by construction), and the body
	is the one forwarding send."
	(self isSmalltalkForwarder and: [self ___irMethodMode___]) ifTrue: [
		self ___emitIRSmalltalkForwarderOn___: builder.
		^ installBool ifTrue: [builder install] ifFalse: [builder]].
	"A method that REBINDS its receiver carries it in a temp instead; the flag
	set by ___irMethodBodyOn___:install: has already made every receiver fast
	path stand down for this build."
	self ___irSelfReboundName___ ifNotNil: [:nm |
		self ___emitIRSelfTransportOn___: builder name: nm].
	"Reads of a body local the flow analysis cannot prove bound carry the
	text's unbound guard (cut 72); a proven def keeps bare reads -- EXCEPT for
	a local that a nested def closes over, which lives in a cell something
	outside the frame can empty, so no flow proof can speak for it."
	(self ___irAssignFlowSafe___: self ___irLocalNameSet___)
		ifTrue: [ | celled |
			celled := self ___irCellCapturedLocalNames___ copy.
			"...and one a nested def can DELETE (``nonlocal x; del x''), for
			the same reason: the unbind happens outside this frame's flow."
			self ___irNestedDeletedLocalNames___ do: [:n | celled add: n].
			celled isEmpty ifFalse: [builder guardLocals: celled]]
		ifFalse: [builder guardLocals: self ___irGuardedLocalNames___].
	"A generator / coroutine body does not run on call: the method answers the
	lazy wrapper over a block holding the body (cut 53)."
	self ___wrapsBody___ ifTrue: [
		self ___emitIRWrappedBodyOn___: builder.
		^ installBool ifTrue: [builder install] ifFalse: [builder]].
	lastStmt := nil.
	body body do: [:stmt |
		lastStmt := stmt.
		stmt ___emitIRStatementOn___: builder].
	"A body that does not end in an explicit return still returns None."
	(lastStmt notNil and: [lastStmt isUnconditionalReturn])
		ifFalse: [builder add: builder returnNone].
	^ installBool ifTrue: [builder install] ifFalse: [builder]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irMethodBodyOn___: aClass install: installBool [
	"Set CallAst>>selfParameterRebound for the WHOLE build when this method
	rebinds its receiver, as generateMethodSourceOn: sets it around
	printBodyOn:.  With it true, isSelfReference: answers false, so every
	receiver fast path the emits reach through ___irIsSelfReceiver___ -- the
	instVar read and store, the fixed-arity self-send, the inferred-slot
	accessor -- degrades to the generic object path.  That IS the semantics of a
	rebound local, and doing it here rather than at each call site is what keeps
	the two build entry points (___irBuilderFor___: and
	___installIRMethodBodyOn___:) from having to agree separately."

	| savedRebound |
	savedRebound := CallAst selfParameterRebound.
	self ___irSelfReboundName___ ifNotNil: [CallAst selfParameterRebound: true].
	^ [self ___irMethodBodyCoreOn___: aClass install: installBool]
		ensure: [CallAst selfParameterRebound: savedRebound]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irMethodLocalClassMethodReason___ [
	"Why a def of a NON-module-scope class may not be built as an IR method, or
	nil when it may (cut 79).

	The one shape admitted is a method of a METHOD-LOCAL class -- a ``class''
	statement inside a def, which cut 76 carries as a helper method.  Its
	method bodies are the SAME shape as a module-level class's: read off the text
	path, the only differences are the qualname prefix in the argument-error
	literals (``f.<locals>.C.get'' for ``C.get''), a captured enclosing local read
	through the class's cell (___classCell___:of:; still refused, as
	NameAst:classCell), and super / __class__ (refused already as
	CallAst:super-methodLocalClass / NameAst:__class__-methodLocalClass).  So the
	body needs no new emit; what differs is the LIFETIME, and importlib's shared
	registration answers that -- the method is built ONCE at emit time and the
	same GsNMethod is shared into each class the helper creates.

	Refused, each exit a census row:

	  * no module class -- an exec/eval doit's class, which has no transport
	    helper at all (``method:doitScopeClass'');
	  * a def with NO enclosing ClassDefAst at all
	    (``invariant:method-noEnclosingClass'', P1.3).  This row used to be
	    ``method:classInClassBody'', a class nested directly in another class
	    body; the static-chain and reaches-a-def tests admitted every such
	    chain (69 -> 1 -> 0).  Given an enclosing class those two tests are
	    complementary -- no def or lambda above it, or one -- so the exit is
	    taken only without one, and a method-mode def is judged only from its
	    own class's method loops.  An INVARIANT, not a shape.

	    THOSE TWO USED TO SHARE ONE ROW NAME, ``method:classNotAtModuleScope'',
	    and that hid which of them the ranking was actually about: they are
	    different shapes with different fixes, and a single number cannot say
	    whether the next cut should teach the class-body value path to carry a
	    shared build or teach a doit scope to have a transport helper at all.
	    Split so the census answers that instead of being read as one item.

	A class with its own ``__slots__'' USED TO BE a third refusal here
	(``method:methodLocalSlots'').  A slot read is an instVar leaf resolved BY
	OFFSET against the class the method is built on (cut 51), and the shared
	build has no such class: it does not exist at emit time, its base is a
	runtime expression, and every call of the enclosing def makes a new one.
	The cut answers that by deferring the OFFSET rather than the whole method --
	the leaf is data in the node tree, so ___irRegenerateOn___: rewrites it per
	class just before generating, and a name the real class turns out not to
	carry raises there and takes the ordinary text fallback.

	A class statement INSIDE such a method was a fourth refusal
	(``method:methodLocalNestedClass'', an undocumented exit through
	___irSubtreeContainsClassDef___).  #983 removed it on the grounds that the
	inner class takes the same compiled-text transport it takes anywhere else.

	IT DID NOT, QUITE.  That transport compiles its helper onto ``aBuilder
	targetClass'', which for this shape is the stand-in a shared build carries
	instead of a class -- so the helper landed where the method would never
	look and test.test_datetime raised a DNU under the flag (bisected to #983,
	cut note 128).  The transport now DEFERS the helper for a shared build and
	files it per class in ___irRegenerateOn___:, which is what makes the claim
	true rather than nearly true."

	(CallAst moduleClassBeingCompiled isNil and: [ModuleAst ___irBuildingDoit___ not])
		ifTrue: [^ #'method:doitScopeClass'].
	(self ___irEnclosingClassIsMethodLocal___
		or: [self ___irEnclosingClassChainIsStatic___
		or: [self ___irEnclosingClassChainReachesADef___]]) ifFalse: [^ #'invariant:method-noEnclosingClass'].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irMethodMode___ [
	"True while this def is being judged / built as a METHOD of a Python class
	(ClassDefAst's emit, or the deferred build under its snapshotted context)
	rather than as a module-level def."

	^ CallAst classBeingCompiled notNil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irMethodModeReason___ [
	"The method-mode conditions of cut 36, or nil when this class-body def may
	be built as an IR method.  Deliberately narrow -- a PLAIN instance method
	of a module-level class whose receiver is named ``self'', never rebound,
	on a class without __slots__ -- so that every emit the body needs is one
	the text path spells the same way for a module def or in one of the few
	self-receiver shapes cut 36 added (the ``self.x'' dynamic-instVar-first
	load, ``self.m(...)'' fixed-arity self-sends, module names through the
	module instance).  Each exit is a census row (``method:...'')."

	"A plain instance method, or (cut 61) a @classmethod: the parser re-classes
	the latter as ClassFunctionDefAst, the text compiles it from the SAME
	per-method source generator with ``cls'' as the receiver name and installs
	it on the metaclass -- so the IR build is the same method built onto
	``<cls> class''.  @staticmethod (module-form source, no receiver) and the
	conditional-def value shapes stay on text."
	(self class == InstanceFunctionDefAst
		or: [self class == ClassFunctionDefAst or: [self class == StaticFunctionDefAst]])
			ifFalse: [^ #'method:notPlainInstanceMethod'].
	"A method of a class a DOIT defines is built through IR while the doit is
	(plan P5.4), its free names the doit's (PyMethodIRBuilder >> leafFor:);
	one compiled as text, in a doit that fell back, stays text."
	(ModuleAst compilingDoitScope notNil and: [ModuleAst ___irBuildingDoit___ not])
		ifTrue: [^ #'method:doit'].
	CallAst classDefIsModuleScope == true ifFalse: [
		"A METHOD-LOCAL class's methods are built too (cut 79); every OTHER
		non-module-scope class still refuses -- see
		___irMethodLocalClassMethodReason___."
		self ___irMethodLocalClassMethodReason___ ifNotNil: [:reason | ^ reason]].
	CallAst inClassBodyValueEmit == true ifTrue: [^ #'method:valueEmit'].
	"A @staticmethod (cut 67) has no receiver: the module-form build onto the
	metaclass, so none of the receiver conditions below apply.  The text's
	static loop clears selfParameterName, so no name maps to the receiver."
	self class == StaticFunctionDefAst ifTrue: [
		"An INVARIANT (P1.3): ClassDefAst's static loop clears
		selfParameterName before it judges, and it is the only loop that judges
		a StaticFunctionDefAst."
		CallAst selfParameterName isNil ifFalse: [^ #'invariant:method-staticWithReceiverName'].
		^ self ___irMethodModeTailReason___].
	"A def that declares NO parameter at all (``def m(*args)'',
	``def __class_getitem__(*args, **kwargs)'' -- how the corpus spells a hook
	that wants the receiver in args[0]).  There is no name for the receiver, so
	nothing in the body can map to it and the prologue is the text's other
	branch, which ___emitIRVarargBindingOn___:pos:names:receiverFirst: now spells: the
	receiver prepended into the *vararg tuple rather than dropped.

	Still refused when the body NAMES the receiver.  With no parameter of its
	own, such a name is the ENCLOSING method's ``self'' captured by a
	method-local class, and the text compiles a captured receiver to bare
	Smalltalk ``self'' -- so the two paths would have to agree on which object
	that is, and this cut does not need to settle it to close the row.
	___namesEnclosingReceiver___: over-approximates on purpose: it asks whether
	the body names the receiver anywhere, so its errors are refusals, never
	wrong answers."
	"ONLY WHILE A NAME STILL MAPS TO THE RECEIVER.  ClassDefAst clears
	selfParameterName for such a def when the carried-over name is an
	enclosing function's local (test_copy's ``def __reduce__(*args):
	self.fail(...)'' in a method-local class), so the read is a class-cell
	read in both paths and nothing is left to agree on.  What still refuses is
	a name that the text maps to the receiver although the def took none --
	a module-level class's ``def m(*args): return self'', where CPython reads
	a global."
	self allParameterNames isEmpty ifTrue: [
		(CallAst selfParameterName notNil
			and: [self ___namesEnclosingReceiver___: CallAst selfParameterName])
				ifTrue: [^ #'method:noSelfNamesReceiver'].
		"``super()'' with NO declared parameter is CPython's ``super(): no
		arguments'' RuntimeError arm -- its check is on co_argcount, and there
		is no argument 0 to take the receiver from.  The IR super shapes (cut
		55) emit the method's own receiver instead, which would answer a working
		super where CPython raises.  SuperPreconditionErrorsTestCase >>
		testAZeroParameterMethodIsCallableThroughItsClass pins that message, and
		caught this exact widening."
		"NO LONGER REFUSED.  ___emitIRSuperZeroOn___: now emits CPython's
		precondition 1 -- ``Super @env1:___noArguments___'', the text's own
		arm -- when the enclosing def declares no positional parameter, which
		is a COMPILE-TIME fact.  This refusal was standing in for that
		missing arm: without it the shape reached the proxy and answered a
		working super where CPython raises, which is what
		SuperPreconditionErrorsTestCase >>
		testAZeroParameterMethodIsCallableThroughItsClass caught."
		^ self ___irMethodModeTailReason___].
	"The receiver is the def's FIRST parameter whatever it is called (cut 60):
	ClassDefAst switches selfParameterName to it per def, the text's
	isSelfReference: maps every read of that name to Smalltalk ``self'', and
	the snapshot the seam takes carries the same name to the deferred build.
	Refused only when the two disagree -- a def with no plain positional
	parameter keeps the class-wide name, which is not this def's receiver."
	"An INVARIANT (P1.3), not a shape: with a parameter, both the instance and
	the classmethod loop of ClassDefAst set selfParameterName to exactly this
	expression before judging, and the deferred build restores that snapshot."
	CallAst selfParameterName == self allParameterNames first asSymbol
		ifFalse: [^ #'invariant:method-receiverNameMismatch'].
	"A REBOUND receiver no longer refuses: the method carries it in a transport
	temp and every receiver fast path stands down for the body
	(___irSelfReboundName___, ___emitIRSelfTransportOn___:name:), which is the
	pair generateMethodSourceOn: emits.

	A DELETED one no longer does either (P1.2).  This used to say ``del self''
	did not compile on the text path; measured, it does -- generateMethodSourceOn:
	carries a deleted receiver in the same transport temp as a rebound one, and
	``del self; self'' raises UnboundLocalError, which is CPython's answer.
	___irSelfReboundName___ already counts a ``del'' as a rebind, so the IR
	build takes the transport temp too, DeleteAst nils it as it nils any local,
	and the read after it carries the unbound guard (___irGuardedLocalNames___
	keeps a deleted parameter)."
	^ self ___irMethodModeTailReason___

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irMethodModeTailReason___ [
	"The method-mode conditions that do not concern the receiver -- shared by
	the receiver-bearing shapes and the @staticmethod shape (cut 67)."

	"A ``@smalltalk'' FORWARDER is built too (P1.2): its whole body is one
	env-0 perform on the receiver, ___emitIRSmalltalkForwarderOn___:, the
	text's generateSmalltalkForwarderSourceOn:argCount: send for send.  Still
	refused when that generator would RAISE (a varargs signature, a target
	selector of the wrong arity -- the text's compile-time error is the answer
	there, and it comes from the fallback), or when the text's header selector
	is not the one the IR would install under (a private name, which the text
	header leaves unmangled)."
	self isSmalltalkForwarder ifTrue: [
		self ___irSmalltalkForwarderBuildable___ ifFalse: [^ #'method:smalltalkForwarder']].
	"A method on the varargs selector (defaults, *args, keyword-only, and
	``__init__'' always -- compilesAsVarargs) is built by the cuts 40-43
	prologue in method mode since cut 44: the receiver is the Smalltalk
	receiver, ``positional'' / ``kwargs'' the two arguments, every other
	parameter a temp (___emitIRVarargsPrologueOn___:)."
	"A __slots__ class no longer refuses (cut 51): ``self.x'' for a slot reads
	and writes the mangled named instVar through an instVar leaf resolved at
	install time against the class the method is built on.  The augmented
	store to an attribute is refused for every receiver still
	(AugAssignAst:target-AttributeAst), slots included."
	"The backing class's named instVars do NOT matter here (cut 45; they did
	until then: ``method:unknownInstVars'' refused every class not rooted at
	PythonInstance, 1152 stdlib methods, and ``method:instVarShadow'' the rest).
	The text keeps its locals in an outer block whenever one is spelled like an
	instVar, because a METHOD temp shadowing an instance variable is a
	CompileError for the source compiler; the IR has no name resolution -- a
	temp and an instVar are distinct leaves whatever they are called -- and
	generateFromIR: accepts the method (measured: a temp ``xval'' on a class
	with instVar ``xval'' compiles, answers its own value and leaves the instVar
	untouched).  Every read and write of the local resolves to the temp, which
	is exactly the text's block-temp semantics."
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irModuleDefStatementReason___ [
	"Why this TOP-LEVEL def's statement cannot be built through IR at module
	scope (___emitIRModuleDefStatementOn___:), as a census Symbol, or nil when
	it can.  The statement evaluates only the def's HEADER -- its decorators,
	and the annotation and default expressions it wraps in blocks -- in the
	module's scope, which has no locals; its body is the module class's
	method, judged by its own seam.  Asked in the module body's emit context
	(ModuleBodySeam class >> irRefusalOf:).  Guarded: eligibility never
	raises."

	^ [
		(decorator_list ifNil: [#()]) do: [:d |
			(self ___irNestedDecoratorRefusal___: d locals: Set new)
				ifNotNil: [:r | ^ ('moduleDef:' , (r asString copyReplaceAll: 'nestedDef:' with: '')) asSymbol]].
		(self ___defaultedPositionalParams___ , self ___defaultedKeywordOnlyParams___) do: [:pair |
			((pair at: 2) ___irEligibleValueLocals___: Set new)
				ifFalse: [^ #'moduleDef:defaultExpr']].
		(self hasAnnotations and: [(self ___irAnnotationsEligible___: Set new) not])
			ifTrue: [^ #'moduleDef:annotationExpr'].
		nil]
		on: Error do: [:ex |
			(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
			ex return: #'invariant:moduleDef-probeRaised']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedBodyBareSuperCall___: node [
	"Does a ZERO-ARGUMENT ``super()'' call occur anywhere under node, nested
	scopes included?

	The shape test the blanket name test above used to stand in for.  A call
	with arguments names its class and object outright and needs none of the
	machinery a bare super() does, so only the bare one refuses the closure;
	see ___irNestedDefReasonUnguarded___ for the measurement that narrowed it.

	Keywords count as arguments for this purpose -- ``super(**kw)'' is not the
	zero-argument rewrite either, and the ordinary call path emits it."

	node isNil ifTrue: [^ false].
	node isString ifTrue: [^ false].
	(node isKindOf: SequenceableCollection) ifTrue: [
		^ node anySatisfy: [:each | self ___irNestedBodyBareSuperCall___: each]].
	(node isKindOf: AbstractNode) ifFalse: [^ false].
	((node isKindOf: CallAst)
		and: [(node function isKindOf: NameAst)
		and: [node function id asSymbol == #'super'
		and: [(node arguments ifNil: [#()]) isEmpty
		and: [(node keywords ifNil: [#()]) isEmpty]]]]) ifTrue: [^ true].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irNestedBodyBareSuperCall___: (node instVarAt: i)) ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedBodyMentions___: aSymbol in: node [
	"Does a NameAst spelled aSymbol occur anywhere under node (nested scopes
	included -- a lambda or deeper def inside this def reads the same
	binding)?"

	node isNil ifTrue: [^ false].
	node isString ifTrue: [^ false].
	(node isKindOf: SequenceableCollection) ifTrue: [
		^ node anySatisfy: [:each | self ___irNestedBodyMentions___: aSymbol in: each]].
	(node isKindOf: AbstractNode) ifFalse: [^ false].
	((node isKindOf: NameAst) and: [node id asSymbol == aSymbol]) ifTrue: [^ true].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irNestedBodyMentions___: aSymbol in: (node instVarAt: i)) ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedDecoratorRefusal___: deco locals: localNames [
	"printDecoratorReceiverOn:deco:'s branches, in ITS order, as the census
	row that refuses, or nil when the decorator is emittable.  A bare-name
	decorator (the parser records those as Symbols) that names a class-body
	sibling is refused (the class-attribute load is not emitted here); a
	module variable no local shadows loads through the module instance
	(___decoratorNameIsModuleGlobal___:); otherwise the bare identifier -- an
	enclosing local, or a resolvable global -- unless a doit would need the
	runtime NameError lookup.  An expression decorator is judged as a value of
	the enclosing scope.

	This was ONE row, `nestedDef:decorator', and it lumped four causes with
	four different owners (P1.3): an expression the IR cannot emit (a
	pass-up), a class-body sibling (P3), a doit's runtime lookup (P5), and a
	bare name nothing here can read -- an enclosing function's local beyond a
	method-local class, which the text reads through the class cell, or a
	class attribute named from inside a method, which CPython answers with
	NameError."

	(deco isKindOf: Symbol) ifFalse: [
		^ (deco ___irEligibleValueLocals___: localNames)
			ifTrue: [nil] ifFalse: [#'nestedDef:decorator-expr']].
	(CallAst classBodyDecoratorScope notNil
		and: [CallAst classBodyDecoratorScope value includes: deco asSymbol])
			ifTrue: [^ #'nestedDef:decorator-classBodySibling'].
	(self ___decoratorNameIsModuleGlobal___: deco) ifTrue: [^ nil].
	"A doit's name nothing binds is its runtime lookup
	(___emitIRDecoratorValue___:on:, plan P5.1)."
	(self ___decoratorNameNeedsRuntimeLookup___: deco) ifTrue: [^ nil].
	"A name nothing static binds -- a star import, ``globals().update'', a
	binding made at run time -- is the text's late module-name read
	(___printDecoratorNameOn___:name:, #1517), which ___emitIRDecoratorValue___:on:
	spells the same way (P1.2: one cause of nestedDef:decorator)."
	(self ___decoratorNameIsUnboundInModule___: deco) ifTrue: [^ nil].
	(localNames includes: deco asString) ifTrue: [^ nil].
	(NameAst isResolvableSymbol: deco asSymbol) ifTrue: [^ nil].
	^ (CallAst classBeingCompiled notNil
		and: [self ___headerLocalBeyondClass___: deco asSymbol])
			ifTrue: [#'nestedDef:decorator-classCell']
			ifFalse: [#'nestedDef:decorator-unresolvedName']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedDefCount___ [
	"How many defs and lambdas this def's body nests (for the census: every one
	is a method the IR path cannot reach until nested defs are transported)."

	^ self ___irCountNestedDefsIn___: body

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedDefReason___: localNames [
	"Why this NESTED def cannot be emitted as a closure block inside its
	enclosing IR method, as a census Symbol (``nestedDef:...''), or nil when it
	can.  Guarded: eligibility never raises."

	^ [self ___irNestedDefReasonUnguarded___: localNames]
		on: Error do: [:ex | #'invariant:nestedDef-probeRaised']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedDefReasonUnguarded___: localNames [
	"The text's closure form (printSmalltalkOn:'s non-module branch) is

	    <name> := ([| ___default_p___ | ___default_p___ := <expr>.     (defaults only)
	        [:___positional___ :___kwargs___ | | <params> <locals> |
	            <arg-count / missing checks; p := positional[i] / kwargs['p'] / default>
	            [ [ stmts ] value. None ] on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue]
	        ]] value) shallowCopy
	            ___pyNamed___: 'name' [doc: '...']; ___pyModuleNamed___: 'mod';
	            ___pyQualname___: 'outer.<locals>.name'; ___pyCode___: (...);
	            ___pySig___: {...}; ___pyClosure___: { (PyCell reader: [x]) ... }.
	    <name> := deco value: { <name> } value: nil.                     (per decorator)

	Admitted (cut 64): a plain (or async / generator) def whose name is a local
	of the enclosing scope, with positional / positional-only parameters,
	defaults (evaluated in the ENCLOSING scope, so they may read its locals),
	*args and **kwargs, a docstring, decorators that are enclosing locals,
	module names, resolvable globals or emittable expressions, and a body every
	statement of which is emittable against the nested scope's locals (the
	enclosing locals plus its own parameters and body locals -- an enclosing
	temp is captured by the Smalltalk block natively) and bound-before-read
	within that body; since cut 66 also annotations (the ``annotate:'' block,
	___emitIRAnnotateBlockOn___:) and ``nonlocal'' (the block writes the
	enclosing temp, as the text does); since cut 74 also a parameter or local
	spelled like a Smalltalk pseudo-variable, which the block declares under
	the text's transport identifier; since the type-parameter cut also PEP 695
	type parameters, whose NAMES the closure carries in the text's own
	``___pyTypeParams___:'' cascade; since THIS cut also a ``global''
	declaration, whose names are taken out of the builder's local table for the
	body's duration (withoutLocalsNamed:do:) and subtracted from
	___irNestedLocals___:, so every read and store of one routes to the module
	the way the parser already makes it in a top-level def.  Refused, each its
	own census row: keyword-only parameters (the text's mutable
	``___kwdefaults___'' cell shape), two bindings
	whose transport identifiers collide (``self'' and ``_self'' in one def),
	``super'' in the
	body, an annotation that is not an emittable value of the enclosing scope,
	a ``nonlocal'' of ``__class__'' or of a name the closure deletes, a def
	whose name lands at module scope, and a class-body runtime scope."

	| own bodyLocals nestedLocals seed |
	"A def a class-body loop, ``try'' or ``with'' binds is judged as the value
	def it is built as (plan P3.7, ___emitIRClassBodyRuntimeDefOn___:)."
	self ___inClassBodyRuntimeScope___
		ifTrue: [^ self ___irClassBodyRuntimeDefReason___: localNames].
	"A def a method-local class body builds as a VALUE (plan P3.5,
	ClassBuildIREmitter >> statementNode:) keeps the marker class the parser
	gives a def in a class body -- InstanceFunctionDefAst, or, re-classed for
	its decorator, StaticFunctionDefAst / ClassFunctionDefAst (plan P3.7),
	whose wrapper the walk applies around the value; the text's closure form
	emits it as any def, and so does this one."
	((self class == FunctionDefAst or: [self class == AsyncFunctionDefAst])
		or: [CallAst classBodyValueDefNode == self
			and: [(self class == InstanceFunctionDefAst)
			or: [(self class == StaticFunctionDefAst) or: [self class == ClassFunctionDefAst]]]])
			ifFalse: [^ #'nestedDef:reclassed'].
	"A nested def whose NAME lands at module scope -- ``global f; def f(): ...''
	-- no longer refuses outright (this cut).  The def STATEMENT stores the
	closure to the module instance instead of to an enclosing temp, which is
	the same ``dynamicInstVarAt:put:'' the plain assignment, the augmented
	assignment and the unpack all route a module-bound name through; only the
	binding target differs, and the closure itself is unchanged.

	A DECORATED one no longer refuses either (P1.2).  printSmalltalkOn:
	re-stores the module binding for EACH decorator step and reads it back with
	``dynamicInstVarAt: #f ifAbsent: [nil]'' between them; the IR tail is the
	leaf form's own emit, ___emitIRNestedDecoratorsOn___:read:store:, handed
	that read and store instead of a leaf.  Every decorated one now takes the
	pre-evaluated wrapper (___needsPreEvaluatedDecorators___), which is handed
	the same read and store (___emitIRPreEvaluatedDecoratedOn___:read:store:),
	so the row nestedDef:moduleScopeTargetDecorated is retired too."
	"...and the name need not be a LOCAL when the def binds the MODULE: the
	parser declared it in the module body's variables precisely because
	``global f'' said so, which is what makes ``localNames includes:'' false
	here.  Measured: dropping the moduleScopeTarget refusal alone moved all
	three sites to this row and gained nothing -- a +0 net that only the
	row-by-row diff shows, and the reason this guard is part of the same cut.

	The name a def BINDS is its private-name MANGLED one (___mangledName___),
	which is the leaf its statement stores to: the def a PEP 695 scope makes
	for ``def __m[T](self)'' in class C binds ``_C__m'', a local of that
	scope, while ``name'' is ``__m''.  Checking the unmangled name refused it
	only after its class had been judged buildable, so the build raised."
	"...nor when it binds the enclosing function's name past a method-local
	class, through the class's setter cell (#2332).  Not under the
	pre-evaluated wrapper, which is written against a leaf: that one stays on
	text, as the module-scope one above does."
	(self isModuleScopeNestedDefTarget not
		and: [self ___nameStoreRoutesToClassCell___: self ___mangledName___ asSymbol])
			ifTrue: [
				self ___needsPreEvaluatedDecorators___
					ifTrue: [^ #'nestedDef:classCellTargetPreDecorated']]
			ifFalse: [
				((localNames includes: name asString)
					or: [(localNames includes: self ___mangledName___ asString)
					or: [self isModuleScopeNestedDefTarget]])
						ifFalse: [^ #'nestedDef:nameNotLocal']].
	"PEP 695 type parameters on a NESTED def no longer refuse (this cut): the
	closure form is an ExecBlock and CAN carry them, so the emit adds the
	text's own cascade -- ``___pyTypeParams___: #('T' )'' -- beside the
	qualname.  See the spec list in ___emitIRNestedBlockOn___:'s caller.

	The refusal this replaces stood immediately after the two guards above,
	which arrived from the module-scope-target cut while this one was in
	flight.  They are independent -- those two decide WHERE the closure's
	name binds, this one decides whether the closure can carry type
	parameters at all -- so the merge keeps both and removes only the line
	this cut retires."
	"Annotations no longer refuse (cut 66): the ``annotate:'' block is emitted at
	the def site (___emitIRAnnotateBlockOn___:), its expressions judged as values
	of the ENCLOSING scope, where CPython evaluates them."
	self hasAnnotations ifTrue: [
		(self ___irAnnotationsEligible___: localNames) ifFalse: [^ #'nestedDef:annotationExpr']].
	"No ``args isNil'' row (`nestedDef:noArgs', P1.3): the parser always builds
	an ArgumentsAst, and a nil would raise on the next line inside
	___irNestedDefReason___:'s guard, which names it as the invariant."
	own := self ___irNestedOwnNames___.
	"A parameter or body local spelled like a Smalltalk pseudo-variable no
	longer refuses (cut 74): the closure's block temp is DECLARED under the
	text's transport identifier (``self'' -> ``_self'',
	___irNestedOwnLeafNames___) while the builder's local table stays keyed by
	the Python name, exactly as cut 70 does for a method's own parameters and
	locals.  What is still refused is a COLLISION between the two spellings --
	a def binding both ``self'' and ``_self'' would want one temp for two
	Python names (the text silently aliases them; we refuse instead)."
	(self ___irLeafNamesCollide___: own) ifTrue: [^ #'nestedDef:leafNameCollision'].
	"``nonlocal'' no longer refuses OUTRIGHT (cut 66): each declared name must
	be an enclosing local, must not be ``__class__'' (the shared class cell),
	and must not be ``del''-ed inside the closure -- NonlocalAst's own
	predicate checks all three as a statement, and names the exit
	(``NonlocalAst:classCell'' / ``:notLocal'' / ``:del''); an admitted
	declaration's stores go to the enclosing temp through the block's capture."
	"A ZERO-ARGUMENT ``super()'' in the closure's own scope: the text asks the
	INNERMOST def for super()'s argument-0 -- a zero-parameter nested def is
	the ``super(): no arguments'' RuntimeError arm, one with parameters the
	guardable-temp path -- neither of which the IR super shapes (cut 55, the
	method's own receiver) emit; SuperPreconditionErrorsTestCase>>
	testANestedDefReadsItsOwnParameterList caught the receiver binding.

	NARROWED FROM THE NAME TO THE SHAPE (this cut), which is the same mistake
	and the same correction cut 88 made for ``super'' in a METHOD.  The test
	used to be ``does a NameAst spelled super occur anywhere below'', and every
	reason above is a reason to refuse the ZERO-ARGUMENT spelling only.
	``super(C, obj)'' names its class and its object outright: it consults no
	frame, asks no def for an argument-0, and is an ordinary two-argument call
	that the probes below judge like any other -- including cut 88's own
	___irSuperStaysOnText___, which still refuses the two spellings that really
	do stay on text.

	Measured on the corpus: of the four refusing sites, THREE were explicit
	two-argument calls -- ``super(arg, cls).__init_subclass__(...)'' in
	_py_warnings' @deprecated, ``super(decorated_class, cls).setUpClass()'' in
	test.support.hashlib_helper, and ``super(MyType, type(mytype)).__setattr__''
	in test_super's test_unusual_getattro.  Only test_obscure_super_errors,
	whose whole subject is the RuntimeError arms, is the shape the note above
	describes.

	A bare mention of the NAME with no call (``callable(super)'') is likewise
	not a rewrite and is left to the ordinary value path."
	"A bare ``super()'' in a nested def refuses only when it would need the
	RUN-TIME machinery.  When this def declares no positional parameter the
	answer is CPython's precondition 1, which is a COMPILE-TIME fact --
	``Super @env1:___noArguments___'', the arm ___emitIRSuperZeroOn___: now
	emits -- so there is nothing left to refuse.  That is the whole of
	test_super's ``def f(): super()'' (test_obscure_super_errors).

	NARROWED AGAIN (P1.2), from ``any further def or lambda'' to the one place
	the answer would really be wrong.  A bare super() in THIS def's own scope
	takes this def's answer whatever else the body nests: the emit reads
	CallAst functionBeingCompiled, which is this def for its own statements.
	One in a DEEPER DEF is that def's to judge and to emit -- it is a statement
	of this body, so its own ___irNestedDefReason___: runs, and its block emit
	makes itself functionBeingCompiled.  Only a LAMBDA does neither: it has its
	own parameter list (``lambda: super()'' is CPython's ``no arguments''
	arm) but neither a super check nor a functionBeingCompiled of its own, so
	its bare super() would be built with THIS def's argument 0.  That is the
	refusal left (___irLambdaBelowHoldsBareSuper___:)."
	(self ___irLambdaBelowHoldsBareSuper___: body)
		ifTrue: [^ #'nestedDef:super'].
	(decorator_list ifNil: [#()]) do: [:d |
		(self ___irNestedDecoratorRefusal___: d locals: localNames)
			ifNotNil: [:r | ^ r]].
	"A decorator that reads the def's own name has to be evaluated before the
	def binds it; the text emit wraps the def to do that
	(___printWithPreEvaluatedDecoratorsOn___:), and so does this one now
	(___emitIRPreEvaluatedDecoratedStatementOn___:) -- except for a def whose
	name lands at module scope, whose decorated form refuses above."
	(args defaults ifNil: [#()]) do: [:d |
		(d ___irEligibleValueLocals___: localNames) ifFalse: [^ #'nestedDef:defaultExpr']].
	nestedLocals := self ___irNestedLocals___: localNames.
	(self ___irBodyEligibleWithLocals___: nestedLocals) ifFalse: [^ #'nestedDef:body'].
	"BOUND-BEFORE-READ NO LONGER REFUSES (this cut), for the reason cut 72 gave
	the method form: a closure the walk cannot prove is built with the text's
	unbound guard on every body-local read (___irNestedGuardedLocalNames___,
	PyMethodIRBuilder>>withGuardedLocals:do:), which is what the text emits for
	EVERY such read anyway; a proven closure keeps its bare reads.  Refusing was
	not conservative -- a bare read of an unbound local answers nil where
	CPython raises UnboundLocalError, which is exactly what
	test_listcomps.test_unbound_local_after_comprehension asserts."
	^ nil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedDeletedLocalNames___ [
	"This def's own locals that a ``del'' INSIDE A NESTED DEF can unbind -- a
	``nonlocal x; del x'' below -- as Symbols.  deletedNamesInSubtree descends
	into nested scopes; intersected with this def's locals, and
	over-approximating (a nested def's own local of the same name counts too),
	which only costs a guard."

	| mine |
	mine := self ___irLocalNameSet___.
	^ (self deletedNamesInSubtree select: [:n | mine includes: n asString])
		collect: [:n | n asSymbol]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedFlowSafe___: localNames [
	"Is every read inside this nested def provably of a bound local?

	NOT USED to decide the guard -- see ___emitIRNestedBlockOn___:, which guards
	unconditionally -- and kept only because ___irNestedDefReason___'s comment
	refers to the walk."

	| bodyLocals seed |
	bodyLocals := self ___irBodyLocalNames___.
	seed := Set new.
	localNames do: [:n | (bodyLocals includes: n) ifFalse: [seed add: n]].
	self ___irAllBoundParamNames___ do: [:p | seed add: p asString].
	^ (body ___irFlowBound___: seed locals: (self ___irNestedLocals___: localNames)) notNil

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedGuardedLocalNames___ [
	"___irGuardedLocalNames___ for a NESTED def -- the closure's own locals
	whose reads carry the text's unbound guard when its flow analysis fails.

	Spelled separately rather than reusing the method-form version because that
	one goes through ___irLocalParamNames___, which drops the FIRST parameter
	whenever ___irStripsReceiver___ is true -- and that is true for a def nested
	inside a class-body method, where ___irMethodMode___ answers about the
	ENCLOSING build.  A closure has no receiver, so every parameter of its own
	is an ordinary binding."

	| names deleted |
	names := OrderedCollection new.
	self ___irBodyLocalNames___ do: [:v | names add: v asSymbol].
	deleted := self deletedNamesInSubtree.
	self ___irAllBoundParamNames___ do: [:p |
		(deleted includes: p asSymbol) ifTrue: [names add: p asSymbol]].
	^ names

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedLocals___: localNames [
	"The local-name set the nested body is judged and emitted against: the
	enclosing locals (read through the block's capture) plus this def's own
	bindings, which shadow them, MINUS every name this def declares ``global''.

	The subtraction is the judgement half of the removal
	___emitIRNestedBlockOn___: makes on the builder's table, and the two must
	agree: a declared global is not a local of this scope, so its stores are
	module-scope stores and its reads are module reads.  Judging it as a local
	while emitting it as a module name is how the store and the read came to
	disagree with each other."

	| set globals |
	set := localNames copy.
	self ___irNestedOwnNames___ do: [:n | set add: n].
	globals := (body notNil and: [body globalNames notNil])
		ifTrue: [body globalNames] ifFalse: [#()].
	globals do: [:g | set remove: g asString ifAbsent: []].
	^ set

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedNonlocalNames___ [
	"Every name some def nested (at any depth) in this def's body declares
	``nonlocal'', as Strings.  A deeper def's declaration may name a middle
	def's local rather than one of ours; treating such a name as reassigned
	costs a transport temp and nothing else."

	| out |
	out := Set new.
	self ___irCollectNonlocalsIn___: body into: out.
	^ out

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedOwnLeafNames___ [
	"The SMALLTALK names the closure block declares its temps under, one per
	___irNestedOwnNames___ entry and in the same order: the text's transport
	identifier, so a binding spelled like a Smalltalk pseudo-variable travels
	as ``_self'' / ``_nil'' / ... (printSmalltalkOn:'s transportParamName:,
	___irLeafNameFor___: here).  The builder's local table stays keyed by the
	PYTHON name, so every read and store inside the block resolves through
	leafFor: unchanged -- cut 70's rule one lexical level down."

	^ self ___irNestedOwnNames___ collect: [:n | self ___irLeafNameFor___: n]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNestedOwnNames___ [
	"The names this nested def binds itself, as Strings: every parameter (of
	any kind) plus its body locals -- the block temps of the closure form."

	| out |
	out := OrderedCollection new.
	self ___irAllBoundParamNames___ do: [:p | out add: p asString].
	self ___irBodyLocalNames___ do: [:v | (out includes: v) ifFalse: [out add: v]].
	^ out

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irNodeContainsClassDef___: aValue [
	"___irSubtreeContainsClassDef___'s walk: reflective over each node's instance
	variables (skipping ``parent'', which walks back up), through collections,
	the shape ClassDefAst>>___irCollectInnerBindingsOf___:into: uses."

	aValue isNil ifTrue: [^ false].
	aValue isString ifTrue: [^ false].
	(aValue isKindOf: ClassDefAst) ifTrue: [^ true].
	(aValue isKindOf: AbstractNode) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #parent ifFalse: [
				(self ___irNodeContainsClassDef___: (aValue instVarAt: i)) ifTrue: [^ true]]].
		^ false].
	(aValue isKindOf: Collection) ifTrue: [
		aValue do: [:each |
			(self ___irNodeContainsClassDef___: each) ifTrue: [^ true]].
		^ false].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irParamNameSet___ [
	"The parameter names as a Set of Strings, for the local-name membership
	test NameAst applies during eligibility and emit."

	| set |
	set := Set new.
	self ___irBuildParamNames___ do: [:each | set add: each asString].
	^ set

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irPosSize___: posLeaf on: aBuilder [
	"``(positional @env0:size)'' -- a fresh node each time (IR nodes are not
	shareable)."

	^ aBuilder send: #size to: (aBuilder var: posLeaf) with: { } env: 0

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"The enclosing locals a nested def statement READS, for the enclosing flow
	analysis: its defaults and decorators (evaluated at the def site, in the
	enclosing scope) and, through the closure, every free variable its body
	reads -- an enclosing local it does not itself bind.  Its own bindings are
	dropped from the set the body is walked against, so a parameter or local
	spelled like an enclosing one is not mistaken for a capture."

	| outer own |
	(args defaults ifNil: [#()]) do: [:d | d ___irReadLocalNamesInto___: aSet locals: localSet].
	(decorator_list ifNil: [#()]) do: [:d |
		(d isKindOf: Symbol)
			ifTrue: [(localSet includes: d asString) ifTrue: [aSet add: d asString]]
			ifFalse: [d ___irReadLocalNamesInto___: aSet locals: localSet]].
	own := self ___irNestedOwnNames___.
	outer := localSet reject: [:n | own includes: n].
	body body do: [:stmt | stmt ___irReadLocalNamesInto___: aSet locals: outer].
	^ self

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irReassignedParamNames___ [
	"The parameters the body rebinds OR deletes (as Strings): each becomes a
	temp fed from a transport argument.  The same test the text path applies
	-- paramNeedsTemp:assigned:instVars: over assignedNamesInBody plus
	deletedNamesInSubtree (a ``del'' is a store of nil to the temp)."

	| assigned deleted nonlocals classReads |
	assigned := self assignedNamesInBody.
	deleted := self deletedNamesInSubtree.
	"A parameter a NESTED def declares ``nonlocal'' is written by that def's
	closure block (cut 66), so it must be a temp too: a Smalltalk argument is
	read-only, and generateFromIR refuses the store (``emitStore: unexpected
	store to method or block arg'').  The text has no transport for this
	shape and fails to compile it (its closure-cell setter writes the bare
	argument, CompileError 1001); the IR does the transport."
	nonlocals := self ___irNestedNonlocalNames___.
	"...and so is one a NESTED CLASS reads: the class statement stores a setter
	cell for it (#2919), which writes the same leaf, and the def's own reads
	must see that write -- as the text path's temp does
	(namesReadInNestedClassesInSubtree)."
	classReads := self namesReadInNestedClassesInSubtree.
	^ (self ___irBuildParamNames___ select: [:p |
		(assigned includes: p asSymbol) or: [(assigned includes: p asString)
			or: [(deleted includes: p asSymbol) or: [(deleted includes: p asString)
			or: [(nonlocals includes: p asString)
			or: [classReads includes: p asSymbol]]]]]])
		collect: [:p | p asString]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irReceiverParamName___ [
	"The parameter this def carries as the Smalltalk receiver (``self'',
	``cls'', whatever it is spelled), or nil when it carries none -- a module
	def or a @staticmethod, where every parameter is an argument."

	| names |
	self ___irStripsReceiver___ ifFalse: [^ nil].
	names := self allParameterNames.
	names isEmpty ifTrue: [^ nil].
	^ names first asString

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irRefusalDetail___: localSet [
	"The predicate is this reason's isNil, so a nil here means the two drifted:
	an INVARIANT (P1.3)."

	^ (self ___irNestedDefReason___: localSet) ifNil: [#'invariant:nestedDef-noReason']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irRefusalIn___: aNode locals: localSet [
	"aNode -- a statement or a load-context expression -- refused.  A class with
	no IR predicate of its own would be the missing shape, but every statement
	class has one, and the expression classes that do not -- JoinedStrAst and
	FormattedValueAst (built for ast.parse only) and RawSmalltalkAst (built by
	the text emitters) -- never sit in a def body the IR judges; so that row is
	an INVARIANT (#'invariant:stmt-<Class>' / #'invariant:value-<Class>',
	P1.3) and guards a node class added without a predicate.  A class that has
	one refused for something inside it, so name the first refusing child
	instead; when no child refuses, the node refused for its own form, and its
	___irRefusalDetail___: says which (#'CallAst:frameSensitive-globals',
	#'shape:TryAst-exceptType'), defaulting to #'shape:<Class>'."

	| isStmt owner prefix |
	isStmt := aNode isKindOf: StatementAst.
	owner := aNode class whichClassIncludesSelector: (isStmt
		ifTrue: [#'___irEligibleStatementLocals___:']
		ifFalse: [#'___irEligibleValueLocals___:']).
	prefix := isStmt ifTrue: ['invariant:stmt-'] ifFalse: ['invariant:value-'].
	(owner isNil or: [owner == AbstractNode])
		ifTrue: [^ (prefix , aNode class name asString) asSymbol].
	(self ___irFirstRefusedChildOf___: aNode locals: localSet) ifNotNil: [:r | ^ r].
	^ aNode ___irRefusalDetail___: localSet

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irRefusalInValue___: value locals: localSet [
	"Judge a statement or a load-context expression; walk THROUGH everything
	else (blocks, handlers, arguments, aliases, keywords, store-context
	targets) to the judgeable nodes beneath it."

	value isNil ifTrue: [^ nil].
	value isString ifTrue: [^ nil].
	(value isKindOf: SequenceableCollection) ifTrue: [
		value do: [:each |
			(self ___irRefusalInValue___: each locals: localSet) ifNotNil: [:r | ^ r]].
		^ nil].
	(value isKindOf: AbstractNode) ifFalse: [^ nil].
	(value isKindOf: StatementAst) ifTrue: [
		^ (value ___irEligibleStatementLocals___: localSet)
			ifTrue: [nil] ifFalse: [self ___irRefusalIn___: value locals: localSet]].
	(value isKindOf: ExpressionAst) ifTrue: [
		((value respondsTo: #ctx)
			and: [value ctx notNil and: [(value ctx isKindOf: LoadAst) not]])
				ifTrue: [^ self ___irFirstRefusedChildOf___: value locals: localSet].
		^ (value ___irEligibleValueLocals___: localSet)
			ifTrue: [nil] ifFalse: [self ___irRefusalIn___: value locals: localSet]].
	^ self ___irFirstRefusedChildOf___: value locals: localSet

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSelector___ [
	"moduleMethodSelector for a module def, instanceMethodSelector (self
	stripped) for a method -- the same selectors the text compiles under, so
	every caller is unaffected."

	"A @staticmethod compiles from the module form onto the metaclass, under
	the class's binding of its name: a private ``__s'' is ``_C__s:'' there,
	which is what ``C.__s(1)'' sends and what ___moduleMethodSourceSelector___
	carries beside its source.  moduleMethodSelector spells the WRITTEN name,
	so its registration was never matched and the method always compiled
	from text (#2447).  A ``@smalltalk'' forwarder keeps the plain name, as
	the text does."
	((self isKindOf: StaticFunctionDefAst) and: [self isSmalltalkForwarder not])
		ifTrue: [
			^ self isSimplePositionalArgs
				ifTrue: [CallAst fastPathSelectorForAttr: self ___mangledName___
					arity: self moduleMethodArity]
				ifFalse: [CallAst varargsSelectorForName: self ___mangledName___]].
	^ self ___irStripsReceiver___
		ifTrue: [ | head |
			"The text's selector head is the MANGLED name (``self.__helper()''
			inside class C compiles to ``_C__helper:''); a def that compiles as
			varargs (instanceMethodSelector) takes ``_<name>:kw:''.  A property
			accessor the class body moves off the getter's name has its private
			name for a head instead (privateAccessorName), as the text's
			redirect gives it: ``___propDeleter_x'', ``____propDeleter_x:kw:'',
			``___propSetter_x:''."
			head := self privateAccessorName ifNil: [self ___mangledName___].
			self compilesAsVarargs
				ifTrue: [CallAst varargsSelectorForName: head]
				ifFalse: [CallAst fastPathSelectorForAttr: head
					arity: self instanceMethodArity]]
		ifFalse: [self moduleMethodSelector]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSelfReboundName___ [
	"The receiver parameter's name when this class-body method REBINDS it
	(``self = None'' to break a reference cycle; ``self = tuple.__new__(cls,
	...)'' in __new__), else nil -- generateMethodSourceOn:'s own test, plus a
	``del'' of the name, which unbinds it just as an assignment rebinds it.
	A nested scope's ``nonlocal self'' store counts as a rebinding too
	(___rebindsParameterNamed___:, #2790).

	CPython treats the self/cls parameter as an ordinary rebindable local, so
	such a method carries it in a TEMP rather than as the Smalltalk receiver."

	| selfName |
	self ___irStripsReceiver___ ifFalse: [^ nil].
	selfName := CallAst selfParameterName.
	selfName isNil ifTrue: [^ nil].
	"ASSIGNMENT ONLY, deliberately.  ``del self'' is a shape the TEXT PATH
	CANNOT COMPILE AT ALL -- measured on main with the flag off, it answers
	``Grail could not compile this method (codegen gap)'' -- so handling it here
	would make the IR path a superset of its own oracle and leave flag-off
	broken for the same source.  It stays refused, under its own row."
	^ (self ___rebindsParameterNamed___: selfName)
		ifTrue: [selfName]
		ifFalse: [nil]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSignalTypeError___: messageNode on: aBuilder [
	"``TypeError ___signal___: (message)''."

	^ aBuilder send: #'___signal___:'
		to: (aBuilder globalNamed: #TypeError) with: { messageNode }

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSignatureReason___ [
	"Which part of a NON-simple signature refuses the varargs ``_name:kw:''
	method form, for the census -- or nil when the emitter builds it.  Cut 40
	admits positional defaults (whose expressions ___irDefaultsReason___
	accepts), cut 41 *args and **kwargs, cut 42 keyword-only and cut 43
	positional-only parameters -- the whole signature grammar.  Guarded:
	eligibility never raises."

	^ [self ___irDefaultsReason___]
		on: Error do: [:ex | #'invariant:signature-probeRaised']

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSingleMissingArgument___: pname kind: kindString on: aBuilder [
	"printSingleMissingArgumentOn:name:kind:'s raise: ``TypeError
	___signalMissingArguments___: #( 'p' ) kind: 'positional' qualifiedName: 'f'''."

	^ aBuilder send: #'___signalMissingArguments___:kind:qualifiedName:'
		to: (aBuilder globalNamed: #TypeError)
		with: {
			aBuilder obj: (Array with: (NameAst ___writtenSpellingOf___: pname)).
			aBuilder obj: kindString.
			aBuilder obj: (self ___qualifiedNameFor___: name) }

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSmalltalkForwarderBuildable___ [
	"Can ___emitIRSmalltalkForwarderOn___: build this ``@smalltalk'' forwarder
	as the text would?  Only in method mode (a module-level @smalltalk def is
	not a forwarder in the text either), only when the text's generator does
	not raise for it -- its signature and arity checks ARE the oracle -- and
	only when the text's header selector (the unmangled ``name'' / ``name:_:'')
	is the selector the IR installs under."

	| n header |
	self ___irMethodMode___ ifFalse: [^ false].
	n := self ___irBuildParamNames___ size.
	[self generateSmalltalkForwarderSourceOn: (WriteStream on: String new) argCount: n]
		on: Error do: [:ex | ^ false].
	header := WriteStream on: String new.
	header nextPutAll: name asString.
	n > 0 ifTrue: [
		header nextPut: $:.
		2 to: n do: [:i | header nextPutAll: '_:']].
	^ header contents = self ___irSelector___ asString

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irStripsReceiver___ [
	"Does the built method carry its first parameter as the Smalltalk RECEIVER?
	True for a class-body instance method or @classmethod (the text's
	generateMethodSourceOn:); false for a module def and for a @staticmethod
	(cut 67), which the text builds from generateModuleMethodSourceOn: -- every
	parameter a Smalltalk argument, the module selector, the module-form
	default memo -- and installs on the metaclass.  ___irMethodMode___ stays
	true for the static case: its body still resolves names in the class
	context (module names through the module instance)."

	^ self ___irMethodMode___ and: [(self isKindOf: StaticFunctionDefAst) not]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irSubtreeContainsClassDef___ [
	"Does a ``class'' statement appear anywhere beneath this def's body?

	NO SENDERS.  #983 removed the one call (the
	``method:methodLocalNestedClass'' refusal in
	___irMethodLocalClassMethodReason___) and this predicate was left behind.

	What it used to guard, and why the guard was not enough: cut 76 carries a
	class statement inside an IR method by compiling a helper onto ``aBuilder
	targetClass'', and for a SHARED build (cut 79) that class is importlib's
	stand-in rather than any class the method runs on.  Removing the refusal
	therefore let the helper be installed where it would never be found, and
	the send -- whose selector is derived from the class's source offset, so it
	is identical on every regeneration -- raised
	``a MyTzInfo class does not understand #'___irClassDef_91742_MyStr___'''
	on test.test_datetime under the flag.

	That is fixed at the install site rather than restored here:
	PyMethodIRBuilder>>___irNoteClassHelper___:source: defers the helper for a
	shared build and ___irRegenerateOn___: files it once per class.  The
	predicate is kept because it is the cheapest way to find this shape in a
	tree, not because anything refuses on it."

	^ self ___irNodeContainsClassDef___: body

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irTopLevelWriteNames___: localSet [
	"The def statement binds its name."

	^ (localSet includes: name asString) ifTrue: [{ name asString }] ifFalse: [#()]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irTransportNameFor___: aParamName index: anIndex [
	"``_x'' unless it collides with another parameter, a body local or a module
	instVar (the text's rule, generateModuleMethodSourceOn:), else ``___<i>''."

	| candidate params bodyVars instVars |
	candidate := '_' , aParamName asString.
	params := self ___irBuildParamNames___ collect: [:p | p asString].
	bodyVars := self ___irBodyLocalNames___.
	instVars := CallAst moduleClassBeingCompiled
		ifNil: [#()]
		ifNotNil: [:cls | cls allInstVarNames collect: [:n | n asString]].
	((params includes: candidate)
		or: [(bodyVars includes: candidate)
		or: [instVars includes: candidate]])
			ifTrue: [^ '___' , anIndex printString].
	^ candidate

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irUsesVarargsForm___ [
	"Does the built method take the varargs ``_name:kw:'' form -- the two
	arguments ``positional'' / ``kwargs'' and the binding prologue -- rather
	than one Smalltalk argument per parameter?  The text's own rule for each
	generator: a module def (generateModuleMethodSourceOn:) whenever the
	signature is not simple-positional; a class-body method
	(generateMethodSourceOn:) under compilesAsVarargs, which ALSO routes a
	simple-positional ``__init__'' there so keyword construction and
	super().__init__(a=1) bind by name."

	^ self ___irStripsReceiver___
		ifTrue: [self compilesAsVarargs]
		ifFalse: [self isSimplePositionalArgs not]

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irVarargsMethodParamNames___ [
	"The two method-argument names of the varargs form, ``{ positional. kwargs }''
	-- generateModuleMethodSourceOn:'s rule: the canonical names unless a
	parameter (the *vararg / **kwarg included) or a body local is spelled the
	same, in which case the internal sentinels ``___pos___'' / ``___kw___'' leave
	the user's name to the temp.  String comparisons on both sides, as there."

	| params bodyVars pos kw |
	params := self ___irAllBoundParamNames___.
	bodyVars := (body variables ifNil: [#()]) asArray collect: [:v | v asString].
	pos := ((params includes: 'positional') or: [bodyVars includes: 'positional'])
		ifTrue: ['___pos___'] ifFalse: ['positional'].
	kw := ((params includes: 'kwargs') or: [bodyVars includes: 'kwargs'])
		ifTrue: ['___kw___'] ifFalse: ['kwargs'].
	^ { pos. kw }

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	"The enclosing locals the nested body WRITES -- only ``nonlocal'' targets
	can be, which cut 64 refuses; kept general for cut 66."

	| outer own |
	own := self ___irNestedOwnNames___.
	outer := localSet reject: [:n | own includes: n].
	body body do: [:stmt | stmt ___irWriteLocalNamesInto___: aSet locals: outer].
	^ self

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___isBuiltinPropertyDef___ [
	"Whether this def is decorated with the BUILTIN property -- bare
	``@property'' or ``@builtins.property'' -- as opposed to ``@enum.property''
	or ``@DynamicClassAttribute''.  The parser normalises all of them to
	#property, which is right for the accessor pair they compile to, and so
	records the difference itself (PythonParser, at the def).  The class
	__dict__ needs it: CPython holds a ``property'' for the builtin and an
	enum.property, which is no property subclass, for the others, and
	Enum.__dir__ treats the two differently."

	^ (self dynamicInstVarAt: #builtinProperty) == true

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___isEarlierModuleDefOfItsName___ [
	"Is this def directly in a module body, with a LATER def of the same name
	directly in that body?  Such a def is not the module class's method
	(isModuleLevelDef, importlib's topLevelDefs), #2166.

	The answer for every def of the body is computed once per body and kept
	in the session compile context (CallAst class >> ___compileContext___):
	isModuleLevelDef is asked for every sibling of every def, through
	___rebindsAnEarlierModuleBinding___, so a scan per question would be cubic
	in the size of the body."

	| ctx entry block set last |
	block := parent.
	(block isKindOf: BlockAst) ifFalse: [^ false].
	ctx := CallAst ___compileContext___.
	entry := ctx at: #'earlierModuleDefs' otherwise: nil.
	(entry notNil and: [(entry at: 1) == block]) ifFalse: [
		set := IdentitySet new.
		last := Dictionary new.
		(block body ifNil: [#()]) do: [:stmt |
			(stmt isKindOf: FunctionDefAst) ifTrue: [
				(last at: stmt name asString ifAbsent: [nil]) ifNotNil: [:prev | set add: prev].
				last at: stmt name asString put: stmt]].
		entry := { block. set }.
		ctx at: #'earlierModuleDefs' put: entry].
	^ (entry at: 2) includes: self

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___isForeignAccessorDecorator___: deco [
	"``@x.setter'' / ``@x.getter'' / ``@x.deleter'' where ``x'' is NOT a
	@property this class body declared -- a user descriptor, say -- so the
	decorator is an ordinary call on whatever ``x'' is, and must run.

	The accessor forms used to be read SYNTACTICALLY: any ``@x.setter'' on a
	def named x became the setter half of a declarative property, so with

	    @Descriptor
	    def foo(self): ...
	    @foo.setter
	    def foo(self, val): ...

	no Descriptor was ever built and C.foo stayed the bare getter
	(test_abc test_customdescriptors_with_abstractmethod)."

	| a |
	(deco isKindOf: AttributeAst) ifFalse: [^ false].
	(deco value isKindOf: NameAst) ifFalse: [^ false].
	a := deco attr asString.
	(a = 'setter' or: [a = 'getter' or: [a = 'deleter']]) ifFalse: [^ false].
	^ (self ___classBodyNamesAProperty___: deco value id asSymbol) not

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___isNamed___: anIdentifier [
	"Whether anIdentifier is this def's own name.  A class body reads a private
	one MANGLED: the decorator of ``@__x.setter def __x'' names ``_C__x''."

	^ anIdentifier asString = name asString
		or: [anIdentifier asString = self ___mangledName___ asString]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___isPackedPropertyGetter___ [
	"Is this a @property getter that compiles in the packed form, because it
	has a default, *args, **kw or a keyword-only parameter?  Not one with a
	wrapping decorator: the property holds that decorator's result
	(ClassDefAst >> ___decoratedPropertyNames___)."

	^ self ___propertyAccessorKind___ == #getter
		and: [self compilesAsVarargs
		and: [self ___wrapsPropertyAccessor___ not]]

]

{ #category : 'Grail-Decorators' }
FunctionDefAst >> ___isPropertyDef___ [
	"Whether this def declares a @property, the
	``@x.setter'' / ``@x.getter'' / ``@x.deleter'' halves included -- they bind
	the same name.

	Asked by ClassDefAst for the set CallAst >> classPropertyNames answers: a
	property's getter compiles to a plain unary method, so a CALL through self
	must NOT fuse into the same-named keyword selector, which is the
	property's setter."

	| decorators |

	decorators := self decoratorList.
	decorators isNil ifTrue: [^ false].
	"An accessor form over a NON-property is no property def at all."
	(decorator_list notNil
		and: [decorator_list anySatisfy: [:d | self ___isForeignAccessorDecorator___: d]])
			ifTrue: [^ false].
	^ decorators anySatisfy: [:each |
		#(#'property' #'setter' #'getter' #'deleter')
			includes: each]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___keepsThePropertyDocstring___ [
	"True when the outermost decorator is ``@<expr>.setter'' or
	``@<expr>.deleter'': CPython's property.setter / .deleter carry the
	property's __doc__ over, so this def does not replace the docstring a
	class's ___methodDocTable___ holds for the name (ClassDefAst >>
	emitMethodDocTableOn:className:) -- test_property's
	``spam.__doc__ == 'BaseClass.getter''' after an undocumented setter and
	deleter.  Read off the syntax, not ___propertyAccessorKind___: a
	subclass's ``@spam.setter'' over ``@BaseClass.spam.getter'' names a
	property this class body does not declare with @property."

	| first |
	decorator_list isNil ifTrue: [^ false].
	decorator_list isEmpty ifTrue: [^ false].
	first := decorator_list at: 1.
	(first isKindOf: AttributeAst) ifFalse: [^ false].
	^ first attr asString = 'setter' or: [first attr asString = 'deleter']

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___keywordCheckSpec___: nPos [
	"What a call site's keyword check needs -- TypeError class >>
	___grailCheckKeywords___:pos:names:skip:accepted:posonly:name: -- as
	{ names . skip . accepted . posonly }, or nil when it has nothing to check.

	  * names, skip: ___multipleValuesParams___:'s parameters, the ones a
	    keyword may find already bound, and the positional index before the
	    first of them;
	  * accepted: every name a keyword may bind (positional-or-keyword, then
	    keyword-only), or nil when the def's **kwargs collects the rest;
	  * posonly: the positional-only names, for the message CPython prefers
	    when one is passed by keyword -- empty when accepted is nil, since
	    **kwargs then takes them too.

	Python spellings throughout, as the messages print them."

	| pairs accepted posonly |
	pairs := self ___multipleValuesParams___: nPos.
	accepted := args kwarg isNil ifTrue: [ | out |
		out := OrderedCollection new.
		args args do: [:a | out add: a pythonName].
		(args kwonlyargs ifNil: [#()]) do: [:a | out add: a pythonName].
		out asArray].
	(pairs isEmpty and: [accepted isNil]) ifTrue: [^ nil].
	posonly := accepted isNil
		ifTrue: [#()]
		ifFalse: [((args posonlyargs ifNil: [#()]) collect: [:a | a pythonName]) asArray].
	^ { (pairs collect: [:pair | pair at: 2]) asArray.
		pairs isEmpty ifTrue: [0] ifFalse: [(pairs first at: 1) - 1].
		accepted.
		posonly }

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___kwonlyParamNameStrings___ [
	"The keyword-only parameter names, as Strings."

	args isNil ifTrue: [^ #()].
	^ ((args kwonlyargs ifNil: [#()]) collect: [:a | a pythonName]) asArray

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___lazyWrapperClass___ [
	"The class a call answers when the body is wrapped.  Three cases, and the
	middle one used to be collapsed into the third:

	  async def + yield  ->  PythonAsyncGenerator   (an ASYNC GENERATOR)
	  async def          ->  PythonCoroutine
	  yield              ->  PythonGenerator

	An ``async def'' containing ``yield'' answered a COROUTINE, on the grounds
	that Grail did not model async generators.  A coroutine has no __aiter__, so
	``async for v in agen()'' raised TypeError naming PythonCoroutine, and asend
	/ athrow / aclose did not exist.  The wrapper now exists; see
	PythonAsyncGenerator, and YieldAst, which must emit the tagged
	___asyncYield___: for these bodies so a yield is distinguishable from an
	await."

	self isAsync ifFalse: [^ 'PythonGenerator'].
	^ self isGenerator
		ifTrue: ['PythonAsyncGenerator']
		ifFalse: ['PythonCoroutine']

]

{ #category : 'Grail-accessing' }
FunctionDefAst >> ___mangledName___ [
	"The name this def BINDS under: private-name mangled inside a class
	body.  CPython mangles the binding (class attribute _C__m) but leaves
	the function's own __name__ as written (__m), so this is used only at
	binding/selector sites -- never for the ___pyNamed___ stamp."

	^ self ___manglePrivate___: name

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___methodSourceSelector___ [
	"The selector generateMethodSourceOn: writes on its pattern line, as a
	String: what the class-body instance method or @classmethod compiles under.
	ClassDefAst carries it beside the source and keys the IR install by it
	(P4.5), so it is read from the def rather than from the generated text.  It
	follows the generator's three heads:

	  * a ``@smalltalk'' forwarder: the PLAIN name over the parameters after
	    self (generateSmalltalkForwarderSourceOn:argCount:);
	  * a varargs def: ``_<mangled>:kw:'';
	  * otherwise ``<mangled>'', ``<mangled>:'', ``<mangled>:_:'', ... over the
	    parameters after self.

	Ask it AFTER generating the source: the generator can change what the def
	compiles as (a ``@bigmemtest'' default makes it varargs).

	Not ___irSelector___, which is the selector an IR build compiles under.
	The two agree wherever the IR method is installed, and only there: the
	install is keyed by THIS selector, so a build under another one is never
	used (a @smalltalk forwarder's private name)."

	| arity |
	arity := self instanceMethodParameterNames size.
	self isSmalltalkForwarder ifTrue: [
		^ (CallAst fastPathSelectorForAttr: name arity: arity) asString].
	self compilesAsVarargs ifTrue: [
		^ (CallAst varargsSelectorForName: self ___mangledName___) asString].
	^ (self fixedAritySelectorFor: arity) asString

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___methodTempsSafeFor___: allLocals [
	"Can this method's locals be Smalltalk METHOD temps rather than temps
	of an outer ``^ [ ... ] value'' block?

	Two things have to hold.

	  * The method is INSTANCE side.  A @classmethod / @staticmethod
	    compiles onto the metaclass, whose instVars are the classInstVar
	    slots ClassDefAst allocates for the class's own attributes — real
	    Python names (``class C: default = 1'' plus ``def m(cls):
	    default = 2''), so a collision there is ordinary, not exotic.
	    Those keep the block.

	  * No local shadows a named instVar of the backing class.  GemStone
	    rejects a method temp that shadows an instance variable (the
	    method then fails to compile and Grail installs a raising stub in
	    its place), while a block temp may shadow one freely — which is
	    why the block was there.  CallAst classBackingInstVarNames answers
	    the set, or nil when this compile cannot know it; nil is
	    conservative and keeps the block.

	Everything else about the two shapes is equivalent: a ``^'' inside the
	wrapper block is a non-local return from the same method, and
	printBodyOn:'s #directMethod mode emits the fall-through ``^ None.''
	that the block form gets as a trailing ``None.''."

	| ivNames |
	self ___decoratorBaseIsClassSide___ ifTrue: [^ false].
	ivNames := CallAst classBackingInstVarNames.
	ivNames isNil ifTrue: [^ false].
	^ (allLocals anySatisfy: [:each | ivNames includes: each asSymbol]) not

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___moduleDefaultKeyFor___: aParamName [
	"The module-keyed memo entry a module-level def's default for aParamName is
	held under (module >> ___moduleDefaultAt:compute:).  One spelling for the
	three places that need it -- the text and IR call paths, and the key table
	``f.__defaults__ = t'' writes through -- so they cannot drift apart."

	^ '___default_' , self name asString , '__' , aParamName asString , '___'

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___moduleMethodSourceSelector___ [
	"The selector generateModuleMethodSourceOn: writes on its pattern line, as a
	String: what a @staticmethod compiles under on the metaclass.  The twin of
	___methodSourceSelector___ (which see) for the module form, where no
	parameter is stripped: a ``@smalltalk'' forwarder in a class body takes the
	PLAIN name, a simple-positional def ``<mangled>'' / ``<mangled>:'' / ...,
	any other ``_<mangled>:kw:''.

	___irSelector___ answers the same selector for a @staticmethod, and must:
	the emission loop finds a def's IR registration by this one (#2447)."

	| arity |
	arity := self allParameterNames size.
	(self isSmalltalkForwarder and: [CallAst classBeingCompiled notNil]) ifTrue: [
		^ (CallAst fastPathSelectorForAttr: name arity: arity) asString].
	self isSimplePositionalArgs ifTrue: [
		^ (self fixedAritySelectorFor: arity) asString].
	^ (CallAst varargsSelectorForName: self ___mangledName___) asString

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___multipleValuesParams___: nPos [
	"The parameters an arity check's duplicate-argument guard covers, as
	{ index in the positional Array . name } pairs: each positional-OR-keyword
	parameter this call site binds positionally.  Positional-only ones are
	left out -- a keyword spelled like one goes to **kwargs or is refused by
	the unexpected-keyword guard -- and so is a stripped receiver, which is
	the first ``___arityReceiverOffset___:'' of them."

	| all po off out |
	all := self allParameterNames.
	po := (args posonlyargs ifNil: [#()]) size.
	off := self ___arityReceiverOffset___: nPos.
	out := OrderedCollection new.
	off + 1 to: all size do: [:k |
		k > po ifTrue: [out add: { k - off . NameAst ___writtenSpellingOf___: (all at: k) }]].
	^ out

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___namesEnclosingReceiver___: aSymbolOrNil [
	"Does this def's body mention a name that compiles to the bare Smalltalk
	receiver?

	Asked of a ZERO-PARAMETER def, where the answer decides whether the def can
	be run without one.  Such a def has no receiver of its own, so any ``self''
	it names is CAPTURED from an enclosing method -- and Grail compiles a
	captured receiver to bare ``self'' rather than to a closure cell, which is
	what makes running the def against a substitute receiver visible in its
	answers rather than merely irrelevant.

	Both spellings are checked: the literal ``self'', which is what nearly every
	body writes, and whatever CallAst has as the receiver name in the scope this
	class is being emitted into, which is what the enclosing def actually called
	it.  A name that is genuinely local to this def would also match -- a false
	positive that costs a call the ability to run receiverless and changes no
	answer, which is the direction the error has to fall.

	ONE false positive is ruled out: the body of a NESTED def or lambda that
	takes the name as a PARAMETER.  There the name is that function's own, and
	cannot be the captured receiver.  pygments' RubyLexer builds its token
	table with exactly that shape (#1426) --

	    def gen_rubystrings_rules():
	        def intp_regex_callback(self, match, ctx): ...

	-- and the whole lexer, with the nine modules that import it, failed on
	``unbound method ... must be called with an instance''.  Only the nested
	BODY is skipped: its defaults, annotations and decorators run in this
	def's scope, so a ``self'' there is still the captured one."

	body ifNil: [^ false].
	(self ___node: body namesFree: #'self') ifTrue: [^ true].
	^ aSymbolOrNil notNil
		and: [aSymbolOrNil asSymbol ~~ #'self'
		and: [self ___node: body namesFree: aSymbolOrNil asSymbol]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___needsPreEvaluatedDecorators___ [
	"Must this def, emitted in the closure form, evaluate its decorator
	expressions first -- and is it not already being emitted inside the
	wrapper that does (___printWithPreEvaluatedDecoratorsOn___:)?

	CPython evaluates the decorator expressions, then the defaults, then makes
	the function, applies the decorators and only then binds the name.  The
	closure emit evaluates the defaults while it makes the function, binds the
	name, and evaluates each decorator after.  That is invisible except in
	three shapes, and those take the wrapper:

	* the def binds a MODULE name (a def in a module-level ``if'', loop,
	  ``try'' or ``with'', or under ``global''), where any code a decorator
	  runs can read the binding: ``@factory() def m'' whose factory calls the
	  previous ``m'' called the new one;
	* a default is an expression, which a decorator expression can observe or
	  be observed by -- ``@deco('x') def g(a=tag('y'))'' ran tag first (#2933);
	* a decorator reads the name it is about to replace: ``@alias.setter def
	  alias'' then read ``.setter'' off the NEW plain function, not the
	  property -- ``ExecBlock object has no attribute 'setter''', which is how
	  beautifulsoup4's _deprecated_alias failed to import.

	A module-level def that compiles to the module's method takes the same
	wrapper whenever it is decorated (printSmalltalkOn:'s module branch)."

	| own |
	(CallAst ___compileContext___ at: #'grailPreDecoratedDef' otherwise: nil) == self
		ifTrue: [^ false].
	self ___applicableLocalDecorators___ isEmpty ifTrue: [^ false].
	self isModuleScopeNestedDefTarget ifTrue: [^ true].
	self ___hasEvaluatedDefault___ ifTrue: [^ true].
	"Compared as binding KEYS (NameAst class >> ___bindingKeyFor___:): a module's
	``_'' is one binding whatever the parser numbered each mention (#2854), so
	``@_.wrap def _'' reads the name its def is about to replace even though
	the read is spelled ``___unused___'' and the def ``___unused2___''."
	own := (NameAst ___bindingKeyFor___: self ___mangledName___) asString.
	"A BARE decorator spelled like the def counts too -- ``h = mark(); @h def
	h()'', where CPython applies the OLD binding.  The parser records a bare
	decorator as a Symbol, which the expression walk below never sees, so the
	local emit bound the new function first and then called it on itself
	(TypeError, both paths)."
	^ self ___applicableLocalDecorators___ anySatisfy: [:deco |
		(deco isKindOf: Symbol)
			ifTrue: [(NameAst ___bindingKeyFor___: deco) asString = own]
			ifFalse: [self ___node: deco readsName: own]]

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___node: aNode namesFree: aSymbol [
	"Does aNode's subtree read or write the name aSymbol anywhere it is not
	the parameter of a nested def or lambda?  The walk is
	___anyDescendantSatisfies___:'s -- every instance variable but ``parent'',
	every node in a collection -- except that a nested def or lambda that
	takes aSymbol as a parameter is entered WITHOUT its body (see
	___namesEnclosingReceiver___:)."

	| ivars skipBody |
	(aNode isKindOf: NameAst) ifTrue: [^ aNode id asSymbol == aSymbol].
	skipBody := ((aNode isKindOf: FunctionDefAst) or: [aNode isKindOf: LambdaAst])
		and: [aNode args notNil and: [aNode args ___bindsParameterNamed___: aSymbol]].
	ivars := aNode class allInstVarNames.
	1 to: ivars size do: [:i |
		| ivar v |
		ivar := ivars at: i.
		(ivar == #'parent' or: [skipBody and: [ivar == #'body']]) ifFalse: [
			v := aNode instVarAt: i.
			(v isKindOf: AbstractNode)
				ifTrue: [(self ___node: v namesFree: aSymbol) ifTrue: [^ true]]
				ifFalse: [
					((v isKindOf: Collection) and: [(v isKindOf: CharacterCollection) not])
						ifTrue: [
							v do: [:e |
								((e isKindOf: AbstractNode)
									and: [self ___node: e namesFree: aSymbol])
										ifTrue: [^ true]]]]]].
	^ false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___node: aValue readsName: aString [
	"Does the expression aValue mention the bare name aString -- a binding key,
	NameAst class >> ___bindingKeyFor___: -- anywhere?  A
	reflective walk over each node's instance variables (skipping ``parent''),
	the shape ___irNodeContainsClassDef___: uses."

	aValue isNil ifTrue: [^ false].
	aValue isString ifTrue: [^ false].
	(aValue isKindOf: NameAst) ifTrue: [
		^ (NameAst ___bindingKeyFor___: aValue id) asString = aString].
	(aValue isKindOf: AbstractNode) ifTrue: [
		aValue class allInstVarNames doWithIndex: [:nameSym :i |
			nameSym == #parent ifFalse: [
				(self ___node: (aValue instVarAt: i) readsName: aString) ifTrue: [^ true]]].
		^ false].
	(aValue isKindOf: Collection) ifTrue: [
		aValue do: [:each |
			(self ___node: each readsName: aString) ifTrue: [^ true]].
		^ false].
	^ false

]

{ #category : 'Grail-declaration checks' }
FunctionDefAst >> ___noteNamesIn___: aScope [

	| inner |
	aScope bind: name.
	aScope visit: args.
	"The parser keeps a decorator that is only a name as a Symbol."
	decorator_list do: [:each |
		(each isKindOf: Symbol) ifTrue: [aScope use: each] ifFalse: [aScope visit: each]].
	inner := aScope functionScope.
	args ___noteParametersIn___: inner.
	inner visit: body

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___outsideOwnScopeFrameDo___: aBlock [
	"Evaluate aBlock with this def's frame, and any above it, off the lexical
	scope stack (CallAst class >> ___scopeStack___), then put them back.

	A default is evaluated in the scope AROUND the def, so a lambda or genexpr
	written in one is named from there: ``def d(x=lambda: 0)'' gives
	``<lambda>'', and a method's gives ``C.<lambda>''.  An IR method build
	pushes the def's frame around the WHOLE method (___installIRMethodOn___:),
	the parameter binding included, so the default's fallback -- the inline
	expression a method runs when the def-time memo has nothing, which is
	every call in a session that BINDS a committed module rather than running
	its body -- named it ``d.<locals>.<lambda>'' (#2930).  The text pushes the
	frame around the body statements only (printBodyOn:), so its fallback
	never had the def on the stack."

	| stack index saved |
	stack := CallAst ___scopeStack___.
	stack isNil ifTrue: [^ aBlock value].
	index := stack findFirst: [:frame | (frame at: 1) == self].
	index = 0 ifTrue: [^ aBlock value].
	saved := stack copyFrom: index to: stack size.
	CallAst ___restoreScopeDepth___: index - 1.
	^ aBlock ensure: [
		CallAst ___restoreScopeDepth___: index - 1.
		CallAst ___scopeStack___ addAll: saved]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___parameterLoadNodes___ [
	"A read of each of this def's parameters, in CPython's co_varnames order
	(positional-only, positional, keyword-only, *vararg, **kwarg), resolved
	exactly as a read in the body is: parented on the body, so a reserved
	name reads its transport temp, a class-body def's first parameter reads
	Smalltalk ``self'', and so on (see AbstractNode's synthesized NameAst for
	the same reason).  Positioned at the def, which the IR stamps need."

	| names |
	names := OrderedCollection new.
	(args posonlyargs ifNil: [#()]) do: [:each | names add: each name].
	(args args ifNil: [#()]) do: [:each | names add: each name].
	(args kwonlyargs ifNil: [#()]) do: [:each | names add: each name].
	args vararg ifNotNil: [:each | names add: each name].
	args kwarg ifNotNil: [:each | names add: each name].
	^ names asArray collect: [:each | | node |
		node := NameAst with: each asSymbol.
		node ctx: LoadAst basicNew.
		node setParent: body.
		node setPositionFrom: self.
		node]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___parserReclassedThisDef___ [
	"Did PythonParser convert this node into one of its class-body subclasses?
	That conversion IS how a @staticmethod / @classmethod / @property is handled,
	so it is also the signal that the decorator must not be applied again.

	Answered by class rather than by a flag, because the conversion is a
	changeClassTo: -- the node's class is the record of it."

	^ (self isKindOf: StaticFunctionDefAst)
		or: [(self isKindOf: ClassFunctionDefAst)
			or: [self isKindOf: InstanceFunctionDefAst]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___preEvaluableDecorators___ [
	"The decorators the pre-evaluated wrapper evaluates first, in source order:
	a module-level def's (applicableModuleDecorators) when it compiles to the
	module's method, the closure emit's otherwise."

	^ (CallAst moduleClassBeingCompiled notNil and: [self isModuleLevelDef])
		ifTrue: [self applicableModuleDecorators]
		ifFalse: [self ___applicableLocalDecorators___]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___preEvaluatedDecoratorIndexOf___: deco [
	"While this def is emitted inside ___printWithPreEvaluatedDecoratorsOn___:,
	the position of deco in the array its decorators were evaluated into;
	nil otherwise, and for a decorator that is not one of them."

	| i |
	(CallAst ___compileContext___ at: #'grailPreDecoratedDef' otherwise: nil) == self
		ifFalse: [^ nil].
	i := self ___preEvaluableDecorators___ indexOfIdentical: deco.
	^ i = 0 ifTrue: [nil] ifFalse: [i]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___printClassCellBoundDefOn___: aStream [
	"Emit a def whose name is an enclosing function's local reached past a
	method-local class (___bindsThroughClassCell___):

	    [| f | f := <the function>.  <its decorators, rebinding f>.
	        (<CallAst class >> ___classCellSetterOf___: f> value: (f)).
	    ] @env0:value.

	The method is compiled apart from that function, so ``f'' is no temp of
	it and the bare ``f := ...'' the def writes did not compile -- the whole
	method was a codegen-gap stub (#2332).  The def is emitted as it always is,
	into a block temp of its own name, and the finished value -- decorators
	applied -- is written through the class's setter cell once, as CPython
	binds the name once.  A read of ``f'' elsewhere goes through the class's
	reader cell, so it is not affected by the temp; the def's own body is a
	closure that reads its free ``f'' the same way.  The wrapper is
	printSmalltalkClassBodyRuntimeDefOn:'s, for the class-body home."

	| ctx previous |
	ctx := CallAst ___compileContext___.
	previous := ctx at: #'grailClassCellBoundDef' otherwise: nil.
	aStream nextPutAll: '[ | '; nextPutAll: self ___mangledName___; nextPutAll: ' |'; lf.
	ctx at: #'grailClassCellBoundDef' put: self.
	[self printSmalltalkOn: aStream]
		ensure: [ctx at: #'grailClassCellBoundDef' put: previous].
	aStream lf.
	self ___printClassCellStoreOf___: self ___mangledName___
		from: self ___mangledName___ on: aStream.
	aStream nextPutAll: '. ] @env0:value.'; lf

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___printDecoratorNameOn___: aStream name: aSymbol [
	"___printDecoratorNameWith___:name: as text on aStream, for the nested-def
	emits, which are not written through a ClassBuildEmitter."

	self ___printDecoratorNameWith___: (ClassBuildTextEmitter on: aStream) name: aSymbol

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___printDecoratorNameWith___: e name: aSymbol [
	"Emit a BARE-NAME decorator (the parser records those as Symbols rather
	than NameAsts) as the receiver of the decorator call.

	Normally the bare Smalltalk identifier is right: it names an enclosing
	method temp, a module-body slot, or a resolvable global.  IN A DOIT it can
	name nothing at all, and then a bare identifier is not a runtime error but
	a COMPILE error -- ``[1031] undefined symbol'' -- which aborts the whole
	exec()/eval() and cannot be caught from Python.  CPython raises NameError
	there, which is catchable, and test_decorators test_errors requires exactly
	that: ``eval(compile('@undef\ndef f(): pass\n...'), ctx)'' must raise
	NameError.

	___resolveBuiltinOrSignal___: is the same emit NameAst's own free-name
	fallback uses, so the two agree: it resolves a name injected into builtins
	at run time and raises the identical NameError on a miss.

	A name from BEYOND the class whose method this decorator is evaluated in
	(``def f(deco): class T: def m(self): class A: @deco def g...'') is no temp
	of that method, so it reads the class's closure cell, exactly as NameAst
	does for a non-bare decorator expression -- see
	___headerLocalBeyondClass___."

	(CallAst classBeingCompiled notNil
		and: [self ___headerLocalBeyondClass___: aSymbol]) ifTrue: [
			CallAst addCapturedClassName: aSymbol.
			^ e paren: [e classCell: aSymbol]].
	(self ___decoratorNameNeedsRuntimeLookup___: aSymbol) ifTrue: [
		^ e paren: [
			e send: #'___resolveBuiltinOrSignal___:' env: 0 to: [e var: 'NameError']
				with: {[e string: (NameAst ___bindingKeyFor___: aSymbol) asString]}]].
	"Compiled module code has the same hole (#1517): a name bound nowhere the
	compiler can see -- undefined, or bound only at run time through
	globals() -- made the WHOLE MODULE fail to compile.  It reads the module's
	globals then builtins at run time instead, raising NameError on a miss,
	which is NameAst's late module-name binding for an ordinary read."
	(self ___decoratorNameIsUnboundInModule___: aSymbol) ifTrue: [
		^ e paren: [
			e send: #'___moduleAttrLoad___:' env: 1
				to: [CallAst ___emitModuleInstanceOn___: e]
				with: {[e symbol: (NameAst ___bindingKeyFor___: aSymbol) asString]}]].
	e var: aSymbol asString

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___printParameterCaptureOn___: aStream [
	"Make every parameter a variable of the lazy wrapper's block, so a
	generator's, coroutine's or async generator's frame has all of them.

	GemStone keeps in a block's context only the temps some block READS.
	A parameter the body never reads was left in the home method, which has
	returned by the time the body runs, so gi_frame.f_locals (before the
	first next and after it) and cr_frame.f_locals lacked it where CPython
	has every parameter (test_inspect test_getgeneratorlocals,
	test_getasyncgenlocals).

	    ___gen___ ifNil: [{ p1 . p2 . ... } @env0:yourself].

	``___gen___'' is never nil, so the branch never runs: one compare when
	the body starts, nothing when the generator is made.

	THE ARRAY'S VALUE MUST BE USED (the ``yourself'').  Measured on 4.0: the
	compiler still captures the variables of a bare ``{ x . y }.'' into the
	context, but leaves the ones only that statement reads out of the
	block's argsAndTemps, which is where PyGeneratorBase >>
	___capturedArgsOf___: learns a context's slot names.  So a captured
	argument went unnamed and the slots after it took the wrong names:
	``def f(x, y): yield x'' reported x holding y's value."

	| loads |
	loads := self ___parameterLoadNodes___.
	loads isEmpty ifTrue: [^ self].
	aStream nextPutAll: '___gen___ ifNil: [{ '.
	loads
		do: [:each | each printSmalltalkOn: aStream]
		separatedBy: [aStream nextPutAll: ' . '].
	aStream nextPutAll: ' } @env0:yourself].'; lf

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___printReceiverRefusalOn___: aStream positional: posName kw: kwName [
	"The text form of the opening check ___refusesReceiver___ describes.
	posName and kwName are the packed form's two arguments, nil for the unary
	form, which has neither."

	aStream
		nextPutAll: 'UnboundMethod @env0:___refuseReceiver___: self positional: ';
		nextPutAll: (posName ifNil: ['nil']);
		nextPutAll: ' kw: ';
		nextPutAll: (kwName ifNil: ['nil']);
		nextPutAll: ' kwonly: #('.
	self ___kwonlyParamNameStrings___ do: [:n |
		aStream space; nextPutAll: n printString].
	aStream
		nextPutAll: ' ) qualifiedName: ';
		nextPutAll: (self ___qualifiedNameFor___: name) printString;
		nextPut: $.;
		lf

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___printWithPreEvaluatedDecoratorsOn___: aStream [
	"Emit the def wrapped so that its decorator expressions are evaluated
	FIRST, as CPython does:

	    [:___grailPreDeco___ |
	        alias := <the function>.
	        alias := (___grailPreDeco___ @env0:at: 1) value: { alias } value: nil.
	    ] @env0:value: { <decorator 1 expr>. ... }.

	The brace array is evaluated before the block runs, so ``alias.setter''
	reads the property still bound to the name, and a default sees what a
	decorator expression did; the def and its decorators then run as they
	always do, each decorator taken from the array
	(___preEvaluatedDecoratorIndexOf___:).  A block parameter because there
	is no way to declare a temp at this point in the emit -- the trick
	emitOrderedLocalDecoratorsOn: uses for a chain.  Only where the order is
	observable (___needsPreEvaluatedDecorators___), and for every decorated
	module-level def that compiles to the module's method: there the block
	holds the whole def statement -- its defaults, the slot clear, and the
	chain stored into the slot (printSmalltalkOn:'s module branch, #2943)."

	| ctx previous applicable |
	ctx := CallAst ___compileContext___.
	previous := ctx at: #'grailPreDecoratedDef' otherwise: nil.
	applicable := self ___preEvaluableDecorators___.
	aStream nextPutAll: '[:___grailPreDeco___ |'; lf.
	ctx at: #'grailPreDecoratedDef' put: self.
	[self printSmalltalkOn: aStream]
		ensure: [ctx at: #'grailPreDecoratedDef' put: previous].
	aStream lf; nextPutAll: '] @env0:value: { '.
	applicable doWithIndex: [:deco :i |
		i > 1 ifTrue: [aStream nextPutAll: '. '].
		self printDecoratorReceiverOn: aStream deco: deco].
	aStream nextPutAll: ' }.'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___privateClassBodyNameIn___: aDefaultNode owner: ownerClassName [
	"The MANGLED name when aDefaultNode is a bare private name -- ``__marker'',
	read as ``_MutableMapping__marker'' -- else nil.  Such a default can only
	mean the class-body binding, so when the stored default is missing (a
	deployed class: see Object >> ___grailClassDefault___:orClassBodyName:)
	the class attribute answers it.  Both emit arms ask this.

	Mangled from ownerClassName when the node answers its name unmangled: the
	IR arm builds a method after the class context that NameAst mangles
	through has moved on (collections.abc's MutableMapping.pop is IR-built)."

	| id mangled stem |
	(aDefaultNode isKindOf: NameAst) ifFalse: [^ nil].
	"The SOURCE spelling decides privacy: the parser has usually mangled ``id''
	already (``_C__x''), keeping ``__x'' in writtenId."
	id := aDefaultNode writtenId asString.
	((id size > 2) and: [(id copyFrom: 1 to: 2) = '__'
		and: [(id size >= 4 and: [(id copyFrom: id size - 1 to: id size) = '__']) not]])
			ifFalse: [^ nil].
	mangled := aDefaultNode id asString.
	mangled = id ifTrue: [mangled := aDefaultNode ___mangledId___ asString].
	(mangled = id and: [ownerClassName notNil]) ifTrue: [
		stem := ownerClassName asString.
		[stem notEmpty and: [stem first = $_]] whileTrue: [stem := stem copyFrom: 2 to: stem size].
		mangled := '_' , stem , id].
	^ mangled

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___propertyAccessorKind___ [
	"Which accessor of a property this def is, read off its OUTERMOST
	decorator: #getter for ``@property'', #setter / #deleter for
	``@<name>.setter'' / ``@<name>.deleter'' naming this def's own name, #other
	for ``@<name>.getter'', and nil for a def whose outermost decorator is not
	a property form at all -- nor one naming ANOTHER property, which is an
	ordinary decorator (isPropertyAccessorDecorator:).

	Only the outermost counts because that is the object the class ends up
	holding: ``@property @deco def x'' is property(deco(x)).  A property form
	further in is not a property this class declares."

	| first |
	decorator_list isNil ifTrue: [^ nil].
	decorator_list isEmpty ifTrue: [^ nil].
	first := decorator_list at: 1.
	(first isKindOf: Symbol) ifTrue: [
		^ first asSymbol == #'property' ifTrue: [#getter] ifFalse: [nil]].
	(self isPropertyAccessorDecorator: first) ifFalse: [^ nil].
	first attr asString = 'setter' ifTrue: [^ #setter].
	first attr asString = 'deleter' ifTrue: [^ #deleter].
	^ #other

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___pythonName___ [
	"The name this def's function shows Python -- its ``__name__'', and its
	code object's ``co_name'' -- as a String.

	It is ``name'', except for ``def _''.  ``_'' is no Smalltalk identifier, so
	the parser renames it to ``___unused___'' or, after a second ``def _'' or
	``class _'' in the scope, a numbered ``___unusedN___'' (PythonParser >>
	underscoreDefName), and that spelling was the function's name: ``def _():
	pass; _.__name__'' answered '___unused___' (#2854).  The selector, temp and
	binding sites keep ``name''; only what Python reads back is mapped."

	^ NameAst ___writtenSpellingOf___: name

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> ___pythonParamNameFor___: aName [
	"The Python name of the parameter whose binding temp is ``aName''.  The
	three generators pass printPositionalUnpackingOn: their parameter lists in
	different shapes -- raw names, transport names, receiver stripped -- so the
	mapping is by lookup over this def's own parameters rather than by index.
	Answers aName unchanged when it matches none, which is the safe direction:
	the name is only ever used in an error message."

	| target |
	target := aName asString.
	((args posonlyargs ifNil: [#()]) , (args args ifNil: [#()])) do: [:a |
		((a name asString = target)
			or: [(self transportParamName: a name) asString = target])
				ifTrue: [^ a pythonName]].
	^ NameAst ___writtenSpellingOf___: target

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___qualifiedNameFor___: aName [
	"``Cls.meth.<locals>.aName'' when this def is nested, else aName unchanged.
	CPython puts ``<locals>'' between an enclosing FUNCTION and the names inside
	it, and nothing between an enclosing CLASS and them -- a class body is not a
	function scope.

	The path comes from CallAst's lexical scope stack, which this def has not yet
	pushed itself onto at stamp time and HAS during its own body emit; the reader
	handles both.  It used to come from ``functionBeingCompiled'' and
	``classBeingCompiled'' directly, which hold one value each and so truncated
	anything deeper than one level: ``def a(): def b(): def c()'' answered
	``b.<locals>.c'' rather than CPython's ``a.<locals>.b.<locals>.c''.

	Shared by the __qualname__ stamp and by the arity-error message, which CPython
	also phrases with the qualified name -- test_keywordonlyarg builds its
	expected text from ``f.__qualname__'', so the two have to agree by
	construction rather than by coincidence."

	^ CallAst ___qualnameFor___: self name: aName

]

{ #category : 'Grail-printing' }
FunctionDefAst >> ___reachableStatements___: stmts [
	"Statements up to and including the first top-level `return`.
	Smalltalk rejects statements after ^ inside a block, so Python's
	(legal) unreachable tail after `return` must be dropped at codegen
	-- test_fractions.Rat.__rmod__ has dead code after its return and
	the whole module failed to compile."

	| out |
	out := OrderedCollection new.
	stmts do: [:each |
		out add: each.
		each isUnconditionalReturn ifTrue: [^ out]].
	^ out

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___readsDecoratorFromClassBody___: deco [
	"Is deco a bare-name decorator of this def that the class body binds,
	while the class body builds this def as a value (CallAst
	classBodyValueDefNode)?  Then it is read by ___emitClassBodyDecoratorRead___:with:
	(#2350).  A name the body binds nowhere is an enclosing-scope read, as
	before."

	(deco isKindOf: Symbol) ifFalse: [^ false].
	CallAst classBodyValueDefNode == self ifFalse: [^ false].
	CallAst classBeingCompiled isNil ifTrue: [^ false].
	(CallAst classBodyBoundNames notNil
		and: [CallAst classBodyBoundNames includes: deco asSymbol]) ifTrue: [^ true].
	^ CallAst classBodyConditionalNames notNil
		and: [CallAst classBodyConditionalNames includes: deco asSymbol]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___readsDecoratorThroughProbe___: deco [
	"Is deco a bare-name decorator read in a class body that can bind a name
	behind codegen's back (CallAst classBodyDynamicLocals: it calls locals() or
	vars())?  Then a write through that mapping may be what binds it, and the
	read asks the class first: ___emitClassBodyDecoratorProbe___:with:read:.

	Only for a def OF the class body: a method the class build decorates (the
	decorator scope is announced and no def is being built as a value), or the
	def the body builds as a value (a def in a class-body ``if'', loop, ``try''
	or ``with'').  A def nested in the latter's body is a function scope, whose
	decorator never sees the class namespace.

	And only when the class body ITSELF calls locals(), vars() or a bare eval()
	or exec() (___classBodyCallsFrameMapping___).  classBodyDynamicLocals is
	also set for a body only one of whose methods mentions them, which cannot
	bind a class-body name; probing there would change the code of every
	decorated method of such a class for nothing."

	(deco isKindOf: Symbol) ifFalse: [^ false].
	CallAst classBodyDynamicLocals ifFalse: [^ false].
	CallAst ___classBeingCompiledVar___ isNil ifTrue: [^ false].
	(CallAst classBodyValueDefNode == self
		or: [CallAst classBodyValueDefNode isNil
			and: [CallAst classBodyDecoratorScope notNil]]) ifFalse: [^ false].
	^ self ___classBodyCallsFrameMapping___

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___readsEarlierBindingOf___: aSymbol [
	"Whether one of this def's decorators is rooted at aSymbol --
	``@foo.setter'' over a non-property ``foo'', ``@foo.classlevel'' -- and so
	READS the earlier binding rather than simply replacing it.  A declarative
	property's own accessors are not: the property machinery assembles those.
	See ClassDefAst >> ___isRebindLaterInBody___:."

	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco |
		(self isPropertyAccessorDecorator: deco) not
			and: [(self ___decoratorRootName___: deco) == aSymbol]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___readsOnlyItsArguments___ [
	"Whether this def's body depends on nothing but its own arguments, so that
	its compiled body computes what CPython would under ANY globals.

	``types.FunctionType(f.__code__, globals, ...)'' runs f's code against the
	globals it is given.  Grail has no bytecode to rebind: a global read is
	compiled against f's own module.  So it can reuse f's compiled body only
	where that makes no difference, and this predicate, stamped onto the
	code object (PyCode >> ___markReadsOnlyItsArguments___), is how it knows.

	Every condition is about where a name could come from other than an
	argument, and each one is a refusal when in doubt:

	  * no free variables -- their cells belong to an activation, and Grail
	    cannot hand the body different ones;
	  * no ``global'' declaration;
	  * every name the body mentions is a parameter or a local.  ``reads'' is
	    the parser's whole mention set, store targets and names propagated out
	    of nested scopes included, so a builtin (``len''), a global and the
	    def's own name all disqualify it;
	  * no nested def, lambda, class or generator expression: CPython takes a
	    new function's ``__module__'', and a class's, from the globals'
	    ``__name__'';
	  * no import, which resolves relative names through the globals."

	| names |
	body isNil ifTrue: [^ false].
	(CallAst ___freeVariableNamesFor___: self) isEmpty ifFalse: [^ false].
	(body globalNames ifNil: [#()]) isEmpty ifFalse: [^ false].
	names := IdentitySet new.
	(body variables ifNil: [#()]) do: [:each | names add: each asSymbol].
	self ___coParameterNames___ do: [:each | names add: each asSymbol].
	((body reads ifNil: [#()]) allSatisfy: [:each | names includes: each asSymbol])
		ifFalse: [^ false].
	^ (body ___anyDescendantSatisfies___: [:node |
		(node isKindOf: FunctionDefAst)
			or: [(node isKindOf: LambdaAst)
			or: [(node isKindOf: ClassDefAst)
			or: [(node isKindOf: GeneratorExpAst)
			or: [(node isKindOf: ImportAst)
			or: [node isKindOf: ImportFromAst]]]]]]) not

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___rebindsAnEarlierModuleBinding___ [
	"Does an EARLIER statement of this module body store the module slot of
	this top-level def's name?

	    @overload
	    def f(x: int) -> int: ...
	    def f(x): return x          # the implementation

	    f = None
	    def f(): ...

	A top-level def compiles to a method on the module class and emits nothing
	at module-body time, while a decorator (printModuleDecoratorsOn:decorators:),
	an assignment or a def nested in an ``if'' / ``try'' stores the module slot
	-- and the slot out-ranks the method.  So the earlier binding stayed what
	every later ``f(...)'' called: for @overload the dummy that raises, which
	is why typing.py had to deviate.  CPython rebinds the name at the def;
	clearing the slot here is that rebinding, since an absent slot IS the
	method.

	Only after such a binding.  An unconditional clear for every undecorated
	def was tried and reverted (docs/Issues.md, ``A top-level def cannot rebind
	a decorated name''); a def no earlier statement stored over is not reached."

	| siblings sym |
	parent isNil ifTrue: [^ false].
	siblings := parent body.
	siblings isNil ifTrue: [^ false].
	sym := self ___mangledName___ asSymbol.
	siblings do: [:stmt |
		stmt == self ifTrue: [^ false].
		((stmt isKindOf: AbstractNode) and: [stmt ___storesModuleSlot___: sym])
			ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___rebindsParameterNamed___: aSymbol [
	"Whether this def rebinds its parameter aSymbol: its own body assigns it, or
	a scope nested in it declares it ``nonlocal'' -- a nested def, a class body,
	or a method of a class defined here, at any depth.  CPython's parameters are
	ordinary locals, so such a store binds OUR name, and the method must read the
	new value afterwards.

	Asked for the RECEIVER parameter, which Grail carries as Smalltalk ``self''
	and which cannot be assigned: a rebound receiver travels in a temp instead
	(generateMethodSourceOn:, ___irSelfReboundName___), and NameAst's receiver
	walks must then name that temp rather than ``self''.  Counting only the
	body's own assignments left a nested store writing to ``self'', so

	    def make2(self):
	        class L:
	            def set(s):
	                nonlocal self
	                self = 'reset'

	did not compile on either codegen arm (#2790).

	OVER-APPROXIMATES, as nonlocalDeclaredNamesInSubtree does: a nested def that
	declares a middle def's own ``self'' nonlocal also counts.  The cost is the
	generic object path for this method's receiver; a miss is a method that will
	not compile."

	^ (self assignedNamesInBody includes: aSymbol asSymbol)
		or: [self nonlocalDeclaredNamesInSubtree includes: aSymbol asSymbol]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___receiverParamName___ [
	"The name of the parameter that ClassDefAst's signature table DROPS --
	``self'' for an instance method, ``cls'' for a classmethod, whatever the
	def actually wrote.  nil when the def declares no positional parameter.

	The table is bound-shaped on purpose (a bound access supplies the
	receiver, and CPython omits it there), but the UNBOUND read must show it:
	CPython's ``signature(Cls.method)'' includes ``self''.  Recording the name
	separately keeps the existing table byte-identical while making the
	unbound form reconstructible -- the alternative, emitting the receiver
	into the spec and stripping it at every bound read, would have needed a
	staticness marker in the table too."

	| allPositional |
	args ifNil: [^ nil].
	allPositional := (args posonlyargs ifNil: [#()]) , (args args ifNil: [#()]).
	allPositional isEmpty ifTrue: [^ nil].
	^ (allPositional at: 1) name asString

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___refusesReceiver___ [
	"Asked of a def compiled as a METHOD (an instance method or a @classmethod,
	never a @staticmethod): does it take no positional argument at all, so that
	the instance -- or the class -- a call through one supplies is an argument
	too many?  ``def h()'' and ``def ko(*, x=3)'' do; ``def m(*args)'' does not,
	since the receiver is args[0] (issue #1434).  Such a method opens with
	UnboundMethod >> ___refuseReceiver___:positional:kw:kwonly:qualifiedName:."

	^ self ___receiverParamName___ isNil
		and: [args isNil or: [args vararg isNil]]

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> ___requiredKeywordOnlyNames___ [
	"The keyword-only parameters declared WITHOUT a default, in order -- the ones
	the generators that bake defaults in can know are required at compile time."

	| result |
	result := OrderedCollection new.
	(args kwonlyargs ifNil: [#()]) doWithIndex: [:each :i |
		((args kw_defaults ifNil: [#()]) at: i ifAbsent: [nil]) isNil
			ifTrue: [result add: each pythonName]].
	^ result asArray

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> ___reservedParamRebound___: aName assigned: assignedNames [
	"Is aName a pseudo-variable-spelled parameter (``self'', ``nil'', ...)
	that the body rebinds?  Such a parameter cannot stay the read-only method
	argument it otherwise rides in as: ``def f(self): self = 7'' compiled
	``_self := 7'' against the argument and failed (CompileError 1029,
	``expected an assignable variable'')."

	^ (self isSmalltalkReservedIdentifier: aName)
		and: [(assignedNames includes: aName asSymbol)
			or: [assignedNames includes: aName asString]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___staticMethodIsOutermost___ [
	"Is ``@staticmethod'' the OUTERMOST decorator on this def, so that the
	class must hold staticmethod(deco(f))?  The same question
	___classMethodIsOutermost___ asks, with the same answer for the other
	positions: ``@deco @staticmethod def f'' is deco(staticmethod(f)), and what
	deco returns is what the class holds."

	| first |
	decorator_list isNil ifTrue: [^ false].
	decorator_list isEmpty ifTrue: [^ false].
	first := decorator_list at: 1.
	^ (first isKindOf: Symbol) and: [first asSymbol == #'staticmethod']

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___stmtEndsWithInlineReturn___: stmt [
	"True when emitting stmt in a ``^''-return mode leaves a caret
	return as the LAST statement at the enclosing block level.  A bare
	ReturnAst obviously does; so does a while/for whose ``else''
	clause ends with a return, because the orelse statements print
	inline after the loop at the same level (django.utils.autoreload's
	wait_for_apps_ready ends with while/else/return).  ``if'' branches
	don't count — their returns sit inside ifTrue:/ifFalse: blocks, so
	a trailing fall-through after the send is still parseable."

	| ivars idx orelse lastStmt |
	(stmt isKindOf: ReturnAst) ifTrue: [^ true].
	((stmt isKindOf: WhileAst) or: [stmt isKindOf: ForAst]) ifFalse: [^ false].
	ivars := stmt class allInstVarNames.
	idx := ivars indexOf: #orelse.
	idx = 0 ifTrue: [^ false].
	orelse := stmt instVarAt: idx.
	orelse isNil ifTrue: [^ false].
	(orelse isKindOf: AbstractNode) ifTrue: [
		"SuiteAst wrapper — take its statement list."
		| sIvars sIdx |
		sIvars := orelse class allInstVarNames.
		sIdx := sIvars indexOf: #body.
		sIdx = 0 ifTrue: [^ false].
		orelse := orelse instVarAt: sIdx].
	(orelse isKindOf: SequenceableCollection) ifFalse: [^ false].
	orelse isEmpty ifTrue: [^ false].
	lastStmt := orelse last.
	^ self ___stmtEndsWithInlineReturn___: lastStmt

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> ___stringsLiteral___: names [
	"names as the source of ONE literal Array of Strings -- ``#('a' 'b')''."

	| ws |
	ws := WriteStream on: String new.
	ws nextPutAll: '#('.
	names do: [:n |
		ws nextPut: $'.
		n do: [:c | c = $' ifTrue: [ws nextPut: $']. ws nextPut: c].
		ws nextPut: $'; space].
	ws nextPut: $).
	^ ws contents

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___valueDefAnnotationsContain___: aNode [
	"Is aNode in one of this def's annotations -- a parameter's or the
	return's?  Asked of a def a class body builds as a value (CallAst
	classBodyValueDefNode): CPython evaluates the annotations in a scope that
	sees the class namespace, so a read there reads the class first, as a
	read in the def's header does (NameAst >> ___emitIRValueOn___:, #2997).
	A lambda or comprehension inside an annotation is a scope of its own,
	which NameAst >> ___readsAsClassBodyValue___ still tells apart."

	| annotations node |
	annotations := IdentitySet new.
	self ___annotatedArgs___ do: [:a | annotations add: a annotation].
	returns ifNotNil: [:r | annotations add: r].
	annotations isEmpty ifTrue: [^ false].
	node := aNode.
	[node notNil and: [node ~~ self]] whileTrue: [
		(annotations includes: node) ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> ___valueDefHeaderContains___: aNode [
	"Is aNode in this def's decorators or parameter defaults -- the parts the
	enclosing scope evaluates -- rather than its body or annotations?  Asked
	of a def a class body builds as a value (CallAst classBodyValueDefNode),
	whose header reads the class namespace (NameAst >> ___emitIRValueOn___:,
	plan P3.7).

	A node hanging directly off the def's ArgumentsAst that is not a parameter
	is a default too, whether or not the parser made it: a bare ``eval(src)''
	default stands for ``eval(src, globals(), locals())'' in a class body
	(CallAst >> ___classBodyEvalExecCall___), and that call is parented in the
	original's place, so a walk from inside it never meets the original.
	Missing it, the locals() read the class-body namespace for its names as
	the def's own body would, past the class: NameError at module level, and
	the module's global of the name inside a function (#3036)."

	| header node |
	header := IdentitySet new.
	(decorator_list ifNil: [#()]) do: [:d | (d isKindOf: AbstractNode) ifTrue: [header add: d]].
	(self ___defaultedPositionalParams___ asArray , self ___defaultedKeywordOnlyParams___ asArray)
		do: [:pair | (pair at: 2) ifNotNil: [:dflt | header add: dflt]].
	node := aNode.
	[node notNil and: [node ~~ self]] whileTrue: [
		(header includes: node) ifTrue: [^ true].
		(args notNil and: [node parent == args and: [(node isKindOf: ArgAst) not]])
			ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-Codegen' }
FunctionDefAst >> ___varargForwarderReach___ [
	"How far past the NAMED positional parameters a ``*args'' def offers
	fixed-arity forwarders.

	Four.  It is a reach, not a limit on what the def accepts: the def still
	takes any number of arguments through its varargs body, and this only
	bounds which fixed-arity ENTRY POINTS are offered for overriding an
	inherited method.  A base method of arity five or more, overridden by a
	``*args'' def, would still be missed -- there are none in the corpus, and
	the alternative is emitting guarded bodies for arities nothing calls."

	^ 4

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___varargsForwarderSourceStripSelf___: stripSelf stem: stem [
	"Shared body for the varargs forwarders.  paramNames is the list of
	Python parameters that become call arguments (self stripped for
	instance methods).  Emit:
	  _name: positional kw: kwargs
	  | p1 p2 ... |
	  p1 := (positional size >= 1) ifTrue: [positional at: 1]
	        ifFalse: [kwargs...'p1'... ifAbsent default/TypeError].
	  ...
	  ^ self name: p1 _: p2 ...       (module: bare selector)
	  ^ self <sel>                    (instance: env-1 fixed selector)

	stem is the name both selectors are built from.  An instance method's is its
	MANGLED name, as the method itself and every call site are: ``def __m(self,
	x)'' in class C compiles to ``_C__m:'', and ``self.__m(x=1)'' sends ``__C__m:kw:''.  The
	raw name here gave the companion ``___m:kw:'' forwarding to ``__m:'', so
	a keyword call to a private method was an uncatchable DNU (#1422).

	The parameter NAMES ``___pos___'' and ``___kw___'' are read at run time:
	UnboundMethod >> ___callPacked___:onSpecial:positional:kw: tells this
	forwarder from a packed method that holds the body by its first argument
	name, because only the latter can be recompiled for a special receiver.

	So are the TEMPS, one per parameter and in order: super() matches keywords to
	them (UnboundMethod >> ___callKeywordForm___:on:args:kw:).  A positional-only
	parameter takes no keyword, and its temp a name no keyword has."

	| stream callParams allParams defaults firstDefault posonlyNames tempFor |
	stream := AppendStream on: Unicode7 new.
	allParams := self allParameterNames.
	callParams := stripSelf
		ifTrue: [allParams copyFrom: 2 to: allParams size]
		ifFalse: [allParams].
	"Positional-only parameters are not keyword-bindable, so their keyword must
	be left for **kwargs instead of ALSO binding the parameter -- the same fix as
	in printPositionalUnpackingOn:..., which this forwarder duplicates for the
	class-body method form.  Fixing only that one left ``C(dict=42)'' still
	double-applying while the equivalent module-level function was correct."
	posonlyNames := (args posonlyargs ifNil: [#()])
		collect: [:a | a name asString].
	tempFor := [:p | (posonlyNames includes: p asString)
		ifTrue: ['___posonly_' , p asString]
		ifFalse: [self transportParamName: p]].
	"Defaults align to the TAIL of args (posonly+args)."
	defaults := args defaults.
	firstDefault := (args posonlyargs size + args args size)
		- (defaults isNil ifTrue: [0] ifFalse: [defaults size]).

	stream nextPut: $_; nextPutAll: stem; nextPutAll: ': ___pos___ kw: ___kw___'; lf.
	callParams isEmpty ifFalse: [
		stream nextPutAll: '| '.
		callParams do: [:p | stream nextPutAll: (tempFor value: p); space].
		stream nextPut: $|; lf.
	].
	"Reject extra positional / unexpected keyword args BEFORE binding (the
	fixed selector we forward to would otherwise silently drop them).  Ahead
	of the loop for the reason printPositionalUnpackingOn: gives: the binding
	raises ``missing required argument'' for the first parameter it cannot
	fill, so running the guards afterwards let that outrank what the caller
	actually did wrong -- passing a positional-only parameter by keyword."
	self printArgCountChecksOn: stream
		positionalName: '___pos___' kwargsName: '___kw___' nPositional: callParams size.
	"The all-at-once missing-parameter check, as in printPositionalUnpackingOn:.
	``firstDefault'' counts over the FULL parameter list, so a stripped receiver
	shifts it by one relative to callParams; clamp because a def may have more
	defaults than this forwarder has parameters."
	self printMissingPositionalCheckOn: stream
		paramNames: callParams
		positionalName: '___pos___'
		kwargsName: '___kw___'
		requiredCount: ((firstDefault - (stripSelf ifTrue: [1] ifFalse: [0]))
			min: callParams size)
		posonlyNames: posonlyNames.
	callParams doWithIndex: [:p :i |
		| absoluteIdx isPosOnly |
		"absolute parameter index in the full (self-included) list, to
		align with the fixed selector's positional order."
		absoluteIdx := stripSelf ifTrue: [i + 1] ifFalse: [i].
		isPosOnly := posonlyNames includes: p asString.
		stream nextPutAll: (tempFor value: p);
			nextPutAll: ' := (___pos___ @env0:size @env0:>= '; print: i;
			nextPutAll: ') ifTrue: [___pos___ @env0:at: '; print: i;
			nextPutAll: '] ifFalse: ['.
		isPosOnly ifFalse: [
			stream
				nextPutAll: '(___kw___ @env0:isNil @env0:not and: [___kw___ @env0:includesKey: ''';
				nextPutAll: (NameAst ___writtenSpellingOf___: p);
				nextPutAll: ''']) ifTrue: [___kw___ @env0:at: '''; nextPutAll: (NameAst ___writtenSpellingOf___: p);
				nextPutAll: '''] ifFalse: ['].
		"Default expression when this param has one; else TypeError."
		(defaults notNil and: [absoluteIdx >= (firstDefault + 1)
			and: [absoluteIdx <= (args posonlyargs size + args args size)]])
			ifTrue: [
				| d |
				d := defaults at: absoluteIdx - firstDefault.
				d printSmalltalkOn: stream ]
			ifFalse: [
				self printSingleMissingArgumentOn: stream
					name: p kind: 'positional' ].
		"One close per gate opened — the kwargs gate is absent for a
		positional-only parameter."
		stream nextPutAll: (isPosOnly ifTrue: ['].'] ifFalse: [']].']); lf.
	].
	"Forward to the fixed-arity selector.

	NON-VIRTUALLY for a def that runs against a CLASS receiver -- __new__,
	and the implicit classmethods __init_subclass__ / __class_getitem__.
	They compile instance-side, and a virtual ``self __new__: x'' on the
	class finds the CLASS-side ``object class >> __new__:'' first -- object's
	allocator, which took the argument for the class to instantiate.
	``A(cls=1)'' for ``def __new__(_cls, cls)'' therefore ran ``1 new'', an
	uncatchable error, while ``A(1)'' worked: only the keyword path goes
	through this forwarder (collections.namedtuple builds exactly this
	__new__, and typing's NamedTuple test calls it with cls=...).  The kernel
	performMethod: forms take at most four arguments; beyond that the send
	stays virtual, as it was."
	((#('__new__' '__init_subclass__' '__class_getitem__') includes: name asString)
		and: [callParams size <= 4]) ifTrue: [
			| fixedSel |
			fixedSel := name.
			callParams isEmpty ifFalse: [
				fixedSel := name , ':'.
				2 to: callParams size do: [:i | fixedSel := fixedSel , '_:']].
			stream nextPutAll: '^ self @env0:'.
			callParams do: [:p |
				stream nextPutAll: 'with: '; nextPutAll: (tempFor value: p); space].
			stream
				nextPutAll: 'performMethod: ';
				nextPutAll: '((self @env0:whichClassIncludesSelector: #''';
				nextPutAll: fixedSel;
				nextPutAll: ''' environmentId: 1) @env0:compiledMethodAt: #''';
				nextPutAll: fixedSel;
				nextPutAll: ''' environmentId: 1)'.
			^ stream contents].
	stream nextPutAll: '^ self '.
	stripSelf
		ifTrue: [
			callParams isEmpty
				ifTrue: [stream nextPutAll: stem]
				ifFalse: [
					stream nextPutAll: stem; nextPutAll: ': '; nextPutAll: (tempFor value: (callParams at: 1)).
					2 to: callParams size do: [:i |
						stream nextPutAll: ' _: '; nextPutAll: (tempFor value: (callParams at: i))]] ]
		ifFalse: [
			callParams isEmpty
				ifTrue: [stream nextPutAll: stem]
				ifFalse: [
					stream nextPutAll: stem; nextPutAll: ': '; nextPutAll: (tempFor value: (callParams at: 1)).
					2 to: callParams size do: [:i |
						stream nextPutAll: ' _: '; nextPutAll: (tempFor value: (callParams at: i))]] ].
	^ stream contents

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___withValueDefAnnotationScope___: aBoolean do: aBlock [
	"Evaluate aBlock -- the emit of this def's annotate block, text or IR --
	with the class-namespace read a METHOD's annotations get, when this is a
	def its class body builds as a value (one in a class-body ``if'', loop,
	``try'' or ``with''; CallAst classBodyValueDefNode) and aBoolean says the
	class build can name the class.

	CPython evaluates a def's annotations, lazily, in a scope that sees the
	class namespace: a name the class binds anywhere is read from it first,
	then from the globals and builtins (NameAst >>
	___readsMethodAnnotationClassScope___).  A method gets that read through
	the class's annotations table.  A value def's annotations were read as
	class-body values instead, which decide at compile time from what the body
	has bound BEFORE the def, so a name bound after it went to the module:
	``class Later'' later in the body was a NameError, and a class attribute
	``Z = 'class''' read the module's Z (#2998).

	The read is the method's, sent to the variable that holds the class in the
	class build (CallAst methodAnnotationClassReceiver) rather than to
	``self'', since the annotate block is a closure there and not a method of
	the class."

	| classDef receiver savedScope savedReceiver |
	(aBoolean and: [CallAst classBodyValueDefNode == self]) ifFalse: [^ aBlock value].
	classDef := self ___classBodyScope___.
	receiver := CallAst ___classBeingCompiledVar___.
	(classDef isNil or: [receiver isNil]) ifTrue: [^ aBlock value].
	savedScope := CallAst methodAnnotationClassScope.
	savedReceiver := CallAst methodAnnotationClassReceiver.
	CallAst methodAnnotationClassScope: classDef ___annotationScopeNames___.
	CallAst methodAnnotationClassReceiver: receiver.
	^ aBlock ensure: [
		CallAst methodAnnotationClassScope: savedScope.
		CallAst methodAnnotationClassReceiver: savedReceiver]

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> ___wrapsBody___ [
	"True when a CALL must not run the body -- it has to answer a lazy object
	instead.  Two reasons, and they emit the same shape:

	  * a GENERATOR (the body contains yield), answering a PythonGenerator
	  * a COROUTINE (``async def''), answering a PythonCoroutine

	Everything that keyed off isGenerator keys off this instead, because the
	question was never really ``is it a generator'' -- it was ``is the body a
	Smalltalk BLOCK rather than a method body''.  That governs the wrapper emit,
	its closing bracket, and whether ``return'' can use the direct ``^'' path or
	must signal PythonReturn for the block handler to catch."

	^ self isGenerator or: [self isAsync]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> ___wrapsPropertyAccessor___ [
	"Does a decorator BENEATH this property accessor's property form replace
	the function -- ``@property @deprecated(...) def x'' -- so the accessor the
	property must call is the decorator's result rather than the compiled
	body?

	@abstractmethod does not count, bare or as ``@abc.abstractmethod'': it
	marks the function and hands the same one back, so the compiled body is
	still the accessor, and the ordinary property path already serves it."

	| marking |
	marking := #('abstractmethod' 'abstractproperty').
	^ self applicableMethodDecorators anySatisfy: [:deco |
		(deco isKindOf: Symbol)
			ifTrue: [(marking includes: deco asString) not]
			ifFalse: [
				"``@abc.abstractmethod'' is the same marker, spelled dotted."
				((deco isKindOf: AttributeAst)
					and: [marking includes: deco attr asString]) not]]

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> allParameterNames [
	"Return an Array of all parameter names in order: posonlyargs then args."

	| result |
	result := OrderedCollection new.
	args posonlyargs do: [:each | result add: each name].
	args args do: [:each | result add: each name].
	^ result asArray

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> applicableMethodDecorators [
	"Decorators to apply at class-build time for a CLASS-BODY method, as
	``Cls.m = A(B(Cls.m))'' -- the module-scope ``applicableModuleDecorators''
	for methods.  Source order preserved (outermost first).

	Empty for a def Grail already handles some other way, because applying the
	decorator on top of that handling would either double-apply it or wrap a
	body that is deliberately not the Python one:

	  * @staticmethod / @classmethod / @property -- handled at PARSE time by
	    re-classing this node (isClassDeclarativeDecorator:), and @property is
	    additionally paired with a synthesized setter.
	  * @x.setter / @x.getter / @x.deleter -- property accessor forms; the def
	    IS the accessor and compiles to the paired selector.
	  * @typing.overload -- the stub is not the implementation.
	  * @requires_resource for a resource the run does not enable, and
	    @cpython_only -- ClassDefAst replaced the BODY with a
	    self.skipTest(...), so there is no real method to wrap.  For a
	    resource it does enable, the method's other decorators apply and
	    @requires_resource itself is left out: it would answer the method
	    unchanged (isRequiresResourceDecorator:).
	  * @bigmemtest and friends -- the def was normalised to a dry-run
	    varargs form with an injected size default.
	  * grail's @smalltalk -- the body is rewritten into an env-0 forwarder."

	(self isOverloadStub
		or: [self isBigmemtestDecorated
		or: [self isSkippedForItsResource
		or: [self isCpythonOnlyDecorated
		or: [self isSmalltalkForwarder]]]]) ifTrue: [^ #()].
	decorator_list isNil ifTrue: [^ #()].
	^ decorator_list reject: [:deco |
		(self isClassDeclarativeDecorator: deco)
			or: [(self isPropertyAccessorDecorator: deco)
			or: [self isRequiresResourceDecorator: deco]]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> applicableModuleDecorators [
	"Decorators to apply at module-body time for a top-level def: ALL of
	decorator_list.  Source order preserved (outermost first), so ``@A @B def f''
	yields { A. B } and is applied as A(B(f)).

	This used to reject the class-declarative ones (staticmethod / classmethod /
	property) on the grounds that the parser had already handled them by
	re-classing the node.  It only does that INSIDE a class -- PythonParser
	re-classes under ``classNesting > 0'' -- so at module scope nothing had
	handled them and rejecting them silently DROPPED the decorator:

	    @classmethod
	    def f(cls, arg): ...
	    type(f)        # CPython: classmethod.  Was: the plain function.

	``classmethod(f)'' spelled as a call already answered a real classmethod, so
	the two spellings disagreed.  It matters beyond introspection because the
	descriptor kind is what a later consumer dispatches on: functools'
	test_callable_register registers ``@classmethod def _(cls, arg)'' with
	singledispatch, and a plain function there is called without its class."

	decorator_list isNil ifTrue: [^ #()].
	^ decorator_list

]

{ #category : 'Grail-other' }
FunctionDefAst >> applyBigmemtestDefaultIfNeeded [
	"Normalisation pass for ``@bigmemtest''-family test methods (see
	isBigmemtestDecorated).  Injects a synthetic trailing default equal
	to CPython's own no-memlimit maxsize (5147) so the required ``size''
	parameter becomes optional and the method is callable with no args
	— the dry-run path CPython itself takes when no ``-M'' limit is set.

	Must run BEFORE compilesAsVarargs is consulted (giving a param a
	default flips the def to the varargs form, whose prologue binds
	``size'' from the default), so ClassDefRuntime invokes it up front.
	Idempotent — guarded on a currently-empty defaults list — and scoped
	to the bigmemtest family plus a real trailing parameter, so no other
	method's codegen is touched."
	(self isBigmemtestDecorated
		and: [(args defaults isNil or: [args defaults isEmpty])
		and: [(args posonlyargs size + args args size) > 1]]) ifTrue: [
			args appendDefault: (ConstantAst new
					value: 5147;
					kind: nil;
					"POSITIONED ON THE ``def'' ITSELF, and it has to be positioned at
					all.  This node is SYNTHETIC -- it stands for no characters of
					the source -- and a node with no beginPosition is not merely
					unmapped: PyMethodIRBuilder>>atNode: computes ``beginPosition -
					sourceBase + 1'' and raised ``nil does not understand #-'', so
					the IR build of every @bigmemtest method fell back to text.
					The def's own extent is what CPython would blame for a default
					evaluated at definition time, and it keeps the node well formed
					for every consumer rather than only for the one that crashed."
					beginPosition: self beginPosition;
					endPosition: self endPosition;
					beginLine: self beginLine;
					endLine: self endLine;
					yourself)].

]

{ #category : 'Grail-printing' }
FunctionDefAst >> args [
	^args

]

{ #category : 'Grail-printing' }
FunctionDefAst >> args: newValue [
	args := newValue

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> argumentDefaultsContainYield: anArgumentsAst [
	"Does a default value -- positional or keyword-only -- of a nested def or
	lambda contain a yield?  Those are evaluated in the enclosing function.
	kw_defaults holds nil for a keyword-only parameter with no default."

	anArgumentsAst isNil ifTrue: [^ false].
	^ (self bodyContainsYieldExceptNestedDefs: anArgumentsAst defaults)
		or: [self bodyContainsYieldExceptNestedDefs: anArgumentsAst kw_defaults]

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> assignedNamesInBody [
	"Return the IdentitySet of names bound anywhere in the body — i.e.
	names that are assigned, augmented-assigned, used as a for-loop
	target, walrus target, except-as / with-as target, or bound by a
	nested ``def`` / ``class`` / ``import`` statement.

	The parser's declareWrite: calls populate body.writes at every
	such binding site; this accessor just exposes that set.  Excludes
	parameter declarations (those use declareVariable:, which lands
	in body.variables but not body.writes — see PythonParser >>
	parseFunctionDefWithDecorators:).  May be nil for hand-built
	BlockAst nodes that predate write-tracking; treat nil as empty."

	^ body writes ifNil: [IdentitySet new]

]

{ #category : 'Grail-accessing' }
FunctionDefAst >> body [

	^ body

]

{ #category : 'Grail-printing' }
FunctionDefAst >> body: newValue [
	body := newValue

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> bodyContainsYieldExceptNestedDefs: stmts [
	"Walk an array of statements (or a single statement) looking
	for YieldAst / YieldFromAst, but don't descend into FunctionDefAst
	or LambdaAst — yield in a nested def belongs to that def."

	stmts isNil ifTrue: [^false].
	(stmts isKindOf: SequenceableCollection) ifFalse: [
		^ self nodeContainsYieldExceptNestedDefs: stmts
	].
	stmts do: [:stmt |
		(self nodeContainsYieldExceptNestedDefs: stmt) ifTrue: [^true]
	].
	^false

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> collectCellCapturedNamesFrom: node into: aSet [
	"Recursive walk adding every nested def's / lambda's free variables to
	aSet.  Shaped like collectDeletedNamesFrom:into:, and descends INTO the
	nested defs for the same reason: a def two levels down may close over a
	local of this one."

	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self collectCellCapturedNamesFrom: each into: aSet].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [
		"A node that cannot say what it closes over simply contributes nothing;
		AlmostOutOfStackError is an Error subclass and must never be eaten."
		([CallAst ___freeVariableNamesFor___: node]
			on: Error do: [:ex |
				(ex isKindOf: AlmostOutOfStackError) ifTrue: [ex pass].
				ex return: #()]) do: [:n | aSet add: n asSymbol]].
	"Skip the parent back-pointer so the walk cannot cycle up the tree."
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self collectCellCapturedNamesFrom: (node instVarAt: i) into: aSet]].

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> collectDeletedNamesFrom: node into: aSet [
	"Recursive walk collecting bare-name ``del'' targets into aSet.
	Handles both a single node and a collection of them."

	| targets |
	node isNil ifTrue: [^ self].
	"Strings and Symbols are SequenceableCollections; recursing into them
	would walk every Character for nothing."
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self collectDeletedNamesFrom: each into: aSet].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	(node isKindOf: DeleteAst) ifTrue: [
		targets := node deletedTargets.
		targets ifNotNil: [
			targets do: [:t |
				(t isKindOf: NameAst) ifTrue: [aSet add: t id asSymbol]]]].
	"``except E as x'' ends in an implicit ``del x'' (PEP 3110).  Counted only
	where x is an ENCLOSING function's variable -- ``nonlocal x'' in the
	handler's function -- which is the case a nested del exists to cover: a
	handler in a method of a function-local class unbinds the function's x
	through the class's setter cell, and a read of x in the function must
	keep its guard (#2332).  A handler's own local is the local flow's
	business, as it was."
	((node isKindOf: ExceptHandlerAst)
		and: [node name notNil
		and: [node ___nearestEnclosingFunctionDeclaresNonlocal___: node name asSymbol]])
			ifTrue: [aSet add: node name asSymbol].
	"Walk every instVar, skipping the ``parent'' back-pointer so the
	walk cannot cycle up the tree."
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self collectDeletedNamesFrom: (node instVarAt: i) into: aSet]].

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> collectNestedClassNamesFrom: node into: aSet inClass: inClass [
	"Recursive walk collecting into aSet every bare name read or written inside
	a class statement beneath this def -- the walk of
	collectNonlocalNamesFrom:into:, counting a NameAst only once it is inside a
	ClassDefAst."

	| nowInClass |
	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self collectNestedClassNamesFrom: each into: aSet inClass: inClass].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	nowInClass := inClass or: [node isKindOf: ClassDefAst].
	(nowInClass and: [node isKindOf: NameAst]) ifTrue: [
		node id ifNotNil: [:n | aSet add: n asSymbol]].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self collectNestedClassNamesFrom: (node instVarAt: i) into: aSet inClass: nowInClass]]

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> collectNonlocalNamesFrom: node into: aSet [
	"Recursive walk collecting ``nonlocal'' declared names into aSet.
	The twin of collectDeletedNamesFrom:into:, and traverses identically."

	node isNil ifTrue: [^ self].
	node isString ifTrue: [^ self].
	(node isKindOf: SequenceableCollection) ifTrue: [
		node do: [:each | self collectNonlocalNamesFrom: each into: aSet].
		^ self].
	(node isKindOf: AbstractNode) ifFalse: [^ self].
	(node isKindOf: NonlocalAst) ifTrue: [
		node names ifNotNil: [:ns |
			ns do: [:n | aSet add: n asSymbol]]].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			self collectNonlocalNamesFrom: (node instVarAt: i) into: aSet]].

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> compilesAsVarargs [
	"True when this def must compile to the varargs ``_name:kw:'' form
	(positional array + keyword dict) rather than a fixed-arity
	selector.  Always for complex signatures (the inverse of
	isSimplePositionalArgs), AND forced for ``__init__'' even when it
	is simple-positional: a fixed-arity selector encodes only arity,
	not parameter names, so it can't bind keyword arguments.  Routing
	``__init__'' through the varargs form (whose prologue already binds
	positional-then-keyword by name, via printPositionalUnpackingOn:)
	makes construction ``Foo(1, 2)'', keyword construction
	``Foo(a=1, b=2)'', and ``super().__init__(a=1, b=2)'' all work
	uniformly — and sidesteps the Super dispatch's positional-arity
	cap, since the varargs form takes any number of arguments.

	Scoped to ``__init__'' for now (the super-call hot spot); other
	simple-positional methods still use fixed-arity selectors and do
	not yet accept keyword calls."

	self isSimplePositionalArgs ifFalse: [^ true].
	^ name asSymbol == #'__init__'

]

{ #category : 'Grail-printing' }
FunctionDefAst >> decorator_list [
	^decorator_list

]

{ #category : 'Grail-printing' }
FunctionDefAst >> decorator_list: newValue [
	decorator_list := newValue

]

{ #category : 'Grail-other' }
FunctionDefAst >> decoratorList [

	^decorator_list

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> decoratorRefersToSmalltalk: deco [
	"Recognise grail's ``@smalltalk'' decorator in every shape the parser
	may store: a bare name (the parser collapses ``@smalltalk'' to the
	Symbol/String ``smalltalk''; a NameAst is handled too for safety), the
	``@grail.smalltalk'' attribute form (AttributeAst attr 'smalltalk'), or
	either wrapped in a call ``@smalltalk('sel')'' / ``@grail.smalltalk('sel')''
	(CallAst — recurse into the called function)."

	(deco isKindOf: Symbol) ifTrue: [^ deco asString = 'smalltalk'].
	(deco isKindOf: String) ifTrue: [^ deco asString = 'smalltalk'].
	(deco isKindOf: NameAst) ifTrue: [^ deco id asString = 'smalltalk'].
	(deco isKindOf: AttributeAst) ifTrue: [^ deco attr asString = 'smalltalk'].
	(deco isKindOf: CallAst) ifTrue: [^ self decoratorRefersToSmalltalk: deco function].
	^ false

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> deletedNamesInSubtree [
	"The IdentitySet of bare names appearing as ``del <name>'' targets
	anywhere beneath this def.  Drives NameAst's decision to KEEP the
	unbound-local guard on a parameter read: a parameter is bound on
	entry in every calling convention Grail emits (method argument,
	prologue temp assigned-or-TypeError, or rebind transport temp), so
	``del'' is the only thing that can unbind one.

	DESCENDS INTO NESTED DEFS AND LAMBDAS, unlike
	bodyContainsYieldExceptNestedDefs:.  ``def outer(a): def inner():
	nonlocal a; del a'' unbinds OUTER's parameter, so a nested del has
	to count against this def.  That over-approximates -- a nested def
	with its own local of the same name also counts -- which only
	costs an unnecessary guard, never correctness.

	MEMOISED, for the reason isGenerator documents: the walk builds a
	fresh ``allInstVarNames'' Array per node, and the guard decision is
	asked once per NAME READ.  Safe to cache: the body is fully parsed
	before codegen runs and no caller rewrites it."

	deletedNamesCache isNil ifTrue: [
		deletedNamesCache := IdentitySet new.
		self collectDeletedNamesFrom: body into: deletedNamesCache].
	^ deletedNamesCache

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitAnnotateBlockOn: aStream [
	"Emit this def's PEP 649 ``__annotate__'' -- a ONE-ARGUMENT block
	taking a Format and answering { param-name -> annotation, ...,
	'return' -> ... }.

	The block is CREATED here, in the enclosing scope, so it captures the
	def's own scope; it is not CALLED until ``__annotations__'' is read.
	That deferral is the whole point.  Grail used to store annotations as
	PEP 563 source strings precisely because evaluating at def-time
	breaks module load -- 55+ werkzeug/flask modules annotate parameters
	with forward references to names not yet bound -- but that made
	``f.__annotations__'' answer strings where CPython 3.14 answers the
	types, and left ``__annotate__'' with nothing to be.  Deferring gets
	both: nothing evaluates during load, and the read sees real values by
	which time the forward-referenced names are bound.

	Each annotation is rendered by ___annotationValue___:source:format:,
	which is handed BOTH the expression (as a block, to evaluate) and its
	source text (for Format.STRING, and to name a ForwardRef).  Per
	annotation rather than per dict, so Format.FORWARDREF can resolve the
	keys it can and leave only the others unresolved."

	"TWO parameters, (positional-array, kwargs-dict): that is Grail's
	shape for a block used as a Python callable, the one
	___pyCallValue___:kw: recognises by numArgs == 2.  A one-parameter
	block is NOT callable from Python -- an env-1 ``value:value:'' send
	finds Object's not-callable raiser before reaching block invocation --
	and annotationlib.get_annotations does call this from Python.

	Its first statement is CPython's prologue -- the ``(format, /)'' binding and
	the refusal of a format above VALUE_WITH_FAKE_GLOBALS (PyAnnotate class >>
	___annotateFormat___:kw:name:) -- and the block is stamped as CPython names
	it, ``f.__annotate__'' (ExecBlock >> ___pyAnnotateNamed___:).  Both were
	missing: the function read ``<closure>'' with signature ``()'' and answered
	FORWARDREF and STRING itself, where test_type_annotations'
	test_generated_annotate expects NotImplementedError."
	| savedOwner qualname |
	qualname := (self ___qualifiedNameFor___: name) , '.__annotate__'.
	aStream nextPutAll: '([:___annArgs___ :___annKw___ | PyAnnotate @env1:___annotateFormat___: ___annArgs___ kw: ___annKw___ name: '.
	self emitStringLiteral: qualname on: aStream.
	aStream nextPutAll: '. ((PyDict @env0:new)'.
	"Mark this def as the annotation owner for the duration, so NameAst
	resolves the annotation expressions in the ENCLOSING scope -- the def's
	own parameters must not shadow (CPython evaluates annotations there)."
	savedOwner := CallAst annotationOwnerDefNode.
	CallAst annotationOwnerDefNode: self.
	self ___withValueDefAnnotationScope___: true do: [
	[self ___annotatedArgs___ do: [:a |
		aStream nextPutAll: ' @env0:at: '''; nextPutAll: a pythonName; nextPutAll: ''' put: '.
		self emitOneAnnotation: a annotation on: aStream.
		aStream nextPut: $;].
	returns ifNotNil: [
		aStream nextPutAll: ' @env0:at: ''return'' put: '.
		self emitOneAnnotation: returns on: aStream.
		aStream nextPut: $;]]
		ensure: [CallAst annotationOwnerDefNode: savedOwner]].
	aStream nextPutAll: ' @env0:yourself)] @env0:___pyAnnotateNamed___: '.
	self emitStringLiteral: qualname on: aStream.
	aStream nextPut: $)

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitClosureCellsOn: aStream [
	"Emit the ``; @env0:___pyClosure___: { <cell>. ... }'' cascade that gives
	this def its ``__closure__'', or nothing when it closes over no enclosing
	binding (CPython answers None there, and so does the accessor when no stamp
	was written).

	Each cell is ``PyCell reader: [x] setter: [:v | x := v]'' -- the same
	capture-by-reference pair ClassDefAst uses for ___cell_<name>___, so
	``cell_contents'' tracks later assignments and writing it reaches the
	enclosing binding.  Emitted in the ENCLOSING scope, where those temps are
	lexically visible; that is the same place the free-variable reads inside
	the body resolve, which is why the blocks compile.

	The free-variable set is CallAst's, the one locals() reports, so
	``sorted(locals()) >= co_freevars'' cannot drift between the two features.
	It is empty for a def compiled to a real Smalltalk METHOD (the walk stops
	at a class body), so a class-body def gets no cells -- a known gap, not a
	wrong answer: CPython would give it cells for the same free variables."

	| freeNames |
	freeNames := CallAst ___freeVariableNamesFor___: self.
	freeNames isEmpty ifTrue: [^ self].
	aStream nextPutAll: '; @env0:___pyClosure___: { '.
	freeNames do: [:each |
		| readSrc |
		"How the name resolves AT THE DEF SITE, which is not always the bare
		identifier -- see CallAst >> ___emitFreeVariableRead___:parent:on:."
		readSrc := CallAst ___freeVariableReadSource___: each asSymbol parent: self parent.
		aStream nextPutAll: '(PyCell @env0:reader: ['; nextPutAll: readSrc.
		"The WRITER half only when the read is the BARE NAME -- that is exactly
		the case where the binding is a plain Smalltalk temp and ``x := v''
		compiles.  Anything else (``self'', a ___classCell___ read, a module
		attribute load) is not an assignable variable, and emitting a setter
		over it is CompileError 1001 at module-load time.  It must also be a
		name the binding scope actually assigns, since a block or method
		ARGUMENT is not assignable either.  Failing both, the cell is
		read-only, which is what CPython's cell was before 3.7."
		((readSrc = each asString)
			and: [CallAst ___freeVariableIsAssignable___: each asSymbol for: self])
			ifTrue: [
				aStream
					nextPutAll: '] setter: [:___cv___ | ';
					nextPutAll: each asString;
					nextPutAll: ' := ___cv___]). ']
			ifFalse: [aStream nextPutAll: ']). ']].
	aStream nextPutAll: '}'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCodeBodySourceOn: aStream [
	"Cascade this def's BODY TEXT onto the PyCode just emitted, when it has
	free variables.

	Only then, deliberately: the one caller is ``exec(f.__code__, g,
	closure=cells)'', which CPython refuses outright for a code object with no
	free variables, so carrying the text for every def in the corpus would be
	a copy per def bought for nothing.

	The text is what makes a substituted closure observable at all -- Grail's
	free variables are Smalltalk temps captured at def time, so a compiled
	closure cannot be re-entered with different cells.  Running the body again
	against a namespace backed by them can."

	| text |
	"``body'' is an instVar here, so the temp has another name."
	self ___emitsBodySource___ ifFalse: [^ self].
	text := self ___grailBodySourceText___.
	aStream nextPutAll: ' @env0:___setBodySource___: '.
	self emitStringLiteral: text on: aStream.
	aStream nextPutAll: ')'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCodeConstsOn: aStream [
	"Cascade this def's co_consts onto the PyCode just emitted: one code object
	per nested scope CPython gives one.

	Since 3.12 that is a GENERATOR EXPRESSION and a nested def or lambda; list,
	set and dict comprehensions were INLINED and no longer appear, so counting
	them would answer three where CPython answers zero.  Grail keeps no
	constant pool at all, so this is the observable part of co_consts and
	nothing else -- which is what code actually asks of it: test_builtin's
	test_all_any_tuple_optimization counts the code objects a genexp leaves, as
	its way of checking the comprehension was not duplicated."

	| scopes |
	scopes := self ___codeConstScopes___.
	scopes isEmpty ifTrue: [^ self].
	"EVERY SEND IN THE GENERATED TEXT IS ENV-QUALIFIED.  This is emitted into
	env-1 source, where a bare ``Array with:'' is a MessageNotUnderstood on a
	Metaclass3.  The result is a TUPLE, which is what co_consts is."
	aStream nextPutAll: ' @env0:___setConsts___: (___tuple___ @env0:withAll: (Array @env0:with: '.
	scopes doWithIndex: [:node :i |
		i > 1 ifTrue: [aStream nextPutAll: ' with: '].
		aStream nextPutAll: '(PyCode @env0:name: '''.
		aStream nextPutAll: node ___codeConstNameFor___.
		aStream nextPutAll: ''' filename: '.
		self emitSourceFilenameLiteralOn: aStream.
		aStream nextPutAll: ' firstlineno: '.
		aStream nextPutAll: node beginLine printString.
		aStream nextPutAll: ')'].
	aStream nextPutAll: ')))'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCodeExtrasOn: aStream [
	"Apply co_flags, and the free-variable names when there are any, to the
	PyCode just emitted.  Chained rather than cascaded: each setter answers the
	code object, so ``((code setFlags: n) setFreevars: names)'' reads back as
	the code object without a trailing ``yourself''."

	| freeNames varNames cellNames |
	aStream
		nextPutAll: ' @env0:___setFlags___: ';
		nextPutAll: self ___coFlags___ printString;
		nextPutAll: ')'.
	"UNARY, so it needs no parenthesis of its own from
	emitCodeExtrasOpenOn: -- it binds to the code object before the
	next keyword setter does."
	self ___readsOnlyItsArguments___ ifTrue: [
		aStream nextPutAll: ' @env0:___markReadsOnlyItsArguments___'].
	freeNames := CallAst ___freeVariableNamesFor___: self.
	freeNames isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setFreevars___: #( '.
		freeNames do: [:each |
			aStream nextPutAll: ''''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''' '].
		aStream nextPutAll: '))'].
	varNames := self ___coVarnames___.
	varNames isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setVarnames___: #( '.
		varNames do: [:each |
			aStream nextPutAll: ''''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''' '].
		aStream nextPutAll: '))'].
	cellNames := self ___coCellvars___.
	cellNames isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setCellvars___: #( '.
		cellNames do: [:each |
			aStream nextPutAll: ''''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''' '].
		aStream nextPutAll: '))'].
	"co_names, and which of them the code loads as a global or an attribute
	(CompileOrderNames), which inspect.getclosurevars reads."
	(CompileOrderNames stampFor: self) ifNotNil: [:pair |
		aStream
			nextPutAll: ' @env0:___setNames___: ';
			nextPutAll: (CompileOrderNames literalFor: pair);
			nextPutAll: ')'].
	self emitCodeConstsOn: aStream.
	self emitCodeBodySourceOn: aStream.
	"A decorated def starts at its first decorator, as in CPython (#1406);
	the constructor's ``firstlineno:'' stays the def line -- see
	PyCode >> ___setDecoratedLine___:."
	self ___decoratedFirstLine___ ifNotNil: [:___l |
		aStream nextPutAll: ' @env0:___setDecoratedLine___: '; nextPutAll: ___l printString; nextPutAll: ')']

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCodeExtrasOpenOn: aStream [
	"One opening parenthesis per setter emitCodeExtrasOn: will apply.

	The setters are UNARY-position cascades onto a finished PyCode, so the
	constructor's keyword message has to be parenthesised first -- without the
	wrap the parser reads one long keyword selector ending in the setter's own
	name and the send does not exist.  Split across two methods because the
	emitters write straight to the stream and the opens have to precede the
	constructor they build."

	aStream nextPutAll: '('.
	(CallAst ___freeVariableNamesFor___: self) isEmpty ifFalse: [
		aStream nextPutAll: '('].
	self ___coVarnames___ isEmpty ifFalse: [
		aStream nextPutAll: '('].
	self ___coCellvars___ isEmpty ifFalse: [
		aStream nextPutAll: '('].
	(CompileOrderNames stampFor: self) ifNotNil: [:pair |
		aStream nextPutAll: '('].
	self ___codeConstScopes___ isEmpty ifFalse: [
		aStream nextPutAll: '('].
	"One more for the body-source setter, on the same rule as the others: each
	cascaded setter needs the constructor parenthesised before it, or the
	parser reads one long keyword selector ending in the setter's own name."
	self ___emitsBodySource___ ifTrue: [
		aStream nextPutAll: '('].
	self ___decoratedFirstLine___ ifNotNil: [:___l |
		aStream nextPutAll: '(']

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCodeFreevarsOn: aStream [
	"Cascade this def's FREE VARIABLE names onto the PyCode just emitted, so
	``func.__code__.co_freevars'' answers them.

	The same set emitClosureCellsOn: uses, deliberately: CPython refuses
	``f.__code__ = g.__code__'' when the two functions disagree on how many free
	variables they have, because the function's cells and its code would then
	be describing different closures -- and a check written against a
	SEPARATELY derived name set could disagree with the cells it is protecting.

	Emits nothing when the def closes over nothing; PyCode>>co_freevars answers
	an empty tuple there, which is CPython's value."

	| freeNames |
	freeNames := CallAst ___freeVariableNamesFor___: self.
	freeNames isEmpty ifTrue: [^ self].
	aStream nextPutAll: ' @env0:___setFreevars___: #( '.
	freeNames do: [:each |
		aStream nextPutAll: ''''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''' '].
	aStream nextPutAll: '))'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCodeFreevarsOpenOn: aStream [
	"The opening parenthesis emitCodeFreevarsOn: will close.

	``___setFreevars___:'' is a UNARY-position cascade onto a finished PyCode,
	so the constructor's keyword message has to be parenthesised first --
	without the wrap the parser reads one long keyword selector
	``name:filename:...kwonlyargcount:___setFreevars___:'' and the send does not
	exist.  Split across two methods because the emitters write straight to the
	stream and the open has to precede the constructor they build."

	(CallAst ___freeVariableNamesFor___: self) isEmpty ifTrue: [^ self].
	aStream nextPutAll: '('

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitCompiledMethodKeywordOnlyBindingOn: aStream kwargsName: kwMethodParam [
	"Bind each keyword-only parameter for the two generators that compile a def
	into a Smalltalk METHOD.  Each param resolves in priority order: the passed
	keyword (from the kwargs dict), else its default, else TypeError.

	ONE method serving both generators, because they had the same 24 lines
	twice and the copies drifted from the positional path in the same way: the
	default expression was emitted INLINE in the method body, so it was
	re-evaluated on every call and its free names resolved as module globals.
	emitDefTimeDefaultFor:node:on: is what the positional binding already does,
	and routing both copies through it is what makes ``def m(self, *, k=e)''
	see the class-body ``e''."

	(args kwonlyargs ifNil: [#()]) doWithIndex: [:each :i |
		| def emitDefault |
		def := (args kw_defaults ifNil: [#()]) at: i ifAbsent: [nil].
		"Emitted TWICE below -- once for each arm of the ``were any keywords
		passed at all'' probe -- so it is a block, not a duplicated branch."
		emitDefault := [
			def isNil
				ifTrue: [
					self printSingleMissingArgumentOn: aStream
						name: each name kind: 'keyword-only']
				ifFalse: [
					self emitDefTimeDefaultFor: each name node: def on: aStream]].
		aStream
			nextPutAll: (NameAst ___transportIdentifierFor___: each name);
			nextPutAll: ' := '; nextPutAll: kwMethodParam;
			nextPutAll: ' ifNil: ['.
		emitDefault value.
		aStream
			nextPutAll: '] ifNotNil: ['; nextPutAll: kwMethodParam;
			nextPutAll: ' @env0:at: ''';
			nextPutAll: each pythonName;
			nextPutAll: ''' ifAbsent: ['.
		emitDefault value.
		aStream nextPutAll: ']].'; lf]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitDefTimeDefaultFor: aParamName node: aDefaultNode on: aStream [
	"Emit ONE parameter default for the two generators that compile a def into a
	Smalltalk METHOD (a module-level function, a class-body method), in a form
	that evaluates it once per DEF rather than once per CALL.

	A method body is not the def's scope and does not run at def time, so writing
	the expression inline there is wrong twice over: a mutable default stops being
	shared across calls, and any name the expression reads is resolved as a module
	GLOBAL -- so a class-body name (``socket_options=default_socket_options'')
	raises NameError.  Both memos below evaluate the expression in a scope that
	can see the name and hand the method back the one value.

	  * module-level def -- ``___moduleDefaultAt:of:compute:'', a module-keyed
	    memo the def statement filled.  On a miss (a session that binds the
	    module) it runs the def statement's block, and only without one the
	    expression written here: this method's temps have the parameters'
	    names, so ``str=str'' written here reads the empty parameter;
	  * class-body method -- the class side table ClassDefAst filled while the
	    class body ran, ``ifNil:'' back to the inline expression so a shape the
	    store does not cover behaves exactly as it did before;
	  * @staticmethod -- the same class side table: its receiver is the class
	    it was reached through (see ___defaultOwnerClassName___).

	The closure (nested-def) generators do NOT come here.  They already wrap the
	def in an outer block that binds the default at def time, which is the one
	form that was right all along."

	| ownerClassName privateName |
	self isModuleLevelDef ifTrue: [
		aStream
			nextPutAll: '(self @env0:___moduleDefaultAt: #''';
			nextPutAll: (self ___moduleDefaultKeyFor___: aParamName);
			nextPutAll: ''' of: ''';
			nextPutAll: name;
			nextPutAll: ''' compute: ['.
		aDefaultNode printSmalltalkOn: aStream.
		aStream nextPutAll: '])'.
		^ self].
	ownerClassName := self ___defaultOwnerClassName___.
	ownerClassName isNil ifTrue: [^ aDefaultNode printSmalltalkOn: aStream].
	privateName := self ___privateClassBodyNameIn___: aDefaultNode owner: ownerClassName.
	aStream
		nextPutAll: '((self @env0:___grailClassDefault___: #';
		nextPut: $';
		nextPutAll: (self ___classDefaultKeyFor___: aParamName className: ownerClassName);
		nextPut: $'.
	privateName notNil ifTrue: [
		aStream nextPutAll: ' orClassBodyName: #'''; nextPutAll: privateName; nextPut: $'].
	aStream
		nextPutAll: ' of: ';
		nextPutAll: PyMethodIRBuilder definingClassName;
		nextPutAll: ') ifNil: ['.
	aDefaultNode printSmalltalkOn: aStream.
	aStream nextPutAll: '])'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitKeywordOnlyBindingOn: aStream [
	"Bind each keyword-only parameter in the closure (block) form.  The block
	form historically left these UNBOUND, so a nested ``def f(*, k): ...''
	declared k as a temp but never assigned it and any use raised
	UnboundLocalError.  Each param resolves in priority order: the passed keyword
	(``___kwargs___''), else the CURRENT ``___kwdefaults___'' cell contents, else
	TypeError.  Consulting the cell (rather than an inlined default) is what lets
	``func.__kwdefaults__ = {...}'' change what the next call binds."

	"Every keyword-only name goes into the all-at-once check, not just the ones
	declared without a default: this form reads its defaults from the LIVE cell,
	so ``del f.__kwdefaults__['k']'' makes a defaulted parameter required, and
	CPython reports it here when the call omits it."
	self printMissingKeywordOnlyCheckOn: aStream
		kwargsName: '___kwargs___'
		defaultsSource: '(___kwdefaults___ @env0:at: 1)'
		names: self ___allKeywordOnlyNames___.
	(args kwonlyargs ifNil: [#()]) do: [:each |
		| nm pn |
		nm := each pythonName.
		pn := self transportParamName: each name.
		aStream nextPutAll: pn; nextPutAll: ' := ___kwargs___ ifNil: ['.
		self emitKwDefaultLookupFor: nm on: aStream.
		aStream
			nextPutAll: '] ifNotNil: [___kwargs___ @env0:at: ''';
			nextPutAll: nm;
			nextPutAll: ''' ifAbsent: ['.
		self emitKwDefaultLookupFor: nm on: aStream.
		aStream nextPutAll: ']].'; lf].

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitKwDefaultLookupFor: nm on: aStream [
	"Emit the ``consult the ___kwdefaults___ cell, else TypeError'' fallback for
	one keyword-only parameter -- used in both arms of its ``___kwargs___'' probe
	(the param may be absent from the kwargs dict, or the dict may be nil)."

	aStream nextPutAll: '(___kwdefaults___ @env0:at: 1) ifNil: ['.
	self printSingleMissingArgumentOn: aStream name: nm kind: 'keyword-only'.
	aStream
		nextPutAll: '] ifNotNil: [:___d___ | ___d___ @env0:at: ''';
		nextPutAll: nm;
		nextPutAll: ''' ifAbsent: ['.
	self printSingleMissingArgumentOn: aStream name: nm kind: 'keyword-only'.
	aStream nextPutAll: ']]'.

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitKwDefaultsCellInitOn: aStream [
	"Emit the def-time keyword-only-defaults CELL inside the def's outer wrapper:
	``___kwdefaults___ := { <dict-or-nil> }''.  The cell is a one-slot Array the
	inner block captures for its per-call keyword-only binding AND that
	``___pyKwDefaults___:'' records on the block, so ``func.__kwdefaults__'' and
	its assignment both see it.  The slot holds a dict of {name -> evaluated
	default} for the keyword-only params that HAVE a default, or nil when none do
	(CPython's ``__kwdefaults__'' is None then).  Each default is evaluated ONCE
	here, at def-time in the enclosing scope -- the correct point, so a mutable
	keyword-only default is shared across calls."

	| anyDefault |
	anyDefault := ((args kw_defaults ifNil: [#()])
		detect: [:d | d notNil] ifNone: [nil]) notNil.
	anyDefault ifFalse: [
		aStream nextPutAll: '___kwdefaults___ := { nil }.'; lf.
		^ self].
	aStream nextPutAll: '___kwdefaults___ := { (PyDict perform: #new env: 0) }.'; lf.
	args kwonlyargs doWithIndex: [:each :i |
		| def |
		def := (args kw_defaults ifNil: [#()]) at: i ifAbsent: [nil].
		def ifNotNil: [
			aStream
				nextPutAll: '(___kwdefaults___ @env0:at: 1) @env0:at: ''';
				nextPutAll: each pythonName;
				nextPutAll: ''' put: ('.
			"PARENTHESISED, and it has to be.  A default that emits a KEYWORD
			send -- a call is ``(f) @env1:value: { } value: nil'' -- runs on
			unbracketed into this one's keywords, and Smalltalk parses the whole
			line as a single ``at:put:value:value:'' to the dict.  Measured as
			``a PyDict does not understand #'at:put:value:value:''' for
			``def f(*, k=note())'' inside a function, on the TEXT path, before
			this parenthesis was added; a literal default hid it."
			def printSmalltalkOn: aStream.
			aStream nextPutAll: ').'; lf]].

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitOneAnnotation: aNode on: aStream [
	"One ``___annotationValue___:source:format:'' send: the annotation
	expression wrapped in a block so it is evaluated only when the
	annotate function runs, plus its codegen-time source text.

	PyAnnotate, not ExecBlock: generated module code compiles against a
	dictionary list without the kernel ``Globals'', so ``ExecBlock'' --
	where this method otherwise belongs -- is an undefined symbol there."

	"Under ``from __future__ import annotations'' the annotation IS its source
	 string, in every format -- CPython 3.14's annotate function for such a def
	 answers strings for VALUE too."
	"PEP 563 stores the UNPARSED expression, so a string literal keeps its
	 quotes; the root-verbatim rule of ___annotationSourceString___ is for
	 recovering text, which is not what the future import does."
	| names |
	CallAst futureAnnotations ifTrue: [
		^ self emitStringLiteral: (aNode ___unparse___: 4) on: aStream].
	aStream nextPutAll: '(PyAnnotate @env1:___annotationValue___: ['.
	"PEP 646's ``*args: *Ts'' -- a STARRED annotation, which CPython's compiler
	evaluates as ``(*Ts,)[0]'': the first element the value iterates to
	(Unpack[Ts] for a TypeVarTuple, the unpacked alias for ``*tuple[int,
	...]'').  Emitted as exactly that here, where the VALUE is built, so the
	node itself stays a StarredAst and the source text below keeps CPython's
	``*Ts''.  StarredAst's own emit raises: a bare starred value means nothing
	anywhere else."
	(aNode isKindOf: StarredAst)
		ifTrue: [
			aStream nextPutAll: '(('.
			aNode value printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ' @env0:___pyStarToArray___) @env0:at: 1)']
		ifFalse: [aNode printSmalltalkOn: aStream].
	aStream nextPutAll: '] source: '.
	self emitStringLiteral: aNode ___annotationSourceString___ on: aStream.
	aStream nextPutAll: ' format: (___annArgs___ @env0:at: 1)'.
	"The enclosing functions' names it reads, each as a thunk, for FORWARDREF's
	partial evaluation (___annotationEnclosingNamesIn___:)."
	names := self ___annotationEnclosingNamesIn___: aNode.
	names isEmpty ifFalse: [
		aStream nextPutAll: ' names: {'.
		names do: [:n |
			aStream space.
			self emitStringLiteral: n id asString on: aStream.
			aStream nextPutAll: '. ['.
			n printSmalltalkOn: aStream.
			aStream nextPutAll: '].'].
		aStream nextPutAll: ' }'].
	aStream nextPutAll: ')'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitOrderedLocalDecoratorApplicationOn: aStream index: i count: n lines: lines [
	"The nested application expression, reading the ALREADY-EVALUATED
	decorators out of the block's array argument.  i is the 1-based index into
	that array; 1 is the outermost decorator, which CPython applies LAST, so it
	is the outermost call here.  At the base case emit the undecorated
	function.  Each call is made at its decorator's line when that is known
	(#1406), as printDecoratorCallOn:line:receiver:argument: lays it out."

	i > n ifTrue: [^ self emitOrderedLocalDecoratorBaseOn: aStream].
	(lines at: i) ifNotNil: [:___line |
		aStream nextPutAll: '(((___curPos___ := '; nextPutAll: ___line printString;
			nextPutAll: ') @env0:-> (___grailDecoFns___ @env0:at: '; nextPutAll: i printString;
			nextPutAll: ')) @env0:value'; lf; tab;
			nextPutAll: 'value: {'; lf; tab;
			nextPutAll: '(('.
		self emitOrderedLocalDecoratorApplicationOn: aStream index: i + 1 count: n lines: lines.
		aStream nextPutAll: ') @env0:-> (___curPos___ := '; nextPutAll: ___line printString;
			nextPutAll: ')) @env0:key } value: nil)'.
		^ self].
	aStream
		nextPutAll: '((___grailDecoFns___ @env0:at: ';
		nextPutAll: i printString;
		nextPutAll: ') value: { '.
	self emitOrderedLocalDecoratorApplicationOn: aStream index: i + 1 count: n lines: lines.
	aStream nextPutAll: ' } value: nil)'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitOrderedLocalDecoratorBaseOn: aStream [
	"The undecorated function at the base of the chain, read the same way the
	one-decorator-at-a-time path reads it: a module-scope nested def has no
	Smalltalk temp to name, so it comes back out of the module instance's
	dynamic-instVar storage."

	(self isModuleScopeNestedDefTarget)
		ifTrue: [
			aStream
				nextPutAll: '(self @env0:dynamicInstVarAt: #''';
				nextPutAll: (NameAst ___bindingKeyFor___: self ___mangledName___);
				nextPutAll: ''' ifAbsent: [nil])']
		ifFalse: [aStream nextPutAll: self ___mangledName___]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitOrderedLocalDecoratorsOn: aStream decorators: decoList [
	"Apply a CHAIN of decorators to a function-local (or module-scope-nested)
	def in CPython's order: evaluate every decorator EXPRESSION top-down, then
	call the resulting decorators bottom-up.

	Emitted as ONE statement, because splitting the phases needs somewhere to
	keep the evaluated decorators and there is no way to declare a temp at this
	point in the emit.  A block parameter is that somewhere:

		foo := [:___grailDecoFns___ |
			((___grailDecoFns___ @env0:at: 1) value: {
				((___grailDecoFns___ @env0:at: 2) value: { foo } value: nil) }
					value: nil)
		] @env0:value: { <deco 1 expr>. <deco 2 expr> }.

	The brace array is the point of the shape: its elements evaluate
	left-to-right, in SOURCE order, and all of them before the block is
	entered -- so every decorator-maker call happens before any decorator is
	applied.  The block then nests the applications the other way up, so the
	decorator nearest the def is called first."

	| n lines |
	n := decoList size.
	"Each decorator's own line, for its evaluation and its call (#1406); see
	printDecoratorCallOn:line:receiver:argument: for the two stores."
	lines := (1 to: n) collect: [:i |
		self ___curPosStoreAvailable___ ifTrue: [self ___decoratorLineFor___: decoList index: i]].
	aStream lf.
	(self isModuleScopeNestedDefTarget)
		ifTrue: [
			aStream
				nextPutAll: self ___moduleStoreReceiverExpr___;
				nextPutAll: ' @env0:dynamicInstVarAt: #''';
				nextPutAll: (NameAst ___bindingKeyFor___: self ___mangledName___);
				nextPutAll: ''' put: ([']
		ifFalse: [
			aStream
				nextPutAll: self ___mangledName___;
				nextPutAll: ' := ['].
	aStream nextPutAll: ':___grailDecoFns___ |'; lf.
	self emitOrderedLocalDecoratorApplicationOn: aStream index: 1 count: n lines: lines.
	aStream nextPutAll: '] @env0:value: { '.
	1 to: n do: [:i |
		i > 1 ifTrue: [aStream nextPutAll: '. '].
		(lines at: i)
			ifNil: [self printDecoratorReceiverOn: aStream deco: (decoList at: i)]
			ifNotNil: [:___line |
				"One line each: an error making decorator i is at its line."
				aStream lf; tab; nextPutAll: '((___curPos___ := '; nextPutAll: ___line printString;
					nextPutAll: ') @env0:-> ('.
				self printDecoratorReceiverOn: aStream deco: (decoList at: i).
				aStream nextPutAll: ')) @env0:value']].
	aStream nextPutAll: ' }'.
	(self isModuleScopeNestedDefTarget)
		ifTrue: [aStream nextPutAll: ').']
		ifFalse: [aStream nextPutAll: '.']

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitPyCodeExprOn: aStream qualname: aQualname [
	"Write the Smalltalk expression building THIS def's ``__code__'' PyCode.

	Shared by the two emitters that stamp a def compiling to a real Smalltalk
	METHOD -- ClassDefAst >> emitMethodCodeTableOn:className: (class body) and
	importlib's top-level-def pass (module body) -- so the three parameter
	counts are derived in exactly one place, and identically to the nested-def
	cascade in printSmalltalkOn: (co_argcount counts posonly+regular positional
	params, self/cls included as in CPython; co_kwonlyargcount the keyword-only
	ones).  beginLine is the ``def'' keyword's line == co_firstlineno.

	The third caller, ___emitLazyWrapperTailOn___:nested:, re-emits this
	expression inside a generator/coroutine wrapper.  Its flags agree with the
	def-time stamp on the function because both are ___coFlags___, a property
	of the def's place in the source (#2909)."

	| poCount regCount kwoCount |
	poCount := args isNil ifTrue: [0] ifFalse: [(args posonlyargs ifNil: [#()]) size].
	regCount := args isNil ifTrue: [0] ifFalse: [(args args ifNil: [#()]) size].
	kwoCount := args isNil ifTrue: [0] ifFalse: [(args kwonlyargs ifNil: [#()]) size].
	self emitCodeExtrasOpenOn: aStream.
	aStream
		nextPutAll: '(PyCode @env0:name: '''; nextPutAll: self ___pythonName___;
		nextPutAll: ''' qualname: '''; nextPutAll: aQualname;
		nextPutAll: ''' filename: '.
	self emitSourceFilenameLiteralOn: aStream.
	aStream
		nextPutAll: ' firstlineno: '; nextPutAll: self beginLine printString;
		nextPutAll: ' argcount: '; nextPutAll: (poCount + regCount) printString;
		nextPutAll: ' posonlyargcount: '; nextPutAll: poCount printString;
		nextPutAll: ' kwonlyargcount: '; nextPutAll: kwoCount printString;
		nextPutAll: ')'.
	self emitCodeExtrasOn: aStream

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitSignatureEntryFor: anArg kind: kindIndex default: aDefaultNodeOrNil on: aStream [
	"One ``{ name . kind . default-text }'' triple.  The default's source
	text comes from ___defaultSourceString___.

	It USED to come from ___annotationSourceString___, the annotations'
	unparser, on the reasoning that it covers the literal shapes real defaults
	take.  It does not, and sharing it was wrong in three ways at once:
	every binary operator rendered as the PEP 604 union bar (``a=1+1'' ->
	``a=1 | 1''), a string literal lost its quotes because an annotation's
	string is a forward reference (``a='abc''' -> ``a=abc'', and the empty
	string -> nothing at all), and a tuple rendered bare so the signature's
	apparent ARITY changed (``j=(1,2)'' -> ``j=1, 2'').  Unary minus, lists and
	dicts fell to the ``<annotation>'' placeholder.  ___defaultSourceString___
	delegates to the annotation form for the nodes where the two agree.

	A parameter with no default emits a TWO-element entry rather than a
	third slot holding Smalltalk nil: nil reaching a Python local is
	indistinguishable from an unassigned one, so ``default = entry[2]''
	raised UnboundLocalError on the very next read."

	aStream nextPutAll: '{ '''; nextPutAll: anArg pythonName; nextPutAll: '''. '.
	aStream nextPutAll: kindIndex printString.
	(aDefaultNodeOrNil isNil or: [aDefaultNodeOrNil isNone]) ifFalse: [
		aStream nextPutAll: '. '.
		self emitStringLiteral: aDefaultNodeOrNil ___defaultSourceString___
			on: aStream].
	aStream nextPutAll: ' }'

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitSignatureSpecOn: aStream [
	^ self emitSignatureSpecOn: aStream skipReceiver: false

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> emitSignatureSpecOn: aStream skipReceiver: skipReceiver [
	"Emit the parameter spec inspect.signature reads: an Array of
	``{ name . kind-index . default-source-text-or-nil }'' in DECLARATION
	order.  Kind indices match inspect._KINDS -- 0 POSITIONAL_ONLY,
	1 POSITIONAL_OR_KEYWORD, 2 VAR_POSITIONAL, 3 KEYWORD_ONLY,
	4 VAR_KEYWORD.

	Defaults are recorded as SOURCE TEXT, not values.  A default is
	evaluated exactly once, at def-time, into the wrapper block this class
	already emits; re-emitting the expression here to capture a value would
	evaluate it a SECOND time, which is observable for a mutable or
	side-effecting default.  inspect._DefaultText documents where text and
	repr can disagree.

	CPython pairs defaults with the LAST parameters of the
	posonly+regular list, and kwonly defaults positionally with
	kwonlyargs."

	| posonly regular allPositional defaults firstDefaulted anyYet sep |
	posonly := args posonlyargs ifNil: [#()].
	regular := args args ifNil: [#()].
	allPositional := posonly , regular.
	defaults := args defaults ifNil: [#()].
	"``def f(a, b=1, c=2)'' has 3 positional params and 2 defaults, so the
	defaults attach to params 2..3 -- the trailing ones."
	firstDefaulted := allPositional size - defaults size + 1.
	"Separator state, NOT a per-group index: a def whose only parameter is
	``**kwargs'' (or a keyword-only one) has an empty positional list, and
	emitting the separator unconditionally in those branches produced
	``{ . {'kwargs'. 4} }'' -- CompileError 1001, which failed every module
	defining such a def."
	anyYet := false.
	sep := [anyYet ifTrue: [aStream nextPutAll: '. ']. anyYet := true].
	aStream nextPutAll: '{ '.
	1 to: allPositional size do: [:i |
		"skipReceiver drops ``self''/``cls'' -- see
		ClassDefAst >> emitMethodSignatureTableOn:className:."
		(skipReceiver and: [i = 1]) ifFalse: [
		sep value.
		self
			emitSignatureEntryFor: (allPositional at: i)
			kind: (i <= posonly size ifTrue: [0] ifFalse: [1])
			default: (i >= firstDefaulted
				ifTrue: [defaults at: i - firstDefaulted + 1]
				ifFalse: [nil])
			on: aStream]].
	args vararg ifNotNil: [:v |
		sep value.
		self emitSignatureEntryFor: v kind: 2 default: nil on: aStream].
	(args kwonlyargs ifNil: [#()]) doWithIndex: [:k :i |
		sep value.
		self
			emitSignatureEntryFor: k
			kind: 3
			default: ((args kw_defaults ifNil: [#()]) at: i ifAbsent: [nil])
			on: aStream].
	args kwarg ifNotNil: [:k |
		sep value.
		self emitSignatureEntryFor: k kind: 4 default: nil on: aStream].
	aStream nextPutAll: ' }'

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> fixedArityForwarderArities [
	"""The instance-method arities (self excluded) this def can be CALLED with,
	from fewest to most.

	The most is every positional parameter; the fewest is that minus the
	defaulted tail, since a defaulted parameter may be omitted.  Keyword-only
	parameters do not appear -- they are never bound positionally -- and
	``**kwargs'' does not change the positional count.

	ARITY 0 IS INCLUDED, and it is the one that needs the forwarder guard in
	___pyAttrLoad___ (§9.36) to be safe.  ``m'' plus ``m:'' is exactly the
	shape of a synthesized property getter/setter pair, so the attribute load
	read an ordinary method as a property and PERFORMED it:

	    class C:
	        def foo(self, a=None):
	            return 42
	    C().foo            --> 42     (CPython: a bound method)
	    C().foo(1)         --> TypeError: 'int' object is not callable

	Measured, not reasoned: that broke ``import werkzeug.local'' through
	re/_parser's ``State >> opengroup(self, name=None)'' -- which returns a
	group id, so ``state.opengroup(name)'' read the id and then tried to call
	it.  Marking the forwarders with a pragma, and having the pair test consult
	it (object >> ___grailIsCallForwarder___:or:in:), tells the two apart -- so the arities can be
	emitted in full and a base ``def m(self)'' overridden by ``def m(self,
	flag=False)'' dispatches like every other override."""

	^ self fixedArityForwarderAritiesStrippingFirst: true

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> fixedArityForwarderAritiesStrippingFirst: stripFirst [
	"""fixedArityForwarderArities, for a def whose first parameter is the
	Smalltalk receiver (stripFirst true: an instance method's ``self'', a
	@classmethod's ``cls'') or for one that has none (false: a @staticmethod,
	whose every parameter is positional -- ``def maketrans(x, y=None,
	z=None)'' is called with one to three)."""

	| maxArity nDefaults minArity |
	maxArity := stripFirst
		ifTrue: [self instanceMethodArity]
		ifFalse: [self moduleMethodArity].
	nDefaults := args defaults isNil ifTrue: [0] ifFalse: [args defaults size].
	minArity := (maxArity - nDefaults) max: 0.
	"``*args'' accepts any number of positionals, so there is no maxArity to
	read off the signature -- but the forwarders only have to cover the
	arities a BASE method might occupy, and each is gated on the superclass
	actually implementing it.  Four past the named parameters reaches every
	dunder in the data model (__exit__ is the three-argument one that
	prompted this) and every ordinary override in the corpus, while keeping
	the emitted source bounded: an unbounded range would put a guarded
	method body in the generated module for an arity nothing can ever call."
	args vararg ifNotNil: [maxArity := maxArity + self ___varargForwarderReach___].
	^ (minArity to: maxArity) asArray

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> fixedAritySelectorFor: nArgs [
	"The Smalltalk selector a call of nArgs positional arguments sends -- the
	one generateInstanceFixedArityForwarderSource: defines, and the one the
	___grailSuperImplements___: gate asks the superclass about."

	| stream |
	nArgs = 0 ifTrue: [^ self ___mangledName___ asString].
	stream := AppendStream on: Unicode7 new.
	stream nextPutAll: self ___mangledName___ asString; nextPutAll: ':'.
	2 to: nArgs do: [:i | stream nextPutAll: '_:'].
	^ stream contents

]

{ #category : 'Grail-other' }
FunctionDefAst >> generateBigmemSkipSource [
	"Body for a ``@bigmemtest(..., dry_run=False)'' test (see
	isBigmemtestWithoutDryRun): skip it, as CPython's default run does."

	| stream |
	stream := AppendStream on: Unicode7 new.
	stream nextPutAll: name; lf.
	stream nextPutAll: '^ self skipTest: ''not enough memory (bigmemtest without a dry run)'''.
	^ stream contents

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> generateBigmemtestUnaryForwarderSource [
	"Fixed-arity 0-arg entry point for a ``@bigmemtest''-decorated test
	method.  applyBigmemtestDefaultIfNeeded gives the method a synthetic
	trailing default, which forces it to the varargs ``_name:kw:'' form —
	right for the CALL path, but invisible to ``dir()'': object>>__dir__
	reports a varargs selector under its ``_name'' spelling, so unittest's
	getTestCaseNames — which filters on a ``test'' prefix — never discovers
	the method.  This companion unary selector restores the plain ``name''
	entry so discovery finds the test, then forwards into the varargs body
	with an empty positional so the injected default supplies the dry-run
	size."
	| stream |
	stream := AppendStream on: Unicode7 new.
	stream nextPutAll: name; lf.
	stream nextPutAll: '^ self _'; nextPutAll: name; nextPutAll: ': { } kw: nil'.
	^ stream contents

]

{ #category : 'Grail-other' }
FunctionDefAst >> generateCpythonOnlySkipSource [
	"Body for a ``@cpython_only''-decorated test method (see
	isCpythonOnlyDecorated): skip it, the way an alternative Python
	implementation does.  Keeps the plain unary selector so unittest's
	dir()-based discovery still finds it; the body raises SkipTest via
	TestCase>>skipTest:, counting it in the skipped column rather than run."
	| stream |
	stream := AppendStream on: Unicode7 new.
	stream nextPutAll: name; lf.
	stream nextPutAll: '^ self skipTest: ''CPython implementation detail'''.
	^ stream contents

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> generateInstanceFixedArityForwarderSource: nArgs [
	"""A fixed-arity entry point of arity nArgs that forwards into this def's
	varargs body, so a fixed-arity send reaches it.

	Same shape as generateBigmemtestUnaryForwarderSource, which does this for
	one special case (arity 0, for dir()-based test discovery); this is the
	general form.  The positional arguments are packed into the array the
	varargs body already unpacks, and ``kw: nil'' means no keywords -- the body
	then applies its own defaults for whatever was not passed."""

	| stream params |
	stream := AppendStream on: Unicode7 new.
	params := (1 to: nArgs) collect: [:i | '___fa' , i printString].
	nArgs = 0
		ifTrue: [stream nextPutAll: name]
		ifFalse: [
			stream nextPutAll: name; nextPutAll: ': '; nextPutAll: (params at: 1).
			2 to: nArgs do: [:i |
				stream nextPutAll: ' _: '; nextPutAll: (params at: i)]].
	stream lf.
	"Marked, so that ``m'' and ``m:'' are not read as a property's getter and
	setter: see Object >> ___grailIsCallForwarder___:or:in:."
	stream nextPutAll: '<grailCallForwarder>'; lf.
	stream nextPutAll: '^ self _'; nextPutAll: name; nextPutAll: ': {'.
	1 to: nArgs do: [:i |
		i > 1 ifTrue: [stream nextPutAll: '. '].
		stream nextPutAll: (params at: i)].
	stream nextPutAll: '} kw: nil'.
	^ stream contents

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> generateInstanceVarargsForwarderSource [
	"As generateModuleMethodVarargsForwarderSource but for an instance
	method: the first Python parameter (self) is stripped — the
	Smalltalk receiver IS self."

	^ self generateInstanceVarargsForwarderSourceNamed: self ___mangledName___ asString

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> generateInstanceVarargsForwarderSourceNamed: aString [
	"The forwarder of a method compiled under aString: the def's mangled name, or
	the private name a property accessor takes (ClassDefAst >>
	___redirectedAccessorNameFor___:)."

	^ self ___varargsForwarderSourceStripSelf___: true stem: aString

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> generateMethodSourceOn: aStream [
	"Generate method source for a class instance method. Strips the self
	parameter (first arg of the Python function). The Smalltalk `self`
	serves as the Python instance.

	For simple positional args:
		foo: ___1 _: ___2
			^ [| a b <body locals> |
			a := ___1. b := ___2.
			[
			[<body>] value.
			] @env0:on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue].
			] value

	For varargs:
		_foo: positional kw: kwargs
			^ [| a b <body locals> |
			a := positional @env0:at: 1.
			b := positional @env0:at: 2.
			...
			] value"

	| paramNames bodyVars allLocals savedReturnMode
	  useDirectReturn useMethodTemps
	  selfName selfRebound selfTransport savedSelfRebound |
	"``@smalltalk''-decorated methods forward to a native (env-0) Smalltalk
	method rather than compiling a Python body — see isSmalltalkForwarder.
	Instance methods and @classmethods strip the first parameter (self /
	cls), so the forwarded arg count is instanceMethodParameterNames size."
	self isSmalltalkForwarder ifTrue: [
		^ self generateSmalltalkForwarderSourceOn: aStream
			argCount: self instanceMethodParameterNames size].
	paramNames := self instanceMethodParameterNames.
	bodyVars := body sortedVariables.

	"CPython treats the self/cls parameter as an ordinary rebindable
	local (``self = None'' to break reference cycles in asgiref;
	``self = tuple.__new__(cls, ...)'' in __new__).  Smalltalk's
	``self'' pseudo-variable is not assignable, so when the body
	rebinds it -- or a nested scope does, through ``nonlocal''
	(___rebindsParameterNamed___:, #2790) -- carry the receiver in a
	``_self'' block temp instead:
	declare the temp, initialise it from the receiver, and print the
	body with CallAst selfParameterRebound set so NameAst emits the
	transport identifier and every receiver fast path (instVar
	read/store, self-send) degrades to the generic object paths."
	selfName := CallAst selfParameterName.
	selfRebound := selfName notNil
		and: [self ___rebindsParameterNamed___: selfName].
	"The transport temp needs the ``_'' prefix only when the param is a
	Smalltalk pseudo-variable (``self'') that can't be declared as a
	temp.  An ordinary self-param name (jinja2's ``Context.call(__self,
	...)`` rebinds ``__self``) is declared under its OWN name -- NameAst
	emits the plain identifier for it (isSelfReference answers false on
	the rebound path and no reserved rename fires), so a prefixed temp
	would leave every body reference undeclared."
	selfTransport := selfRebound
		ifTrue: [(self isSmalltalkReservedIdentifier: selfName asString)
			ifTrue: [NameAst ___transportIdentifierFor___: selfName]
			ifFalse: [selfName asString]]
		ifFalse: [nil].

	self compilesAsVarargs ifFalse: [
		| transportNames |
		"Pick a per-parameter transport name (the Smalltalk method-arg
		identifier that carries the value into the block temp).  Prefer
		the underscore-prefixed form (``_x'' for Python ``x'') so the
		selector reads traceably; fall back to the ``___N'' positional
		placeholder when ``_x'' would collide with another parameter or
		a body local.  Phase B: instance attributes live in dynamic-
		instVar storage (not static slots), so no per-class instVar
		collision check is necessary."
		transportNames := paramNames collect: [:each |
			| candidate |
			candidate := '_' , each.
			((paramNames includes: candidate)
				or: [bodyVars includes: candidate asSymbol])
				ifTrue: [nil]
				ifFalse: [candidate]].
		1 to: paramNames size do: [:i |
			(transportNames at: i) isNil ifTrue: [
				transportNames at: i put: '___' , i printString].
		].

		aStream nextPutAll: self ___mangledName___.
		paramNames isEmpty ifFalse: [
			aStream nextPutAll: ': '; nextPutAll: (transportNames at: 1).
			2 to: paramNames size do: [:i |
				aStream nextPutAll: ' _: '; nextPutAll: (transportNames at: i).
			].
		].
		aStream lf.

		"Build the locals set — paramNames (always declared as block
		temps for the no-shadow rule) + body locals.  Phase B: no
		longer filter against classIvars; instance attributes live in
		dynamic-instVar storage, not in static instVar slots, so a
		bare-name body local (``x = ...; print(x)'') must always be
		declared as a Smalltalk temp.  ``self.x = ...'' goes through
		AttributeAst's dynamicInstVarAt:put: emit and is a separate
		write target from the bare-name local."
		allLocals := OrderedCollection new.
		allLocals add: '___curPos___'.  "traceback: current-execution-position temp"
		"A pseudo-variable-spelled parameter (``def m(self, nil)'') cannot be a
		temp under its own name; it is declared as its transport identifier,
		which NameAst's reserved-name rename reads and writes."
		paramNames do: [:each |
			allLocals add: ((self isSmalltalkReservedIdentifier: each)
				ifTrue: [NameAst ___transportIdentifierFor___: each]
				ifFalse: [each])].
		bodyVars do: [:each |
			| declared |
			"Reserved-named body locals (``self = super(...).__new__(cls)``
			in a def whose receiver param is ``cls``) must be DECLARED
			under their ``_<name>'' transport -- NameAst's reserved-name
			rename points every read/write at that temp, and the
			pseudo-variable itself can't be a Smalltalk temp."
			declared := (self isSmalltalkReservedIdentifier: each)
				ifTrue: [NameAst ___transportIdentifierFor___: each]
				ifFalse: [each].
			(allLocals includes: declared) ifFalse: [
				(CallAst isSelfReference: each) ifFalse: [
					allLocals add: declared
				]
			]
		].
		selfRebound ifTrue: [
			(allLocals includes: selfTransport) ifFalse: [
				allLocals add: selfTransport]].

		"Drop the outer ``^ [ ... ] value'' wrapper whenever the body
		can sit at method scope: ``^''-return is safe (non-generator,
		no with/try-finally) and no local would shadow an instVar of
		the backing class (see ___methodTempsSafeFor___:).

		The rule this replaces was ``allLocals isEmpty'', meant to help
		zero-other-arg methods like ``def sum(self): return self.x +
		self.y''.  It never fired: allLocals always carries the
		``___curPos___'' traceback temp, so EVERY method of a Python
		class took the block.

		Dropping the wrapper is not cosmetic.  Every Python local and
		parameter is a temp of that block, and GemStone gives a home
		scope ONE VariableContext holding every variable any block in
		it shares — so a nested ``def'' closing over a single local
		kept the WHOLE frame reachable, arguments included.  A
		per-key callback built in ``__setitem__(self, key, value)''
		therefore pinned ``key'' for as long as the callback lived,
		and a WeakKeyDictionary's weak keys could never be reclaimed.
		At method scope only the variables a block actually reads are
		shared, which is what module-level defs have always done (and
		why the identical code shape did not leak there).

		(Despite this method's name, ``class method'' here means
		``method of a Python class'' — covers instance methods,
		@classmethod, and @staticmethod alike.)"
		useDirectReturn := (self ___wrapsBody___ not)
			and: [body hasReturnBlocking ~~ true].
		useMethodTemps := useDirectReturn
			and: [self ___methodTempsSafeFor___: allLocals].

		"The temps and the parameter copies are the same either way —
		only the ``^ ['' that puts them in a block is conditional."
		self ___emitPythonPragmaOn___: aStream.
		useMethodTemps ifFalse: [aStream nextPutAll: '^ ['].
		allLocals isEmpty ifFalse: [
			aStream nextPutAll: '| '.
			allLocals do: [:each | aStream nextPutAll: each; space].
			aStream nextPut: $|; lf.
		].
		"``def h()'': the receiver is an argument it does not take (#1434)."
		self ___refusesReceiver___ ifTrue: [
			self ___printReceiverRefusalOn___: aStream positional: nil kw: nil].
		1 to: paramNames size do: [:i |
			aStream
				nextPutAll: (NameAst ___transportIdentifierFor___: (paramNames at: i));
				nextPutAll: ' := ';
				nextPutAll: (transportNames at: i);
				nextPut: $.;
				lf.
		].
		selfRebound ifTrue: [
			aStream nextPutAll: selfTransport;
				nextPutAll: ' := self.'; lf].
	] ifTrue: [
		"Varargs selector.  Rename method params to internal sentinels
		when the user's *vararg / **kwarg name would collide — same
		rationale as the module-method varargs branch."
		| posMethodParam kwMethodParam |
		"The collision isn't limited to *vararg/**kwarg names: ANY
		parameter or body local named ``positional''/``kwargs''
		shadows the method param as a block temp, so the kw-binding
		preamble reads nil and every keyword-passed argument binds
		None.  twilio's TwilioHttpClient.request builds a LOCAL dict
		named ``kwargs'' — data/auth silently vanished."
		"asString both sides: paramNames/bodyVars carry Symbols, and
		GemStone Symbol equality is identity — a bare includes: with a
		String probe never matches."
		posMethodParam := ((args vararg notNil and: [args vararg name asString = 'positional'])
			or: [(paramNames detect: [:p | p asString = 'positional'] ifNone: [nil]) notNil
			or: [(bodyVars detect: [:v | v asString = 'positional'] ifNone: [nil]) notNil]])
			ifTrue: ['___pos___'] ifFalse: ['positional'].
		kwMethodParam := ((args kwarg notNil and: [args kwarg name asString = 'kwargs'])
			or: [(paramNames detect: [:p | p asString = 'kwargs'] ifNone: [nil]) notNil
			or: [(bodyVars detect: [:v | v asString = 'kwargs'] ifNone: [nil]) notNil]])
			ifTrue: ['___kw___'] ifFalse: ['kwargs'].
		aStream nextPut: $_; nextPutAll: self ___mangledName___;
			nextPutAll: ': '; nextPutAll: posMethodParam;
			nextPutAll: ' kw: '; nextPutAll: kwMethodParam; lf.

		"Declare param locals (positional + *vararg + kwonly + **kwarg)
		+ body locals.  Match the module-method path so every parameter
		shape — defaults, *args, kwonly, **kwargs — has a binding
		emitted below.  The locals are computed BEFORE anything is
		emitted because they decide the shape: method-scope temps when
		nothing would shadow an instVar, the outer ``^ [ ... ] value''
		block otherwise (same decision, and the same closure-retention
		reason, as the simple-positional branch above)."
		allLocals := OrderedCollection new.
		allLocals add: '___curPos___'.  "traceback: current-execution-position temp"
		paramNames do: [:each |
			allLocals add: ((self isSmalltalkReservedIdentifier: each)
				ifTrue: [NameAst ___transportIdentifierFor___: each]
				ifFalse: [each])].
		args vararg ifNotNil: [allLocals add: args vararg name].
		args kwonlyargs do: [:each | | declared |
			declared := (self isSmalltalkReservedIdentifier: each name)
				ifTrue: [NameAst ___transportIdentifierFor___: each name]
				ifFalse: [each name].
			(allLocals includes: declared) ifFalse: [
				allLocals add: declared].
		].
		args kwarg ifNotNil: [allLocals add: args kwarg name].
		bodyVars do: [:each |
			| declared |
			"Phase B: body locals are always temps — no classIvars
			filter; instance state lives in dynamic instVar storage now.
			Reserved-named locals declare their ``_<name>'' transport
			(see the fixed-arity branch above)."
			declared := (self isSmalltalkReservedIdentifier: each)
				ifTrue: [NameAst ___transportIdentifierFor___: each]
				ifFalse: [each].
			(allLocals includes: declared) ifFalse: [
				(CallAst isSelfReference: each) ifFalse: [
					allLocals add: declared
				]
			]
		].
		selfRebound ifTrue: [
			(allLocals includes: selfTransport) ifFalse: [
				allLocals add: selfTransport]].
		useDirectReturn := (self ___wrapsBody___ not)
			and: [body hasReturnBlocking ~~ true].
		useMethodTemps := useDirectReturn
			and: [self ___methodTempsSafeFor___: allLocals].
		self ___emitPythonPragmaOn___: aStream.
		useMethodTemps ifFalse: [aStream nextPutAll: '^ ['].
		allLocals isEmpty ifFalse: [
			aStream nextPutAll: '| '.
			allLocals do: [:each | aStream nextPutAll: each; space].
			aStream nextPut: $|; lf.
		].

		"``def ko(*, x=3)'': the receiver is an argument it does not take, and
		the arity check below counts only ``positional'' (#1434)."
		self ___refusesReceiver___ ifTrue: [
			self ___printReceiverRefusalOn___: aStream
				positional: posMethodParam kw: kwMethodParam].
		"Positional / kwargs / default unpacking for the named params."
		self printPositionalUnpackingOn: aStream
			paramNames: paramNames
			positionalName: posMethodParam
			kwargsName: kwMethodParam.
		"Bind *vararg to the tail of positional, wrapped as a tuple."
		args vararg ifNotNil: [
			aStream
				nextPutAll: args vararg name;
				nextPutAll: ' := ___tuple___ perform: #withAll: env: 0 withArguments: { '.
			"NO NAMED PARAMETER AT ALL means there was no ``self'' to strip,
			and the RECEIVER belongs in *args: CPython binds it as args[0], so
			``def m(*args)'' called as ``c.m(1)'' sees ``(c, 1)'' and
			``c.m()'' sees ``(c,)''.  This generator strips the first declared
			parameter and binds the Smalltalk receiver to it (see the method
			comment); with nothing declared there was nothing to strip, and
			the receiver was simply dropped -- ``(1,)'' and ``()''.

			Correct for the CLASS side too, which shares this generator: a
			``@classmethod def m(*args)'' gets the class as args[0] in
			CPython, and on a class-side method the Smalltalk receiver IS the
			class.  @staticmethod does NOT come through here -- ClassDefAst
			compiles those with generateModuleMethodSourceOn:, which is right,
			since a static method has no receiver to contribute.

			test_genericclass's test_class_getitem is the corpus case: its
			hook is written ``def __class_getitem__(*args, **kwargs)'' and
			has to see the class as args[0].

			EXCEPT WHEN THERE IS NO RECEIVER.  ``Cls.m(1, 2)'' calls the plain
			function, so args is (1, 2); UnboundMethod runs such a call against
			its ___noReceiver___ object and hands over every argument, and that
			object is left out here."
			self allParameterNames isEmpty
				ifTrue: [
					aStream
						nextPutAll: '((self == (UnboundMethod @env0:___noReceiver___)) ifTrue: [#()] ifFalse: [Array @env0:with: self]) @env0:, (';
						nextPutAll: posMethodParam;
						nextPutAll: ' @env0:copyFrom: 1 to: ';
						nextPutAll: posMethodParam;
						nextPutAll: ' @env0:size)']
				ifFalse: [
					aStream
						nextPutAll: posMethodParam;
						nextPutAll: ' @env0:copyFrom: ';
						nextPutAll: (paramNames size + 1) printString;
						nextPutAll: ' to: ';
						nextPutAll: posMethodParam;
						nextPutAll: ' @env0:size'].
			aStream nextPutAll: ' }.'; lf.
		].
		"Bind keyword-only args from the kwargs dict, falling back to
		the corresponding kw_default expression."
		self printMissingKeywordOnlyCheckOn: aStream
			kwargsName: kwMethodParam
			defaultsSource: nil
			names: self ___requiredKeywordOnlyNames___.
		self emitCompiledMethodKeywordOnlyBindingOn: aStream
			kwargsName: kwMethodParam.
		"Bind **kwarg to the user-visible dict.  Python's ``**kwargs''
		collects only the keyword args that DON'T match a named
		parameter, so copy the incoming kwargs (never mutate the
		caller's dict) and drop the keyword-only parameter names that
		were already bound above.  Without the drop they leak into
		**kwargs — e.g. werkzeug's ``open(*a, buffered=False,
		follow_redirects=False, **kw)'' saw both kw-only names in kw,
		so its ``if not kwargs'' guard wrongly failed.  Keys are String
		per the codegen convention."
		args kwarg ifNotNil: [
			aStream
				nextPutAll: args kwarg name;
				nextPutAll: ' := ('; nextPutAll: kwMethodParam;
				nextPutAll: ' ifNil: [(PyDict perform: #new env: 0)]) @env0:copy.';
				lf.
			args kwonlyargs do: [:each |
				aStream
					nextPutAll: args kwarg name;
					nextPutAll: ' @env0:removeKey: '''; nextPutAll: each pythonName;
					nextPutAll: ''' ifAbsent: []. '; lf.
			].
			"Regular named params bind from the kw dict too (``def
			f(body=None, **kw)`` called as ``f(body=x, voice=y)``), so
			they must be dropped the same way — without this, twilio's
			TwiML verbs saw every declared param duplicated into the
			attrs dict.  posonlyargs stay: a keyword spelled like a
			positional-only param legitimately lands in **kwargs."
			args args do: [:each |
				aStream
					nextPutAll: args kwarg name;
					nextPutAll: ' @env0:removeKey: '''; nextPutAll: each pythonName;
					nextPutAll: ''' ifAbsent: []. '; lf.
			].
		].
		selfRebound ifTrue: [
			aStream nextPutAll: selfTransport;
				nextPutAll: ' := self.'; lf].
	].

	"Push the return-emit mode.  #directMethod when useMethodTemps is
	set (body at method scope, no wrapper); #direct otherwise (body
	inside the outer ``^ [ ... ] value'' block).  #exception when
	``^'' can't safely escape the body (generator or
	with/try-finally — those still need the PythonReturn handler)."
	savedReturnMode := CallAst returnEmitMode.
	savedSelfRebound := CallAst selfParameterRebound.
	[
		CallAst returnEmitMode:
			(useMethodTemps == true
				ifTrue: [#directMethod]
				ifFalse: [
					(self ___wrapsBody___ or: [body hasReturnBlocking == true])
						ifTrue: [#exception]
						ifFalse: [#direct]]).
		CallAst selfParameterRebound: selfRebound.
		self printBodyOn: aStream.
	] ensure: [
		CallAst returnEmitMode: savedReturnMode.
		CallAst selfParameterRebound: savedSelfRebound].
	"Close the outer block only when one was opened."
	useMethodTemps == true ifFalse: [aStream nextPutAll: '] @env0:value'].

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> generateMethodStubSource [
	"Generate a stub for pre-registration (same idea as generateModuleMethodStubSource
	but with self stripped from parameters)."

	| stream paramNames |
	stream := AppendStream on: Unicode7 new.
	self compilesAsVarargs ifTrue: [
		stream nextPut: $_; nextPutAll: name; nextPutAll: ': positional kw: kwargs'.
	] ifFalse: [
		paramNames := self instanceMethodParameterNames.
		stream nextPutAll: name.
		paramNames isEmpty ifFalse: [
			stream nextPutAll: ': ___1'.
			2 to: paramNames size do: [:i |
				stream nextPutAll: ' _: ___'; nextPutAll: i printString.
			].
		].
	].
	stream nextPut: Character lf; nextPutAll: '^ nil'.
	^ stream contents

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> generateModuleMethodSourceOn: aStream [
	"Generate the full method source for compiling this def as a real env-1
	method on a module class.

	For simple positional args (no *args, **kwargs, defaults):
		name: a _: b
			| <body locals> |
			^ [
			[
			<body statements>
			] value.
			] @env0:on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue].

	For varargs (has *args, **kwargs, or defaults):
		_name: positional kw: kwargs
			| a b <body locals> |
			a := positional @env0:at: 1.
			b := positional @env0:at: 2.
			^ [
			[
			<body statements>
			] value.
			] @env0:on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue]."

	| paramNames bodyVars allLocals assignedNames needsTemp instVarNames canOptimise
	  savedReturnMode useDirectReturn useMethodTemps |
	"A ``@smalltalk'' forwarder on a @staticmethod (this generator also
	serves @staticmethod bodies, signalled by classBeingCompiled being
	non-nil).  A static method has no self/cls parameter, but its compiled
	method is class-side — so the Smalltalk receiver ``self'' IS the class,
	ALL parameters are forwarded, and the send dispatches to a class-side
	env-0 selector.  Module-level @smalltalk defs (classBeingCompiled nil)
	fall through — the receiver there would be the module instance, which
	isn't a supported forward target."
	(self isSmalltalkForwarder and: [CallAst classBeingCompiled notNil]) ifTrue: [
		^ self generateSmalltalkForwarderSourceOn: aStream
			argCount: self allParameterNames size].
	paramNames := self allParameterNames.
	bodyVars := body sortedVariables.
	"Whether to apply the method-arg optimisation (use the real Python
	parameter name as the Smalltalk method argument when it's read-only
	and not a pseudo-var).  Only safe when we know exactly which class
	the resulting method will live on — module-level defs compile onto
	moduleClassBeingCompiled, whose allInstVarNames we can enumerate.
	@staticmethod / @classmethod bodies also go through this generator
	but compile onto a Python class's metaclass (signalled by
	classBeingCompiled being non-nil), whose instVar set we can't
	enumerate at codegen time."
	canOptimise := CallAst moduleClassBeingCompiled notNil
		and: [CallAst classBeingCompiled isNil].
	instVarNames := canOptimise
		ifTrue: [IdentitySet withAll:
			(CallAst moduleClassBeingCompiled allInstVarNames
				collect: [:each | each asSymbol])]
		ifFalse: [IdentitySet new].

	self isSimplePositionalArgs ifTrue: [
		| transportNames |
		"Compute per-parameter ``needs a block temp'' decisions.  See
		paramNeedsTemp:assigned:instVars: for the three conditions that
		force a temp; otherwise the param serves as the Smalltalk method
		argument directly.  When the optimisation isn't safe (see
		``canOptimise'' above), force a temp for every param — the
		original conservative behaviour."
		assignedNames := self assignedNamesInBody.
		"A ``del'' of one of our own parameters also needs a writable
		temp: DeleteAst emits ``name := nil'', which cannot target a
		Smalltalk METHOD ARGUMENT (CompileError 1029, ``expected an
		assignable variable'').  deletedNamesInSubtree covers the
		nested case too -- ``def outer(a): def inner(): nonlocal a;
		del a'' unbinds OUTER's parameter, so outer is the def that
		has to carry the temp.  Copy rather than mutate:
		assignedNamesInBody hands back the parse's own writes set."
		self deletedNamesInSubtree isEmpty ifFalse: [
			assignedNames := (IdentitySet withAll: assignedNames)
				addAll: self deletedNamesInSubtree;
				yourself].
		"...and a nested scope's ``nonlocal x; x = v'' binds OUR x for exactly
		the same reason the del does.  Only the del half was covered, so a
		nested WRITE to a parameter emitted a store against the method argument
		and failed to compile."
		self nonlocalDeclaredNamesInSubtree isEmpty ifFalse: [
			assignedNames := (IdentitySet withAll: assignedNames)
				addAll: self nonlocalDeclaredNamesInSubtree;
				yourself].
		"...and so does a name a NESTED CLASS reads: its class statement stores
		a setter cell for every enclosing variable its methods use, so that
		``m.__closure__[i].cell_contents = v'' writes it (#2919), and that
		setter assigns the parameter (ClassDefAst >>
		___emitClosureCellStoresOn:className:saved:savedWrite:)."
		self namesReadInNestedClassesInSubtree isEmpty ifFalse: [
			assignedNames := (IdentitySet withAll: assignedNames)
				addAll: self namesReadInNestedClassesInSubtree;
				yourself].
		needsTemp := paramNames collect: [:each |
			canOptimise
				ifTrue: [self paramNeedsTemp: each assigned: assignedNames instVars: instVarNames]
				ifFalse: [true]].

		"For each param that needs a temp, pick the method-arg name used
		to transport the value into the block.  When canOptimise is
		true (module-level def whose target class's instVars we can
		fully enumerate), prefer ``_X'' so the selector and the copy
		line read traceably; fall back to ``___N'' if ``_X'' would
		collide with another parameter, a body local, or an instVar.
		When canOptimise is false (class method body, target class's
		instVars include unknown inherited slots), stay on ``___N''
		— a collision against an inherited instVar would otherwise
		surface as a CompileError at runtime.

		Real-world collision the instVar check catches: urllib.parse
		does ``import string as _string'' at module level, so
		``_string'' is an instVar; a later ``def unquote_to_bytes(
		string):'' would otherwise emit ``unquote_to_bytes: _string''
		and clash."
		transportNames := paramNames collect: [:each | each].
		1 to: paramNames size do: [:i |
			(needsTemp at: i) ifTrue: [
				| candidate |
				candidate := '_' , (paramNames at: i).
				(self isSmalltalkReservedIdentifier: (paramNames at: i))
					ifTrue: [
						"A pseudo-variable param rides in as its transport
						identifier, read-only -- unless the body rebinds it
						(``def f(self): self = ...''), when it arrives
						positionally and is copied into a writable temp
						spelled as that identifier, like any rebound param."
						transportNames at: i put: ((self ___reservedParamRebound___: (paramNames at: i) assigned: assignedNames)
							ifTrue: ['___' , i printString]
							ifFalse: [NameAst ___transportIdentifierFor___: (paramNames at: i)])]
					ifFalse: [
						(canOptimise
							and: [(paramNames includes: candidate) not
							and: [(bodyVars includes: candidate asSymbol) not
							and: [(instVarNames includes: candidate asSymbol) not]]])
							ifTrue: [transportNames at: i put: candidate]
							ifFalse: [transportNames at: i put: '___' , i printString]].
			].
		].

		"Emit selector line.  Each keyword's argument is either the real
		parameter name (when the param is read-only inside the body and
		not a Smalltalk pseudo-var) or the ``_X'' (or ``___N'') transport
		name that will be unpacked into a block temp below."
		aStream nextPutAll: self ___mangledName___.
		paramNames isEmpty ifFalse: [
			aStream nextPutAll: ': '.
			aStream nextPutAll: ((needsTemp at: 1)
				ifTrue: [transportNames at: 1]
				ifFalse: [paramNames first]).
			2 to: paramNames size do: [:i |
				aStream nextPutAll: ' _: '.
				aStream nextPutAll: ((needsTemp at: i)
					ifTrue: [transportNames at: i]
					ifFalse: [paramNames at: i]).
			].
		].
		aStream lf.

		"Build outer-block locals: reassigned/reserved params (need a
		writable temp) followed by body-only locals (excluding ones that
		are direct method arguments).

		Pseudo-variable param names (``self'', ``super'', ``nil'',
		``true'', ``false'', ``thisContext'') are EXCLUDED here even
		though needsTemp is true for them — Smalltalk forbids declaring
		them as temps or assigning to them.  Body references to the
		Python parameter resolve to the transport identifier directly,
		via NameAst's reserved-param rename (see NameAst >>
		emitTransportNameForReservedParam:on:)."
		allLocals := OrderedCollection new.
		allLocals add: '___curPos___'.  "traceback: current-execution-position temp"
		1 to: paramNames size do: [:i |
			((needsTemp at: i)
				and: [(self isSmalltalkReservedIdentifier: (paramNames at: i)) not])
				ifTrue: [allLocals add: (paramNames at: i)].
			(self ___reservedParamRebound___: (paramNames at: i) assigned: assignedNames)
				ifTrue: [allLocals add: (NameAst ___transportIdentifierFor___: (paramNames at: i))].
		].
		bodyVars do: [:each |
			(allLocals includes: each) ifFalse: [
				((paramNames includes: each) and: [
					(needsTemp at: (paramNames indexOf: each)) not]) ifFalse: [
					(self isSmalltalkReservedIdentifier: each)
						ifFalse: [allLocals add: each]
						ifTrue: [
							"Reserved-named BODY LOCAL (``self = cls(**kw)''
							in a nested function or @staticmethod __new__):
							declare the ``_<name>'' transport temp; NameAst's
							reserved-name rename points reads and writes at
							it.  A reserved-named PARAM also appears in
							body.variables (the parser registers params
							there) but its ``_<name>'' is already the METHOD
							ARG — declaring it as a temp too would shadow-
							collide, so skip anything the transportNames
							slot already carries."
							| transport |
							transport := NameAst ___transportIdentifierFor___: each.
							((allLocals includes: transport)
								or: [(paramNames includes: transport)
								or: [(transportNames detect: [:t | t asString = transport] ifNone: [nil]) notNil
								or: [paramNames includes: each]]])
								ifFalse: [allLocals add: transport]]
				].
			].
		].

		"Decide between method-scope temps and an outer block wrapper.

		Method temps are simpler (no ``^ [ ... ] value'' wrap, just
		``selector | temps | inits. body. ^ None.'') but GemStone
		forbids them from shadowing instVars.  When every entry in
		allLocals is safe (matches no instVar of the moduleClass),
		emit at method scope; otherwise fall back to the outer block
		form whose block temps ARE allowed to shadow.  The optimisation
		is gated on canOptimise (we need the instVar set) and on
		useDirect (the method-scope form needs the ``^''-return path —
		generator and with/try-finally bodies still need the wrapper)."
		useDirectReturn := (self ___wrapsBody___ not)
			and: [body hasReturnBlocking ~~ true].
		useMethodTemps := canOptimise
			and: [useDirectReturn
			and: [(allLocals anySatisfy: [:n |
				instVarNames includes: n asSymbol]) not]].

		self ___emitPythonPragmaOn___: aStream.
		useMethodTemps ifTrue: [
			"Method scope: temps at the top, params transported in
			directly, body inline.  Trailing ``^ None.'' (or just
			``^ X.'' when the body ends with a return) comes from
			printBodyOn: in #directMethod mode."
			allLocals isEmpty ifFalse: [
				aStream nextPutAll: '| '.
				allLocals do: [:each | aStream nextPutAll: each; space].
				aStream nextPut: $|; lf.
			].
			"Pseudo-variable params (``self'', ``super'', ...) skip
			the copy line — they aren't temps; body references resolve
			to the transport identifier via NameAst's reserved-param
			rename."
			1 to: paramNames size do: [:i |
				((needsTemp at: i)
					and: [(self isSmalltalkReservedIdentifier: (paramNames at: i)) not])
					ifTrue: [
						aStream
							nextPutAll: (paramNames at: i);
							nextPutAll: ' := ';
							nextPutAll: (transportNames at: i);
							nextPut: $.;
							lf.
				].
				(self ___reservedParamRebound___: (paramNames at: i) assigned: assignedNames)
					ifTrue: [
						aStream
							nextPutAll: (NameAst ___transportIdentifierFor___: (paramNames at: i));
							nextPutAll: ' := ';
							nextPutAll: (transportNames at: i);
							nextPut: $.;
							lf].
			].
		] ifFalse: [
			"Outer-block form: wrap so block temps can shadow instVars
			and so the method has a single ``^ <expr>'' shape even when
			the body contains multiple statements or a generator wrap."
			aStream nextPutAll: '^ ['.
			allLocals isEmpty ifFalse: [
				aStream nextPutAll: '| '.
				allLocals do: [:each | aStream nextPutAll: each; space].
				aStream nextPut: $|; lf.
				1 to: paramNames size do: [:i |
					((needsTemp at: i)
						and: [(self isSmalltalkReservedIdentifier: (paramNames at: i)) not])
						ifTrue: [
							aStream
								nextPutAll: (paramNames at: i);
								nextPutAll: ' := ';
								nextPutAll: (transportNames at: i);
								nextPut: $.;
								lf.
					].
					(self ___reservedParamRebound___: (paramNames at: i) assigned: assignedNames)
						ifTrue: [
							aStream
								nextPutAll: (NameAst ___transportIdentifierFor___: (paramNames at: i));
								nextPutAll: ' := ';
								nextPutAll: (transportNames at: i);
								nextPut: $.;
								lf].
				].
			].
		].
	] ifFalse: [
		"Varargs selector.  Method-param names are normally ``positional''
		and ``kwargs''; when the user's *vararg or **kwarg name collides
		(``def render(self, *args, **kwargs):'' makes ``kwargs'' both
		the method param AND a block temp, which shadows the param so
		``kwargs := kwargs ifNil: [...]'' reads nil), rename the method
		params to internal sentinels that body code never names."
		| posMethodParam kwMethodParam |
		"The collision isn't limited to *vararg/**kwarg names: ANY
		parameter or body local named ``positional''/``kwargs''
		shadows the method param as a block temp, so the kw-binding
		preamble reads nil and every keyword-passed argument binds
		None.  twilio's TwilioHttpClient.request builds a LOCAL dict
		named ``kwargs'' — data/auth silently vanished."
		"asString both sides: paramNames/bodyVars carry Symbols, and
		GemStone Symbol equality is identity — a bare includes: with a
		String probe never matches."
		posMethodParam := ((args vararg notNil and: [args vararg name asString = 'positional'])
			or: [(paramNames detect: [:p | p asString = 'positional'] ifNone: [nil]) notNil
			or: [(bodyVars detect: [:v | v asString = 'positional'] ifNone: [nil]) notNil]])
			ifTrue: ['___pos___'] ifFalse: ['positional'].
		kwMethodParam := ((args kwarg notNil and: [args kwarg name asString = 'kwargs'])
			or: [(paramNames detect: [:p | p asString = 'kwargs'] ifNone: [nil]) notNil
			or: [(bodyVars detect: [:v | v asString = 'kwargs'] ifNone: [nil]) notNil]])
			ifTrue: ['___kw___'] ifFalse: ['kwargs'].
		aStream nextPut: $_; nextPutAll: self ___mangledName___;
			nextPutAll: ': '; nextPutAll: posMethodParam;
			nextPutAll: ' kw: '; nextPutAll: kwMethodParam; lf.

		"Wrap in block for same instVar-shadowing reason"
		self ___emitPythonPragmaOn___: aStream.
		aStream nextPutAll: '^ ['.

		"Declare param locals (positional + *vararg + kwonly + **kwarg)
		+ body locals as block temps."
		"Every entry goes through transportParamName: (a String; reserved
		names become ``_<name>'') so the includes: dedupe below compares
		String-to-String — Symbol entries would dodge it (Symbol
		equality is identity) and re-declare the same temp."
		allLocals := OrderedCollection new.
		allLocals add: '___curPos___'.  "traceback: current-execution-position temp"
		paramNames do: [:each | allLocals add: (self transportParamName: each)].
		args vararg ifNotNil: [allLocals add: (self transportParamName: args vararg name)].
		args kwonlyargs do: [:each |
			| transport |
			transport := self transportParamName: each name.
			(allLocals includes: transport) ifFalse: [allLocals add: transport].
		].
		args kwarg ifNotNil: [
			| transport |
			transport := self transportParamName: args kwarg name.
			(allLocals includes: transport) ifFalse: [allLocals add: transport].
		].
		bodyVars do: [:each |
			| transport |
			"Reserved-named body locals (``self = cls(**kw)'' in a nested
			function) are carried in the ``_<name>'' transport temp;
			NameAst's reserved-name rename points reads and writes at it."
			transport := self transportParamName: each.
			(allLocals includes: transport) ifFalse: [allLocals add: transport].
		].
		allLocals isEmpty ifFalse: [
			aStream nextPutAll: '| '.
			allLocals do: [:each | aStream nextPutAll: each; space].
			aStream nextPut: $|; lf.
		].

		"Unpack positional args into locals (with default-arg fallback).
		Reserved-named params bind through their ``_<name>'' transport."
		self printPositionalUnpackingOn: aStream
			paramNames: (paramNames collect: [:p | self transportParamName: p])
			positionalName: posMethodParam
			kwargsName: kwMethodParam.
		"Bind *vararg to the tail of positional, wrapped as a tuple."
		args vararg ifNotNil: [
			aStream
				nextPutAll: (self transportParamName: args vararg name);
				nextPutAll: ' := ___tuple___ perform: #withAll: env: 0 withArguments: { ';
				nextPutAll: posMethodParam;
				nextPutAll: ' @env0:copyFrom: ';
				nextPutAll: (paramNames size + 1) printString;
				nextPutAll: ' to: ';
				nextPutAll: posMethodParam;
				nextPutAll: ' @env0:size }.';
				lf.
		].
		"Bind keyword-only args from the kwargs dict, falling back to
		the corresponding kw_default expression.  A nil entry in
		kw_defaults means the kwonly arg is required (no default) —
		emit a TypeError if missing.  Lookup keys are symbols since
		kwargs dicts are built with symbol keys."
		self printMissingKeywordOnlyCheckOn: aStream
			kwargsName: kwMethodParam
			defaultsSource: nil
			names: self ___requiredKeywordOnlyNames___.
		self emitCompiledMethodKeywordOnlyBindingOn: aStream
			kwargsName: kwMethodParam.
		"Bind **kwarg to the user-visible dict.  Python's ``**kwargs''
		collects only the keyword args that DON'T match a named
		parameter, so copy the incoming kwargs (never mutate the
		caller's dict) and drop the keyword-only parameter names that
		were already bound above.  Without the drop they leak into
		**kwargs — e.g. werkzeug's ``open(*a, buffered=False,
		follow_redirects=False, **kw)'' saw both kw-only names in kw,
		so its ``if not kwargs'' guard wrongly failed.  Keys are String
		per the codegen convention."
		args kwarg ifNotNil: [
			aStream
				nextPutAll: args kwarg name;
				nextPutAll: ' := ('; nextPutAll: kwMethodParam;
				nextPutAll: ' ifNil: [(PyDict perform: #new env: 0)]) @env0:copy.';
				lf.
			args kwonlyargs do: [:each |
				aStream
					nextPutAll: args kwarg name;
					nextPutAll: ' @env0:removeKey: '''; nextPutAll: each pythonName;
					nextPutAll: ''' ifAbsent: []. '; lf.
			].
			"Regular named params bind from the kw dict too (``def
			f(body=None, **kw)`` called as ``f(body=x, voice=y)``), so
			they must be dropped the same way — without this, twilio's
			TwiML verbs saw every declared param duplicated into the
			attrs dict.  posonlyargs stay: a keyword spelled like a
			positional-only param legitimately lands in **kwargs."
			args args do: [:each |
				aStream
					nextPutAll: args kwarg name;
					nextPutAll: ' @env0:removeKey: '''; nextPutAll: each pythonName;
					nextPutAll: ''' ifAbsent: []. '; lf.
			].
		].
	].

	"Emit the PythonReturn handler wrapping the body.  When there are
	no outer-block locals (no reassigned/reserved params and no body
	locals), the on:do: expression sits directly after ^ — no outer
	block wrapper needed.  Otherwise it's nested inside the outer
	``[| temps | ... ] value`` block opened above.  Append a trailing
	``None`` so an implicit fall-off (no explicit ``return``) yields
	the Python None singleton, not Smalltalk nil.

	For generator functions (body contains ``yield``), the body itself
	doesn't run on call — it's wrapped in a 1-arg block that takes a
	``___gen___`` parameter (the PythonGenerator), and the outer
	expression returns the generator.  ``yield`` inside the body emits
	``___gen___ ___yield___: value``.

	Push #direct return-emit mode for non-generator bodies (a Smalltalk
	``^'' inside the body returns from this method — the right frame
	for Python's ``return'').  Two cases force the conservative
	#exception path back:
	  - Generators: body runs in a forked GsProcess where ``^''
	    targets the wrong activation.
	  - Bodies containing ``with'' or ``try/finally'': those
	    codegens emit cleanup statements AFTER the inlined body in
	    the same Smalltalk block, so a ``^'' inside the body would
	    leave dead code that GemStone rejects at parse time.

	#directMethod is picked when useMethodTemps decided method-scope
	temps are safe — body sits at method scope, no outer block."
	savedReturnMode := CallAst returnEmitMode.
	[
		CallAst returnEmitMode:
			(useMethodTemps == true
				ifTrue: [#directMethod]
				ifFalse: [
					(self ___wrapsBody___ or: [body hasReturnBlocking == true])
						ifTrue: [#exception]
						ifFalse: [#direct]]).
		self printBodyOn: aStream.
	] ensure: [CallAst returnEmitMode: savedReturnMode].
	"Close the outer block only when we opened one."
	useMethodTemps == true ifFalse: [aStream nextPutAll: '] @env0:value'].

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> generateModuleMethodStubSource [
	"Generate a minimal stub method source for pre-registration on the module
	class. The stub has the correct selector header with parameter names but
	just returns nil. It gets replaced by the real method after codegen."

	| stream paramNames |
	stream := AppendStream on: Unicode7 new.
	self isSimplePositionalArgs ifTrue: [
		paramNames := self allParameterNames.
		stream nextPutAll: name.
		paramNames isEmpty ifFalse: [
			stream nextPutAll: ': ___1'.
			2 to: paramNames size do: [:i |
				stream nextPutAll: ' _: ___'; nextPutAll: i printString.
			].
		].
	] ifFalse: [
		stream nextPut: $_; nextPutAll: name; nextPutAll: ': positional kw: kwargs'.
	].
	stream nextPut: Character lf; nextPutAll: '^ nil'.
	^ stream contents

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> generateModuleMethodVarargsForwarderSource [
	"Emit a varargs ``_name:kw:'' method that binds positional-then-
	keyword by declared parameter name and forwards to the fixed-arity
	module method.  Lets keyword call sites reach a simple-positional
	module function."

	^ self ___varargsForwarderSourceStripSelf___: false stem: name

]

{ #category : 'Grail-other' }
FunctionDefAst >> generateResourceSkipSource [
	"Body for a ``@requires_resource''-decorated test method (see
	isRequiresResourceDecorated): skip it, the way CPython's default (no
	``-u'') run does.  The method keeps its plain unary selector so
	unittest's dir()-based discovery still finds it; the body raises
	SkipTest via TestCase>>skipTest:, so it is counted in the skipped
	column rather than run."
	| stream res |
	res := self requiresResourceName.
	stream := AppendStream on: Unicode7 new.
	stream nextPutAll: name; lf.
	stream nextPutAll: '^ self skipTest: ''resource '; nextPutAll: res asString;
		nextPutAll: ' is not enabled'''.
	^ stream contents

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> generateSmalltalkForwarderSourceOn: aStream argCount: argCount [
	"Emit the complete env-1 method source for a ``@smalltalk''-decorated
	forwarder.  The header is the ordinary fixed-arity selector (name /
	name: / name:_: ...); the body performs the target env-0 selector on
	the receiver ``self'' with the method's arguments, and maps a nil
	result to Python None.

	``argCount'' is the number of forwarded arguments, which also picks the
	receiver:
	  - instance method   -> self is the instance   (self stripped: argCount
	    = instanceMethodParameterNames size)
	  - @classmethod       -> self is the class      (cls stripped, same count)
	  - @staticmethod      -> self is the class too, but NO first parameter is
	    stripped (argCount = allParameterNames size), compiled class-side.

	Only fixed positional signatures are supported (no defaults, *args,
	**kwargs, keyword-only args, and not __init__ — which Grail forces to
	the varargs form)."

	| targetSel numExpected |
	self compilesAsVarargs ifTrue: [
		self error: 'grail @smalltalk forwarder ''' , name asString ,
			''' must have a fixed positional signature (no defaults, *args, **kwargs or keyword-only args; and not __init__)'].
	targetSel := self smalltalkForwarderTargetSelector: argCount.
	"Validate that the target selector's arity matches the forwarded args."
	numExpected := (targetSel includes: $:)
		ifTrue: [targetSel occurrencesOf: $:]
		ifFalse: [
			(targetSel size > 0 and: [(targetSel at: 1) isLetter or: [(targetSel at: 1) = $_]])
				ifTrue: [0] ifFalse: [1]].
	numExpected = argCount ifFalse: [
		self error: 'grail @smalltalk selector ''' , targetSel asString ,
			''' expects ' , numExpected printString ,
			' argument(s) but method ''' , name asString ,
			''' forwards ' , argCount printString].
	"Header — the same selector a normal instance method would expose."
	aStream nextPutAll: name asString.
	argCount > 0 ifTrue: [
		aStream nextPutAll: ': ___1'.
		2 to: argCount do: [:i | aStream nextPutAll: ' _: ___' , i printString]].
	aStream lf.
	"Body — forward to the env-0 target via perform:, coercing nil to None."
	aStream nextPutAll: '| ___stResult___ |'; lf.
	aStream nextPutAll: '___stResult___ := self perform: #'''.
	aStream nextPutAll: targetSel asString.
	aStream nextPutAll: ''' env: 0 withArguments: { '.
	1 to: argCount do: [:i | aStream nextPutAll: '___' , i printString , '. '].
	aStream nextPutAll: '}.'; lf.
	aStream nextPutAll: '^ ___stResult___ == nil ifTrue: [None] ifFalse: [___stResult___]'

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> generateStaticVarargsForwarderSource [
	"As generateInstanceVarargsForwarderSource but for a @staticmethod, which has
	no receiver to strip: every parameter is the caller's."

	^ self ___varargsForwarderSourceStripSelf___: false
		stem: self ___mangledName___ asString

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> hasAnnotations [
	"True when any parameter or the return carries an annotation --
	gates emission of the __annotations__ stamp."

	^ returns notNil or: [self ___annotatedArgs___ notEmpty]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> hasSignatureSpec [
	"True when this def declares any parameter at all -- gates emission of
	the inspect.signature spec.  A niladic def renders as ``()'' with or
	without a spec, so it does not pay for one."

	args ifNil: [^ false].
	^ args posonlyargs notEmpty
		or: [args args notEmpty
		or: [args kwonlyargs notEmpty
		or: [args vararg notNil
		or: [args kwarg notNil]]]]

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> instanceMethodArity [
	"Return the arity excluding the self parameter."

	^ self moduleMethodArity - 1 max: 0

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> instanceMethodParameterNames [
	"Return parameter names excluding the self parameter (first arg).
	For `def foo(self, a, b):` returns #('a' 'b')."

	| all |
	all := self allParameterNames.
	all isEmpty ifTrue: [^ #()].
	^ all copyFrom: 2 to: all size

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> instanceMethodSelector [
	"Return the Smalltalk selector for this function as a class instance method.
	Same convention as module methods but with self stripped:
	  def foo(self): → #foo (0 real args)
	  def foo(self, a): → #foo: (1 real arg)
	  def foo(self, a, b): → #foo:_: (2 real args)
	For complex signatures → #_foo:kw: (varargs)."

	self compilesAsVarargs ifTrue: [
		^ CallAst varargsSelectorForName: name
	].
	^ CallAst fastPathSelectorForAttr: name arity: self instanceMethodArity

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> isAsync [
	"True if this def was written ``async def''.

	A FLAG rather than the node's class, because the class already carries
	something else: a def inside a CLASS BODY is re-classed to
	Instance/Static/ClassFunctionDefAst, and overwriting that with
	AsyncFunctionDefAst is what silently discarded every async method.  The two
	facts are independent, so they need independent storage."

	^ isAsyncFlag == true

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> isAsync: aBoolean [
	isAsyncFlag := aBoolean.
	^ self

]

{ #category : 'Grail-other' }
FunctionDefAst >> isBigmemtestDecorated [
	"True if this def carries a CPython ``@support.bigmemtest(size, ...)''
	decorator (or the ``bigaddrspacetest'' / ``precisionbigmemtest''
	siblings).  In CPython that decorator wraps the method and, in a
	dry run (no ``-M'' memory limit), calls it with ``size'' set to a
	small maxsize (5147).  Grail does not apply this ONE decorator — the def is
	normalised to a dry-run varargs form instead, so applicableMethodDecorators
	excludes it — and test.support's
	bigmemtest is a passthrough — so the wrapped body keeps its
	``(self, size)'' signature with ``size'' REQUIRED, and unittest,
	invoking the method with no arguments, errors.  Recognising the
	decorator lets applyBigmemtestDefaultIfNeeded inject that dry-run
	default so the method runs.

	Shapes recognised: ``@bigmemtest(...)'' (Call>Name), ``@support.
	bigmemtest(...)'' (Call>Attribute), and the uncalled bare forms."
	| names |
	decorator_list isNil ifTrue: [^ false].
	names := #('bigmemtest' 'bigaddrspacetest' 'precisionbigmemtest').
	^ decorator_list anySatisfy: [:deco | | fn |
		fn := (deco isKindOf: CallAst) ifTrue: [deco function] ifFalse: [deco].
		((fn isKindOf: NameAst) and: [names includes: fn id asString])
			or: [(fn isKindOf: AttributeAst)
				and: [names includes: fn attr asString]]
	]

]

{ #category : 'Grail-other' }
FunctionDefAst >> isBigmemtestWithoutDryRun [
	"True for ``@bigmemtest(..., dry_run=False)'' (or a sibling spelled that
	way).  CPython's bigmemtest runs a test at the small dry-run size only when
	the decorator allows a dry run; with dry_run=False and no ``-M'' memory
	limit -- a default run -- it raises SkipTest('not enough memory') instead,
	because the body cannot say anything useful about a small input
	(test_pickle's test_huge_* tests assert that a >4GiB value is REFUSED).
	The dry-run normalisation below would run those bodies at 5147 anyway, so
	ClassDefAst emits a skipping body for them instead."

	| names |
	decorator_list isNil ifTrue: [^ false].
	names := #('bigmemtest' 'bigaddrspacetest' 'precisionbigmemtest').
	^ decorator_list anySatisfy: [:deco | | fn |
		(deco isKindOf: CallAst) and: [
			fn := deco function.
			(((fn isKindOf: NameAst) and: [names includes: fn id asString])
				or: [(fn isKindOf: AttributeAst) and: [names includes: fn attr asString]])
			and: [deco keywords notNil and: [deco keywords anySatisfy: [:kw |
				kw arg asString = 'dry_run'
					and: [(kw value isKindOf: ConstantAst) and: [kw value value == false]]]]]]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> isClassDeclarativeDecorator: deco [
	"True if ``deco`` is a bare-name decorator that Grail handles at
	parse time by re-classing the FunctionDefAst (staticmethod /
	classmethod / property).  Those must NOT be re-applied as
	runtime decorator calls — the AST node is already a
	StaticFunctionDefAst / ClassFunctionDefAst, and the @property
	getter is paired with an auto-generated setter."

	| s |
	(deco isKindOf: Symbol) ifFalse: [^ false].
	s := deco asSymbol.
	^ s == #'staticmethod' or: [s == #'classmethod' or: [s == #'property']]

]

{ #category : 'Grail-other' }
FunctionDefAst >> isCpythonOnlyDecorated [
	"True if this def carries a ``@cpython_only'' (or ``@support.cpython_only'')
	decorator.  In CPython that marks a test of an implementation detail not
	required of other Python implementations; alternative implementations
	(PyPy, ...) skip such tests.  This decorator is excluded from class-body
	decorator application (applicableMethodDecorators) because the BODY is
	replaced instead, so without help
	the body RUNS and fails on behaviour Grail is not obliged to match (gc
	tracking, exact object identity of interned singletons, split-table dict
	internals, ...).  Recognising the decorator lets ClassDefRuntime emit a
	skipping body instead.

	Shapes recognised: bare ``@cpython_only'' (NameAst) and
	``@support.cpython_only'' / ``@test.support.cpython_only'' (AttributeAst)."
	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco | | fn |
		fn := (deco isKindOf: CallAst) ifTrue: [deco function] ifFalse: [deco].
		((fn isKindOf: NameAst) and: [fn id asString = 'cpython_only'])
			or: [(fn isKindOf: AttributeAst)
				and: [fn attr asString = 'cpython_only']]
	]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> isDeleterDecorated [
	"True when this def is a property DELETER (``@x.deleter def x(self)'').
	Such a def has the SAME unary signature as the property getter, so
	compiling it under the plain name ``x'' would OVERWRITE the getter; the
	ClassDefAst emit redirects it to a distinct ``___propDeleter_x'' selector
	that the delete path (object>>___pyAttrDelete___) invokes for ``del
	obj.x''.

	Over ANY x, a declared @property or not.  An @x.deleter over an assigned
	property -- ``x = property(doc='hello')'' -- is an ordinary decorator
	(___isForeignAccessorDecorator___:), but its def still shares the
	getter's unary selector; compiled under the plain name, it replaced the
	getter, so the property's fget ran the deleter's body (test_descr
	test_properties_plus).  The delete path runs the redirected selector
	unless a nearer class holds a value of its own under x
	(object >> ___nearerClassHolds___:before:)."

	decorator_list isNil ifTrue: [^ false].
	^ (decorator_list detect: [:deco |
		(deco isKindOf: AttributeAst)
			and: [(deco value isKindOf: NameAst)
			and: [deco attr asString = 'deleter']]] ifNone: [nil]) notNil

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> isGenerator [
	"True if this function''s body contains a ``yield`` (or
	``yield from``) expression — not counting yields inside
	*nested* defs, which belong to their own generator scope.

	MEMOISED, because the answer costs a full walk of the body subtree and
	is asked for repeatedly: nine call sites in this class's own codegen,
	plus TryAst consulting ``functionBeingCompiled isGenerator'' once per
	TRY STATEMENT.  A def was re-walked ten-odd times, and each visit built
	a fresh ``node class allInstVarNames'' Array to find its children --
	which put this walk on the stack for about half of all profiler samples
	taken over the SUnit suite.

	Safe to cache: the body is fully parsed before any of these callers run,
	and none of them rewrites it.  nil means not yet computed (the answer
	itself is a Boolean, so it is never ambiguous)."

	isGeneratorCache isNil ifTrue: [
		isGeneratorCache := self bodyContainsYieldExceptNestedDefs: body body].
	^ isGeneratorCache

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> isModuleLevelDef [
	"True if this def is a direct child of a module body (not nested inside
	another function or class). Parent chain: self → BlockAst → ModuleAst."

	parent ifNil: [^false].
	(parent isKindOf: BlockAst) ifFalse: [^false].
	parent parent ifNil: [^false].
	(parent parent isKindOf: ModuleAst) ifFalse: [^ false].
	"NOT a def a later top-level def of the same name replaces (#2166).  The
	module class has one method per name, and it is the LAST def's; an
	earlier one is built as a def in a module-level ``if'' is -- a closure
	stored in the slot when its statement runs (isModuleScopeNestedDefTarget)
	-- so code between the two sees the first, and ``@overload'' is handed
	its stub.  Only in a module class's compile, where the method exists."
	CallAst moduleClassBeingCompiled isNil ifTrue: [^ true].
	"NOT a ``def _'' either (#2854), which is built the same way for the same
	reason.  Its method's selector would be a numbered ``___unusedN___''
	(PythonParser >> underscoreDefName), but the name it binds is ``_''
	(NameAst class >> ___bindingKeyFor___:), shared with every other ``_''
	in the module, so no method can stand for it.  importlib's topLevelDefs
	leave it out to match."
	(NameAst ___isUnderscoreBinding___: name) ifTrue: [^ false].
	^ (self ___isEarlierModuleDefOfItsName___) not

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> isModuleScopeNestedDefTarget [
	"Phase A: true if this nested (non-isModuleLevelDef) def lands at
	module scope — the parser declared its name in module body
	variables, no enclosing function shadows it, and we're inside a
	module-body compile (not a user class body).  Drives whether the
	bare ``<name> := ...'' emit gets rewritten to a
	dynamicInstVarAt:put: store."

	| node |
	CallAst moduleClassBeingCompiled ifNil: [^ false].
	"``global f'' in the nearest enclosing scope forces the module route,
	ahead of BOTH guards below: it holds inside a class METHOD (where the
	receiver becomes the module singleton, not self), and it holds for a
	name the module body never mentions -- ``def f(): global g; def g()...''
	creates the module binding at call time, so g is not in
	moduleVariableNames.  Missing it emitted a bare assignment to a name
	the parser had (correctly) not declared, and the method failed to
	compile."
	(self ___nearestEnclosingScopeDeclaresGlobal___: self ___mangledName___ asSymbol)
		ifTrue: [^ true].
	CallAst classBeingCompiled ifNotNil: [^ false].
	CallAst moduleVariableNames ifNil: [^ false].
	(CallAst moduleVariableNames includes: self ___mangledName___ asSymbol) ifFalse: [^ false].
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [
				(self ___enclosingDefDeclares___: node named: self ___mangledName___ asSymbol)
					ifTrue: [^ false]
			].
		node := node parent.
	].
	^ true

]

{ #category : 'Grail-other' }
FunctionDefAst >> isOverloadStub [
	"True if this def is decorated with ``@typing.overload'' or bare
	``@overload''.  Those defs are type-checker stubs only — at
	runtime they're meant to be inert; CPython's typing.overload
	returns a stub that raises NotImplementedError if called.  Grail
	skips compiling them as real methods so the LAST def (the
	real implementation) is the only thing in the class method
	dict.

	Without this, Grail compiles each @overload-decorated stub to a
	fixed-arity method (``name'', ``name:'', ``name:_:''), and the
	last def — which usually has defaults and therefore compiles
	only to the varargs ``_name:kw:'' — fails to overwrite them.
	Symptom: ``headers.pop'' returns None because the unary ``pop''
	method is the stub body (``...; return None''), not the real
	dispatch entry that the unary form's defaults should hit.

	Recognises three shapes:
	  - bare ``@overload''                (NameAst id = 'overload')
	  - ``@typing.overload''              (AttributeAst attr 'overload')
	  - ``@t.overload'' (aliased typing)  (same shape)
	"

	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco |
		"A bare decorator NAME reaches here as a Symbol -- the parser's form for
		``@name'' (see ___wrapsPropertyAccessor___) -- not a NameAst, so bare
		``@overload'' (``from typing import overload'') was never recognised and
		only ``@typing.overload'' was.  pydantic spells it bare, and its
		GenerateSchema._get_args_resolving_forward_refs answered the stub's
		None (docs/Support_Pydantic.md, Phase 5)."
		((deco isKindOf: Symbol) and: [deco asString = 'overload'])
			or: [((deco isKindOf: NameAst) and: [deco id asString = 'overload'])
			or: [(deco isKindOf: AttributeAst)
				and: [deco attr asString = 'overload']]]
	]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> isPropertyAccessorDecorator: deco [
	"``@x.setter'' / ``@x.getter'' / ``@x.deleter'' -- an AttributeAst whose
	value is a plain name.  The decorated def IS the accessor and compiles to
	the property's paired selector; calling ``x.setter(...)'' at class-build
	time would be meaningless."

	| a |
	(deco isKindOf: AttributeAst) ifFalse: [^ false].
	(deco value isKindOf: NameAst) ifFalse: [^ false].
	a := deco attr asString.
	(a = 'setter' or: [a = 'getter' or: [a = 'deleter']]) ifFalse: [^ false].
	"And only under the property's own name.  ``@foo.setter def oof(self, v)''
	binds a SECOND property, oof, and leaves foo as it was (test_property
	test_property_name): an ordinary decorator call again."
	(self ___isNamed___: deco value id) ifFalse: [^ false].
	"Only over a property this class declared; over anything else it is an
	ordinary decorator call (___isForeignAccessorDecorator___:)."
	^ (self ___classBodyNamesAProperty___: deco value id asSymbol)

]

{ #category : 'Grail-other' }
FunctionDefAst >> isRequiresResourceDecorated [
	"True if this def carries a CPython ``@support.requires_resource(res)''
	(or bare ``@requires_resource(res)'') decorator.  That decorator skips
	the test unless the named resource is enabled via regrtest's ``-u''
	option, and answers the test unchanged when it is.  Grail has no ``-u'',
	and this decorator is excluded from the class-body decorator application
	(applicableMethodDecorators) whatever the resource: for a resource the
	run does not enable, ClassDefAst replaces the BODY with a skipping one
	(isSkippedForItsResource), and for one it does, the decorator would
	answer the method unchanged anyway.

	Shapes recognised: ``@requires_resource(...)'' (Call>Name) and
	``@support.requires_resource(...)'' (Call>Attribute)."
	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco | self isRequiresResourceDecorator: deco]

]

{ #category : 'Grail-other' }
FunctionDefAst >> isRequiresResourceDecorator: deco [
	"True if deco is ``@requires_resource(...)'' (Call>Name) or
	``@support.requires_resource(...)'' (Call>Attribute)."

	| fn |
	fn := (deco isKindOf: CallAst) ifTrue: [deco function] ifFalse: [deco].
	^ ((fn isKindOf: NameAst) and: [fn id asString = 'requires_resource'])
		or: [(fn isKindOf: AttributeAst)
			and: [fn attr asString = 'requires_resource']]

]

{ #category : 'Grail-other' }
FunctionDefAst >> isSetterDecorated [
	"True when this def is a property SETTER, ``@x.setter def x(self, v)'' -- or
	``@Base.x.setter'', which reads the property off another class.  Compiled
	under the plain name it would be ``x:'', the selector a call ``obj.x(v)''
	sends; ClassDefAst gives it ``___propSetter_x:'' instead
	(___isRedirectedAccessor___:).

	Over ANY object, a declared @property or not, as isDeleterDecorated: the
	class holds what the decorator answers, and the def is only its argument."

	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco |
		(deco isKindOf: AttributeAst) and: [deco attr asString = 'setter']]

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> isSimplePositionalArgs [
	"True if the function takes only simple positional args (no *args, **kwargs,
	defaults, or keyword-only args). These can use fixed-arity selectors."

	args vararg ifNotNil: [^false].
	args kwarg ifNotNil: [^false].
	args defaults isEmpty ifFalse: [^false].
	args kwonlyargs isEmpty ifFalse: [^false].
	args kw_defaults isEmpty ifFalse: [^false].
	^ true

]

{ #category : 'Grail-other' }
FunctionDefAst >> isSkippedForItsResource [
	"True if a ``@requires_resource(res)'' decorator of this def names a
	resource the run does not enable (requiresResourceName), so that
	ClassDefAst emits a skipping body for it, as CPython's run without
	``-u res'' skips it."

	^ self requiresResourceName notNil

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> isSmalltalkForwarder [
	"True when this def is decorated with grail's ``@smalltalk'' — bare
	``@smalltalk'', ``@smalltalk('selector')'', or either of the
	``@grail.smalltalk'' attribute forms.  Such a method has no Python
	body (``...''); Grail rewrites it at compile time into a forwarder
	that dispatches to a native env-0 Smalltalk method on the receiver.
	See generateSmalltalkForwarderSourceOn:."

	decorator_list isNil ifTrue: [^ false].
	^ decorator_list anySatisfy: [:deco | self decoratorRefersToSmalltalk: deco]

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> isSmalltalkReservedIdentifier: aString [
  ^ self class isSmalltalkReservedIdentifier: aString

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> moduleMethodArity [
	"Return the total positional parameter count (posonlyargs + args)."

	^ args posonlyargs size + args args size

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> moduleMethodSelector [
	"Return the Smalltalk selector for this function when compiled as a module method.
	Simple positional → fixed-arity (#name, #name:, #name:_:, etc.).
	Complex signatures → varargs (#_name:kw:)."

	self isSimplePositionalArgs ifTrue: [
		^ CallAst fastPathSelectorForAttr: name arity: self moduleMethodArity
	].
	^ CallAst varargsSelectorForName: name

]

{ #category : 'Grail-other' }
FunctionDefAst >> name [

	^name

]

{ #category : 'Grail-printing' }
FunctionDefAst >> name: newValue [
	name := newValue

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> namesReadInNestedClassesInSubtree [
	"The IdentitySet of names that appear inside a class statement anywhere
	beneath this def.

	A third twin of deletedNamesInSubtree and nonlocalDeclaredNamesInSubtree,
	for the same reason: a class statement stores a SETTER cell for every
	enclosing variable its methods use, not only the ones they assign (#2919),
	and that setter assigns this def's name -- so a parameter it names needs a
	writable temp, a Smalltalk method argument being read-only.

	OVER-APPROXIMATES, as its twins do: every name in the class counts,
	whatever scope it resolves to.  The cost is one needless temp copy; a miss
	is a module that will not compile.  Asked once per def while its source is
	generated."

	| names |
	names := IdentitySet new.
	self collectNestedClassNamesFrom: body into: names inClass: false.
	^ names

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> needsFixedArityForwarders [
	"""True for a def that compiles as VARARGS but accepts a bounded number of
	positional arguments, so it should ALSO get fixed-arity entry points.

	The MIRROR IMAGE of needsVarargsForwarder.  That one adds a ``_name:kw:''
	companion so a KEYWORD call site reaches a fixed-arity def; this one adds
	``name:'' / ``name:_:'' companions so a FIXED-ARITY call site reaches a def
	that compiled as varargs.

	Without it a subclass override cannot replace a fixed-arity base method.
	Base-class code calling ``self.m(x)'' emits ``m:''; an override written
	``def m(self, x, flag=False)'' compiles only to ``_m:kw:''; the send finds
	the BASE's ``m:'' and the override never runs -- silently, with no DNU.
	That is the shape stdlib subclassing takes whenever CPython grows a keyword
	(``colorize=False''), and it is recorded in section 9.35 of
	docs/Python_Traceback_Design.md.

	``*args'' USED TO BE EXCLUDED HERE, on the ground that its positional
	arity is unbounded so the forwarders could not be enumerated.  True, and
	beside the point: the set that MATTERS is not every arity the def accepts,
	it is every arity the SUPERCLASS already implements under that name -- and
	that set is both bounded and, at the emit site, already asked about.  Each
	forwarder is wrapped in ``___grailSuperImplements___:'' (ClassDefAst), so
	a candidate the base does not have is never compiled.

	The cost of the exclusion was the same silent failure the rest of this
	method describes, in the one shape most likely to hit a dunder:

	    class Sub(Mixin, Base):
	        def __exit__(self, *d): ...

	Base's ``__exit__:_:_:'' was found instead of Sub's, on a DIRECT call as
	well as through ``with'', so the override never ran.  That is how
	contextlib's ported ExitStack unwound nothing.

	ONE exclusion remains:

	  * ``__init__'' -- compilesAsVarargs forces it to the varargs form ON
	    PURPOSE (see there), and construction / super dispatch resolve it by
	    name.  Adding a fixed-arity entry point would reintroduce exactly the
	    positional-arity cap that routing through varargs exists to sidestep."""

	self compilesAsVarargs ifFalse: [^ false].
	name asSymbol == #'__init__' ifTrue: [^ false].
	^ self fixedArityForwarderArities notEmpty

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> needsVarargsForwarder [
	"True for a simple-positional def that should ALSO get a varargs
	``_name:kw:'' companion so keyword call sites bind.  A fixed-arity
	selector (``greet:_:'') encodes only arity, so a keyword call
	``greet(request, name='x')'' — which Django's URL dispatcher makes
	for every captured kwarg — routes to ``_greet:kw:'' and would DNU.
	Skip zero-parameter defs (nothing to bind by keyword) and defs
	that already compile as varargs."

	^ self isSimplePositionalArgs
		and: [self compilesAsVarargs not
		and: [self allParameterNames notEmpty]]

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> nodeContainsYieldExceptNestedDefs: node [
	"Recursive walk over a single AST node looking for yield without
	descending into nested defs/lambdas."

	node isNil ifTrue: [^false].
	(node isKindOf: YieldAst) ifTrue: [^true].
	(node isKindOf: YieldFromAst) ifTrue: [^true].
	"A nested def's or lambda's BODY is its own scope, but its default values
	and its decorators are evaluated HERE, when the def or lambda is created:
	``def f(): lambda x=(yield): 1'' makes f a generator.  Skipping the whole
	node left f an ordinary function whose yield then named an unbound
	___gen___, a Smalltalk CompileError rather than a generator
	(test_generators' coroutine doctest)."
	(node isKindOf: LambdaAst)
		ifTrue: [^ self argumentDefaultsContainYield: node args].
	(node isKindOf: FunctionDefAst) ifTrue: [
		^ (self bodyContainsYieldExceptNestedDefs: node decoratorList)
			or: [self argumentDefaultsContainYield: node args]].
	"Walk all instVars of this AST node; recurse into AbstractNode
	children and SequenceableCollection containers.  Skip the
	``parent`` back-pointer to avoid cycling up the tree."
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			| child |
			child := node instVarAt: i.
			(child isKindOf: AbstractNode) ifTrue: [
				(self nodeContainsYieldExceptNestedDefs: child) ifTrue: [^true]
			] ifFalse: [
				(child isKindOf: SequenceableCollection) ifTrue: [
					(self bodyContainsYieldExceptNestedDefs: child) ifTrue: [^true]
				]
			]
		]
	].
	^false

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> nonlocalDeclaredNamesInSubtree [
	"The IdentitySet of names declared ``nonlocal'' anywhere beneath this def.

	The ASSIGNMENT twin of deletedNamesInSubtree, and it exists for the same
	reason: a nested scope's write through such a declaration binds THIS def's
	name, so if that name is a parameter it needs a writable temp -- a
	Smalltalk method argument is read-only.  Only the ``del'' half was covered,
	so

	    def f(x):
	        def inner():
	            nonlocal x
	            x += 1

	compiled ``x := ...'' against the method argument and died with
	CompileError 1001, ``expected an assignable variable'', taking the whole
	module down.  A nested CLASS body declaring it does the same thing
	(test_scope's testNonLocalClass shape).

	OVER-APPROXIMATES deliberately, as its twin does: a nested def with its own
	unrelated local of the same name also counts.  The cost is one needless
	temp copy; a miss is a module that will not compile.

	MEMOISED, as deletedNamesInSubtree is.  The text asks it once per def
	while the def's source is generated, but the IR asks it once per name READ
	(___irSelfReboundName___, through ___rebindsParameterNamed___:), and the
	walk builds a fresh ``allInstVarNames'' Array per node: a doit defining a
	20-method class spent more than half its time here (plan P5.4).  Safe to
	cache for deletedNamesInSubtree's reason: the body is fully parsed before
	codegen runs and no caller rewrites it."

	nonlocalNamesCache isNil ifTrue: [
		nonlocalNamesCache := IdentitySet new.
		self collectNonlocalNamesFrom: body into: nonlocalNamesCache].
	^ nonlocalNamesCache

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> paramNeedsTemp: aName assigned: assignedNames instVars: instVarNames [
	"Return true if Python parameter aName needs to be a block-local
	temp rather than serving as the Smalltalk method argument
	directly.  Three cases force the temp:
	  - The body rebinds the parameter (Smalltalk method args are
	    read-only; Python parameters are rebindable).
	  - The parameter name collides with a Smalltalk pseudo-variable
	    (self / super / nil / true / false / thisContext).
	  - The parameter name matches an instVar of the enclosing class
	    (GemStone forbids method args from shadowing instVars; block
	    temps may, which is why the fallback works)."

	(assignedNames includes: aName asSymbol) ifTrue: [^ true].
	(self isSmalltalkReservedIdentifier: aName) ifTrue: [^ true].
	(instVarNames includes: aName asSymbol) ifTrue: [^ true].
	^ false

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> printArgCountChecksOn: aStream positionalName: posName kwargsName: kwName nPositional: nPos [
	"Emit the CPython arg-count guards for a varargs entry, raising the
	catchable TypeError instead of silently dropping the extras, in the
	order CPython raises them:

	  0. the keywords, in call order -- one naming a parameter already
	     bound positionally, or (unless **kwargs collects it) one matching
	     no parameter a keyword may bind (printKeywordChecksOn:...).
	  1. too-many-positional -- more positional args than accepted (skipped
	     when the def has *args to absorb the tail).

	Without these, ``f(a, b)'' called ``f(1, 2, 3)'' or ``f(1, 2, z=3)''
	quietly ignored the extras (test_operator's pow/attrgetter/itemgetter/
	methodcaller).  ``nPos'' is the count of accepted positional params at
	this site (self already stripped for instance methods).  Emitted right
	after the named-param unpacking.  Messages skip CPython's exact
	singular/plural + quoting since no caller inspects them.

	HISTORY: the unexpected-keyword guard first regressed Django's WSGI stack
	-- it exposed a latent bug where ``WeakMethod'' (not a `ref` subclass, so
	Django's dispatcher never dereferenced it) was invoked directly as a
	signal receiver with ``signal=/sender=/**named''.  Fixed at the source
	(WeakMethod.__call__ now derefs + forwards), after which the guard is
	regression-clean."

	"1. Too many positional args -- skipped when *args absorbs the tail.
	Match CPython's too_many_positional() wording exactly (a plain function
	is scored on it -- test_keywordonlyarg testTooManyPositionalErrorMessage):
	  * with positional defaults the accepted count is a RANGE,
	    ``from <required> to <nPos>'' (plural always);
	  * with none it is the single ``<nPos>'' (singular only when nPos = 1).
	``given'' and the was/were suffix are runtime (given = posName size); the
	suffix is ``was'' only for a lone extra arg (given = 1, i.e. nPos = 0).

	A METHOD COUNTS ITS RECEIVER, on both sides, as CPython's does: ``def
	m(self, a)'' called ``C().m(1, 2)'' takes 2 and was given 3.  ``nPos'' and
	posName arrive with self already stripped, so both numbers were one short
	(#1472); ___arityReceiverOffset___: puts it back, and is 0 for a module def
	or a @staticmethod, whose messages are unchanged."
	"0. The keywords, as CPython binds them: in call order, before it counts
	the positional arguments (initialize_locals).  The first one at fault
	decides the message -- a parameter already bound positionally (#1477),
	then, when the def collects no **kwargs, a name no parameter takes by
	keyword (preferring CPython's positional-only message when one of those
	was passed by keyword).  So ``f(1, 2, 3, c=4)'' for ``def f(a, b)'' names
	'c', not the positional count, and ``f(1, c=3, a=2)'' names 'c', not 'a'.
	Only when the call passed keywords; the check itself is one runtime send
	(TypeError class >> ___grailCheckKeywords___:pos:names:skip:accepted:posonly:name:,
	whose sibling ___grailCheckMultipleValues___:pos:kw:skip:name: says why it
	is not emitted inline)."
	self printKeywordChecksOn: aStream positionalName: posName kwargsName: kwName nPositional: nPos.
	args vararg isNil ifTrue: [ | defcount sig plural prefix off total given |
		off := self ___arityReceiverOffset___: nPos.
		total := nPos + off.
		given := off = 0
			ifTrue: ['(' , posName , ' @env0:size)']
			ifFalse: ['((' , posName , ' @env0:size) @env0:+ ' , off printString , ')'].
		defcount := (args defaults ifNil: [#()]) size.
		defcount > 0
			ifTrue: [
				sig := 'from ' , ((total - defcount) max: 0) printString , ' to ' , total printString.
				plural := 's']
			ifFalse: [
				sig := total printString.
				plural := total = 1 ifTrue: [''] ifFalse: ['s']].
		prefix := (self ___qualifiedNameFor___: name)
			, '() takes ' , sig , ' positional argument' , plural , ' but '.
		args kwonlyargs isEmpty
			ifTrue: [
				"No keyword-only section."
				aStream
					nextPutAll: '(('; nextPutAll: posName;
					nextPutAll: ' @env0:size) @env0:> '; print: nPos;
					nextPutAll: ') ifTrue: [TypeError ___signal___: (''';
					nextPutAll: prefix;
					nextPutAll: ''' @env0:, '; nextPutAll: given;
					nextPutAll: ' @env0:printString @env0:, ('; nextPutAll: given;
					nextPutAll: ' @env0:> 1 ifTrue: ['' were given''] ifFalse: ['' was given'']))].'; lf ]
			ifFalse: [
				"CPython's too_many_positional() grows a parenthetical when the
				call ALSO bound keyword-only parameters: ``takes 3 positional
				arguments but 6 positional arguments (and 2 keyword-only
				arguments) were given'' -- counts pluralized separately, the
				verb always ``were'' (test_positional_only_arg
				test_positional_only_and_kwonlyargs_invalid_calls regex-pins
				the whole sentence).  The count is runtime: keys of the kw
				dict that name a keyword-only parameter."
				aStream
					nextPutAll: '(('; nextPutAll: posName;
					nextPutAll: ' @env0:size) @env0:> '; print: nPos;
					nextPutAll: ') ifTrue: [ | ___kg___ | ___kg___ := 0.'; lf;
					nextPutAll: '  ('; nextPutAll: kwName;
					nextPutAll: ' @env0:isNil) ifFalse: [{ '.
				args kwonlyargs do: [:a |
					aStream nextPutAll: ''''; nextPutAll: a pythonName; nextPutAll: '''. '].
				aStream
					nextPutAll: '} @env0:do: [:___n___ | '; nextPutAll: kwName;
					nextPutAll: ' @env0:keysDo: [:___k___ | (___k___ @env0:asString) @env0:= ___n___ ifTrue: [___kg___ := ___kg___ @env0:+ 1]]]].'; lf;
					nextPutAll: '  ___kg___ @env0:> 0 ifTrue: [TypeError ___signal___: (''';
					nextPutAll: prefix;
					nextPutAll: ''' @env0:, '; nextPutAll: given;
					nextPutAll: ' @env0:printString @env0:, '' positional argument'' @env0:, (';
					nextPutAll: given;
					nextPutAll: ' @env0:> 1 ifTrue: [''s''] ifFalse: ['''']) @env0:, '' (and '' @env0:, ___kg___ @env0:printString @env0:, '' keyword-only argument'' @env0:, (___kg___ @env0:> 1 ifTrue: [''s''] ifFalse: ['''']) @env0:, '') were given'')].'; lf;
					nextPutAll: '  TypeError ___signal___: (''';
					nextPutAll: prefix;
					nextPutAll: ''' @env0:, '; nextPutAll: given;
					nextPutAll: ' @env0:printString @env0:, ('; nextPutAll: given;
					nextPutAll: ' @env0:> 1 ifTrue: ['' were given''] ifFalse: ['' was given'']))].'; lf ] ].

]

{ #category : 'Grail-other' }
FunctionDefAst >> printArgList: anArray on: aStream [


	aStream nextPutAll: '{ '.
	anArray do: [:arg |
		aStream
			nextPut: $#;
			nextPutAll: arg name;
			nextPutAll: '. ';
			yourself.
	].
	aStream nextPut: $}.

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> printBodyOn: aStream [
	"Emit the function body.

	Two shapes, picked by ``CallAst returnEmitMode'':

	  #direct   — body statements emit directly; ``return X'' inside
	              the body emits ``^ X.'' (Smalltalk non-local return
	              targets the surrounding real method).  No on:do:
	              wrapper is needed — the Smalltalk method's own
	              return semantics carry the value out.  Used for
	              top-level defs and class methods that aren't
	              generators.

	  default   — body wraps in ``[ ... ] on: PythonReturn do: [...]''
	              and ``return X'' raises PythonReturn.  Required for
	              block-form bodies (nested def closures) and
	              generator coroutines where ``^'' would target the
	              wrong frame.

	Body locals are hoisted into the enclosing function block by
	generateMethodSourceOn: / generateModuleMethodSourceOn:, so the
	body statements sit directly inside the block.  The trailing
	``None.'' is the implicit fall-through return value when no
	Python ``return'' fires."

	| mode useDirect useMethod lastIsReturn savedFunction savedScopeDepth |
	mode := CallAst returnEmitMode.
	useDirect := mode == #direct.
	useMethod := mode == #directMethod.
	"In any ``^''-based mode the body's final ``return X'' compiles to
	``^ X.'' — and GemStone requires ``^'' to be the last statement of
	its enclosing block.  When the body's last top-level statement IS
	a ReturnAst we therefore omit the trailing fall-through (it would
	be unreachable and the compiler would reject it).  Functions whose
	last statement isn't a return — most decorators, side-effecting
	routines — still get a fall-through (``None.'' inside the block in
	#direct mode, ``^ None.'' at method scope in #directMethod mode)
	so the implicit return matches Python's ``return None''."
	"Judge the REACHABLE statement list: unreachable code after a
	top-level `return` is dropped at emit (___reachableStatements___:),
	so `return 1` followed by dead statements still ends the emitted
	body with ^ and must suppress the fall-through."
	lastIsReturn := (useDirect or: [useMethod])
		and: [body body notEmpty
		and: [self ___stmtEndsWithInlineReturn___:
			(self ___reachableStatements___: body body) last]].

	self ___wrapsBody___ ifTrue: [
		aStream nextPutAll: self ___lazyWrapperClass___ , ' @env1:withBlock: [:___gen___ |'; lf.
	].
	(useDirect or: [useMethod]) ifFalse: [
		aStream nextPutAll: '['; lf.
	].
	"Expose this def as the current function scope while its body
	statements emit, so the locals() rewrite in CallAst sees the right
	variable set.  Save/restore (not set/nil) so a nested def's body
	hands the enclosing def back on exit."
	savedFunction := CallAst functionBeingCompiled.
	CallAst functionBeingCompiled: self.
	"Same window on the LEXICAL SCOPE STACK.  This is the path a class defined
	in a METHOD comes through, so it is what makes ``Outer.meth.<locals>.Inner''
	reachable at all -- the class is emitted here, inside the method source, with
	Outer's own frame still on the stack underneath."
	savedScopeDepth := CallAst ___pushScope___: self kind: #function name: name.
	[
		self ___wrapsBody___ ifTrue: [self ___printParameterCaptureOn___: aStream].
		(self ___reachableStatements___: body body) do: [:each |
			self ___emitCurPosBefore: each on: aStream.
			each printSmalltalkOn: aStream.
			aStream lf].
	] ensure: [
		CallAst functionBeingCompiled: savedFunction.
		CallAst ___restoreScopeDepth___: savedScopeDepth].
	lastIsReturn ifFalse: [
		useMethod
			ifTrue: [aStream nextPutAll: '^ None.'; lf]
			ifFalse: [aStream nextPutAll: 'None.'; lf].
	].
	(useDirect or: [useMethod]) ifFalse: [
		aStream nextPutAll: '] @env0:on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue]'.
	].
	"nested: false names the method form: this def compiles to a real
	Smalltalk method (class body or module top level)."
	self ___wrapsBody___ ifTrue: [
		self ___emitLazyWrapperTailOn___: aStream nested: false.
	].
	(useDirect or: [useMethod]) ifFalse: [
		aStream nextPutAll: '.'; lf.
	].

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printDecoratorCallOn: aStream line: aLine receiver: receiverBlock argument: argumentBlock [
	"printDecoratorCallWith:line:receiver:argument: as text on aStream, for the
	nested-def emits; receiverBlock and argumentBlock write onto aStream."

	self printDecoratorCallWith: (ClassBuildTextEmitter on: aStream) line: aLine
		receiver: receiverBlock argument: argumentBlock

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printDecoratorCallWith: e line: aLine receiver: receiverBlock argument: argumentBlock [
	"One decorator's application, at the decorator's OWN line (#1406): CPython
	evaluates ``@A'' at A's line and calls it there, so that is the line a
	traceback through it -- and sys._getframe(1).f_lineno inside it -- reports.
	The def line was reported instead.

	    (((___curPos___ := LA) @env0:-> (A)) @env0:value
	        @env1:___pyCallValue___: {
	        ((<inner chain>) @env0:-> (___curPos___ := LA)) @env0:key } kw: nil)

	TWO stores, for the two readers of a position.  A frame's LINE comes from
	a text scan -- the last ``___curPos___ := '' at or above the line its send
	is on -- so the call's keyword gets a line of its own directly under A's
	store, and the inner chain starts on the next line, where its own store
	is.  The running VALUE is what a catching frame reads, and the inner
	chain leaves it at the inner decorator's line, so it is put back after the
	inner chain answers and before A is called: an Association evaluates its
	key and then its value, which is the one way to order two expressions
	inside a Smalltalk expression."

	| store |
	store := [e paren: [e assign: '___curPos___' from: [e integer: aLine]]].
	e paren: [
		e sendOnNextLine: #'___pyCallValue___:kw:' env: 1
			to: [e send: #value env: 0 to: [e paren: [
				e send: #'->' env: 0 to: store with: {[e paren: receiverBlock]}]]]
			with: {
				[e braceArrayOnNextLine: {[
					e send: #key env: 0 to: [e paren: [
						e send: #'->' env: 0 to: [e paren: argumentBlock] with: {store}]]]}].
				[e nilLiteral]}]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printDecoratorChainOn: aStream decorators: decoList index: i [
	"Recursively emit the nested decorator-application expression
	A(B(...(f)...)) as ``(decoRecv ___pyCallValue___: { <inner> } kw: nil)''.
	index i is the 1-based position in decoList (1 = outermost decorator);
	at the base case (i past the end) emit the original function read as
	a BoundMethod from the module instance."

	| modName |
	i > decoList size ifTrue: [
		modName := CallAst moduleClassBeingCompiled name.
		aStream
			nextPutAll: '((';
			nextPutAll: CallAst ___moduleInstanceSource___;
			nextPutAll: ') @env1:___moduleAttrLoad___: #''';
			nextPutAll: name;
			nextPutAll: ''')'.
		^ self].
	^ self ___mapDecorator___: (self ___decoratorNodeFor___: decoList index: i) on: aStream do: [
		(self ___curPosStoreAvailable___ ifTrue: [self ___decoratorLineFor___: decoList index: i])
			ifNil: [
				aStream nextPutAll: '(('.
				self printDecoratorReceiverOn: aStream deco: (decoList at: i).
				aStream nextPutAll: ') @env1:___pyCallValue___: { '.
				self printDecoratorChainOn: aStream decorators: decoList index: i + 1.
				aStream nextPutAll: ' } kw: nil)']
			ifNotNil: [:___line |
				self printDecoratorCallOn: aStream line: ___line
					receiver: [self printDecoratorReceiverOn: aStream deco: (decoList at: i)]
					argument: [self printDecoratorChainOn: aStream decorators: decoList index: i + 1]]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printDecoratorReceiverOn: aStream deco: deco [
	"printDecoratorReceiverWith:deco: as text on aStream, for the nested-def
	emits, which are not written through a ClassBuildEmitter."

	self printDecoratorReceiverWith: (ClassBuildTextEmitter on: aStream) deco: deco

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printDecoratorReceiverWith: e deco: deco [
	"Emit the decorator expression as the receiver of a
	___pyCallValue___:kw: send.  A bare-Symbol module-scope
	decorator routes through ___moduleAttrLoad___ so the function
	lazy-wraps as a BoundMethod; an AttributeAst form
	(``module.deco_name'') falls through to its own emit."

	(self ___preEvaluatedDecoratorIndexOf___: deco) ifNotNil: [:i |
		^ e paren: [e send: #'at:' env: 0 to: [e var: '___grailPreDeco___'] with: {[e integer: i]}]].

	"In a class body that calls locals() or vars(), a bare name may be bound
	only through that mapping, so the class is asked first (#2323)."
	(self ___readsDecoratorThroughProbe___: deco) ifTrue: [
		^ self ___emitClassBodyDecoratorProbe___: deco with: e
			read: [self printDecoratorReceiverWith: e deco: deco]].
	(deco isKindOf: Symbol) ifTrue: [
		"A CLASS-BODY name used as the decorator itself -- ``@_deco'' naming a
		sibling def, or a callable assigned in the class body.  Checked BEFORE
		the module scope, because the class body's binding shadows a module
		global of the same name, exactly as it does in CPython.

		This path never reached NameAst, which is where the equivalent lookup
		for a name INSIDE a decorator expression lives: the parser records a
		bare decorator as a Symbol rather than a NameAst.  So the class-body
		name was emitted as a bare Smalltalk identifier, and that is not a
		swallowed NameError but a COMPILE error -- ``undefined symbol'' --
		which takes the whole module down rather than one decorator."
		(CallAst classBodyDecoratorScope notNil
			and: [CallAst classBodyDecoratorScope value includes: deco asSymbol])
			ifTrue: [
				^ e paren: [
					e send: #'___pyAttrLoad___:' env: 1 to: [e var: CallAst classBodyDecoratorScope key]
						with: {[e symbol: deco asString]}]].
		"The same for a def the class body builds as a VALUE (a def in a
		class-body ``if'', loop, ``try'' or ``with''), which no decorator scope
		covers: the name went to the module scope below, and was a NameError,
		or the module global it shadows (#2350)."
		(self ___readsDecoratorFromClassBody___: deco) ifTrue: [
			^ self ___emitClassBodyDecoratorRead___: deco with: e].
		(self ___decoratorNameIsModuleGlobal___: deco)
			ifTrue: [
				e paren: [
					e send: #'___moduleAttrLoad___:' env: 1
						to: [e paren: [
							CallAst ___emitModuleInstanceOn___: e]]
						with: {[e symbol: (NameAst ___bindingKeyFor___: deco) asString]}]
			]
			ifFalse: [self ___printDecoratorNameWith___: e name: deco].
		^ self
	].
	e parenthesizedNode: deco

]

{ #category : 'Grail-other' }
FunctionDefAst >> printDefaultsList: anArray on: aStream [


	aStream nextPutAll: '{ '.
	anArray do: [:arg |
		arg == None ifTrue: [
			aStream nextPutAll: 'None. '.
		] ifFalse: [
			arg printSmalltalkWithParenthesisOn: aStream.
			aStream
				nextPutAll: '. ';
				yourself.
		].
	].
	aStream nextPut: $}.

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> printKeywordChecksOn: aStream positionalName: posName kwargsName: kwName nPositional: nPos [
	"printArgCountChecksOn:'s keyword check, when the call passed keywords:
	``(kw isNil) ifFalse: [TypeError ___grailCheckKeywords___: kw pos: positional
	names: #('a' 'b') skip: 0 accepted: #('a' 'b') posonly: #() name: 'f']''.
	Nothing when the def has no parameter a keyword could find bound and
	collects the rest in **kwargs (___keywordCheckSpec___:)."

	| spec |
	spec := self ___keywordCheckSpec___: nPos.
	spec ifNil: [^ self].
	aStream
		nextPutAll: '('; nextPutAll: kwName;
		nextPutAll: ' @env0:isNil) ifFalse: [TypeError @env0:___grailCheckKeywords___: ';
		nextPutAll: kwName;
		nextPutAll: ' pos: '; nextPutAll: posName;
		nextPutAll: ' names: '; nextPutAll: (self ___stringsLiteral___: (spec at: 1));
		nextPutAll: ' skip: '; print: (spec at: 2);
		nextPutAll: ' accepted: ';
		nextPutAll: ((spec at: 3) ifNil: ['nil'] ifNotNil: [:a | self ___stringsLiteral___: a]);
		nextPutAll: ' posonly: '; nextPutAll: (self ___stringsLiteral___: (spec at: 4));
		nextPutAll: ' name: '; print: (self ___qualifiedNameFor___: name) asString;
		nextPutAll: '].'; lf

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printMarkingDecoratorsOn: e decorators: decoList className: aClassName siblingNames: siblingNames [
	"Run a PROPERTY ACCESSOR's marking decorators -- @abstractmethod and the
	like, which mark the function and hand the same one back -- for their
	effect, WITHOUT the class-attribute store printMethodDecoratorsOn: makes.

	That store put the marked accessor under the property's NAME, where it
	shadowed the property at every class read: ``C.foo'' for ``@property
	@abc.abstractmethod def foo'' answered a function, and a ``@foo.setter
	@abstractmethod'' def stored its SETTER there.  With no store the class
	read answers the property (UnboundMethod >> ___grailPropertyOrSelf___),
	built from the very handles marked here: the chain's base is this
	accessor's OWN selector -- ``___propSetter_name'' for a setter,
	``___propDeleter_name'' for a deleter (___decoratorBaseName___) -- so an
	abstract setter marks the property's fset, as
	CPython's property(fget, fset).__isabstractmethod__ requires.  (A
	metaclass's namespace gets the property from ClassDefAst's re-read after
	___grailOwnPropertyNames___ is compiled.)

	A decorator that raises propagates, as in CPython (issue #1369)."

	| saved |
	CallAst classBodyDecoratorScope: aClassName -> siblingNames.
	saved := CallAst inDecoratorEmit.
	CallAst inDecoratorEmit: true.
	e statement: [
		[self
			printMethodDecoratorChainOn: e
			decorators: decoList
			index: 1
			className: aClassName
			baseName: self ___decoratorBaseName___ asString]
				ensure: [
					CallAst classBodyDecoratorScope: nil.
					CallAst inDecoratorEmit: saved]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printMethodDecoratorChainOn: e decorators: decoList index: i className: aClassName [
	"The chain over the method compiled under this def's own name."

	^ self printMethodDecoratorChainOn: e decorators: decoList index: i
		className: aClassName baseName: name

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printMethodDecoratorChainOn: e decorators: decoList index: i className: aClassName baseName: baseName [
	"Nested decorator application A(B(...(the method)...)).  At the base case
	emit an UnboundMethod naming the COMPILED method -- what CPython hands a
	decorator, a plain function taking self first.

	Minted DIRECTLY rather than read back as ``Cls.m''.  The read is not
	idempotent: the rebinding this chain feeds stores onto the committed class,
	so a second execution of the class body would read the FIRST run's wrapper
	as its base and wrap the wrapper.  Flask's ``@setupmethod'' showed exactly
	that -- two nested setupmethod frames around one _add_url_rule, and the
	inner guard raising NotImplementedError.  Naming the compiled method
	directly makes re-execution replace the wrapper instead of stacking on it."

	i > decoList size ifTrue: [
		self ___innermostDeclarativeWrapper___ ifNotNil: [:wrapper |
			"The outer decorators receive the descriptor itself; see
			___innermostDeclarativeWrapper___.  It wraps the same handle the
			outermost-classmethod path uses: an UnboundMethod rooted at the
			metaclass, which PyClassMethod >> __get__ binds to ``cls''."
			^ e paren: [
				e send: #'__new__:' env: 1 to: [e var: wrapper] with: {[
					wrapper == #'PyClassMethod'
						ifTrue: [self ___emitUnboundMethodOf___: [e send: #class env: 0 to: [e var: aClassName]]
							selector: baseName on: e]
						ifFalse: [wrapper == #'PyStaticMethod'
							ifTrue: [self ___emitBoundMethodOf___: aClassName selector: baseName on: e]
							ifFalse: [self ___emitUnboundMethodOf___: [e var: aClassName]
								selector: baseName on: e]]]}]].
		"A @classmethod / @staticmethod def is compiled CLASS-side, so the
		UnboundMethod form -- which resolves instance-side -- names nothing and
		the decorator dies on the first call.  Hand those a BoundMethod on the
		class instead: calling it dispatches the class-side selector with the
		class as receiver, which is exactly ``cls'' for a classmethod and an
		ignored receiver for a staticmethod.  It is also the right descriptor
		distinction for a decorator to see -- CPython hands over a classmethod
		or staticmethod OBJECT here, neither of which binds an instance."
		(self ___decoratorBaseIsClassMethod___
			and: [self ___classMethodIsOutermost___])
			ifTrue: [
				"``@classmethod @deco def m(cls, ...)'' is classmethod(deco(m)):
				deco wraps the RAW function, which still takes ``cls'', and
				classmethod binds it afterwards.  Handing deco a BoundMethod on
				the class instead bound cls FIRST, so the wrapper never saw it --
				CPython passes (cls, x) where Grail passed (x).  An UnboundMethod
				rooted at the METAclass is the unbound form: called with
				(cls, ...) it performs the class-side selector on cls."
				self ___emitUnboundMethodOf___: [e send: #class env: 0 to: [e var: aClassName]]
					selector: baseName on: e]
			ifFalse: [self ___decoratorBaseIsClassSide___
			ifTrue: [
				"@staticmethod: the receiver is ignored, so a BoundMethod on the
				class is the right shape already."
				self ___emitBoundMethodOf___: aClassName selector: baseName on: e]
			ifFalse: [
				self ___emitUnboundMethodOf___: [e var: aClassName] selector: baseName on: e]].
		^ self].
	"At the decorator's own line (#1406) -- the class statement's was used."
	^ e mapDecorator: (self ___decoratorNodeFor___: decoList index: i) of: self do: [
		| inner |
		inner := [self
			printMethodDecoratorChainOn: e
			decorators: decoList
			index: i + 1
			className: aClassName
			baseName: baseName].
		(self ___curPosStoreAvailable___ ifTrue: [self ___decoratorLineFor___: decoList index: i])
			ifNil: [
				e paren: [
					e send: #'___pyCallValue___:kw:' env: 1
						to: [e paren: [self printDecoratorReceiverWith: e deco: (decoList at: i)]]
						with: {[e braceArray: {inner}]. [e nilLiteral]}]]
			ifNotNil: [:___line |
				self printDecoratorCallWith: e line: ___line
					receiver: [self printDecoratorReceiverWith: e deco: (decoList at: i)]
					argument: inner]]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printMethodDecoratorsOn: e decorators: decoList className: aClassName siblingNames: siblingNames [
	| ___savedDecoEmit___ |
	"Rebind a decorated class-body method: ``Cls.m = A(B(Cls.m))''.

	This is what CPython does, one step removed.  There, the decorator runs
	during class-body execution and the class dict never holds anything but
	the final wrapper.  Grail compiles the def to a real Smalltalk method
	first, so the earliest the decorator can run is once the class exists --
	hence a store over the compiled method rather than in place of it.  For
	that store to be visible the class-attribute lookup has to beat the
	compiled method on BOTH the class and the instance path; see
	object >> ___classChainAttrLookup___: and its caller.

	Emitted BEFORE the metaclass hook and class decorators, matching CPython's
	order: the class body -- decorated methods and all -- is complete before
	either of those sees the class.  It also has to precede
	___canonicalClassRegister___, which is what makes the store DEFINITIONAL
	rather than a runtime mutation, and the store goes straight to the
	committed per-class holder so it cannot be dropped by the warm-reuse
	overlay reset.

	The original method is read ONCE as the innermost base of the chain, so a
	chain threads correctly even when an inner decorator returns a fresh
	wrapper.

	A decorator that raises propagates out of the class statement, as in
	CPython.  It used to be applied inside ``on: AbstractException do:'',
	leaving the compiled method silently undecorated (issue #1369)."

	"A decorator may name a SIBLING def -- ``@t.register(int)''.  Announce the
	class-body namespace for the duration of the chain so NameAst resolves such
	a name off the class rather than the module; see
	CallAst >> classBodyDecoratorScope.  Cleared on the way out, including on
	an emit error, so it can never leak into an unrelated compile."
	CallAst classBodyDecoratorScope: aClassName -> siblingNames.
	"And claim inDecoratorEmit for the SAME duration -- the flag CLASS
	decorators already raise, and the exclusion
	NameAst >> ___readsThroughClassCell___ documents: this chain emits INLINE
	in whatever scope emits the classdef, where an enclosing method's temp IS
	reachable as a bare identifier.  Without the flag, a method decorator
	whose base was an enclosing-function local (``import types'' in the
	method, ``@types.coroutine'' on the class-body def) emitted the
	METHOD-BODY cell-read form instead -- ``self ___classCell___: ...'' --
	which was wrong twice over at this position: the cell store is emitted
	AFTER the decorator loop, and ``self'' here is the ENCLOSING receiver,
	not the class holding the cells.  The read raised, the application
	handler then in place swallowed it, and the decorator silently never
	applied (the probe matrix lives in docs/Issues.md; test_asyncgen's
	test_python_async_iterator_types_coroutine_anext was the sighting)."
	___savedDecoEmit___ := CallAst inDecoratorEmit.
	CallAst inDecoratorEmit: true.
	"A decorated @classmethod's chain now produces a PLAIN callable taking
	``cls'' (see printMethodDecoratorChainOn:), so re-apply the classmethod
	descriptor over the result -- classmethod(deco(m)), CPython's order.
	PyClassMethod already answers __get__, which the class-attribute read
	paths honour, so the class gets bound on every access shape.

	The same for an outermost @staticmethod: staticmethod(deco(f)).  Stored
	bare, the wrapper deco returned was an ordinary function in the class, and
	an instance bound itself to it -- ``self.f(1)'' under ``@staticmethod
	@lru_cache'' raised ``takes 1 positional argument but 2 were given''."
	e statement: [
		e send: #'___classHolderAttrStore___:put:' env: 1 to: [e var: aClassName] with: {
			[e symbol: self ___mangledName___].
			[| chain |
			chain := [[self
				printMethodDecoratorChainOn: e
				decorators: decoList
				index: 1
				className: aClassName
				baseName: self ___decoratorBaseName___]
					ensure: [
						CallAst classBodyDecoratorScope: nil.
						CallAst inDecoratorEmit: ___savedDecoEmit___]].
			(self ___decoratorBaseIsClassMethod___
				and: [self ___classMethodIsOutermost___])
				ifTrue: [e paren: [e send: #'__new__:' env: 1 to: [e var: 'PyClassMethod'] with: {chain}]]
				ifFalse: [self ___staticMethodIsOutermost___
					ifTrue: [e paren: [e send: #'__new__:' env: 1 to: [e var: 'PyStaticMethod'] with: {chain}]]
					ifFalse: [chain value]]]}].
	"The namespace a metaclass is handed must hold the DECORATED object; see
	object class >> ___grailNsRebind___:."
	e statement: [
		e send: #'___grailNsRebind___:' env: 1 to: [e var: aClassName] with: {[e string: self ___mangledName___ asString]}]

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> printMissingKeywordOnlyCheckOn: aStream kwargsName: kwName defaultsSource: defaultsSource names: names [
	"Emit the matching check for keyword-only parameters, before their binding
	loop -- so a call missing several is reported in one message, and after the
	positional check, which CPython lets outrank it.

	Unguarded, unlike the positional one: a keyword-only parameter is filled by
	NAME, so there is no count to compare that would prove them all present.
	Only defs that actually declare keyword-only parameters emit it at all.

	``defaultsSource'' is Smalltalk source for the def's __kwdefaults__ dict, or
	nil where the generator bakes each default in and the set is fixed at
	compile time; in that case ``names'' holds only the parameters that have no
	default."

	names isEmpty ifTrue: [^ self].
	aStream
		nextPutAll: 'TypeError ___checkMissingKeywordOnly___: '; nextPutAll: kwName;
		nextPutAll: ' defaults: '; nextPutAll: (defaultsSource ifNil: ['nil']);
		nextPutAll: ' names: '.
	self printNameLiteralArray: names on: aStream.
	aStream
		nextPutAll: ' qualifiedName: ''';
		nextPutAll: (self ___qualifiedNameFor___: name);
		nextPutAll: '''.'; lf

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> printMissingPositionalCheckOn: aStream paramNames: paramNames positionalName: posName kwargsName: kwName requiredCount: nRequired posonlyNames: posonlyNames [
	"Emit the ``every unfilled positional parameter, in one message'' check that
	has to run BEFORE the binding loop -- see ___checkMissingPositional___ for
	why it cannot be part of it.

	Guarded by a size comparison so the ordinary call pays a compare and no
	send: when the caller passed at least as many positional args as there are
	REQUIRED parameters, none of them can be unfilled.  That is the overwhelming
	majority of calls, and this check is emitted into every def in the corpus.

	``nRequired'' is the count of parameters with no default.  They are always
	the leading ones (Python rejects a bare parameter after a defaulted one), so
	the required set is paramNames' prefix and its parameter positions are
	1..nRequired -- which is what lets the runtime check compare against the
	positional count by index."

	| displayNames posonlyCount |
	nRequired <= 0 ifTrue: [^ self].
	"Report the PYTHON name.  paramNames may hold transport names (``_self'' for
	a parameter named ``self''), which is what the binding temps are called but
	not what the caller wrote."
	displayNames := (1 to: nRequired) collect: [:i |
		self ___pythonParamNameFor___: (paramNames at: i)].
	"Positional-only parameters are a prefix of the parameter list, so a count is
	enough for the runtime check -- but count only the CONSECUTIVE leading ones
	rather than trusting that, since the callers build paramNames differently."
	posonlyCount := 0.
	[posonlyCount < nRequired
		and: [posonlyNames includes: (paramNames at: posonlyCount + 1) asString]]
			whileTrue: [posonlyCount := posonlyCount + 1].
	aStream
		nextPutAll: '(('; nextPutAll: posName;
		nextPutAll: ' @env0:size) @env0:< '; print: nRequired;
		nextPutAll: ') ifTrue: [TypeError ___checkMissingPositional___: ';
		nextPutAll: posName; nextPutAll: ' kwargs: '; nextPutAll: kwName;
		nextPutAll: ' names: '.
	self printNameLiteralArray: displayNames on: aStream.
	aStream
		nextPutAll: ' posonly: '; print: posonlyCount;
		nextPutAll: ' qualifiedName: ''';
		nextPutAll: (self ___qualifiedNameFor___: name);
		nextPutAll: '''].'; lf

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printModuleDecoratorsOn: aStream decorators: decoList [
	"Apply module-level function decorators.  ``@A @B def f'' rebinds f
	to A(B(f)); the result is stored into f's dynamic-instVar slot so
	both attribute reads and bare calls pick it up (an absent slot would
	route a bare call to the fast self-send of the undecorated method), and
	through module >> ___storeDecoratedDef___:value:, so that another
	module's direct send ``mod f: x'' calls it too (#2870).
	The original function is read ONCE as a BoundMethod (the innermost
	base of the chain) via ___moduleAttrLoad___:, and the decorators
	nest around it — so a chain threads correctly even when an inner
	decorator returns a fresh wrapper rather than the original.

	A decorator that raises propagates, as in CPython: the module stops at
	that def.  It used to be applied inside ``on: AbstractException do:'',
	leaving the def silently undecorated -- added for werkzeug's
	``@LocalProxy'', which applies cleanly now -- and that hid real defects
	(issue #1369): a stub getfullargspec unregistered every Django template
	tag, and missing test.support decorators ran tests meant to be skipped."

	aStream
		lf;
		nextPutAll: 'self @env0:___storeDecoratedDef___: #''';
		nextPutAll: name;
		nextPutAll: ''' value: '.
	self printDecoratorChainOn: aStream decorators: decoList index: 1.
	aStream nextPutAll: '.'

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> printNameLiteralArray: names on: aStream [
	"``#( ''a'' ''b'' )'' -- a Smalltalk literal array of parameter names.  No
	escaping: these are Python identifiers by construction."

	aStream nextPutAll: '#( '.
	names do: [:each | aStream nextPut: $'; nextPutAll: each asString; nextPutAll: ''' '].
	aStream nextPut: $)

]

{ #category : 'Grail-other' }
FunctionDefAst >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		nextPutAll: name;
		nextPut: $);
		yourself.

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> printPositionalUnpackingOn: aStream paramNames: paramNames [
	"Module / class method form — uses the canonical ``positional``
	and ``kwargs`` parameter names that Grail's method headers bind."

	^ self
		printPositionalUnpackingOn: aStream
		paramNames: paramNames
		positionalName: 'positional'
		kwargsName: 'kwargs'

]

{ #category : 'Grail-Module Method Compilation' }
FunctionDefAst >> printPositionalUnpackingOn: aStream paramNames: paramNames positionalName: posName kwargsName: kwName [
	"Emit Smalltalk code that binds each named parameter, in priority order:
	  1. positional[i] when the call site passed at least i positional args
	  2. kwargs[#name] when kwargs is non-nil and contains the param name
	  3. the parameter's default expression (if it has one)
	  4. TypeError (missing required argument)

	`args defaults` holds the default ASTs right-aligned across the combined
	posonlyargs + args sequence (CPython semantics): the last N parameters
	have defaults, the earlier ones are required.

	``posName`` / ``kwName`` are the Smalltalk identifiers that hold the
	positional Array + keyword Dictionary at this codegen point.  The
	closure path passes underscored sentinels (``___positional___`` /
	``___kwargs___``) so a user parameter named ``positional`` or ``kwargs``
	doesn't collide with the dispatch temps."

	| numParams numDefaults firstWithDefault posonlyNames |
	numParams := paramNames size.
	numDefaults := args defaults size.
	firstWithDefault := numParams - numDefaults + 1.
	"A POSITIONAL-ONLY parameter (declared before ``/'') can never be bound by
	keyword: CPython routes such a keyword to **kwargs and leaves the parameter
	on its default.  Grail fell through to the kwargs lookup for EVERY parameter,
	so the keyword did both -- bound the parameter AND stayed in **kwargs, hence
	got applied twice.  ``collections.UserDict(dict=[('one', 1)])'' built
	{'one': 1, 'dict': [('one', 1)]} instead of {'dict': [('one', 1)]}
	(test_userdict test_init / test_update / test_all); that is exactly why
	upstream fences these parameters off -- any name is a legal dict key.

	Matched by NAME, not by index: the three callers build ``paramNames''
	differently (the module / class-method forms may drop the receiver and may
	pass names already transported), so a posonly PREFIX LENGTH would be wrong
	for some of them.  Both spellings are collected for the same reason.

	``asString'' on BOTH sides, as elsewhere in this class: paramNames carries
	SYMBOLS, and a Symbol/String comparison does not answer true in the
	direction ``includes:'' happens to test -- which silently made every
	parameter look keyword-bindable and left the class-body method form still
	double-applying after the module-level one was fixed."
	posonlyNames := OrderedCollection new.
	(args posonlyargs ifNil: [#()]) do: [:a |
		posonlyNames add: a name asString.
		posonlyNames add: (self transportParamName: a name) asString].
	"Arity + keyword guards BEFORE the per-parameter binding, not after it.
	The binding loop raises ``missing required argument'' as it goes, so
	whichever parameter it reaches first won the report -- and CPython decides
	the other way round, validating the CALL before complaining about what it
	could not fill.  ``def f(a, /, b)'' called ``f(a=1, b=2)'' has to say the
	positional-only parameter was passed by keyword; running the guards last
	said ``missing required argument: a'', which names the right parameter for
	entirely the wrong reason and hides what the caller actually did wrong."
	self printArgCountChecksOn: aStream
		positionalName: posName kwargsName: kwName nPositional: numParams.
	"...and the missing-parameter report likewise cannot be made from inside the
	binding loop, which sees one parameter at a time: CPython names EVERY
	unfilled parameter in one message.  Emitted as a pre-pass over the same
	inputs the loop is about to use."
	self printMissingPositionalCheckOn: aStream
		paramNames: paramNames
		positionalName: posName
		kwargsName: kwName
		requiredCount: firstWithDefault - 1
		posonlyNames: posonlyNames.
	1 to: numParams do: [:i |
		| pname pyName hasDefault isPosOnly |
		pname := paramNames at: i.
		"Some callers hand in TRANSPORT identifiers (``___nil___''), which are
		the Smalltalk spelling but not the keyword a caller writes."
		pyName := NameAst ___writtenSpellingOf___: (NameAst ___pythonNameForTransportIdentifier___: pname).
		hasDefault := i >= firstWithDefault.
		isPosOnly := posonlyNames includes: pname asString.
		"Open the positional gate.  The TARGET is the parameter's Smalltalk
		identifier (a pseudo-variable spelling travels as ___nil___); the kwargs
		lookup below keeps the Python name, which is the keyword."
		aStream
			nextPutAll: (NameAst ___transportIdentifierFor___: pname);
			nextPutAll: ' := ((';
			nextPutAll: posName;
			nextPutAll: ' @env0:size) @env0:>= ';
			print: i;
			nextPutAll: ') ifTrue: [';
			nextPutAll: posName;
			nextPutAll: ' @env0:at: ';
			print: i;
			nextPutAll: '] ifFalse: ['.
		"Kwargs fallback — only if kwargs may be non-nil at the call
		site (varargs methods accept both).  Lookup keys are Python
		``str''s (per CPython spec); CallAst's printKeywordsDictOn:
		builds the kwargs dict with String keys to match.

		SKIPPED entirely for a positional-only parameter, which is not
		keyword-bindable — see the posonlyNames comment above.  The gate is
		what opens the second bracket, so the close below matches on the same
		condition."
		isPosOnly ifFalse: [
			aStream
				nextPutAll: '(';
				nextPutAll: kwName;
				nextPutAll: ' @env0:isNil @env0:not and: [';
				nextPutAll: kwName;
				nextPutAll: ' @env0:includesKey: ''';
				nextPutAll: pyName;
				nextPutAll: ''']) ifTrue: [';
				nextPutAll: kwName;
				nextPutAll: ' @env0:at: ''';
				nextPutAll: pyName;
				nextPutAll: '''] ifFalse: ['].
		hasDefault ifTrue: [
			"Reference the pre-evaluated default temp captured by the
			enclosing block (closure form only — the closure path wraps
			in an outer block that binds ``___default_<pname>___`` at
			def-time).  The module/class-method generators have no such
			block, so they go through emitDefTimeDefaultFor:node:on:
			instead, which memoizes on the module or the defining class."
			(posName = '___positional___')
				ifTrue: [
					aStream nextPutAll: '___default_'; nextPutAll: pname; nextPutAll: '___'
				] ifFalse: [
					"Compiled into a METHOD (module-level function, or class-body
					method), whose body is neither the def's scope nor def time.
					emitDefTimeDefaultFor:node:on: picks the memo that fits -- and is
					the SAME method the keyword-only binding calls, which is the point:
					the two kinds of default now resolve names identically by
					construction rather than by two copies agreeing."
					self
						emitDefTimeDefaultFor: pname
						node: (args defaults at: i - firstWithDefault + 1)
						on: aStream
					]
		] ifFalse: [
			"Unreachable once the pre-pass above has run -- kept as the binding's
			own last word, and phrased identically so a call that somehow arrives
			here does not report the parameter in older wording."
			self printSingleMissingArgumentOn: aStream
				name: pyName kind: 'positional'
		].
		"One closing bracket per gate opened: the positional gate always, the
		kwargs gate only for a keyword-bindable parameter."
		aStream nextPutAll: (isPosOnly ifTrue: ['].'] ifFalse: [']].']); lf
	]

]

{ #category : 'Grail-code generation' }
FunctionDefAst >> printPropertyAccessorOn: e className: aClassName siblingNames: siblingNames baseName: baseName [
	"The callable this def contributes to a DECORATED property's
	``property(fget, fset, fdel)'': its decorator chain over the method
	compiled as baseName, or -- an accessor with no decorator of its own --
	that method alone, as an UnboundMethod.

	The same scope bookkeeping as printMethodDecoratorsOn:, for the same
	reasons: a decorator may name a sibling def, and the chain emits inline in
	the scope that emits the classdef."

	| savedDecoEmit |
	CallAst classBodyDecoratorScope: aClassName -> siblingNames.
	savedDecoEmit := CallAst inDecoratorEmit.
	CallAst inDecoratorEmit: true.
	[self
		printMethodDecoratorChainOn: e
		decorators: self applicableMethodDecorators
		index: 1
		className: aClassName
		baseName: baseName]
			ensure: [
				CallAst classBodyDecoratorScope: nil.
				CallAst inDecoratorEmit: savedDecoEmit]

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> printSingleMissingArgumentOn: aStream name: aName kind: kindString [
	"One parameter's missing-argument raise, in CPython's wording.  Used by the
	per-parameter binding fallbacks, which the pre-pass checks now reach first
	but which still have to compile to something."

	aStream nextPutAll: 'TypeError ___signalMissingArguments___: '.
	self printNameLiteralArray:
		(Array with: (kindString = 'positional'
			ifTrue: [self ___pythonParamNameFor___: aName]
			ifFalse: [NameAst ___writtenSpellingOf___: aName]))
		on: aStream.
	aStream
		nextPutAll: ' kind: '''; nextPutAll: kindString;
		nextPutAll: ''' qualifiedName: ''';
		nextPutAll: (self ___qualifiedNameFor___: name);
		nextPutAll: ''''

]

{ #category : 'Grail-Class Body' }
FunctionDefAst >> printSmalltalkClassBodyRuntimeDefOn: aStream [
	"Emit a ``def'' that a class-body try/for/while/with binds:

		[ | f | f := <function value>.
		  Cls ___classBodyDefinitionalStore___: #'f' put: f. ] value.

	It cannot be compiled as a Smalltalk METHOD the way an unconditional
	class-body def is -- whether it exists at all is a runtime fact, and the
	same selector may be bound by more than one branch of the statement.  A
	plain function stored as a class attribute binds the receiver on an
	instance read and comes back raw on a class read, which is what CPython
	does with a function in a class namespace.

	@staticmethod / @classmethod reach here re-classed by the parser rather
	than carrying a runtime decorator.  The decorator chain applies them at
	their own place (#2987), so the store wraps only for an implicit
	descriptor: ___classBodyValueStoreWrapper___."

	| clsName wrapper savedRuntimeClass savedValueDefNode |
	clsName := CallAst classBodyRuntimeClass.
	wrapper := self ___classBodyValueStoreWrapper___.
	aStream nextPutAll: '[ | '; nextPutAll: self ___mangledName___; nextPutAll: ' |'; lf.
	savedRuntimeClass := CallAst classBodyRuntimeClass.
	savedValueDefNode := CallAst classBodyValueDefNode.
	CallAst classBodyRuntimeClass: nil.
	CallAst classBodyValueDefNode: self.
	[self printSmalltalkOn: aStream] ensure: [
		CallAst classBodyRuntimeClass: savedRuntimeClass.
		CallAst classBodyValueDefNode: savedValueDefNode].
	aStream lf;
		nextPutAll: clsName;
		nextPutAll: ' @env1:___classBodyDefinitionalStore___: #''';
		nextPutAll: self ___mangledName___;
		nextPutAll: ''' put: '.
	wrapper
		ifNil: [aStream nextPutAll: self ___mangledName___]
		ifNotNil: [aStream nextPutAll: '('; nextPutAll: wrapper;
			nextPutAll: ' value: { '; nextPutAll: self ___mangledName___; nextPutAll: ' } value: nil)'].
	aStream nextPutAll: '. ] @env0:value.'; lf

]

{ #category : 'Grail-other' }
FunctionDefAst >> printSmalltalkOn: aStream [
	"When compiling a user module, top-level defs are compiled as
	real methods separately. In the initialize stream, emit a BoundMethod
	assignment so the instVar holds a callable reference for first-class use
	(e.g. `f = add; f(1, 2)`). Nested defs still use the block form."

	| fixedCount paramNames savedReturnMode savedFunction savedScopeDepth moduleDecorators
	  poCount regCount kwoCount hasKwonly hasPosDefaults needsOuterBlock |
	"A ``def'' inside a class-body try/for/while/with.  The value form below
	emits ``<name> := ...'', which needs a declared temp AND a home on the
	class -- neither exists in ClassDefAst's class-build code, so without this
	the def is an undefined symbol and the whole class fails to compile.
	Same shape as emitClassBodyIfDef: (a def in a class-body ``if''): give the
	emit its ``<name> :='' target as a block temp, then store the result as a
	class attribute.  The flag is cleared inside, so the def's own body treats
	its bare names as the locals they are -- and so this branch does not
	re-enter on the recursive call."
	self ___inClassBodyRuntimeScope___ ifTrue: [
		^ self printSmalltalkClassBodyRuntimeDefOn: aStream].
	(CallAst moduleClassBeingCompiled notNil and: [self isModuleLevelDef]) ifTrue: [
		"Top-level def: the real env-1 method has already been
		compiled on the module class (by importlib's topLevelDefs
		pass).  Without decorators, emit nothing — the CallAst bare-
		call dispatcher probes the dynamic instVar at call time, and
		an absent slot routes to the fast self-send path.

		Decorators ARE applied at module-body time: ``@A @B def f''
		rebinds f to A(B(f)).  The original function is read as a
		BoundMethod via ``___moduleAttrLoad___:'', each decorator is
		called on the previous result via ``___pyCallValue___:kw:'', and
		the final value is stored in f's dynamic-instVar slot.  Bare
		calls ``f(...)'' probe that slot first (an absent slot routes to
		the fast self-send of the real method), so a decorator that
		returns a wrapper takes effect, while one that merely mutates and
		returns the original (jinja2's ``@pass_environment'' family) still
		resolves to the same BoundMethod with its tag attached.  The
		parse-time class-declarative decorators (staticmethod /
		classmethod / property) are excluded — the parser already handled
		them by re-classing this node."
		"A DECORATED one evaluates its decorator expressions first, as CPython
		does, and runs the rest of the statement inside the wrapper that holds
		them (___printWithPreEvaluatedDecoratorsOn___:, which emits this branch
		again).  The rest clears the slot before the chain reads the base
		through it, so a decorator evaluated afterwards read the NEW function
		under the def's name -- ``@k.wrap def k'' found no ``wrap'' (#2943), and
		a decorator factory that calls the previous ``k'' called the new one --
		and the defaults ran before the decorators (#2933)."
		(self applicableModuleDecorators notEmpty
			and: [(CallAst ___compileContext___ at: #'grailPreDecoratedDef' otherwise: nil) ~~ self])
				ifTrue: [^ self ___printWithPreEvaluatedDecoratorsOn___: aStream].
		"Record this top-level function's PEP 649 ``__annotate__'' on the
		module instance, keyed by the plain Python name.  ``self'' here is
		the module instance (the module body compiles to a method on the
		module class); BoundMethod >> __annotations__ calls it back.
		Emitted before any decorator application so the annotations are
		available regardless of decoration."
		self hasAnnotations ifTrue: [
			aStream
				lf;
				nextPutAll: 'self @env0:___setFunctionAnnotations___: ''';
				nextPutAll: name;
				nextPutAll: ''' annotate: '.
			self emitAnnotateBlockOn: aStream.
			aStream nextPutAll: '.'].
		"Same for the inspect.signature parameter spec -- a module-level def
		compiles to a method, so it cannot carry the def-time cascade."
		self hasSignatureSpec ifTrue: [
			aStream
				lf;
				nextPutAll: 'self @env0:___setFunctionSignature___: ''';
				nextPutAll: name;
				nextPutAll: ''' spec: '.
			self emitSignatureSpecOn: aStream.
			aStream nextPutAll: '.'].
		"...and its default VALUES, for __defaults__ / __kwdefaults__ and the
		signature -- see ___emitModuleDefaultsBlockOn___:."
		self ___emitModuleDefaultsBlockOn___: aStream.
		"Clear a slot an earlier statement stored, for a decorated def as well:
		its chain reads the base through the slot, so the real
		``@pass_context def sync_do_map'' after two @overload stubs wrapped the
		previous stub's _overload_dummy instead of its own method (jinja2's
		|map filter).

		A DECORATED def clears it whatever stored it, because the PREVIOUS body
		can have: a module rebuilt into its committed instance (a source edit or
		an install: docs/Persistent_Modules_and_Classes.md D2, D7) still holds
		that body's decorated value there, and the chain then wrapped the old
		wrapper, whose closure held the previous body's function and globals --
		typing's ``@_tp_cache'' looked its function up in a ``_caches'' the new
		body had replaced, and every generic subscript raised KeyError.  An
		undecorated def keeps the narrower rule: clearing for every one was
		tried and reverted (___rebindsAnEarlierModuleBinding___)."
		(self applicableModuleDecorators notEmpty or: [self ___rebindsAnEarlierModuleBinding___])
			ifTrue: [
				aStream
					lf;
					nextPutAll: 'self @env0:removeDynamicInstVar: #''';
					nextPutAll: name;
					nextPutAll: '''.']
			ifFalse: [
				"Otherwise the statement BINDS the name (#2166): the body's first
				act marked it unbound (ModuleAst >> ___emitUnboundDefMarksOn___:),
				and this removes that marker and nothing else
				(module >> ___bindModuleDef___:).  The clear above removes it too."
				aStream
					lf;
					nextPutAll: 'self @env0:___bindModuleDef___: #''';
					nextPutAll: name;
					nextPutAll: '''.'].
		moduleDecorators := self applicableModuleDecorators.
		moduleDecorators isEmpty ifTrue: [^self].
		self printModuleDecoratorsOn: aStream decorators: moduleDecorators.
		^self
	].

	"A decorator that READS THIS DEF'S OWN NAME -- ``@alias.setter'' after
	``@property def alias'' -- must be evaluated before the def rebinds the
	name.  See ___printWithPreEvaluatedDecoratorsOn___:."
	self ___needsPreEvaluatedDecorators___ ifTrue: [
		^ self ___printWithPreEvaluatedDecoratorsOn___: aStream].
	"``nonlocal f; def f(): ...'' in a method of a function-local class: the
	function's f, through the class's setter cell (#2332).  See
	___printClassCellBoundDefOn___:."
	self ___bindsThroughClassCell___ ifTrue: [
		^ self ___printClassCellBoundDefOn___: aStream].
	"Block params are renamed to underscored sentinels so a user
	parameter named ``positional`` or ``kwargs`` (Jinja2's
	``optimizeconst`` wraps ``def new_func(self, node, frame,
	**kwargs):``) doesn't collide with the dispatch temps —
	Smalltalk rejects a block where the same name appears as both
	a parameter and a declared temp.  The dispatch code below
	(printPositionalUnpackingOn: + the *vararg / **kwarg bindings)
	is rerouted to the sentinel names to match.

	Defaults are pre-evaluated in the OUTER scope (wrapped in a
	zero-arg outer block invoked immediately with ``value``) so a
	default expression that references its own parameter name —
	jinja2's ``def root(context, missing=missing):`` — sees the
	enclosing module binding rather than the (nil) inner temp.
	Python's semantics evaluate defaults at def-time in the
	enclosing scope; matching that here is the only way ``X=X``
	default-capture works without raising UnboundLocalError."
	"Phase A: nested-def assignment target (inside an `if`/`for`/etc.
	at module scope) needs to route through dynamicInstVarAt:put: when
	the parser declared the name in module body variables.  Without
	this, the bare ``<name> := ...'' wouldn't compile (no Smalltalk
	temp / instVar slot).  Function-local nested defs keep the bare
	assignment because the surrounding function declares the name as
	a block temp."
	(self isModuleScopeNestedDefTarget) ifTrue: [
		aStream
			nextPutAll: self ___moduleStoreReceiverExpr___;
			nextPutAll: ' @env0:dynamicInstVarAt: #''';
			nextPutAll: (NameAst ___bindingKeyFor___: self ___mangledName___);
			nextPutAll: ''' put: ('
	] ifFalse: [
		aStream
			nextPutAll: self ___mangledName___;
			nextPutAll: ' := '
	].
	"A def-time outer wrapper block (run immediately via ``] value'') is needed
	when there are positional defaults (evaluated once, in the enclosing scope)
	OR keyword-only parameters (whose mutable ___kwdefaults___ cell must also be
	built once at def-time and captured by the inner block)."
	hasPosDefaults := args notNil and: [args defaults notNil and: [args defaults notEmpty]].
	hasKwonly := args notNil and: [args kwonlyargs notNil and: [args kwonlyargs notEmpty]].
	needsOuterBlock := hasPosDefaults or: [hasKwonly].
	"Open the paren that ``) @env0:shallowCopy'' (or, for a keyword-only def, the
	wrapper's own ``] value)'') closes once the block is built -- see the comment
	there for why the def's value must be a copy."
	aStream nextPut: $(.
	"Emit a def-time default-capture outer block when there are defaults or
	keyword-only params.  The outer block runs immediately (``] value``) and
	returns the inner function block; defaults that reference the enclosing
	scope (jinja2's ``missing=missing``) resolve there at def-time instead of
	failing in the inner block where the same name is the local being bound."
	needsOuterBlock ifTrue: [
		| numDefaults firstWithDefault positionals |
		"``defaults'' covers the POSITIONAL-ONLY params and the regular ones
		together -- CPython's arguments node applies it to
		``posonlyargs , args'' as one sequence -- so the name each default
		belongs to has to be looked up in that combined list.  Indexing
		``args args'' alone made the arithmetic go off the front of it for any
		def whose defaults reach back into the posonly section: ``def f(a=1, /,
		b=2)'' has 2 defaults over 1 regular arg, so firstWithDefault was 0 and
		codegen died with a raw OffsetError (2003 objErrBadOffsetIncomplete,
		max:1 actual:0) -- an uncatchable Smalltalk error during compilation, so
		the whole module failed to import rather than one def failing.  That is
		both of test_call's and test_positional_only_arg's IMPORTERRORs."
		positionals := (args posonlyargs ifNil: [#()]) , (args args ifNil: [#()]).
		numDefaults := hasPosDefaults ifTrue: [args defaults size] ifFalse: [0].
		firstWithDefault := positionals size - numDefaults + 1.
		aStream nextPut: $[; lf; nextPutAll: '| '.
		1 to: numDefaults do: [:i |
			aStream
				nextPutAll: '___default_';
				nextPutAll: (self transportParamName: (positionals at: firstWithDefault + i - 1) name);
				nextPutAll: '___ '].
		hasKwonly ifTrue: [aStream nextPutAll: '___kwdefaults___ '].
		aStream nextPutAll: '|'; lf.
		1 to: numDefaults do: [:i |
			| pname |
			"THE TRANSPORT NAME, not the Python one.  printPositionalUnpackingOn:
			is handed transported names and spells the read as
			``___default_<transported>___'', so declaring the temp under the
			Python name left the two disagreeing -- invisibly, because the two
			are the SAME string for every name that is not a Smalltalk reserved
			word.  ``def handler(x, self=self)'' declared ___default_self___ and
			read ___default__self___, and the whole method then failed to
			compile."
			pname := self transportParamName: (positionals at: firstWithDefault + i - 1) name.
			aStream nextPutAll: '___default_'; nextPutAll: pname; nextPutAll: '___ := '.
			(args defaults at: i) printSmalltalkOn: aStream.
			aStream nextPut: $.; lf].
		hasKwonly ifTrue: [self emitKwDefaultsCellInitOn: aStream].
	].
	"For a keyword-only def, the inner block gets its OWN paren so shallowCopy +
	the ___kwdefaults___ stamp apply to it INSIDE the wrapper (where the cell is
	in scope); other defs let the outer paren above serve."
	hasKwonly ifTrue: [aStream nextPut: $(].
	aStream
		nextPutAll: '[:___positional___ :___kwargs___ |';
		lf;
		increaseIndent.
	"Collect every name we need as a block temp: fixed positionals,
	*vararg, **kwarg, AND every variable declared in the body.  The
	body's BlockAst now includes parameter names (added by
	PythonParser>>parseFunctionDefWithDecorators), so we must declare
	all locals here in a single `| ... |` pane and emit the body's
	statements without re-declaring temps.

	Reserved-name params (``self'', ``super'', ``nil'', ``true'',
	``false'', ``thisContext'') are transported as ``_<name>'' — the
	Smalltalk pseudo-variables can't be declared as temps or used as
	assignment targets.  Body references to the Python name resolve
	to the transport identifier via NameAst's reserved-param rename."
	"Combined positional sequence: posonlyargs come before args (the
	regular positional params).  Both feed the same ___positional___
	unpacking below — Python's ``/'' is a parse-time marker, not a
	runtime dispatch boundary."
	fixedCount := args posonlyargs size + args args size.
	paramNames := OrderedCollection new.
	args posonlyargs do: [:arg | paramNames add: (self transportParamName: arg name)].
	args args do: [:arg | paramNames add: (self transportParamName: arg name)].
	args vararg ifNotNil: [paramNames add: (self transportParamName: args vararg name)].
	args kwarg ifNotNil: [paramNames add: (self transportParamName: args kwarg name)].
	"Merge bodyVars while preserving uniqueness.  Reserved-name body
	locals (``self = cls(**initkwargs)'' in django's View.as_view
	inner function) are declared via their ``_<name>'' transport —
	NameAst's reserved-name rename points every read and write at
	that temp; the pseudo-variable itself can't be declared."
	body sortedVariables do: [:n |
		((paramNames includes: n)
			or: [paramNames includes: (self transportParamName: n)])
			ifFalse: [paramNames add: (self transportParamName: n)].
	].
	"Traceback: every function carries a ___curPos___ temp holding its current
	execution position (set by ___emitCurPosBefore: before each statement)."
	paramNames add: '___curPos___'.
	paramNames isEmpty ifFalse: [
		aStream nextPutAll: '| '.
		paramNames do: [:n | aStream nextPutAll: n; space].
		aStream nextPut: $|; lf.
	].
	"Bind fixed positionals (with default fallback) — closure path
	uses the underscored sentinels declared as block params.  Pass
	transported param names so reserved-name params resolve to the
	``_<name>'' temp the body actually references."
	self
		printPositionalUnpackingOn: aStream
		paramNames: ((args posonlyargs, args args)
			collect: [:a | self transportParamName: a name])
		positionalName: '___positional___'
		kwargsName: '___kwargs___'.
	"Bind *vararg to the tail of positional, wrapped as a tuple. When
	the call passed exactly the fixed args, the tail is empty."
	args vararg ifNotNil: [
		aStream
			nextPutAll: (self transportParamName: args vararg name);
			nextPutAll: ' := ___tuple___ perform: #withAll: env: 0 withArguments: { ___positional___ @env0:copyFrom: ';
			print: fixedCount + 1;
			nextPutAll: ' to: ___positional___ @env0:size }.';
			lf.
	].
	"Bind **kwarg to the keyword dict (or an empty dict if nil was passed).
	When the def also has keyword-only or regular named params, COPY first and
	drop those names so they bind to their own parameters, not into **kwargs
	(mirrors the module-method path); with neither, the plain alias is kept
	unchanged.

	The regular named params used to be missing here, although the method path
	has dropped them since twilio: a NESTED ``def f(tag=None, **kw)'' called as
	``f(tag=1)'' bound tag AND left it in kw.  A class-body def under ``if'' is
	emitted in this closure form too, so ``__init_subclass__(cls, tag=None,
	**kw)'' there passed tag on to ``super().__init_subclass__(**kw)''.
	Positional-only names stay, as on the method path: a keyword spelled like
	one legitimately lands in **kwargs."
	args kwarg ifNotNil: [
		(hasKwonly or: [args args notEmpty])
			ifTrue: [
				aStream
					nextPutAll: (self transportParamName: args kwarg name);
					nextPutAll: ' := (___kwargs___ ifNil: [(PyDict perform: #new env: 0)]) @env0:copy.';
					lf.
				((args kwonlyargs ifNil: [#()]) , args args) do: [:each |
					aStream
						nextPutAll: (self transportParamName: args kwarg name);
						nextPutAll: ' @env0:removeKey: '''; nextPutAll: each pythonName;
						nextPutAll: ''' ifAbsent: []. '; lf]]
			ifFalse: [
				aStream
					nextPutAll: (self transportParamName: args kwarg name);
					nextPutAll: ' := ___kwargs___ ifNil: [(PyDict perform: #new env: 0)].';
					lf].
	].
	"Bind keyword-only params (previously left UNBOUND in the closure form --
	a nested ``def f(*, k): ...'' raised UnboundLocalError on any use of k)."
	hasKwonly ifTrue: [self emitKeywordOnlyBindingOn: aStream].
	"Generator functions wrap the entire body in ``PythonGenerator
	@env1:withBlock: [:___gen___ | ... ]`` so a call returns a lazy
	generator instead of running the body to completion.  Matches
	the module-method path's ``printBodyOn:``; without this, a
	closure-form ``def gen(): yield x`` would emit ``___gen___
	___yield___:`` references with no surrounding declaration —
	compile error ``undefined symbol ___gen___``.  Eval and exec
	paths both flow through this closure form."
	self ___wrapsBody___ ifTrue: [
		aStream nextPutAll: self ___lazyWrapperClass___ , ' @env1:withBlock: [:___gen___ |'; lf.
	].
	aStream
		nextPutAll: '[';
		lf;
		increaseIndent.
	aStream
		nextPutAll: '[';
		lf;
		increaseIndent.
	"Iterate body statements directly so BlockAst doesn't re-declare temps
	(parameters are now in body.variables via the parser change, and the
	outer `| ... |` above already declares them).

	Force #exception return-emit mode here: this body is a Smalltalk
	*block*, not a method.  A ``^'' inside would do a non-local return
	out of the enclosing Smalltalk method (the wrong frame from
	Python's standpoint — Python's ``return'' should only exit this
	nested function, not its containing scope).  The surrounding
	``[...] on: PythonReturn do: [...]'' handler catches PythonReturn
	and yields the value as the block's result, which is what the
	caller of the nested function sees."
	savedReturnMode := CallAst returnEmitMode.
	savedFunction := CallAst functionBeingCompiled.
	"...and onto the LEXICAL SCOPE STACK, beside functionBeingCompiled and for
	the same window: a def or class written inside this body reads its own
	__qualname__ off the stack, and the single slot cannot spell a chain."
	savedScopeDepth := CallAst ___pushScope___: self kind: #function name: name.
	[
		CallAst returnEmitMode: #exception.
		"Expose this def as the current function scope for the body
		emit — the locals() rewrite reads it (same save/restore as
		printBodyOn:, which this closure path bypasses)."
		CallAst functionBeingCompiled: self.
		self ___wrapsBody___ ifTrue: [self ___printParameterCaptureOn___: aStream].
		(self ___reachableStatements___: body body) do: [:stmt |
			self ___emitCurPosBefore: stmt on: aStream.
			stmt printSmalltalkOn: aStream.
			aStream lf].
	] ensure: [
		CallAst returnEmitMode: savedReturnMode.
		CallAst functionBeingCompiled: savedFunction.
		CallAst ___restoreScopeDepth___: savedScopeDepth].
	aStream
		decreaseIndent;
		nextPutAll: '] @env0:value.';
		lf.
	"Implicit fall-off return value is Python ``None``. Explicit ``return``
	signals PythonReturn (caught by the outer handler) and bypasses this."
	aStream nextPutAll: 'None.'; lf.
	aStream
		decreaseIndent;
		nextPutAll: '] @env0:on: PythonReturn do: [:___ex___ | ___ex___ @env0:returnValue]';
		lf.
	"nested: true names the closure form, whose def-time ___pyCode___:
	cascade a few lines below stamps the def's own __code__."
	self ___wrapsBody___ ifTrue: [
		self ___emitLazyWrapperTailOn___: aStream nested: true.
	].
	aStream nextPutAll: '.'; lf.
	aStream decreaseIndent; nextPutAll: ']'.
	"Close the default-pre-eval outer block if any.  When defaults exist,
	``name := [ ___default_X___ := X. [inner] ] value`` — the outer block
	evaluates immediately to capture defaults at def-time, returning the inner
	block as the actual callable.  With no defaults (and no keyword-only params)
	the outer wrapper is the inner block directly.

	A keyword-only def closes DIFFERENTLY: its inner block got its own paren, so
	close it here, shallowCopy it, and stamp the ___kwdefaults___ cell -- all
	still INSIDE the wrapper, the only place the cell temp is in scope -- then
	close+eval the wrapper and the outer value paren.  The def-site stamps below
	then cascade onto the block the wrapper returns."
	hasKwonly ifTrue: [
		aStream nextPutAll: ') @env0:shallowCopy @env0:___pyKwDefaults___: ___kwdefaults___'; lf.
		aStream nextPutAll: '] @env0:value)'.
	] ifFalse: [
		hasPosDefaults ifTrue: [aStream nextPutAll: '] @env0:value'].
	].
	"Every execution of a ``def'' must yield a DISTINCT function object -- that
	is what CPython does, and Python code depends on it.  GemStone reuses a
	CLEAN block (one referencing no self, instance variable, enclosing temp or
	thisContext) as a compile-time literal, so a nested def whose body captures
	nothing answers the SAME ExecBlock on every execution, and everything keyed
	on that object -- user attributes, a __doc__ or __name__ written by
	functools.update_wrapper, the memoized __annotations__ -- is shared across
	invocations:

		def run_once(tag):
			def inner(x): pass
			seen = getattr(inner, 'stamp', 'ABSENT')
			inner.stamp = tag
			return seen
		# CPython: ('ABSENT', 'ABSENT').  Shared block: ('ABSENT', 'first').

	The copy is taken HERE, before the stamps below, so the stamps address the
	object the def's name will actually be bound to.  Taking it afterwards (as
	the last cascade message) also defeats the sharing, but then every stamp
	writes against the original -- which works only for the DEF-SITE stamps,
	keyed by ``method'', and silently loses any PER-OBJECT one.  ``__annotate__''
	is per-object (it closes over the enclosing scope, so it is NOT the same
	function for every execution of the def), and stamping it on the original
	left every annotated def reporting ``{}''.

	shallowCopy preserves ``method'' -- so the def-site slots still resolve to
	one shared entry, which is correct because those values are identical for
	every execution -- and preserves the captured home context, so closures and
	shared mutable enclosing temps behave unchanged.

	Why a copy rather than forcing the block to be non-clean: both defeat the
	sharing, but a marker that makes the block non-clean must be a USED
	reference (the compiler eliminates a discarded one) and therefore executes
	on every invocation, measured at +2ns per CALL.  The copy costs ~10ns once
	per def execution and nothing per call."
	"For a keyword-only def the ``) shallowCopy'' already happened INSIDE the
	wrapper (with the ___kwdefaults___ stamp); here we only close the plain
	cases."
	hasKwonly ifFalse: [aStream nextPutAll: ') @env0:shallowCopy'].
	"Stamp the closure's ``__name__'' from the def's lexical name so
	``func.__name__'' answers 'name', not the ``<closure>'' placeholder.
	``___pyNamed___:'' returns self, so it sits transparently in front of
	the assignment / decorator pipeline.  flask's ``@app.route'' reads
	``view_func.__name__'' to key ``view_functions'' and the rule
	endpoint; without a real name the lookup KeyErrors."
	"Stamp __name__ (always), plus __annotations__ when the def carries
	annotations and __doc__ when it opens with a docstring -- as ONE
	keyword send, because two chained keyword sends would parse as a
	single combined selector.  The four shapes are
	``___pyNamed___:''/``:annotations:''/``:doc:''/``:annotations:doc:'',
	each defined on ExecBlock.  All stamps return self, so this composes
	transparently in the ``name := <block>'' assignment / decorator
	pipeline.  The annotate FUNCTION is built HERE, in the enclosing
	scope, so it captures that scope -- but it is not called until
	``__annotations__'' is read (PEP 649)."
	aStream nextPutAll: ' @env0:___pyNamed___: '''; nextPutAll: self ___pythonName___; nextPutAll: ''''.
	self hasAnnotations ifTrue: [
		aStream nextPutAll: ' annotate: '.
		self emitAnnotateBlockOn: aStream].
	"NO DOCSTRING AT optimize >= 2.  ``python -OO'' strips them, and
	compile(..., optimize=2) is the same request one compile at a time --
	test_compile reads ``f.__doc__'' back at each level and expects None only
	at 2."
	(self ___docString___ notNil and: [self ___grailOptimizeLevel___ < 2])
		ifTrue: [
			aStream nextPutAll: ' doc: '.
			self emitStringLiteral: self ___docString___ on: aStream].
		"Stamp func.__code__ (a PyCode) at def-time -- a CASCADE onto the same
		block receiver as ___pyNamed___ (chaining another keyword send would
		instead form one combined selector).  ___pyCode___: returns self, so the
		cascade value stays the block.  co_firstlineno (the def line) drives
		tracebacks; the three parameter counts (co_argcount / co_posonlyargcount
		/ co_kwonlyargcount) are what introspection reads -- co_argcount counts
		posonly+regular positional params (self/cls included, as in CPython),
		co_kwonlyargcount the keyword-only ones."
		poCount := args isNil ifTrue: [0] ifFalse: [(args posonlyargs ifNil: [#()]) size].
		regCount := args isNil ifTrue: [0] ifFalse: [(args args ifNil: [#()]) size].
		kwoCount := args isNil ifTrue: [0] ifFalse: [(args kwonlyargs ifNil: [#()]) size].
		"__qualname__ when this def is nested inside something.  A CASCADE, like
		___pyCode___: below and for the same reason: emitted as another keyword
		part of ``___pyNamed___:'' it would swallow the following ``annotate:'' /
		``doc:'' into one combined selector that does not exist -- which turned 22
		tests into uncatchable Smalltalk errors when tried that way."
		self ___emitQualnameOn___: aStream name: name.
		"PEP 695 type parameters, when the def declares any.  A CASCADE, for the
		same reason as the qualname beside it."
		(type_params notNil and: [type_params notEmpty]) ifTrue: [
			aStream nextPutAll: '; @env0:___pyTypeParams___: #('.
			type_params do: [:n |
				aStream nextPutAll: ''''; nextPutAll: n asString; nextPutAll: ''' '].
			aStream nextPutAll: ')'].
		aStream
			nextPutAll: '; @env0:___pyCode___: '.
		self emitCodeExtrasOpenOn: aStream.
		"co_qualname as well as co_name: the qualified name the stamp above
		gives __qualname__, not the bare name it used to be (#2329)."
		aStream
			nextPutAll: '(PyCode @env0:name: '''; nextPutAll: self ___pythonName___;
			nextPutAll: ''' qualname: '''; nextPutAll: (self ___qualifiedNameFor___: name);
			nextPutAll: ''' filename: '.
		self emitSourceFilenameLiteralOn: aStream.
		aStream
			nextPutAll: ' firstlineno: '; nextPutAll: self beginLine printString;
			nextPutAll: ' argcount: '; nextPutAll: (poCount + regCount) printString;
			nextPutAll: ' posonlyargcount: '; nextPutAll: poCount printString;
			nextPutAll: ' kwonlyargcount: '; nextPutAll: kwoCount printString;
			nextPutAll: ')'.
		self emitCodeExtrasOn: aStream.
		"Stamp the def-time PARAMETER SPEC, another cascade onto the same
		receiver.  This is what makes inspect.signature real: Grail has no code
		object to introspect, so the compiler records the parameter names, kinds
		and default SOURCE TEXT it already has.  Only emitted for a def that has
		parameters -- a niladic def needs no spec, and signature() renders ``()''
		for one either way."
		self hasSignatureSpec ifTrue: [
			aStream nextPutAll: '; @env0:___pySig___: '.
			self emitSignatureSpecOn: aStream].
		"Stamp func.__closure__ -- one PyCell per FREE VARIABLE, cascaded onto
		the same block receiver.  Each cell carries the reader/writer block pair
		for that variable, so it reads and writes the enclosing scope's LIVE
		binding (Smalltalk blocks capture by reference) rather than a snapshot;
		the ___cell_<name>___ / ___cellSetter_<name>___ pair ClassDefAst emits
		for class-method capture works the same way.
		Only emitted when the def actually closes over something -- CPython's
		__closure__ is None otherwise, which the accessor answers when no stamp
		is present, so a niladic-capture def pays nothing."
		self emitClosureCellsOn: aStream.
	"Phase A: close the dynamicInstVarAt:put: paren opened above when
	this is a module-scope nested def; otherwise just emit the
	statement-terminating period."
	(self isModuleScopeNestedDefTarget)
		ifTrue: [aStream nextPutAll: ').']
		ifFalse: [aStream nextPutAll: '.'].
	"Apply decorators bottom-up.  ``@A @B def f: ...`` rebinds f to
	``A(B(f))`` — the decorator nearest the def (B) runs first, so
	iterate in reverse.  Skip Symbol entries that are class-body
	special markers -- but ONLY when the parser actually re-classed this node,
	which is what handles them.

	It re-classes under ``classNesting > 0'', and it zeroes classNesting while
	parsing a body, so a def nested inside a FUNCTION is left a plain
	FunctionDefAst and nothing has handled its ``@classmethod'' at all.  Skipping
	it there silently DROPPED the decorator and left a plain function: that is why
	functools' test_callable_register -- whose class and registrations live inside
	the test METHOD -- registered a plain function with singledispatch, which was
	then called without its class.

	A def inside an ``if'' in a class BODY is the other case: classNesting is
	still positive there, so it WAS re-classed, and applying the decorator again
	double-wraps it (six ClassBodyConditionalTestCase errors when this
	distinction was missing).  ___decoratorRealisedByReclass___: tells the two
	apart, per decorator."
	decorator_list isNil ifFalse: [ | applicable |
		"CPython evaluates every decorator EXPRESSION top-down and only then
		APPLIES the resulting decorators, bottom-up.  test_decorators
		test_eval_order pins the exact interleaving:
		makedec1/makedec2/makedec3 then calldec3/calldec2/calldec1.

		The per-decorator emit below fuses the two phases -- it evaluates AND
		applies each decorator before looking at the next, giving
		makedec3/calldec3/makedec2/calldec2/... instead.  With a single decorator
		the two orders coincide, so only a CHAIN needs the split emit; the
		module-scope path (printModuleDecoratorsOn:) already nests its chain into
		one expression and was never affected."
		applicable := decorator_list reject: [:deco |
			self ___decoratorRealisedByReclass___: deco].
		applicable size > 1 ifTrue: [
			self emitOrderedLocalDecoratorsOn: aStream decorators: applicable.
			^ self].
		applicable reverseDo: [:deco |
			(self ___decoratorRealisedByReclass___: deco) not ifTrue: [
				"At the decorator's own line (#1406): this is a statement, so
				one store before it covers both making and calling it."
				(self ___curPosStoreAvailable___ ifTrue: [self ___decoratorLineFor___: applicable index: 1]) ifNotNil: [:___line |
					aStream lf; nextPutAll: '___curPos___ := '; nextPutAll: ___line printString;
						nextPutAll: '.'].
				"Phase A: decorator re-bind uses dynamicInstVarAt:put: when
				the target name is module-scope (parser-declared in module
				body and not shadowed by an enclosing function)."
				(self isModuleScopeNestedDefTarget) ifTrue: [
					aStream
						lf;
						nextPutAll: self ___moduleStoreReceiverExpr___;
			nextPutAll: ' @env0:dynamicInstVarAt: #''';
						nextPutAll: (NameAst ___bindingKeyFor___: self ___mangledName___);
						nextPutAll: ''' put: ('
				] ifFalse: [
					aStream
						lf;
						nextPutAll: self ___mangledName___;
						nextPutAll: ' := '
				].
				(self ___preEvaluatedDecoratorIndexOf___: deco) ifNotNil: [:___i |
					aStream nextPutAll: '(___grailPreDeco___ @env0:at: '; print: ___i; nextPutAll: ')']
				ifNil: [
				(deco isKindOf: Symbol)
					ifTrue: [
						"Phase A: a Symbol decorator (parser stored the bare
						name as a Symbol rather than a NameAst) that names a
						module-scope global needs to read through the module
						instance's dynamic-instVar storage — bare emit would
						compile-fail with ``undefined symbol''.  Route via
						``___moduleAttrLoad___:'' so top-level defs lazy-wrap
						as BoundMethods (the typical decorator case).

						A name the class body binds, on a def the class body
						builds as a value, is read from the class namespace
						first (#2350): printDecoratorReceiverOn:deco:, which a
						chain of decorators (emitOrderedLocalDecoratorsOn:)
						already reaches."
						((self ___readsDecoratorFromClassBody___: deco)
							or: [self ___readsDecoratorThroughProbe___: deco])
							ifTrue: [self printDecoratorReceiverOn: aStream deco: deco]
							ifFalse: [
						(self ___decoratorNameIsModuleGlobal___: deco)
							ifTrue: [
								aStream
									nextPutAll: '((';
									nextPutAll: CallAst ___moduleInstanceSource___;
									nextPutAll: ') @env1:___moduleAttrLoad___: #''';
									nextPutAll: (NameAst ___bindingKeyFor___: deco);
									nextPutAll: ''')'
							]
							ifFalse: [self ___printDecoratorNameOn___: aStream name: deco]]
					]
					ifFalse: [deco printSmalltalkWithParenthesisOn: aStream]].
				"Phase A: when the target is module-scope, the value-block
				arg ``{ name }'' reads the just-defined function through
				dynamicInstVarAt: (no Smalltalk temp exists), and the
				trailing ``)'' closes the dynamicInstVarAt:put: paren
				opened above.  Function-local targets keep the bare
				``{ name }'' form."
				(self isModuleScopeNestedDefTarget) ifTrue: [
					aStream
						nextPutAll: ' value: { (self @env0:dynamicInstVarAt: #''';
						nextPutAll: (NameAst ___bindingKeyFor___: self ___mangledName___);
						nextPutAll: ''' ifAbsent: [nil]) } value: nil).'
				] ifFalse: [
					aStream
						nextPutAll: ' value: { ';
						nextPutAll: self ___mangledName___;
						nextPutAll: ' } value: nil.'
				].
			].
		].
	].

]

{ #category : 'Grail-IR Codegen' }
FunctionDefAst >> privateAccessorName [
	"nil, or the private name a class body compiles this property accessor
	under because the plain one is the getter's: ``___propDeleter_x'' for a
	deleter, ``___propSetter_x'' for a setter, ``___propGetter_x'' for a
	decorated property's getter
	(ClassDefAst >> ___redirectedAccessorNameFor___:).  The class body puts it
	in the compile context while it registers this def for an IR build
	(CallAst class >> redirectedAccessor), and a deferred build runs under a
	snapshot of that context, so the build installs under the selector the
	text's redirect gives (___irSelector___)."

	| redirect |
	redirect := CallAst redirectedAccessor.
	^ (redirect notNil and: [redirect key == self])
		ifTrue: [redirect value]
		ifFalse: [nil]

]

{ #category : 'Grail-other' }
FunctionDefAst >> requiresResourceName [
	"The resource this def is skipped for: of its ``@requires_resource(res)''
	decorators, the first whose res the run does not enable (FunctionDefAst
	class >> enabledTestResources).  A def may carry several --
	test_unicodedata's test_normalization needs network AND cpu -- and one
	that is off is enough to skip it; CPython's skip message names the
	outermost.  Answers nil when every one is enabled, and 'a' for a res that
	is not a plain string literal, which is taken as not enabled."

	decorator_list isNil ifTrue: [^ nil].
	decorator_list do: [:deco |
		(self isRequiresResourceDecorator: deco) ifTrue: [ | res |
			res := 'a'.
			((deco isKindOf: CallAst)
				and: [deco arguments notNil and: [deco arguments notEmpty]]) ifTrue: [
					((deco arguments first isKindOf: ConstantAst)
						and: [deco arguments first value isKindOf: CharacterCollection])
							ifTrue: [res := deco arguments first value asString]].
			(self class enabledTestResources includes: res) ifFalse: [^ res]]].
	^ nil

]

{ #category : 'Grail-printing' }
FunctionDefAst >> returns [
	^returns

]

{ #category : 'Grail-printing' }
FunctionDefAst >> returns: newValue [
	returns := newValue

]

{ #category : 'Grail-other' }
FunctionDefAst >> setBlock: aBlockAst [

	body := aBlockAst.

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> smalltalkForwarderExplicitSelector [
	"The explicit env-0 selector string supplied as ``@smalltalk('sel')''
	(or ``@grail.smalltalk('sel')''), or nil for the bare ``@smalltalk''
	form (whose target selector is derived from the method name + arity).
	The decorator argument, when present, must be a string literal."

	decorator_list isNil ifTrue: [^ nil].
	decorator_list do: [:deco |
		(self decoratorRefersToSmalltalk: deco) ifTrue: [
			(deco isKindOf: CallAst) ifTrue: [
				| posArgs first |
				posArgs := deco arguments.
				(posArgs isNil or: [posArgs isEmpty]) ifTrue: [^ nil].
				first := posArgs first.
				((first isKindOf: ConstantAst) and: [first value isKindOf: String])
					ifTrue: [^ first value asString].
				self error: 'grail @smalltalk(...) selector must be a string literal'.
			].
			^ nil.
		].
	].
	^ nil

]

{ #category : 'Grail-Class Method Compilation' }
FunctionDefAst >> smalltalkForwarderTargetSelector: argCount [
	"The env-0 selector this forwarder dispatches to: the explicit string
	from ``@smalltalk('sel')'', else derived from the method name and
	arity (name / name: / name:_: ...) — the same convention Grail uses
	for a normal fixed-arity method."

	| explicit |
	explicit := self smalltalkForwarderExplicitSelector.
	explicit ifNotNil: [^ explicit asString].
	^ (CallAst fastPathSelectorForAttr: name arity: argCount) asString

]

{ #category : 'Module Method Compilation' }
FunctionDefAst >> transportParamName: aName [
	"Return the Smalltalk identifier that holds a Python parameter
	value.  Reserved-name params (``self'', ``super'', ``nil'',
	``true'', ``false'', ``thisContext'') become ``_<name>'' — they
	can't be declared as temps or used as assignment targets in
	Smalltalk.  NameAst's reserved-param rename matches this so body
	references read the transport identifier."

	^ (self isSmalltalkReservedIdentifier: aName)
		ifTrue: [NameAst ___transportIdentifierFor___: aName]
		ifFalse: [aName asString]

]

{ #category : 'Grail-printing' }
FunctionDefAst >> type_comment [
	^type_comment

]

{ #category : 'Grail-printing' }
FunctionDefAst >> type_comment: newValue [
	type_comment := newValue

]

{ #category : 'Grail-printing' }
FunctionDefAst >> type_params [
	^type_params

]

{ #category : 'Grail-printing' }
FunctionDefAst >> type_params: newValue [
	type_params := newValue

]
