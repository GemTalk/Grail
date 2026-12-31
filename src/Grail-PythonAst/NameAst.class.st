"Names refer to objects. Names are introduced by name binding operations.

The following constructs bind names: formal parameters to functions, import statements, class and function definitions (these bind the class or function name in the defining block), and targets that are identifiers if occurring in an assignment, for loop header, or after as in a with statement or except clause. The import statement of the form from ... import * binds all names defined in the imported module, except those beginning with an underscore. This form may only be used at the module level.

A target occurring in a del statement is also considered bound for this purpose (though the actual semantics are to unbind the name).

Each assignment or import statement occurs within a block defined by a class or function definition or at the module level (the top-level code block).

If a name is bound in a block, it is a local variable of that block, unless declared as nonlocal or global. If a name is bound at the module level, it is a global variable. (The variables of the module code block are local and global.) If a variable is used in a code block but not defined there, it is a free variable.

Each occurrence of a name in the program text refers to the binding of that name established by certain name resolution rules.




https://docs.python.org/3/reference/executionmodel.html#naming-and-binding"
Class {
	#name : 'NameAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'id',
		'ctx',
		'writtenId'
	],
	#category : 'Parser'
}

{ #category : 'other' }
NameAst class >> ___bindingKeyFor___: aName [
	"The KEY the Python name aName is stored under in a module: its dynamic
	instance variable, and the name every read of it asks the module for
	(___moduleAttrLoad___:, globals(), getattr, ``from m import'').

	It is aName, except for ``_''.  ``_'' is no Smalltalk identifier, so the
	parser renames it at every mention, to ``___unused___'' or, after a second
	``def _'' or ``class _'' in a scope, a numbered ``___unusedN___''
	(PythonParser >> underscoreDefName).  A temp needs that spelling; a key
	does not, and storing under it showed the rename to everything that
	reads the module (#2854): ``_'' was missing from globals(), ``from m
	import _'' raised ImportError, and because a read takes the spelling of
	the last def the PARSER saw, ``if c: def _() ... else: def _() ...''
	read a name only the second def bound, and raised NameError whenever the
	first one ran.  At module scope all of them are one binding, so they
	are all stored as ``_''."

	^ (self ___isUnderscoreBinding___: aName)
		ifTrue: [#'_']
		ifFalse: [aName asSymbol]

]

{ #category : 'other' }
NameAst class >> ___doitScopeBinds___: aSymbol [
	"Does a dictionary the DOIT being compiled brought to its symbol list bind
	aSymbol?  Those are the dictionaries AHEAD of Grail's own Python
	dictionary on ModuleAst compilingDoitScope: a doit's list is its scope
	inserted in front of importlib >> ___grailCompileSymbolList___ (Python,
	PythonModules, the curated kernel dictionary), and what follows the Python
	dictionary is implementation and module classes, not names the evaluated
	code can see.  Position rather than identity, because the kernel
	dictionary is built afresh for every list."

	| scope python |
	scope := ModuleAst compilingDoitScope.
	scope isNil ifTrue: [^ false].
	(scope isKindOf: SymbolDictionary) ifTrue: [^ scope includesKey: aSymbol].
	python := System myUserProfile symbolList objectNamed: #Python.
	scope do: [:dict |
		dict == python ifTrue: [^ false].
		(dict includesKey: aSymbol) ifTrue: [^ true]].
	^ false

]

{ #category : 'other' }
NameAst class >> ___isDoitHandle___: aSymbol [
	"Is aSymbol one of the names the compiler parks in an exec's scope for its own
	use, and no binding of the source's?"

	^ aSymbol == #'___pyGlobals___'
		or: [aSymbol == #'___pyGlobalsView___'
		or: [aSymbol == #'___pyShadows___']]

]

{ #category : 'other' }
NameAst class >> ___isUnderscoreBinding___: aName [
	"Is aName how the parser spells a Python ``_'' -- ``___unused___'', or the
	numbered ``___unusedN___'' a second ``def _'' or ``class _'' gets
	(PythonParser >> underscoreDefName)?  ``_'' is no Smalltalk identifier, so
	it is renamed at every mention, and the spelling then looks like one of
	codegen's own ``___'' helpers, which the IR builder keeps from nested
	scopes (PyMethodIRBuilder >> nestedFunctionDo:, pythonLocalNames)."

	| s digits |
	s := aName asString.
	(s size >= 12 and: [(s copyFrom: 1 to: 9) = '___unused'
		and: [(s copyFrom: s size - 2 to: s size) = '___']]) ifFalse: [^ false].
	digits := s copyFrom: 10 to: s size - 3.
	^ digits allSatisfy: [:c | c isDigit]

]

{ #category : 'other' }
NameAst class >> ___pythonNameForTransportIdentifier___: aName [
	"Inverse of ___transportIdentifierFor___: -- ``___nil___'' answers ``nil'',
	and any other name answers itself."

	| s inner |
	s := aName asString.
	(s size > 6 and: [(s copyFrom: 1 to: 3) = '___' and: [(s copyFrom: s size - 2 to: s size) = '___']])
		ifFalse: [^ s].
	inner := s copyFrom: 4 to: s size - 3.
	^ (self isReservedSmalltalkIdentifier: inner asSymbol)
		ifTrue: [inner]
		ifFalse: [s]

]

{ #category : 'other' }
NameAst class >> ___transportIdentifierFor___: aSymbol [
	"The Smalltalk IDENTIFIER a Python binding travels under.  Six Python names
	are Smalltalk pseudo-variables and can be neither declared as temps nor
	assigned, so they travel under Grail's own ``___x___'' spelling: ``super''
	-> ``___super___''.  Every other name is itself.

	The spelling used to be a single underscore, ``_super'', and that is a
	name Python code uses too: ``def __call__(self, format=None, *, _self=None)
	... self, format = _self, self'' (test_annotationlib) put the parameter
	``_self'' and the rebound receiver ``self'' in ONE temp, and the method did
	not compile.  No Python binding is spelled ``___self___``.

	FunctionDefAst has always declared its params and body locals this way and
	printSmalltalkOn: has always read them this way.  This is the same rule
	lifted to class side, for the three emitters that also have to name such a
	binding: ClassDefAst >> ___stVarName___ (the variable holding a class while
	its body is built), CallAst >> ___classBeingCompiledVar___ (that variable
	seen from a class-body statement), and the closure-cell stores, which read
	and write an enclosing method's temp from the classdef emit.  All four
	spellings must agree or the generated method does not compile."

	^ (self isReservedSmalltalkIdentifier: aSymbol asSymbol)
		ifTrue: ['___' , aSymbol asString , '___']
		ifFalse: [aSymbol asString]

]

{ #category : 'other' }
NameAst class >> ___writtenSpellingOf___: aName [
	"aName, a scope's key for a variable, as a compile-time message quotes it:
	``_'' for any of the parser's spellings of ``_'' (___isUnderscoreBinding___:),
	and every other name as it is.  A private name stays mangled, because
	CPython's symbol table quotes the mangled name too: ``nonlocal __x'' in
	class C is ``no binding for nonlocal '_C__x' found''."

	^ (self ___isUnderscoreBinding___: aName)
		ifTrue: ['_']
		ifFalse: [aName asString]

]

{ #category : 'other' }
NameAst class >> doitScopeNameFor: aSymbol [
	"The identifier under which aSymbol is carried in a DOIT (exec/eval)
	scope: the name itself, unless it collides with a Smalltalk
	pseudo-variable, in which case a mangled stand-in.

	Names in an exec'd body resolve as SYMBOL-LIST globals -- the scope is
	a SymbolDictionary the compiler is handed, not a set of block temps
	(ModuleAst >> evaluateSource:usingModuleScope:as:).  That works for
	every ordinary name and silently fails for exactly six: emitting
	``self'' compiles to Smalltalk's pseudo-variable, which in a doit
	executed with ``_executeInContext: nil'' is nil.  So

	    class C:
	        def m(self):
	            exec('self.assertEqual(1, 1)')

	saw ``self'' as nil rather than the receiver -- and a bare ``self''
	could never be ASSIGNED in exec'd source either, since ``self := x''
	is not legal Smalltalk (test_scope testScopeOfGlobalStmt,
	testClassAndGlobal).

	Both halves must agree on this name -- codegen (NameAst
	printSmalltalkOn:, ModuleAst ensureModuleScope:) and the scope seeding
	/ reflect-back in builtins _exec: / _eval: -- so it lives here as the
	single definition rather than being spelled out at each site.

	``_'' is no identifier either, and the parser spells it ``___unused___''
	in the exec'd code itself, so that is its slot when the name comes from
	Python -- a key of the exec's globals, a doit-global miss (#2854)."

	aSymbol asSymbol == #'_' ifTrue: [^ #'___unused___'].
	^ (self isReservedSmalltalkIdentifier: aSymbol)
		ifTrue: [('___pyresv_' , aSymbol asString , '___') asSymbol]
		ifFalse: [aSymbol asSymbol]

]

{ #category : 'other' }
NameAst class >> doitScopeNameToPythonName: aSymbol [
	"Inverse of doitScopeNameFor: -- the Python name a doit-scope
	identifier stands for.  Used by the reflect-back loops in builtins
	_exec: / _eval:, which copy the scope's bindings out to the caller's
	globals mapping and must restore the original spelling.

	Every spelling the parser gives ``_'' is ``_'' (NameAst class >>
	___bindingKeyFor___:, #2854): exec('_ = 3', g) bound g['___unused___']."

	| s |
	(self ___isUnderscoreBinding___: aSymbol) ifTrue: [^ '_'].
	s := aSymbol asString.
	((s beginsWith: '___pyresv_') and: [s endsWith: '___'])
		ifFalse: [^ aSymbol asString].
	^ s copyFrom: 11 to: s size - 3

]

{ #category : 'other' }
NameAst class >> isFastPathBuiltinName: aSymbol [
	"Return true if `builtins` has any env-1 fast-path method matching
	`aSymbol`. Delegates to the general form with builtins as the class."

	^ self isFastPathBuiltinName: aSymbol on: builtins

]

{ #category : 'other' }
NameAst class >> isFastPathBuiltinName: aSymbol on: aClass [
	"Return true if `aClass` has any env-1 fast-path method matching
	`aSymbol`. We check the common fixed-arity keyword forms (`aSymbol:`,
	`aSymbol:_:`, `aSymbol:_:_:`) plus the varargs form (`_aSymbol:kw:`),
	since walking the entire env-1 method dict per Name reference would
	be too expensive at codegen time.

	Note: we deliberately do NOT check the bare unary `aSymbol` form,
	because that selector may be a legacy block-getter on unconverted
	modules, or a stored-attribute accessor on converted modules."

	| md s |
	md := aClass methodDictForEnv: 1.
	s := aSymbol asString.
	(md includesKey: (s , ':') asSymbol) ifTrue: [^true].
	(md includesKey: (s , ':_:') asSymbol) ifTrue: [^true].
	(md includesKey: (s , ':_:_:') asSymbol) ifTrue: [^true].
	(md includesKey: ('_' , s , ':kw:') asSymbol) ifTrue: [^true].
	^ false

]

{ #category : 'other' }
NameAst class >> isReservedSmalltalkIdentifier: aSymbol [
	"True if aSymbol names a Smalltalk pseudo-variable.  Mirrors
	FunctionDefAst's instance-side check; lifted to class side so the
	body-rename test in printSmalltalkOn: can call it without an
	AST-context instance."

	^ #(#'self' #'super' #'thisContext' #'nil' #'true' #'false')
		includes: aSymbol asSymbol

]

{ #category : 'Grail-codegen helpers' }
NameAst class >> isResolvableSymbol: aSymbol [
	"True if a USER-WRITTEN bare name may bind directly to a Smalltalk
	global at compile time.  Used by the free-name fallback in
	printSmalltalkOn: to decide between emitting the bare identifier and
	emitting a runtime module-attribute lookup.

	Two conditions, both required.  The name must be one Python itself
	would resolve unqualified -- i.e. it is in CPython's builtins namespace
	(see builtins class >> ___builtinNamespaceNames___) -- and it must
	actually resolve on this user's symbol list.

	The builtins gate is the important half.  Grail's Python
	SymbolDictionary is also its implementation namespace: alongside the 93
	real builtins it holds module classes (``json'', ``math''),
	implementation classes (``PyDict'', ``PyRawSocket'', ``BoundMethod'') and
	flattened ``module_attr'' names (``sys_flags'', ``os_path''), and the
	symbol list reaches the whole GemStone kernel beyond that.  Resolving
	against all of it made 166 names bind that CPython would not resolve at
	all: ``json'' worked with no import, and ``Decimal'' silently bound to
	GemStone's ScaledDecimal.  Now those raise NameError, as they should.

	This gates only names the USER wrote.  Internal classes that codegen
	EMITS -- ``Python'', ``BoundMethod'', ``PyLazyExceptSelector'' -- are
	written straight into the generated source and never come through here,
	so they are unaffected."

	^ (builtins ___builtinNamespaceNames___ includes: aSymbol)
		and: [(System myUserProfile symbolList objectNamed: aSymbol) notNil]

]

{ #category : 'other' }
NameAst class >> with: aSymbol [

	^self basicNew
		id: aSymbol;
		yourself

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___annotationScopeClass___ [
	"The class whose namespace this read sees through a PEP 695 annotation
	scope written in that class's body, or nil.

	CPython gives a generic class's or alias's type-parameter scope, a
	TypeVar's bound and an alias's value each an annotation scope, and one in
	a class body -- or nested in one that is -- sees the class namespace
	(Python/symtable.c:1251-1258 and 2866-2876).  Grail has them as the scope
	function PythonParser >> ___rewriteTypeParamStatement___ builds, the
	lambdas it synthesizes for bounds, defaults and a generic alias's value
	(___isAnnotationScopeLambda___:), and a plain alias's value
	(TypeAliasValueAst).

	Walking out from the read: crossing one of those goes on, and the first
	class body reached after one answers that class.  Any other scope stops the
	walk -- a def's or user lambda's body, a comprehension or a generator
	expression past its first iterable, and a class body reached before any
	annotation scope, which is a class body's own read.  A name the scope
	function binds itself -- a type parameter -- is that scope's, not the
	class's.  A method's annotations are not reached this way: they live in a
	class-side table (___readsMethodAnnotationClassScope___)."

	| child node crossed inClauseIter |
	(ctx isKindOf: LoadAst) ifFalse: [^ nil].
	CallAst annotationScopeReadsSuppressed == true ifTrue: [^ nil].
	crossed := false.
	inClauseIter := false.
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: ClassDefAst) and: [child == node body])
			ifTrue: [^ crossed ifTrue: [node] ifFalse: [nil]].
		(node isKindOf: TypeAliasValueAst) ifTrue: [crossed := true].
		((node isKindOf: LambdaAst) and: [child == node body]) ifTrue: [
			(self ___isAnnotationScopeLambda___: node) ifFalse: [^ nil].
			crossed := true].
		((node isKindOf: FunctionDefAst) and: [node ___bodyHolds___: child]) ifTrue: [
			((CallAst ___isTypeParamScope___: node)
				and: [(self ___functionBindsPythonLocal___: node named: id asSymbol) not])
					ifFalse: [^ nil].
			crossed := true].
		(node isKindOf: ComprehensionAst) ifTrue: [
			inClauseIter := (self ___generatorIterOf___: node) == child].
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]]) ifTrue: [
				| generators |
				generators := self ___compGeneratorsOf___: node.
				(inClauseIter
					and: [generators notNil
					and: [generators notEmpty and: [generators first == child]]])
						ifFalse: [^ nil].
				inClauseIter := false].
		child := node.
		node := node parent].
	^ nil

]

{ #category : 'other' }
NameAst >> ___boundAtTopLevel___: aSymbol [
	"True iff the OUTERMOST BlockAst on the parent chain (the module /
	eval body) genuinely binds aSymbol -- its precise ``writes'' set
	(assignments, def / class names, imports; comprehension targets and
	global-declared names excluded by the parser)."

	| node rootBlock writesSet |
	node := parent.
	rootBlock := nil.
	[node notNil] whileTrue: [
		(node isKindOf: BlockAst) ifTrue: [rootBlock := node].
		node := node parent.
	].
	rootBlock isNil ifTrue: [^ false].
	writesSet := rootBlock writes.
	^ writesSet notNil and: [writesSet includes: aSymbol asSymbol]

]

{ #category : 'other' }
NameAst >> ___boundInNestedFunction___: aSymbol [
	"True when the nearest enclosing binder of aSymbol is a NESTED
	plain function or lambda (not the class method itself).  Walk
	outward: the first plain FunctionDefAst/LambdaAst that declares
	aSymbol as a parameter or writes it in its body claims the name;
	hitting the method (Instance/Class/StaticFunctionDefAst) first
	means the name is the receiver parameter."

	| node ivars idx argsNode blockNode writesSet child |
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: InstanceFunctionDefAst)
			or: [(node isKindOf: ClassFunctionDefAst)
			or: [node isKindOf: StaticFunctionDefAst]]) ifTrue: [^ false].
		(((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			and: [self ___defScopesName___: node enteredFrom: child]) ifTrue: [
			ivars := node class allInstVarNames.
			idx := ivars indexOf: #args.
			argsNode := idx > 0 ifTrue: [node instVarAt: idx] ifFalse: [nil].
			argsNode notNil ifTrue: [
				| argsIvars found |
				argsIvars := argsNode class allInstVarNames.
				found := false.
				#(#args #posonlyargs #kwonlyargs) do: [:fld |
					| fldIdx lst |
					fldIdx := argsIvars indexOf: fld.
					fldIdx > 0 ifTrue: [
						lst := argsNode instVarAt: fldIdx.
						lst ifNotNil: [
							(lst anySatisfy: [:a | a name asSymbol == aSymbol asSymbol])
								ifTrue: [found := true]]]].
				#(#vararg #kwarg) do: [:fld |
					| fldIdx v |
					fldIdx := argsIvars indexOf: fld.
					fldIdx > 0 ifTrue: [
						v := argsNode instVarAt: fldIdx.
						(v notNil and: [v name asSymbol == aSymbol asSymbol])
							ifTrue: [found := true]]].
				found ifTrue: [^ true]
			].
			(node isKindOf: FunctionDefAst) ifTrue: [
				idx := ivars indexOf: #body.
				blockNode := idx > 0 ifTrue: [node instVarAt: idx] ifFalse: [nil].
				(blockNode notNil and: [blockNode isKindOf: BlockAst]) ifTrue: [
					writesSet := blockNode writes.
					(writesSet notNil and: [writesSet includes: aSymbol asSymbol])
						ifTrue: [^ true]
				]
			]
		].
		child := node.
		node := node parent.
	].
	^ false

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___builtinMayBeShadowed___ [
	"Is this the name of a builtin, in code exec() is compiling, that a global of
	the exec's may hide by the time the code runs (#3794)?

	Nothing the compiler can see binds the name.  But CPython's LOAD_GLOBAL asks
	the globals before the builtins every time, so ``g['len'] = f'' changes what a
	function that exec() put in g calls.  An imported module's code asks the
	module (CallAst >> ___moduleGlobalShadowName___)."

	| scope |
	ModuleAst compilingDoitShadowsAssociation isNil ifTrue: [^ false].
	CallAst moduleClassBeingCompiled isNil ifFalse: [^ false].
	((builtins ___builtinNamespaceNames___) includes: id asSymbol) ifFalse: [^ false].
	id asSymbol == #'__debug__' ifTrue: [^ false].
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ false].
	(self ___sourceBindingShadows___: id) ifTrue: [^ false].
	"A global bound by now is read from its slot, always.  An empty slot does not
	keep a call from the builtin."
	scope := ModuleAst compilingDoitScope objectNamed: #'___pyGlobals___'.
	((scope isKindOf: SymbolDictionary)
		and: [(scope at: (NameAst doitScopeNameFor: id asSymbol) otherwise: nil) ~~ nil])
			ifTrue: [^ false].
	^ self ___classBodyBindsLocally___ not

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___classBodyBindsLocally___ [
	"Does the class body this read is made in bind the name itself, anywhere --
	an assignment or augmented one, a loop, ``with'', ``except'' or walrus
	target, an import, a match capture, a ``del'', a def or a nested class --
	without declaring it ``global'' or ``nonlocal''?

	Then the name is a LOCAL of the class body, and CPython reads it there with
	LOAD_NAME: the class namespace, then the globals, then the builtins.  An
	enclosing function's binding of the same name is not consulted at all:

	    def f():
	        y = 'o'
	        class D:
	            r = y          # the GLOBAL y, or NameError -- never 'o'
	            y = 1

	A name the body does not bind is a free variable instead, and does read
	the function's (#2431)."

	| cls sym |
	cls := self ___classBodyScope___.
	cls isNil ifTrue: [^ false].
	sym := id asSymbol.
	(cls ___classBodyDeclaresElsewhere___: sym) ifTrue: [^ false].
	"Defs, nested classes and method aliases, as the class build collected
	them; then every other binder, which the body walk finds."
	({ CallAst classFunctionNames. CallAst classStaticFunctionNames.
		CallAst classNestedClassNames }
			anySatisfy: [:names | names notNil and: [names includes: self ___mangledId___ asSymbol]])
				ifTrue: [^ true].
	(CallAst classMethodAliasTargets notNil
		and: [CallAst classMethodAliasTargets includesKey: sym]) ifTrue: [^ true].
	^ (cls ___classBodyNamesIn___: cls body unbindingOnly: false) includes: sym

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___classBodyBindsSpecialSpelling___ [
	"Is this a read of ``super'' or ``__class__'' whose class body binds that
	name itself -- an assignment, a def, a nested class, an import, a loop or
	``with'' target, a walrus, anything the class-body read finds in the
	class namespace (#2375)?

	Both spellings have branches of their own, which answer the builtin
	``super'' and the ENCLOSING class's ``__class__'' cell.  CPython has no such
	branches: a class body reads every name with LOAD_NAME, so a binding the
	body makes wins like any other, and before it runs the read goes to the
	globals and builtins -- never to an enclosing function's cell, because a
	name the body binds is a local of the body:

	    class C:
	        super = 1
	        x = super + 1          # 2, not ``type + int''
	        __class__ = 5
	        y = __class__          # 5, not NameError

	So such a read is an ordinary class-body value read
	(___readsAsClassBodyValue___), and the spelling's own branch keeps every
	read whose body does not bind the name.  The sets are the ones that read
	consults, so the two cannot disagree about whether the binding exists.

	A body that declares the name ``global'' reads the module's binding, which
	that read's first branch writes: ``global __class__; __class__ = 7; x =
	__class__'' is 7, not the enclosing class."

	| sym |
	sym := id asSymbol.
	(sym == #'super' or: [sym == #'__class__']) ifFalse: [^ false].
	(self ___classBodyScope___ ifNotNil: [:cls |
		(cls body globalNames ifNil: [#()]) includes: sym]) == true ifTrue: [^ true].
	{CallAst classAttrNames. CallAst classFunctionNames.
		CallAst classStaticFunctionNames. CallAst classNestedClassNames.
		CallAst classBodyConditionalNames} do: [:names |
			(names notNil and: [names includes: sym]) ifTrue: [^ true]].
	^ CallAst classMethodAliasTargets notNil
		and: [CallAst classMethodAliasTargets includesKey: sym]

]

{ #category : 'Grail-scoping' }
NameAst >> ___classBodyHasBound___: aSymbol [
	"Has the class body being emitted bound aSymbol by now -- the class-namespace
	half of its LOAD_NAME?  The same name sets, gated the same way, that
	___emitClassBodyValueWith___: reads a class-body name from: a sibling def or
	its alias, a @staticmethod, a nested class or a class attribute once the
	statement binding it has run (classBodyBoundNames), and a name bound in a
	class-body loop, ``if'', ``try'', ``with'' or walrus, whose binding is a
	run-time fact that read answers with the module global or the builtin when
	it did not run.

	Asked only within the class body's own emit window, never from a scope
	nested in it: by CallAst >> ___scopeCallNameIsBound___ for the scope-reading
	calls and a bare eval / exec (#2374, #2408), and by ___pythonBindingShadows___:
	for every builtin fast path (#2409, #2505).  Those names are builtins', which
	private-name mangling never touches."

	| boundByNow |
	boundByNow := CallAst classBodyBoundNames isNil
		or: [CallAst classBodyBoundNames includes: aSymbol].
	(CallAst classBodyConditionalNames notNil
		and: [CallAst classBodyConditionalNames includes: aSymbol]) ifTrue: [^ true].
	boundByNow ifFalse: [^ false].
	(CallAst classMethodAliasTargets notNil
		and: [CallAst classMethodAliasTargets includesKey: aSymbol]) ifTrue: [^ true].
	^ { CallAst classFunctionNames. CallAst classStaticFunctionNames.
		CallAst classNestedClassNames. CallAst classAttrNames }
			anySatisfy: [:names | names notNil and: [names includes: aSymbol]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___classBodyKey___ [
	"The key a class-body read of this name looks the class's own namespace up
	by, as a String: the mangled name, except that every spelling the parser
	gives ``_'' is ``_'' (NameAst class >> ___bindingKeyFor___:), which is what
	the definitional store keeps it under (object >> ___grailClassBodyKey___:,
	#2613)."

	^ (NameAst ___bindingKeyFor___: self ___mangledId___) asString

]

{ #category : 'other' }
NameAst >> ___classBodyReadsPastDoitLocals___ [
	"Is this name one the class body around it binds, in source exec() ran with
	separate locals, that only those locals bind outside the class (#3636)?

	CPython reads such a name with LOAD_NAME: the class namespace, then the
	globals, then the builtins.  So ``b = b'' does not find a ``b'' of the
	locals.  ___readsPastDoitLocals___ answers for a name the body never binds."

	^ ModuleAst compilingDoitScope notNil
		and: [self ___classBodyBindsLocally___
		and: [self ___onlyDoitLocalsBind___]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___classBodySiblingDescriptorClass___ [
	"For a class-body read of a sibling @staticmethod or @classmethod def: the
	name of the descriptor class CPython's namespace holds it as,
	'PyStaticMethod' or 'PyClassMethod' (FunctionDefAst >>
	___classBodyValueWrapper___, the parser's re-classing), else nil.  The
	def compiled under this name -- the last of the body's defs that has it.

	Not the IMPLICIT ones ___classBodyValueWrapper___ also names: CPython's
	type.__new__ wraps a plain ``__new__'' or ``__init_subclass__'' after the
	body has run, so the body itself reads the plain function."

	| cls found |
	cls := self ___classBodyScope___.
	cls isNil ifTrue: [^ nil].
	found := nil.
	cls ___allFunctionDefs___ do: [:d |
		d ___mangledName___ asString = self ___mangledId___ asString ifTrue: [found := d]].
	found isNil ifTrue: [^ nil].
	((found isKindOf: StaticFunctionDefAst) or: [found isKindOf: ClassFunctionDefAst])
		ifFalse: [^ nil].
	^ found ___classBodyValueWrapper___

]

{ #category : 'other' }
NameAst >> ___classScopeHidesReceiver___: aSymbol [
	"True when this name, read or stored where it is, cannot be the receiver
	of the method being compiled because a CLASS STATEMENT lies between it and
	that method (#2363).

	CallAst >> isSelfReference: compares a name with selfParameterName, and
	while a class BODY is emitted that is the receiver name of the class's own
	methods -- ``self'' whenever no method says otherwise -- which has nothing
	to do with the body.  So a class-body ``self = NS(); y = self'' read the
	Smalltalk receiver (the module instance of a module-level class, the
	enclosing method's receiver of a method-local one), and since #2304
	``self.attr = 1'' stored on it.  CPython reads the class namespace, then
	the scopes enclosing the class, so once the walk outward leaves a class
	body:

	- the class body claims a name it binds, when the name is in that body and
	  not in a function nested inside it (a lambda or def does not see the
	  class namespace);
	- the method the class is built in is the receiver only under its OWN
	  receiver name, and a static method has none;
	- reaching the module means a module global, never the receiver.

	A name in a method body reaches its method before any class, and answers
	false: the common case is untouched.  Bindings in plain functions are
	___boundInNestedFunction___:'s question, which ___namesNoReceiver___: asks
	beside this one."

	| node child pastClass inFunction |
	child := self.
	node := parent.
	pastClass := false.
	inFunction := false.
	[node notNil] whileTrue: [
		((node isKindOf: InstanceFunctionDefAst)
			or: [(node isKindOf: ClassFunctionDefAst)
			or: [node isKindOf: StaticFunctionDefAst]]) ifTrue: [
				pastClass ifFalse: [^ false].
				(node isKindOf: StaticFunctionDefAst) ifTrue: [^ true].
				^ (node ___receiverParamName___ ifNil: [^ true]) asSymbol ~~ aSymbol asSymbol].
		(((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			and: [self ___defScopesName___: node enteredFrom: child])
				ifTrue: [inFunction := true].
		((node isKindOf: ClassDefAst) and: [node body == child]) ifTrue: [
			(inFunction not
				and: [(node body writes ifNil: [#()]) includes: aSymbol asSymbol])
					ifTrue: [^ true].
			pastClass := true].
		child := node.
		node := node parent].
	^ pastClass

]

{ #category : 'other' }
NameAst >> ___compGeneratorsOf___: compNode [
	"The `generators' sequence of a comprehension node, by instVar index --
	AST nodes have no public getters."

	| idx |
	idx := compNode class allInstVarNames indexOf: #generators.
	idx = 0 ifTrue: [^ nil].
	^ compNode instVarAt: idx

]

{ #category : 'other' }
NameAst >> ___compNodeBindsTarget___: compNode named: aSymbol [
	"True if compNode (a ListComp/DictComp/SetComp/GeneratorExp) has
	any generator whose target binds aSymbol.  The target is either
	a NameAst (`for x in xs') or a TupleAst (`for k, v in pairs')."

	| ivars idx gens |
	ivars := compNode class allInstVarNames.
	idx := ivars indexOf: #generators.
	idx = 0 ifTrue: [^ false].
	gens := compNode instVarAt: idx.
	gens ifNil: [^ false].
	gens do: [:gen |
		"Recursive pattern match: covers plain names, nested tuple /
		list patterns, and starred targets (``for a, (b, *c) in ...'')."
		(self ___targetPattern___: gen target bindsName: aSymbol)
			ifTrue: [^ true]
	].
	^ false

]

{ #category : 'other' }
NameAst >> ___declaredInEnclosingFunction___: aSymbol [
	"True if aSymbol is declared as a local in some FunctionDefAst
	or LambdaAst between this NameAst and the surrounding module
	body — i.e. some enclosing function parameter or assignment
	target.  Used by the load-context codegen to prefer a function-
	local read over the module-scope-name shortcut so a function
	parameter named ``x`` doesn't get read as a module instVar just
	because ``x`` also appears as a comprehension loop var somewhere
	in the same module."

	| node |
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [
				"Python LEGB closure rule: a name defined in ANY
				enclosing function (parameter or assignment target) is
				accessible from a nested function/lambda via Smalltalk
				closure capture, so emit the bare identifier rather
				than routing through module dynamicInstVarAt:.  Keep
				walking past the first enclosing function so a name
				declared two scopes out still wins over a same-named
				module global."
				(self ___functionDeclaresLocal___: node named: aSymbol)
					ifTrue: [^ true].
				"Stop at the outermost FunctionDef/Lambda — beyond that
				is module scope or class scope, neither of which
				counts as an ``enclosing function'' for this check."
			].
		node := node parent.
	].
	^ false

]

{ #category : 'other' }
NameAst >> ___defScopesName___: aFunctionNode enteredFrom: aChildNode [
	"A def's parameters scope its BODY, not its own DEFAULTS.

	``def h(y, self=self)'' evaluates that default at def time, in the scope
	that CONTAINS h -- so a name inside h's arguments node must walk past h
	rather than bind to h's own parameter of the same name.  Both walks below
	consult this, because both were reading the inner def's parameters for a
	name that is not in its scope: the default emitted h's transport temp
	(``_self'') into the enclosing method, where no such temp exists, and the
	whole method then failed to compile.

	Answers true for every step that is not an arguments node, so the ordinary
	body walk is unchanged."

	| argsIndex |
	argsIndex := aFunctionNode class allInstVarNames indexOf: #args.
	argsIndex = 0 ifTrue: [^ true].
	^ (aFunctionNode instVarAt: argsIndex) ~~ aChildNode

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___doitClassBodyReadKind___ [
	"Which of the text's EXEC/EVAL CLASS-BODY branches of
	___emitSmalltalkOn___: reads this name, as a Symbol, or nil for none (the
	read then takes the ordinary doit reads).  Asked by the IR, for the body of
	a class a doit defines built through IR (plan P5.4), so that it reads what
	the text reads: the class namespace for a name the body has bound by now,
	then the doit's scope.  ___emitDoitClassBodyValueWith___: writes each."

	| boundBefore mangled |
	((ctx isKindOf: LoadAst)
		and: [CallAst classBeingCompiled notNil
		and: [CallAst moduleClassBeingCompiled isNil
		and: [ModuleAst compilingDoitScope notNil
		and: [CallAst inClassBodyValueEmit == true
		and: [self ___inNestedScopeWithinClassBody___ not]]]]]) ifFalse: [^ nil].
	self ___readsImplicitClassBodyName___ ifTrue: [^ #implicit].
	mangled := self ___mangledId___ asSymbol.
	boundBefore := CallAst classBodyBoundNames isNil
		or: [CallAst classBodyBoundNames includes: mangled].
	(boundBefore and: [CallAst classFunctionNames notNil
		and: [CallAst classFunctionNames includes: mangled]]) ifTrue: [^ #sibling].
	(boundBefore and: [CallAst classStaticFunctionNames notNil
		and: [CallAst classStaticFunctionNames includes: mangled]]) ifTrue: [^ #static].
	(boundBefore and: [CallAst classNestedClassNames notNil
		and: [CallAst classNestedClassNames includes: mangled]]) ifTrue: [^ #nested].
	(CallAst classBodyConditionalNames notNil
		and: [CallAst classBodyConditionalNames includes: mangled]) ifTrue: [^ #conditional].
	(boundBefore and: [CallAst classAttrNames notNil
		and: [CallAst classAttrNames includes: mangled]]) ifTrue: [^ #attr].
	(self ___classBodyReadsPastDoitLocals___
		or: [(NameAst ___doitScopeBinds___: (NameAst doitScopeNameFor: id asSymbol)) not
		and: [(self isModuleVariableName: id) not
		and: [self ___classBodyBindsLocally___]]]) ifTrue: [^ #dynamic].
	^ nil

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitAnnotationScopeClassReadOn___: aClassDef on: aStream [
	"The read ___annotationScopeClass___ found, from aClassDef's namespace.

	A name the class body declares ``global'' is an explicit global of the
	scope and reads the globals only (Python/symtable.c:743-746): a ``Cls.x =
	v'' after the class statement is not seen (test_type_params
	test_explicit_global).  Every other name is looked up in the class
	namespace FIRST -- LOAD_FROM_DICT_OR_GLOBALS or LOAD_FROM_DICT_OR_DEREF
	(Python/codegen.c:3228, 3254) -- so a metaclass namespace that raises for
	it raises here (test_broken_class_namespace).  Where the namespace has
	none, a name the body binds is an implicit global and goes to the globals
	and builtins, never to an enclosing function (Python/symtable.c:747-750;
	test_binding_uses_global), and any other name reads as it would have.  The
	class is reached through the variable its build holds it in, which the
	inline scope sees."

	((aClassDef body globalNames ifNil: [#()]) includes: id asSymbol)
		ifTrue: [^ self ___emitGlobalReadOn___: aStream].
	aStream
		nextPutAll: '((';
		nextPutAll: aClassDef ___stVarName___;
		nextPutAll: ' @env1:___annotationScopeValueFor___: #''';
		nextPutAll: self ___mangledId___;
		nextPutAll: ''') @env0:ifNil: ['.
	(aClassDef ___annotationScopeNames___ includes: self ___mangledId___ asSymbol)
		ifTrue: [self ___emitGlobalReadOn___: aStream]
		ifFalse: [self ___emitOrdinaryReadOn___: aStream].
	aStream nextPutAll: '])'

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitBuiltinFirstClassRead___: aName with: e [
	"emitBuiltinFirstClassRead:on:, written through a ClassBuildEmitter so the
	class-body read (___emitClassBodyValueWith___:) builds it as text or as IR
	from one spelling.  See emitBuiltinFirstClassRead:on: for the shape."

	| builtinsInstance |
	self ___builtinsAreOverridden___ ifTrue: [
		^ e paren: [
			e send: #'___resolveBuiltinOrSignal___:' env: 0 to: [e var: 'NameError']
				with: {[e string: aName asString]}]].
	builtinsInstance := [e paren: [
		e send: #'___instance___' env: 0 to: [e paren: [
			e send: #'at:' env: 0 to: [e var: 'Python'] with: {[e plainSymbol: 'builtins']}]]]].
	^ e paren: [
		e send: #'___globalAt___:otherwise:' env: 1 to: builtinsInstance with: {
			[e symbol: aName asString].
			[e block: [
				e send: #'receiver:selector:' env: nil to: [e var: 'BoundMethod'] with: {
					builtinsInstance.
					[e plainSymbol: aName asString]}]]}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitClassBodyClassCellWith___: e [
	"A class-body VALUE read of ``__class__'' (___readsAsClassBodyClassCell___),
	written through a ClassBuildEmitter so the text and the IR-built
	method-local class helper share it (plan P3.3c).  The body's own class
	does not exist yet, so CPython's ``__class__'' there is the ENCLOSING
	class's cell -- the class whose method the class statement sits in -- and
	a NameError when there is none (CallAst >> printEnclosingClassOn:)."

	CallAst ___enclosingClassRead___ ifNotNil: [:read |
		^ CallAst ___emitEnclosingClassRead___: read on: e].
	^ e paren: [
		e send: #'___signal___:' env: 1 to: [e var: 'NameError']
			with: {[e string: 'name ''__class__'' is not defined']}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitClassBodyDynamicReadWith___: e [
	"A class-body value read in a body that calls locals() or vars()
	(CallAst classBodyDynamicLocals), written through a ClassBuildEmitter so
	the text and the IR-built method-local class helper share it (plan P3.6):

	    ((<cls> @env1:___classBodyNameRead___: #'x') @env0:ifNil: [<read>])

	CPython reads every class-body name with LOAD_NAME, which asks the body's
	namespace first, so ``locals()['x'] = 43'' followed by ``y = x'' reads 43.
	Grail resolves the namespace half statically, which is exact only for a
	body whose bindings are all statements.  A write through the body's
	locals() binds a name no statement mentions in the per-class holder, so
	the read asks the class for it first, without walking the bases (LOAD_NAME
	never sees an inherited attribute), and otherwise reads the name as it
	would have been read: the class-body value read itself, entered again
	with the probe off.  See ___emitSmalltalkOn___:'s CLASS-BODY LOAD_NAME
	branch, which still writes this for the reads this description does not
	cover (a doit, a def built as a value); the text both write is the same."

	^ e paren: [
		e send: #'ifNil:' env: 0
			to: [e paren: [
				e send: #'___classBodyNameRead___:' env: 1
					to: [e var: CallAst ___classBeingCompiledVar___]
					with: {[e symbol: self ___mangledId___]}]]
			with: {[e block: [
				CallAst classBodyDynamicLocals: false.
				[self ___emitClassBodyValueWith___: e]
					ensure: [CallAst classBodyDynamicLocals: true]]]}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitClassBodyOwnCellWith___: e [
	"A read of the class's OWN implicit cell from a function scope written in
	its body (___readsAsClassBodyOwnCell___), through a ClassBuildEmitter so
	the text and the IR-built method-local class helper share it (plan P3.5):
	``__class__'' is the class being defined, filled once it exists, and
	``__classdict__'' its namespace.  The class is the variable the body is
	building it in, which the lambda's block closes over."

	| clsVar |
	clsVar := CallAst ___classBeingCompiledVar___.
	id asSymbol == #'__class__' ifTrue: [
		"CPython creates the cell for this read, so the class must bind one
		(ClassDefAst's ___grailBindClassCell___)."
		CallAst classNeedsClassCell: true.
		^ e paren: [e send: #'___grailOwnClassCellValue___' env: 1 to: [e var: clsVar]]].
	CallAst classNeedsClassDict: true.
	^ e paren: [e send: #'___grailClassDictCell___' env: 1 to: [e var: clsVar]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitClassBodyValueWith___: e [
	"A class-body VALUE read of this name -- an attribute value, a default, a
	bare expression -- written through a ClassBuildEmitter, so the class build
	makes it as text (ClassBuildTextEmitter, from ___emitSmalltalkOn___:) or as
	IR (ClassBuildIREmitter, from ___emitIRValueOn___: in a method-local class
	helper built through IR, plan P3.3) from ONE description.

	This is ___emitSmalltalkOn___:'s dispatcher for the reads
	___readsAsClassBodyValue___ admits, in the same order, with the branches
	that cannot fire there left out: no doit, no annotation or decorator scope,
	no nested function scope, and none of the ``__class__'' /
	``__classdict__'' / ``super'' spellings.  The locals()/vars() probe
	(classBodyDynamicLocals) is described here too, at the place
	___emitSmalltalkOn___: puts it (plan P3.6).  The text it
	writes is the text those branches wrote, byte for byte (the P3 trace diff
	proves it); each branch keeps its reason where it stands in
	___emitSmalltalkOn___:, and this method only names it.

	CPython's class body reads every name with LOAD_NAME: the class namespace,
	then the enclosing scopes.  Grail resolves the namespace half statically --
	a sibling def, a sibling @staticmethod, a nested class, a conditionally
	bound name, a prior class attribute -- each only once the statement that
	binds it has run (classBodyBoundNames), and the enclosing half as a method
	body does."

	| mangled clsVar |
	"``__debug__'' folds at optimize >= 1."
	((id asString = '__debug__') and: [self ___grailOptimizeLevel___ >= 1])
		ifTrue: [^ e var: 'false'].
	"A name the class body declared ``global'' is an explicit global of the
	scope and reads the globals only (Python/symtable.c:743-746), past a
	same-named local of the enclosing function, which the branches below
	would read: ``def f(): x = 1; class C: global x; y = x'' gave C.y the
	local 1 (#2353).  The annotation-scope read already knew it
	(___emitAnnotationScopeClassReadOn___:on:)."
	(self ___classBodyScope___ notNil
		and: [(self ___classBodyScope___ body globalNames ifNil: [#()]) includes: id asSymbol])
			ifTrue: [^ self ___emitModuleInstanceLoadOf___: id with: e].
	"The enclosing method's own receiver parameter, however it is spelled
	(___readsReceiverOfEnclosingMethod___:)."
	((((CallAst isSelfReference: id)
			and: [(self ___namesNoReceiver___: id) not])
		or: [self ___readsReceiverOfEnclosingMethod___: id])
		and: [(self ___isEnclosingComprehensionTarget___: id) not])
			ifTrue: [^ e var: 'self'].
	"A reserved-named enclosing local, under its transport identifier."
	((self ___enclosingFuncDeclaresReservedParam___: id)
		and: [self ___readsThroughClassCell___ not]) ifTrue: [
			^ self ___emitLocalRead___: (NameAst ___transportIdentifierFor___: id)
				guarded: (self ___guardedLocalNeedsCheck___: id) with: e].
	"A builtin read as a value; ``type'' is the class."
	self isFastPathBuiltinName ifTrue: [
		id asSymbol == #'type' ifTrue: [^ e var: 'type'].
		^ self ___emitBuiltinFirstClassRead___: id with: e].
	"``__module__'', ``__qualname__'' and ``__firstlineno__'', which CPython's
	class body binds before its first statement (#2346): the class's own
	binding, read where it lives, else the enclosing scopes' as for any name
	the namespace lacks."
	(CallAst inClassBodyValueEmit == true and: [self ___readsImplicitClassBodyName___])
		ifTrue: [
			^ e paren: [
				e send: #'ifNil:' env: 0
					to: [e paren: [
						e send: #'___classBodyDynamicRead___:' env: 1
							to: [e var: CallAst ___classBeingCompiledVar___]
							with: {[e symbol: id asString]}]]
					with: {[e block: [self ___emitModuleInstanceLoadOf___: id with: e]]}]].
	"A body that calls locals() or vars() asks the class first for a name bound
	behind codegen's back (plan P3.6): ___emitClassBodyDynamicReadWith___:."
	(CallAst classBodyDynamicLocals and: [CallAst inClassBodyValueEmit == true])
		ifTrue: [^ self ___emitClassBodyDynamicReadWith___: e].
	clsVar := CallAst ___classBeingCompiledVar___.
	mangled := self ___mangledId___.
	"A sibling-method ALIAS answers the original's function.  This and the
	class-namespace branches below fire only inside the class body's emit
	window, as the text's do: a method decorator applied after the body
	(___emitMethodDecoratorValueWith___:) reads its names here too, and there
	the class namespace is the decorator scope's, already tested."
	(CallAst inClassBodyValueEmit == true
		and: [CallAst classMethodAliasTargets notNil
		and: [(CallAst classMethodAliasTargets includesKey: id asSymbol)
		and: [CallAst classBodyBoundNames isNil
			or: [CallAst classBodyBoundNames includes: id asSymbol]]]])
		ifTrue: [
			^ e paren: [
				e send: #'___pyAttrLoad___:' env: 1 to: [e var: clsVar]
					with: {[e symbol: (CallAst classMethodAliasTargets at: id asSymbol) asString]}]].
	"The class namespace: a sibling def, a sibling @staticmethod, a nested
	class, a conditionally bound name, a prior class attribute."
	CallAst inClassBodyValueEmit == true ifTrue: [
		((CallAst classFunctionNames notNil
			and: [(CallAst classFunctionNames includes: mangled asSymbol)
			and: [CallAst classBodyBoundNames isNil
				or: [CallAst classBodyBoundNames includes: mangled asSymbol]]]))
			ifTrue: [^ self ___emitSiblingFunctionWith___: e].
		((CallAst classStaticFunctionNames notNil
			and: [(CallAst classStaticFunctionNames includes: mangled asSymbol)
			and: [CallAst classBodyBoundNames isNil
				or: [CallAst classBodyBoundNames includes: mangled asSymbol]]]))
			ifTrue: [
				"The staticmethod object, as CPython's namespace holds it
				(#2364); the def's own class-side method when no def of the
				body is found for it."
				self ___classBodySiblingDescriptorClass___ ifNotNil: [:w |
					^ self ___emitSiblingFunctionWith___: e].
				^ e paren: [
					e send: #'receiver:selector:' env: nil to: [e var: 'BoundMethod']
						with: {[e var: clsVar]. [e plainSymbol: mangled]}]].
		((CallAst classNestedClassNames notNil
			and: [(CallAst classNestedClassNames includes: mangled asSymbol)
			and: [CallAst classBodyBoundNames isNil
				or: [CallAst classBodyBoundNames includes: mangled asSymbol]]]))
			ifTrue: [
				^ e paren: [
					e send: #'___dynamicClassAttr___:' env: 1 to: [e var: clsVar]
						with: {[e symbol: self ___classBodyKey___]}]].
		(CallAst classBodyConditionalNames notNil
			and: [CallAst classBodyConditionalNames includes: mangled asSymbol])
			ifTrue: [
				^ e paren: [
					e send: #'ifNil:' env: 0
						to: [e paren: [
							e send: #'___classBodyDynamicRead___:' env: 1 to: [e var: clsVar]
								with: {[e symbol: self ___classBodyKey___]}]]
						with: {[e block: [self ___emitModuleInstanceLoadOf___: id with: e]]}]].
		((CallAst classAttrNames notNil
			and: [(CallAst classAttrNames includes: mangled asSymbol)
			and: [CallAst classBodyBoundNames isNil
				or: [CallAst classBodyBoundNames includes: mangled asSymbol]]]))
			ifTrue: [
				^ e paren: [
					e send: #'ifNil:' env: 0
						to: [e paren: [e send: mangled env: nil to: [e var: clsVar]]]
						with: {[e block: [self ___emitModuleInstanceLoadOf___: id with: e]]}]]].
	"The enclosing scopes, as a method body reads them: a same-module
	function (dynamic slot first), a module name, a late-bound free name."
	(CallAst moduleFunctionNames notNil
		and: [(CallAst moduleFunctionNames includes: id asSymbol)
		and: [(self ___localBindingShadows___: id) not]])
		ifTrue: [^ self ___emitModuleFunctionReadWith___: e].
	((self isModuleScopeName: id)
		and: [((self ___pythonLocalInEnclosingFunctions___: id)
			or: [self ___isEnclosingComprehensionTarget___: id]) not])
		ifTrue: [^ self ___emitModuleInstanceLoadOf___: id with: e].
	((self isVariableIsDeclared: id) not
		and: [(self ___isEnclosingComprehensionTarget___: id) not
		and: [(self class isResolvableSymbol: id asSymbol) not]])
		ifTrue: [
			(self class isFastPathBuiltinName: id asSymbol)
				ifTrue: [^ self ___emitBuiltinFirstClassRead___: id with: e].
			^ self ___emitModuleInstanceLoadOf___: id with: e].
	"A name the class body binds is a local of the body, whose LOAD_NAME
	skips every enclosing function (___classBodyBindsLocally___, #2431): the
	globals, then the builtins, as the late module-name read below."
	((self ___readsThroughClassCell___
		or: [self ___pythonLocalInEnclosingFunctions___: id])
		and: [CallAst inClassBodyValueEmit == true
		and: [self ___classBodyBindsLocally___]]) ifTrue: [
			(self class isFastPathBuiltinName: id asSymbol)
				ifTrue: [^ self ___emitBuiltinFirstClassRead___: id with: e].
			^ self ___emitModuleInstanceLoadOf___: id with: e].
	"A local of a function beyond the enclosing method's class: its cell."
	self ___readsThroughClassCell___ ifTrue: [
		CallAst addCapturedClassName: id.
		^ e paren: [e classCell: id]].
	"A local of the enclosing method (a temp of the helper)."
	(self ___pythonLocalInEnclosingFunctions___: id) ifTrue: [
		^ self ___emitLocalRead___: id asString
			guarded: (self ___guardedLocalNeedsCheck___: id) with: e].
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ e var: id asString].
	"Late module-name binding -- in the class body's emit window only, as the
	text's; a method decorator applied after the body reads the bare name."
	(CallAst inClassBodyValueEmit == true
		and: [(self class isResolvableSymbol: id asSymbol) not]) ifTrue: [
		self isFastPathBuiltinName ifTrue: [
			id asSymbol == #'type' ifTrue: [^ e var: 'type'].
			^ self ___emitBuiltinFirstClassRead___: id with: e].
		^ self ___emitModuleInstanceLoadOf___: id with: e].
	^ e var: id asString

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitDoitClassBodyValueWith___: e [
	"The text's EXEC/EVAL CLASS-BODY read of this name (___emitSmalltalkOn___,
	the branch for a class body with no module class), through a
	ClassBuildEmitter, for the IR-built body of a class a doit defines (plan
	P5.4): the class namespace -- a sibling def, a sibling @staticmethod, a
	nested class, a conditionally bound name, a prior class attribute, the
	implicit ``__module__'' and the like -- then the doit's scope
	(___emitDoitEnclosingScopeLoadOf___:with:).  ___doitClassBodyReadKind___
	says which."

	| kind clsVar mangled |
	kind := self ___doitClassBodyReadKind___.
	clsVar := CallAst ___classBeingCompiledVar___.
	mangled := self ___mangledId___.
	kind == #implicit ifTrue: [
		^ e paren: [
			e send: #'ifNil:' env: 0
				to: [e paren: [
					e send: #'___classBodyDynamicRead___:' env: 1 to: [e var: clsVar]
						with: {[e symbol: id asString]}]]
				with: {[e block: [self ___emitDoitEnclosingScopeLoadOf___: id with: e]]}]].
	kind == #sibling ifTrue: [^ self ___emitSiblingFunctionWith___: e].
	kind == #static ifTrue: [
		self ___classBodySiblingDescriptorClass___ ifNotNil: [:w |
			^ self ___emitSiblingFunctionWith___: e].
		^ e paren: [
			e send: #'receiver:selector:' env: nil to: [e var: 'BoundMethod']
				with: {[e var: clsVar]. [e plainSymbol: mangled]}]].
	kind == #nested ifTrue: [
		^ e paren: [
			e send: #'___dynamicClassAttr___:' env: 1 to: [e var: clsVar]
				with: {[e symbol: self ___classBodyKey___]}]].
	"A conditionally-bound name: what the class itself holds, which an
	unconditional binding of it is too, then the doit's scope -- as the
	module class body reads one (___emitClassBodyValueWith___:, #3639)."
	kind == #conditional ifTrue: [
		^ e paren: [
			e send: #'ifNil:' env: 0
				to: [e paren: [
					e send: #'___classBodyDynamicRead___:' env: 1 to: [e var: clsVar]
						with: {[e symbol: self ___classBodyKey___]}]]
				with: {[e block: [self ___emitDoitEnclosingScopeLoadOf___: id with: e]]}]].
	kind == #attr ifTrue: [
		^ e paren: [
			e send: #'ifNil:' env: 0
				to: [e paren: [e send: mangled env: nil to: [e var: clsVar]]]
				with: {[e block: [self ___emitDoitEnclosingScopeLoadOf___: id with: e]]}]].
	^ e paren: [
		e send: #'ifNil:' env: 0
			to: [e paren: [
				e send: #'___classBodyDynamicRead___:' env: 1 to: [e var: clsVar]
					with: {[e symbol: mangled]}]]
			with: {[e block: [self ___emitDoitEnclosingScopeLoadOf___: id with: e]]}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitDoitEnclosingScopeLoadOf___: aSymbol with: e [
	"emitDoitEnclosingScopeLoad:on:, through a ClassBuildEmitter (plan P5.4):
	the doit's scope, past exec()'s separate locals where a class body must
	not see them (#3636); the scope's own slot for a name the doit binds;
	otherwise the name resolved at run time through the scope, else NameError."

	self ___classBodyReadsPastDoitLocals___ ifTrue: [
		^ e paren: [
			e send: #'___resolveDoitGlobalPastLocals___:scope:' env: 0 to: [e var: 'NameError']
				with: {[e string: (NameAst ___bindingKeyFor___: aSymbol)]. [e var: '___pyGlobals___']}]].
	((self isModuleVariableName: aSymbol)
		or: [CallAst moduleFunctionNames notNil
			and: [CallAst moduleFunctionNames includes: aSymbol asSymbol]])
		ifTrue: [^ e var: aSymbol asString].
	((ModuleAst compilingDoitScope) notNil
		and: [((ModuleAst compilingDoitScope) resolveSymbol: #'___pyGlobals___') notNil])
			ifTrue: [
				^ e paren: [
					e send: #'___resolveDoitGlobal___:scope:' env: 0 to: [e var: 'NameError']
						with: {[e string: (NameAst ___bindingKeyFor___: aSymbol)]. [e var: '___pyGlobals___']}]].
	^ e paren: [
		e send: #'___resolveBuiltinOrSignal___:' env: 0 to: [e var: 'NameError']
			with: {[e string: (NameAst ___bindingKeyFor___: aSymbol)]}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitGlobalReadOn___: aStream [
	"This name read from the GLOBALS, then builtins, in a form no enclosing
	function's binding of it can shadow: the module instance's attribute, or
	in a DOIT the exec's scope slot through its handle, as a ``global''
	declaration reads it (the declared-global branch of
	___emitSmalltalkOn___:), and then the exec's globals as the code runs
	(NameError class >> ___resolveDoitGlobal___:scope:), so a global the exec's
	caller binds afterwards is seen too (test_type_params
	test_explicit_global_with_no_static_bound).  It is what an annotation scope
	falls back to for a name its class binds.  Compiling neither, it is the
	read the name would have had."

	| moduleClass |
	(ModuleAst compilingDoitScope notNil
		and: [(ModuleAst compilingDoitScope resolveSymbol: #'___pyGlobals___') notNil])
			ifTrue: [
				aStream
					nextPutAll: '((___pyGlobals___ @env0:at: #''';
					nextPutAll: (NameAst doitScopeNameFor: self ___mangledId___ asSymbol) asString;
					nextPutAll: ''' otherwise: nil) @env0:ifNil: [NameError @env0:___resolveDoitGlobal___: ''';
					nextPutAll: (NameAst ___bindingKeyFor___: self ___mangledId___);
					nextPutAll: ''' scope: ___pyGlobals___])'.
				^ self].
	moduleClass := CallAst moduleClassBeingCompiled.
	moduleClass isNil ifTrue: [^ self ___emitOrdinaryReadOn___: aStream].
	self
		emitModuleAttrLoad: self ___mangledId___
		receiverExpr: CallAst ___moduleInstanceSource___
		on: aStream

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRAnnotationScopeClassRead___: aClassDef on: aBuilder [
	"___emitAnnotationScopeClassReadOn___:on: in IR, for a PEP 695 annotation
	scope written in the body of a method-local class whose helper is built
	through IR (plan P3.5): a type parameter's bound or default, an alias's
	value, a generic method's or class's scope function.  The class namespace
	first, through the variable the helper builds the class in --
	``((<cls> @env1:___annotationScopeValueFor___: #'x') ifNil: [...])'',
	the ifNil: inlined as the text's compiles -- then, for a name the class
	body binds or declares ``global'', the module's globals; any other name
	reads as it would have outside the annotation scope."

	| moduleRead probe |
	"In a DOIT the globals are the exec's, read as ___emitGlobalReadOn___:
	reads them there: a class a doit defines has no module (plan P5.4)."
	moduleRead := (ModuleAst compilingDoitScope notNil and: [aBuilder doitGlobalsVar notNil])
		ifTrue: [[self ___emitIRDoitGlobalReadOn___: aBuilder]]
		ifFalse: [[
			aBuilder
				send: #'___moduleAttrLoad___:'
				to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
				with: { aBuilder obj: (NameAst ___bindingKeyFor___: self ___mangledId___) }
				env: 1]].
	((aClassDef body globalNames ifNil: [#()]) includes: id asSymbol)
		ifTrue: [^ moduleRead value].
	probe := aBuilder
		send: #'___annotationScopeValueFor___:'
		to: (aBuilder classBuildEmitter valueOf: [
			aBuilder classBuildEmitter var: aClassDef ___stVarName___])
		with: { aBuilder obj: self ___mangledId___ asSymbol }
		env: 1.
	^ aBuilder ifNilValue: probe then: [
		(aClassDef ___annotationScopeNames___ includes: self ___mangledId___ asSymbol)
			ifTrue: [aBuilder add: moduleRead value]
			ifFalse: [
				| savedScope savedSuppressed |
				savedScope := CallAst methodAnnotationClassScope.
				savedSuppressed := CallAst annotationScopeReadsSuppressed.
				CallAst methodAnnotationClassScope: nil.
				CallAst annotationScopeReadsSuppressed: true.
				[aBuilder add: (self ___emitIRValueOn___: aBuilder)] ensure: [
					CallAst methodAnnotationClassScope: savedScope.
					CallAst annotationScopeReadsSuppressed: savedSuppressed]]]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRBuiltinValueReadOn___: aBuilder [
	"emitBuiltinFirstClassRead:on: (cut 68) -- a builtin FUNCTION read as a
	value (``f = len'', ``map(len, xs)''):
	    (((Python @env0:at: #builtins) @env0:___instance___) @env1:___globalAt___: #len
	        otherwise: [BoundMethod receiver: ((Python @env0:at: #builtins) @env0:___instance___)
	                                 selector: #len])
	The chain probes the module's dynamic slot first (a runtime
	``builtins.len = fake'' and the cached wrap both live there, so ``len is
	len'' holds) and wraps on a miss -- the block is a real block, evaluated
	only on the miss, as the text's."

	| builtinsInst |
	"UNDER A ``__builtins__'' OVERRIDE (an exec'd doit, plan P5.2, decision D2)
	the chain below reads the one real builtins singleton, which is what the
	caller replaced: the runtime resolver reads the override instead, and
	raises NameError when it has no such name -- the text's spelling
	(___emitBuiltinFirstClassRead___:with:)."
	self ___builtinsAreOverridden___ ifTrue: [
		aBuilder atNode: self.
		^ aBuilder send: #'___resolveBuiltinOrSignal___:' to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: id asString } env: 0].
	builtinsInst := [aBuilder send: #'___instance___'
		to: (aBuilder send: #at: to: (aBuilder globalNamed: #Python)
			with: { aBuilder obj: #builtins } env: 0)
		with: { } env: 0].
	aBuilder atNode: self.
	^ aBuilder
		send: #'___globalAt___:otherwise:'
		to: builtinsInst value
		with: { aBuilder obj: id asSymbol.
			aBuilder inBlockDo: [aBuilder add: (aBuilder
				send: #receiver:selector: to: (aBuilder globalNamed: #BoundMethod)
				with: { builtinsInst value. aBuilder obj: id asSymbol } env: 0)] }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRDoitGlobalReadOn___: aBuilder [
	"A DOIT's run-time read of a name no leaf of its scope answers (plan P5.1):
	``NameError @env0:___resolveDoitGlobal___: 'x' scope: ___pyGlobals___'' --
	the exec's scope while it runs, then the globals dict it was handed, then
	builtins -- as emitDoitEnclosingScopeLoad:on: spells it, so a function the
	doit defines sees a global bound after it was compiled.  A doit with no
	``___pyGlobals___'' handle (refused before an IR build) would take the
	builtins resolver, as the text's does."

	| globals key |
	key := NameAst ___bindingKeyFor___: id.
	aBuilder atNode: self.
	globals := aBuilder doitGlobalsVar.
	globals isNil ifTrue: [
		^ aBuilder
			send: #'___resolveBuiltinOrSignal___:' to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: key } env: 0].
	^ aBuilder
		send: #'___resolveDoitGlobal___:scope:' to: (aBuilder globalNamed: #NameError)
		with: { aBuilder obj: key. globals } env: 0

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRMethodAnnotationClassScopeReadOn___: aBuilder [
	"___emitMethodAnnotationClassScopeReadOn___: in IR, for a method annotation
	in a class's annotations table built through IR (MethodAnnotationsTable):
	the class the table runs on is the method's receiver.  A def the body binds
	reads as what the namespace holds for it, ``(self @env1:___classBodySiblingValue___:
	#'f')''; any other name is ``((self @env1:___annotationScopeValueFor___:
	#'x') ifNil: [<the global read>])'', the ifNil: inlined as the text's
	compiles, and the global read the module instance's attribute, as
	___emitGlobalReadOn___: writes it outside an exec().

	Sent to the class build's variable instead of ``self'' in a value def's
	annotate block, as the text is (CallAst methodAnnotationClassReceiver)."

	| sym probe moduleClass receiver |
	sym := self ___mangledId___ asSymbol.
	aBuilder atNode: self.
	receiver := [CallAst methodAnnotationClassReceiver
		ifNil: [aBuilder selfNode]
		ifNotNil: [:var |
			aBuilder classBuildEmitter valueOf: [aBuilder classBuildEmitter var: var]]].
	(CallAst classFunctionNames notNil and: [CallAst classFunctionNames includes: sym])
		ifTrue: [
			^ aBuilder send: #'___classBodySiblingValue___:' to: receiver value
				with: { aBuilder obj: sym } env: 1].
	moduleClass := CallAst moduleClassBeingCompiled.
	moduleClass isNil ifTrue: [
		^ self error: 'a method annotation''s class-namespace read with no module class'].
	probe := aBuilder send: #'___annotationScopeValueFor___:' to: receiver value
		with: { aBuilder obj: sym } env: 1.
	^ aBuilder ifNilValue: probe then: [
		aBuilder add: (aBuilder
			send: #'___moduleAttrLoad___:'
			to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
			with: { aBuilder obj: sym }
			env: 1)]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRModuleFunctionReadOn___: aBuilder [
	"printSmalltalkOn:'s read of a same-module top-level FUNCTION inside a
	method (cut 50) -- the dynamic-slot-first shape:

	    (((<Mod> @env0:___instance___) @env0:dynamicInstVarAt: #'f')
	        @env0:ifNil: [(<Mod> @env0:___instance___) @env1:___functionHandleFor___: #'f'])
	        @env0:___resolvedGlobal___

	The slot is probed FIRST because a module-level decorator stores its
	wrapper there.  A miss asks the module for the function's handle
	(module >> ___functionHandleFor___:), which caches it in the slot only
	where that store writes nothing committed (issue #851).  This read used to
	mint the handle and store it in the slot itself, so the first call a
	method of a DEPLOYED module made to a function its body never read wrote
	the committed module, and the session could no longer commit cleanly."

	| modInst probe |
	modInst := [CallAst ___irModuleInstanceNodeOn___: aBuilder].
	aBuilder atNode: self.
	probe := aBuilder send: #dynamicInstVarAt: to: modInst value
		with: { aBuilder obj: id asSymbol } env: 0.
	"The value read goes through ___resolvedGlobal___ (#2166): a def whose
	statement has not run holds a GrailUnboundDef, which answers the builtin
	or raises NameError; any other value answers itself."
	^ aBuilder send: #'___resolvedGlobal___' to: (aBuilder ifNilValue: probe then: [
		aBuilder add: (aBuilder send: #'___functionHandleFor___:' to: modInst value
			with: { aBuilder obj: id asSymbol } env: 1)]) with: #() env: 0

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRValueCoreOn___: aBuilder [
	"A local reads its registered leaf; a module name loads through the module
	instance (``(self @env1:___moduleAttrLoad___: #'name')'', which probes
	dynamic-instVar storage, falls through to class-method lookup, and raises
	NameError on miss -- emitModuleAttrLoad:'s shape); a resolvable global
	reads its symbol-list association, as the bare identifier compiles to."

	| kind |
	aBuilder atNode: self.
	"``__debug__'' is a compile-time False at optimize >= 1, as the text's
	emitters fold it (___emitSmalltalkOn___:), in a class body or not: the
	level belongs to this one compile, and the builtins value is everyone's.
	Asked from plan P5.3, when a doit compiled with a level began to build
	through IR."
	(id asSymbol == #'__debug__'
		and: [(ctx isKindOf: LoadAst) and: [self ___grailOptimizeLevel___ >= 1]])
			ifTrue: [^ aBuilder falseLit].
	"A free read in the top-level code of an exec() / eval() handed a LIVE
	mapping, resolved as it runs, in LOAD_NAME order: the text's first doit
	branch (___readsDoitLiveMapping___), the same send."
	self ___readsDoitLiveMapping___ ifTrue: [
		^ aBuilder
			send: #'___resolveDoitName___:' to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: id asString } env: 0].
	"A METHOD annotation's read of a name its class body binds, in a class's
	annotations table built through IR: the class namespace first, as the
	text's ___emitSmalltalkOn___: reads it (___readsMethodAnnotationClassScope___)."
	self ___readsMethodAnnotationClassScope___ ifTrue: [
		^ self ___emitIRMethodAnnotationClassScopeReadOn___: aBuilder].
	"A read in the DECORATORS or DEFAULTS of a def a method-local class helper
	builds as a value (a def in a class-body ``if'', loop, ``try'' or
	``with''): evaluated in the class body, where CPython evaluates them, so a
	class-body value read -- asked with the value-def window closed, which
	otherwise marks every read under the def as the def's own (plan P3.7).
	So is a read in its ANNOTATIONS, which CPython evaluates in a scope that
	sees the class namespace (#2997): left in the window, ``def f(self, x:
	Inner)'' in a class-body ``if'' read Inner from the module and raised
	NameError when its annotations were asked for.
	The text reads these through ___emitSmalltalkOn___:'s class-body branches."
	(aBuilder classBuildEmitter notNil
		and: [CallAst classBodyValueDefNode notNil
		and: [(CallAst classBodyValueDefNode ___valueDefHeaderContains___: self)
			or: [CallAst classBodyValueDefNode ___valueDefAnnotationsContain___: self]]]) ifTrue: [
			| savedValueDef |
			savedValueDef := CallAst classBodyValueDefNode.
			CallAst classBodyValueDefNode: nil.
			[self ___readsAsClassBodyValue___ ifTrue: [
				^ aBuilder classBuildEmitter valueOf: [
					self ___emitClassBodyValueWith___: aBuilder classBuildEmitter]]]
				ensure: [CallAst classBodyValueDefNode: savedValueDef]].
	"A CLASS-BODY VALUE READ in a method-local class helper built through IR
	(plan P3.3): the class-body read the text writes, through the helper's
	ClassBuildIREmitter -- one description, two outputs."
	(aBuilder classBuildEmitter notNil and: [self ___readsAsClassBodyValue___]) ifTrue: [
		^ aBuilder classBuildEmitter valueOf: [
			self ___emitClassBodyValueWith___: aBuilder classBuildEmitter]].
	"...and in the body of a class a DOIT defines (plan P5.4).  A name the body
	declares ``global'' is the exec's, even where an enclosing def binds it."
	(aBuilder classBuildEmitter notNil
		and: [ModuleAst compilingDoitScope notNil
		and: [CallAst moduleClassBeingCompiled isNil
		and: [(ctx isKindOf: LoadAst)
		and: [CallAst inClassBodyValueEmit == true
		and: [self ___inNestedScopeWithinClassBody___ not
		and: [self ___classBodyScope___ notNil
		and: [(self ___classBodyScope___ body globalNames ifNil: [#()])
			includes: id asSymbol]]]]]]]) ifTrue: [
				"...past the exec's separate locals, as a declared global is read
				at the top level (___readsDeclaredGlobalPastDoitLocals___)."
				aBuilder doitGlobalsVar isNil ifTrue: [^ self ___emitIRDoitGlobalReadOn___: aBuilder].
				aBuilder atNode: self.
				^ aBuilder
					send: #'___resolveDoitGlobalPastLocals___:scope:' to: (aBuilder globalNamed: #NameError)
					with: { aBuilder obj: (NameAst ___bindingKeyFor___: id). aBuilder doitGlobalsVar } env: 0].
	"A body that can
	bind names behind codegen's back -- locals(), vars(), a bare exec, or a
	namespace from a metaclass's __prepare__ -- asks the namespace first, as
	the text's CLASS-BODY LOAD_NAME branch does, then reads as it otherwise
	would (that read re-entered with the probe off)."
	(aBuilder classBuildEmitter notNil
		and: [ModuleAst compilingDoitScope notNil
		and: [CallAst moduleClassBeingCompiled isNil
		and: [(ctx isKindOf: LoadAst)
		and: [CallAst classBodyDynamicLocals
		and: [CallAst classBeingCompiled notNil
		and: [CallAst inClassBodyValueEmit == true
		and: [self ___inNestedScopeWithinClassBody___ not]]]]]]]) ifTrue: [
			| probe |
			aBuilder atNode: self.
			probe := aBuilder
				send: #'___classBodyNameRead___:'
				to: (aBuilder classBuildEmitter valueOf: [
					aBuilder classBuildEmitter var: CallAst ___classBeingCompiledVar___])
				with: { aBuilder obj: self ___mangledId___ asSymbol }
				env: 1.
			^ aBuilder ifNilValue: probe then: [
				CallAst classBodyDynamicLocals: false.
				[aBuilder add: (self ___emitIRValueOn___: aBuilder)]
					ensure: [CallAst classBodyDynamicLocals: true]]].
	"...and the text's doit class-body read, through the helper's
	ClassBuildIREmitter."
	(aBuilder classBuildEmitter notNil and: [self ___doitClassBodyReadKind___ notNil]) ifTrue: [
		^ aBuilder classBuildEmitter valueOf: [
			self ___emitDoitClassBodyValueWith___: aBuilder classBuildEmitter]].
	"...and a read in a class-body METHOD DECORATOR (plan P3.3c)."
	(aBuilder classBuildEmitter notNil and: [self ___readsAsMethodDecoratorValue___]) ifTrue: [
		^ aBuilder classBuildEmitter valueOf: [
			self ___emitMethodDecoratorValueWith___: aBuilder classBuildEmitter]].
	(aBuilder classBuildEmitter notNil and: [self ___readsAsClassBodyClassCell___]) ifTrue: [
		^ aBuilder classBuildEmitter valueOf: [
			self ___emitClassBodyClassCellWith___: aBuilder classBuildEmitter]].
	"...and, from a lambda or generator expression in a class-body value, the
	class's OWN ``__class__'' / ``__classdict__'' cell (plan P3.5)."
	(aBuilder classBuildEmitter notNil and: [self ___readsAsClassBodyOwnCell___]) ifTrue: [
		^ aBuilder classBuildEmitter valueOf: [
			self ___emitClassBodyOwnCellWith___: aBuilder classBuildEmitter]].
	"...and a read in a PEP 695 annotation scope written in the class body,
	which sees the class namespace (plan P3.5)."
	aBuilder classBuildEmitter notNil ifTrue: [
		self ___annotationScopeClass___ ifNotNil: [:classDef |
			^ self ___emitIRAnnotationScopeClassRead___: classDef on: aBuilder]].
	"``__class__'' in a def a method-local class helper builds INLINE (plan
	P3.5) -- one in a class-body ``if'', or the method a PEP 695 scope function
	there returns -- is the class's build variable, as the text's
	printDefiningClassOn: reads it there (CallAst class >>
	___printClassObjectOn___:cellSelector:), with the same cell wrapper when the
	cell can be rebound."
	((ctx isKindOf: LoadAst)
		and: [id asSymbol == #'__class__'
		and: [aBuilder classBuildEmitter notNil
		and: [CallAst classBodyValueDefNode notNil
		and: [CallAst ___emitsInlineInClassBuild___
		and: [(self ___declaredInEnclosingFunction___: #'__class__') not
			or: [self ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__']]]]]])
		ifTrue: [
			| classRead |
			CallAst classNeedsClassCell: true.
			CallAst ___recordClassCellMethod___.
			classRead := aBuilder classBuildEmitter valueOf: [
				aBuilder classBuildEmitter var: CallAst ___classBeingCompiledVar___].
			CallAst classCellRebindable ifTrue: [
				classRead := aBuilder send: #'___grailClassCellValue___' to: classRead with: { } env: 1].
			^ classRead].
	self ___irIsSelfReceiver___ ifTrue: [^ aBuilder selfNode].
	"A ``global''-declared name is a MODULE binding for that whole scope --
	never a local -- so the declaration has to be tested BEFORE the leaf.
	Usually there is no leaf to confuse it: the parser strips a declared global
	from ``writes'', so ``global x; x = 1'' registers none and the store and the
	read both route to the module already (cut 69).  An except-as / with-as
	TARGET is different: the parser records it in body.variables whichever way
	it is declared, so a leaf DOES exist, and the branch below would read that
	temp -- nil, because the store went to the module -- instead of the module
	variable.  ``except ZeroDivisionError as e'' under ``global e'' therefore
	read None where CPython reads the exception (test.test_global
	test_caught_exception; the store half is ___emitIRModuleScopeStoreOf___:)."
	"...and in a DOIT, where the globals are the exec's: a def the doit holds
	that declares the name ``global'' reads it from the exec's scope while the
	exec runs, then from the globals dict it was handed, then builtins
	(NameError class >> ___resolveDoitGlobal___:scope:).  The text's
	``global'' branch, and its comprehension-target exception, decide when."
	((ctx isKindOf: LoadAst)
		and: [ModuleAst compilingDoitScope notNil
		and: [(self ___isEnclosingComprehensionTarget___: id) not
		and: [(self ___globalDeclarationWinsFor___: id)
		and: [self ___readsDeclaredGlobalPastDoitLocals___ not]]]])
		ifTrue: [^ self ___emitIRDoitGlobalReadOn___: aBuilder].
	(self ___readsPastDoitLocals___ and: [aBuilder doitGlobalsVar notNil]) ifTrue: [
		| globals |
		aBuilder atNode: self.
		globals := aBuilder doitGlobalsVar.
		^ aBuilder
			send: #'___resolveDoitGlobalPastLocals___:scope:' to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: id). globals } env: 0].
	(CallAst moduleClassBeingCompiled notNil
		and: [self ___nearestEnclosingFunctionDeclaresGlobal___: id asSymbol])
		ifTrue: [
			| recv |
			recv := CallAst classBeingCompiled notNil
				ifTrue: [CallAst ___irModuleInstanceNodeOn___: aBuilder]
				ifFalse: [aBuilder selfNode].
			aBuilder atNode: self.
			^ aBuilder
				send: #'___moduleAttrLoad___:' to: recv
				with: { aBuilder obj: (NameAst ___bindingKeyFor___: id) }].
	"Tested before the leaf for the same reason the ``global'' declaration above
	is: ``nonlocal __class__'' names the class's shared cell for the whole
	scope, never this frame's temp -- and a temp IS registered for it, so the
	leaf would otherwise win and read nil."
	(((aBuilder leafFor: id asSymbol) notNil)
		and: [(id asSymbol == #'__class__'
			and: [self ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__']) not
		and: [(self ___readsEnclosingDefPastDoitLeaf___: aBuilder) not]])
		ifTrue: [
		| read |
		"A carried capture's seeded copy in a method-local class helper is read
		through its reader block, from the class body and from every scope the
		helper builds inside it (plan P3.5, #2292): see ClassBuildIREmitter >>
		carriedLeaf:cell:setter:."
		read := (aBuilder classBuildEmitter notNil
				ifTrue: [aBuilder classBuildEmitter readOfCarriedLeaf: (aBuilder leafFor: id asSymbol)])
			ifNil: [aBuilder localVar: id asSymbol].
		"Two reasons a local read carries the text's unbound guard ``(x ifNil:
		[UnboundLocalError ___signalUnbound___: #x])'', the ifNil: inlined as
		the text relies on.  (cut 72) The def's own flow proof failed, so every
		body local and every deleted parameter is guarded, exactly as the text
		guards every such read.  (cut 64) The read is a FREE variable inside a
		nested def's closure block: the enclosing def's proof covers only the
		def statement's moment, and the binding can be emptied afterwards --
		``del x'' in the enclosing body, or ``del cell.cell_contents'' through
		__closure__ -- where CPython raises at the closure's next read.  A
		closure's OWN locals keep the bare read: its own walk proved them."
		"A DOIT's scope name is a third: its slot is pre-created unbound
		(ModuleAst >> ensureModuleScope:), and a ``del'' can empty it, so every
		read of it is guarded, at any depth, as the text guards it
		(___emitSmalltalkOn___:'s last doit branch)."
		((aBuilder guardsLocal: id asSymbol)
			or: [(aBuilder isDoitScopeLeaf: (aBuilder leafFor: id asSymbol))
			or: [aBuilder inNestedFunction and: [self ___irFreeReadNeedsGuard___]]])
				ifFalse: [^ read].
		^ aBuilder ifNilValue: read then: [
			aBuilder add: (self ___irUnboundReadSignalWith___: aBuilder)]].
	kind := self ___irNonLocalLoadKind___: Set new.
	kind == #module ifTrue: [
		^ aBuilder
			send: #'___moduleAttrLoad___:'
			to: aBuilder selfNode
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: id) }].
	kind == #moduleInstance ifTrue: [
		"Inside a METHOD ``self'' is the Python instance, so the module name
		loads through the module singleton -- the text's ``(<ModuleClass>
		@env0:___instance___) @env1:___moduleAttrLoad___: #name''."
		^ aBuilder
			send: #'___moduleAttrLoad___:'
			to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: id) }].
	kind == #moduleFunction ifTrue: [^ self ___emitIRModuleFunctionReadOn___: aBuilder].
	kind == #builtinValue ifTrue: [^ self ___emitIRBuiltinValueReadOn___: aBuilder].
	kind == #dunderClass ifTrue: [
		"printDefiningClassOn: for a module-scope class: ``((<Mod>
		@env0:___instance___) @env1:<ClassName>)'', wrapped in
		``@env1:___grailClassCellValue___'' when the cell can be rebound."
		| classRead |
		classRead := (CallAst ___irModuleClassCellKeyFor___: aBuilder)
			ifNil: [
				aBuilder
					send: (CallAst ___moduleClassReadSelector___: CallAst classBeingCompiled asString) asSymbol
					to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
					with: { } env: 1]
			ifNotNil: [:key |
				"In a method of the class, the cell its class statement stored
				(#2388), read as a method-local class's ``__class__'' is."
				aBuilder
					send: #'___dunderClassCell___:of:' to: aBuilder selfNode
					with: { aBuilder obj: key. aBuilder definingClassNode }
					env: 1].
		CallAst classCellRebindable ifTrue: [
			classRead := aBuilder send: #'___grailClassCellValue___' to: classRead with: { } env: 1].
		^ classRead].
	kind == #dunderClassCell ifTrue: [
		"``(self @env1:___dunderClassCell___: #'<the statement key>' of: <the
		defining class>)'' -- printClassObjectOn:cellSelector:'s method-local
		branch.

		___localDunderClassCellRead___ is what makes ClassDefAst emit the cell
		store, so it fires here exactly as it does on the text branch; without it the
		class carries no ___cell_<Cls>___ and the read finds nothing.

		AND THE REBINDABLE WRAPPER APPLIES HERE TOO.  This arm used to
		decline it, reasoning that the read ``already goes through the cell,
		which is the thing a rebind changes''.  It does not: the two sends
		ask different questions.  ``___dunderClassCell___:'' answers the cell's
		OWNER -- the class -- and ``___grailClassCellValue___'' answers what the
		cell HOLDS, which is the class until something rebinds it.  So the
		one-send form is right for every class whose cell is never written
		and silently wrong for one that is: ``nonlocal __class__; __class__ =
		'shadowed' '' stored the cell and the read handed back the class
		(SuperTwoArgLocalTestCase>>testExplicitLocalShadowsClassNameCell,
		flag-on only).  The text has no such split -- both arms go through
		___printClassCellReadOn___:selector:around:, whose whole purpose is
		that the two class expressions ``cannot end up disagreeing about
		whether the cell matters'' -- so this is the same guard the arm above
		applies, on the same flag."
		| classRead |
		CallAst classNeedsClassCell: true.
		CallAst ___recordClassCellMethod___.
		"In a def a method-local class helper builds inline (plan P3.5), the
		class's build variable, as the text reads it there
		(CallAst class >> ___printClassObjectOn___:cellSelector:)."
		classRead := (CallAst ___emitsInlineInClassBuild___ and: [aBuilder classBuildEmitter notNil])
			ifTrue: [
				aBuilder classBuildEmitter valueOf: [
					aBuilder classBuildEmitter var: CallAst ___classBeingCompiledVar___]]
			ifFalse: [
				"The class statement's own cell, not the name-binding one
				(CallAst class >> localClassCellKey)."
				CallAst ___localDunderClassCellRead___.
				aBuilder
					send: #'___dunderClassCell___:of:' to: aBuilder selfNode
					with: {
						aBuilder obj: CallAst ___localDunderClassCellKey___ asSymbol.
						aBuilder definingClassNode }
					env: 1].
		CallAst classCellRebindable ifTrue: [
			classRead := aBuilder
				send: #'___grailClassCellValue___' to: classRead with: { } env: 1].
		^ classRead].
	kind == #superClass ifTrue: [^ aBuilder globalNamed: #Super].
	kind == #superShadowed ifTrue: [
		"``((<Mod> @env0:___instance___ @env1:___grailShadowedSuper___) ifNil:
		[Super])'' -- the text's shape exactly, ifNil: inlined as source
		compilation inlines it.  The probe answers a value mock.patch set on the
		module long after its body was compiled, which is why this is a run-time
		read and not a compile-time choice."
		| probe |
		probe := aBuilder
			send: #'___grailShadowedSuper___'
			to: (CallAst ___irModuleInstanceNodeOn___: aBuilder)
			with: { } env: 1.
		^ aBuilder ifNilValue: probe then: [
			aBuilder add: (aBuilder globalNamed: #Super)]].
	kind == #classCell ifTrue: [
		"A CLASS-METHOD CLOSURE CELL: a read of an enclosing function's local
		from inside a class method's body.  The method has no home context, so
		the enclosing temp is unreachable; the class emit stores each captured
		name on the class at DEFINITION time and the read takes it from there
		(PyMethodIRBuilder >> classCell:).

		NO ``CallAst addCapturedClassName:'' here, deliberately, and the reason
		is a sequencing one worth stating.  That registration is what makes the
		class emit store the cell at all, and it has to happen BEFORE the emit
		writes its cell stores -- but an IR method is built at the seam's
		registration point or later, by which time those stores are already
		written.  It is not needed: a class-body method's TEXT TWIN is generated
		whatever path builds it (it is the fallback literal of its own
		___irInstallDef: statement), and the text branch fires the registration
		as it runs.  Same argument as #dunderClass above; if the twin ever stops
		being generated, both break together."
		^ aBuilder classCell: id].
	kind == #global ifTrue: [^ aBuilder globalNamed: id asSymbol].
	kind == #doitGlobal ifTrue: [^ self ___emitIRDoitGlobalReadOn___: aBuilder].
	Error signal: 'IR codegen: unhandled name load ' , id asString

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___emitIRValueOn___: aBuilder [
	"In code exec() compiled a builtin's name is the exec's global of that name,
	if it has one when the code runs (___builtinMayBeShadowed___, #3794):
	___emitSmalltalkOn___:'s twin."

	| shadows |
	((ctx isKindOf: LoadAst) and: [self ___builtinMayBeShadowed___])
		ifFalse: [^ self ___emitIRValueCoreOn___: aBuilder].
	shadows := [aBuilder var: (GsComVarLeaf new
		literalVariable: ModuleAst compilingDoitShadowsAssociation)].
	aBuilder atNode: self.
	^ aBuilder
		ifValue: (aBuilder send: #== to: shadows value with: { aBuilder nilLit } env: 0)
		then: [aBuilder add: (self ___emitIRValueCoreOn___: aBuilder)]
		else: [
			aBuilder add: (aBuilder
				ifValue: (aBuilder send: #== to: (aBuilder
						send: #'___globalNamed___:' to: shadows value
						with: { aBuilder obj: id asSymbol } env: 0)
					with: { aBuilder nilLit } env: 0)
				then: [aBuilder add: (self ___emitIRValueCoreOn___: aBuilder)]
				else: [aBuilder add: (aBuilder
					send: #'___globalNamed___:' to: shadows value
					with: { aBuilder obj: id asSymbol } env: 0)])]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitLocalRead___: anIdentifier guarded: aBoolean with: e [
	"A read of a local, ``x'' or ``(x ifNil: [<unbound signal> #x])'' when
	the binding can be unbound -- ___emitSmalltalkOn___:'s local and
	reserved-name branches, through a ClassBuildEmitter."

	aBoolean ifFalse: [^ e var: anIdentifier].
	^ e paren: [
		e send: #'ifNil:' env: nil to: [e var: anIdentifier] with: {[e block: [
			self ___readsFreeVariable___
				ifTrue: [
					e send: #'___signalUnboundFree___:' env: 0 to: [e var: 'NameError']
						with: {[e symbol: self ___unboundReadSymbolName___]}]
				ifFalse: [
					e send: #'___signalUnbound___:' env: nil to: [e var: 'UnboundLocalError']
						with: {[e symbol: self ___unboundReadSymbolName___]}]]]}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitMethodAnnotationClassScopeReadOn___: aStream [
	"The read ___readsMethodAnnotationClassScope___ asks for, from the class
	the annotations table runs on -- Smalltalk ``self'' there, the class that
	compiled it.

	A def the body binds is always in the namespace, so it reads as what the
	namespace holds for it (object class >> ___classBodySiblingValue___:).  Any
	other name is the class's own entry, raw as CPython's dict holds it
	(object class >> ___annotationScopeValueFor___:).  Only when the class has
	none -- a binding the body has not reached yet, or one a ``del'' removed
	-- does the read go on, and then to the globals and builtins, never to an
	enclosing function: a name the class
	binds is an implicit global of the annotation scope (Python/symtable.c:731
	-751), so a binding of it in the function around the class is not
	consulted (test_type_params test_binding_uses_global).

	The class is ``self'' in a method's annotations table, and the class
	build's variable in a value def's annotate block
	(CallAst methodAnnotationClassReceiver, #2998)."

	| receiver |
	receiver := CallAst methodAnnotationClassReceiver ifNil: ['self'].
	(CallAst classFunctionNames notNil
		and: [CallAst classFunctionNames includes: self ___mangledId___ asSymbol])
			ifTrue: [
				aStream
					nextPutAll: '(';
					nextPutAll: receiver;
					nextPutAll: ' @env1:___classBodySiblingValue___: #''';
					nextPutAll: self ___mangledId___;
					nextPutAll: ''')'.
				^ self].
	aStream
		nextPutAll: '((';
		nextPutAll: receiver;
		nextPutAll: ' @env1:___annotationScopeValueFor___: #''';
		nextPutAll: self ___mangledId___;
		nextPutAll: ''') @env0:ifNil: ['.
	self ___emitGlobalReadOn___: aStream.
	aStream nextPutAll: '])'

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitMethodDecoratorValueWith___: e [
	"A read of this name in a class-body METHOD DECORATOR's expression, written
	through a ClassBuildEmitter, so the class build makes it as text
	(ClassBuildTextEmitter, from ___emitSmalltalkOn___:) or as IR
	(ClassBuildIREmitter, from ___emitIRValueOn___: in a method-local class
	helper built through IR, plan P3.3c) from ONE description -- the reads
	___readsAsMethodDecoratorValue___ admits.

	A name the class body binds is read off the class, through the decorator
	scope (CallAst >> classBodyDecoratorScope, whose reason is the branch of
	___emitSmalltalkOn___: it mirrors).  Every other name is read as
	___emitSmalltalkOn___:'s remaining branches read it, which are the
	class-body value read's: that dispatcher already tests the body's emit
	window wherever the text does, so it serves both moments a decorator is
	applied at -- AT THE DEF, inside the window (ClassDefAst >>
	___defsDecoratedAtTheirPosition___), and in the decorator pass after the
	body, outside it."

	| scope |
	((id asString = '__debug__') and: [self ___grailOptimizeLevel___ >= 1])
		ifTrue: [^ e var: 'false'].
	scope := CallAst classBodyDecoratorScope.
	(scope value includes: id asSymbol) ifTrue: [
		^ e paren: [
			e send: #'___classBodyNamespaceValue___:' env: 1 to: [e var: scope key]
				with: {[e symbol: id asString]}]].
	^ self ___emitClassBodyValueWith___: e

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitModuleFunctionReadWith___: e [
	"The class-context read of a same-module top-level FUNCTION, through a
	ClassBuildEmitter: the module's dynamic slot first (a module-level
	decorator stores its wrapper there), else the handle the module answers
	for the compiled def (module >> ___functionHandleFor___:, which caches it
	in the slot only where that writes nothing committed, issue #851).
	___emitIRModuleFunctionReadOn___: is the same shape for a method built
	through IR."

	| modInstance |
	modInstance := [e paren: [
		CallAst ___emitModuleInstanceOn___: e]].
	"Through ___resolvedGlobal___, for a def whose statement has not run yet
	(#2166): see ___emitIRModuleFunctionReadOn___:."
	^ e paren: [e send: #'___resolvedGlobal___' env: 0 to: [e paren: [
		e ifNil: [e paren: [
				e send: #'dynamicInstVarAt:' env: 0 to: modInstance with: {[e symbol: id asString]}]]
			env: 0
			temps: #()
			do: [
				e send: #'___functionHandleFor___:' env: 1 to: modInstance
					with: {[e symbol: id asString]}]]]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitModuleInstanceLoadOf___: aName with: e [
	"emitModuleAttrLoad:receiverExpr:on: with the module instance as the
	receiver -- ``(<Mod> @env0:___instance___ @env1:___moduleAttrLoad___:
	#'name')'' -- through a ClassBuildEmitter."

	^ e paren: [
		e send: #'___moduleAttrLoad___:' env: 1
			to: [CallAst ___emitModuleInstanceOn___: e]
			with: {[e symbol: (NameAst ___bindingKeyFor___: aName) asString]}]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitOrdinaryReadOn___: aStream [
	"This read as it is emitted outside any annotation scope's view of a class
	namespace: the fallback the class-namespace reads take where they have no
	better one."

	| savedScope savedSuppressed |
	savedScope := CallAst methodAnnotationClassScope.
	savedSuppressed := CallAst annotationScopeReadsSuppressed.
	CallAst methodAnnotationClassScope: nil.
	CallAst annotationScopeReadsSuppressed: true.
	[self ___emitSmalltalkOn___: aStream] ensure: [
		CallAst methodAnnotationClassScope: savedScope.
		CallAst annotationScopeReadsSuppressed: savedSuppressed]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitSiblingFunctionWith___: e [
	"___printSiblingFunctionOn___:, through a ClassBuildEmitter: a class-body
	read of a sibling def answers THE FUNCTION -- or, for a @staticmethod or
	@classmethod def, the staticmethod / classmethod object the namespace
	holds for it (object class >> ___classBodySiblingDescriptor___:wrapper:,
	#2364)."

	^ self ___classBodySiblingDescriptorClass___
		ifNil: [
			e paren: [
				e send: #'___classBodySiblingValue___:' env: 1
					to: [e var: CallAst ___classBeingCompiledVar___]
					with: {[e symbol: self ___mangledId___]}]]
		ifNotNil: [:wrapper |
			e paren: [
				e send: #'___classBodySiblingDescriptor___:wrapper:' env: 1
					to: [e var: CallAst ___classBeingCompiledVar___]
					with: {[e symbol: self ___mangledId___]. [e var: wrapper]}]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___emitSmalltalkCoreOn___: aStream [
	"Name dispatch — see docs/Rewrite_Dispatch_Model.md.

	When a name in load context resolves to a fast-path builtin method,
	emit a BoundMethod wrapper instead of the bare identifier. This makes
	first-class function uses like `f = abs; f(-5)` work without going
	through the legacy block-in-symbol-list path.

	`Fast-path builtin' here means: the name is not shadowed by a local in
	any enclosing scope, and the builtins class has at least one env-1
	method whose Smalltalk selector base matches this name (`abs`, `abs:`,
	`abs:_:`, etc.). The BoundMethod stores the unary selector (Python
	0-arg form) by convention, and forwards calls via reflective dispatch;
	a future revision can use the actual call-site arity if known.

	Note: this method is called for both load and store contexts —
	`AssignAst >> printSmalltalkOn:` invokes it on its target (LHS) too.
	The unbound-local check (Phase C-2) only applies in load context;
	stores must emit the bare identifier so the surrounding
	`<name> := <value>` is well-formed.

	Direct call sites like `abs(5)` are special-cased in
	`CallAst>>printSmalltalkOn:` and bypass this method entirely."
	"A CLASS-BODY VALUE READ has one description, written through a
	ClassBuildEmitter, which the IR-built method-local class helper shares
	(___emitClassBodyValueWith___:, plan P3.3).  The branches below keep their
	reasons; that method is their dispatcher for those reads."
	self ___readsAsClassBodyValue___ ifTrue: [
		^ self ___emitClassBodyValueWith___: (ClassBuildTextEmitter on: aStream)].
	"...and so has a read in a class-body METHOD DECORATOR
	(___emitMethodDecoratorValueWith___:, plan P3.3c)."
	self ___readsAsMethodDecoratorValue___ ifTrue: [
		^ self ___emitMethodDecoratorValueWith___: (ClassBuildTextEmitter on: aStream)].
	"...and a class-body value's read of ``__class__''
	(___emitClassBodyClassCellWith___:, plan P3.3c)."
	self ___readsAsClassBodyClassCell___ ifTrue: [
		^ self ___emitClassBodyClassCellWith___: (ClassBuildTextEmitter on: aStream)].
	"``__debug__'' IS A COMPILE-TIME CONSTANT AT optimize >= 1.  CPython folds
	it -- it cannot change while a program runs -- and ``python -O'' makes it
	False; compile(..., optimize=1) is the same request one compile at a time.
	Emitted as the literal rather than read from builtins, because the builtins
	value is shared by every module and this level belongs to ONE compile.

	At -1 and 0 it is left alone and reads True from builtins, which is what
	the interpreter's own value is."
	((id asString = '__debug__') and: [self ___grailOptimizeLevel___ >= 1])
		ifTrue: [aStream nextPutAll: 'false'. ^ self].
	"A free read in the TOP-LEVEL code of an exec()/eval() handed a LIVE
	mapping resolves at run time, in CPython's LOAD_NAME order -- see
	___readsDoitLiveMapping___."
	self ___readsDoitLiveMapping___ ifTrue: [
		aStream
			nextPutAll: '(NameError @env0:___resolveDoitName___: ''';
			nextPutAll: id asString;
			nextPutAll: ''')'.
		^ self].
	"A METHOD annotation's read of a name its class body binds looks in the
	class namespace first -- see ___readsMethodAnnotationClassScope___."
	self ___readsMethodAnnotationClassScope___ ifTrue: [
		^ self ___emitMethodAnnotationClassScopeReadOn___: aStream].
	"...and so does a read in any other annotation scope written in a class
	body -- a type parameter's, a bound's, an alias's value."
	self ___annotationScopeClass___ ifNotNil: [:classDef |
		^ self ___emitAnnotationScopeClassReadOn___: classDef on: aStream].

	"Class-body name referenced from a class-body METHOD DECORATOR.
	``@t.register(int)'' names ``t'', a sibling def -- a local of the class
	body in CPython, which has no counterpart in Grail, so the name used to
	fall through to the module and raise NameError.  Because the decorator
	application is wrapped in a handler, that failure was silent: the
	decorator never took effect and the undecorated method stayed in place.
	Resolve it off the class, which is where the class body's bindings live
	(the def's own decorator chain stored them there moments earlier).

	Scoped to the names the class body actually binds as defs, so a decorator
	naming a MODULE global -- ``@functools.singledispatchmethod'' -- is
	untouched.  See CallAst >> classBodyDecoratorScope."
	((ctx isKindOf: LoadAst)
		and: [CallAst classBodyDecoratorScope notNil
		and: [(CallAst classBodyDecoratorScope value includes: id asSymbol)]])
		ifTrue: [
			aStream
				nextPutAll: '(';
				nextPutAll: CallAst classBodyDecoratorScope key;
				nextPutAll: ' @env1:___classBodyNamespaceValue___: #''';
				nextPutAll: id;
				nextPutAll: ''')'.
			^ self
		].
	"self parameter in class method → Smalltalk self.  NOT when a
	nested function between here and the method binds the name itself
	(``def view(request): self = cls(**kw)'' inside View.as_view) —
	that ``self'' is the nested def's own local and takes the
	reserved-name transport rename below.
	…and NOT when an enclosing COMPREHENSION binds the same name as its
	iteration variable.  PEP 709 inlines the comprehension into this method, so
	the target is a real Smalltalk block temp that ComprehensionAst already
	declares -- but the receiver branch claimed the name first and emitted
	``self'' for it, which for the STORE meant generating ``self := …''.
	That is not Smalltalk: the method failed to compile, ___compileMethod:
	installed its NameError stub in place of the body, and the def raised
	``Grail could not compile this method (codegen gap)'' when called.  Reached
	by test_listcomps' test_inner_cell_shadows_outer_no_store in class scope:

	    def f(x):
	        return [lambda: x for x in range(x)], x

	Standing down gives CPython's answer on all three readings of ``x'' at once,
	because ___isEnclosingComprehensionTarget___: excludes the first clause's
	iterable: ``range(x)'' and the trailing ``x'' stay the PARAMETER (self, 2 --
	CPython restores it after an inlined comprehension), while the target and the
	lambda's capture of it become the block temp."
	"...and the receiver of the method a class statement stands in, read past
	that class, however it is spelled (___readsReceiverOfEnclosingMethod___:)."
	((((CallAst isSelfReference: id)
			and: [(self ___namesNoReceiver___: id) not])
		or: [self ___readsReceiverOfEnclosingMethod___: id])
		and: [(self ___isEnclosingComprehensionTarget___: id) not]) ifTrue: [
		aStream nextPutAll: 'self'.
		^ self
	].
	"Reserved-name parameter rename: when the Python parameter name is
	a Smalltalk pseudo-variable (``self'', ``super'', ``nil'', ``true'',
	``false'', ``thisContext'') — typically ``def f(self, ...)'' at
	module level — the method-arg slot is renamed to ``_<name>'' (the
	transport identifier).  Body references to the original Python
	name must emit the transport form so they read the actual value
	instead of Smalltalk's pseudo-variable.  Applies to load and store
	contexts alike; without this, ``self`` in a module-level def's
	body would read Smalltalk's implicit self (the module instance),
	not the first call argument."
	"...but ONLY where that transport temp is actually in scope.  The walk above
	crosses class boundaries, and a class METHOD string-compiles onto the class
	with no lexical link to the enclosing method's temps -- so for a reserved
	name bound OUTSIDE the class, ``_<name>'' names a temp that does not exist
	in the method being compiled.  Every other free variable takes the
	closure-cell branch below for exactly this reason; standing down here is
	what lets a reserved-named one join it:

	    def f():
	        class super: ...          # binds ``super'' as _super in f
	        class C:
	            def method(self):
	                return super().msg   # a CELL read, not f's temp

	The two branches ask ONE predicate, not two copies of it: a class body's
	attribute-value, base and decorator expressions all emit INLINE in the
	enclosing method, where ``_super'' is reachable and no cell exists -- so a
	stand-down that did not repeat those exclusions verbatim left
	``class C: borrowed = super.msg'' with nothing to handle it, reading the
	module instead."
	((self ___enclosingFuncDeclaresReservedParam___: id)
		and: [self ___readsThroughClassCell___ not])
		ifTrue: [
		"A READ after ``del self'' is UnboundLocalError, as for any deleted
		local -- the same guard the ordinary local branch below emits, so the
		nilled transport temp is never handed out as None."
		((ctx isKindOf: LoadAst) and: [self ___guardedLocalNeedsCheck___: id]) ifTrue: [
			aStream
				nextPut: $(;
				nextPutAll: (NameAst ___transportIdentifierFor___: id);
				nextPutAll: ' ifNil: [';
				nextPutAll: self ___unboundReadSignal___;
				nextPutAll: '])'.
			^ self].
		aStream nextPutAll: (NameAst ___transportIdentifierFor___: id).
		^ self
	].
	"``__class__'' inside a method is the class the method was DEFINED in --
	CPython gives every method an implicit closure cell holding it, which is
	also what zero-arg ``super()'' reads.  Grail had no such name, so the read
	fell through to the fast-path builtin wrap just below and answered a
	BoundMethod for ``builtins.__class__'' -- the same object for every class,
	so ``__class__ is X'' was false everywhere and nothing errored to say so
	(test_super's test___class___instancemethod / _classmethod / _staticmethod,
	and the __class___mro / _new / _delayed group).

	It is the DEFINING class, not type(self): a method inherited by a subclass
	still sees the class whose body it appeared in, which is what makes
	CallAst's cell key name-specific.  Both share printDefiningClassOn: so the
	two readings cannot drift.

	Load context only -- a store still emits the bare identifier so
	``<name> := <value>'' stays well-formed -- and stood down when an
	ENCLOSING FUNCTION declares ``__class__'' itself, so an explicit
	``nonlocal __class__'' local (which popScope now keeps, see PythonParser)
	still wins.

	The test is deliberately per-enclosing-function rather than
	isVariableIsDeclared:, which also consults MODULE scope.  ``global
	__class__'' anywhere in a module registers the name there, and
	test_super does exactly that inside one test
	(test_various___class___pathologies) -- which made ``__class__'' look
	declared for the whole file and stood this branch down in every unrelated
	method, leaving them all on the BoundMethod fallback.  A module-level
	binding of ``__class__'' is not what a method's implicit cell reads
	anyway.

	A def inside a class-body ``if'' / ``for'' / ``try'' / ``with'' is emitted
	as a VALUE while inClassBodyValueEmit is still on, so that flag alone read
	its body as class-body code and raised ``name '__class__' is not defined''.
	classBodyValueDefNode marks that window: inside it the read is a method's."
	"A FUNCTION SCOPE written directly in a class body -- a lambda, or a
	generator expression's body -- closes over the class's implicit cells like
	a method does: ``__class__'' is the class BEING DEFINED (filled once it
	exists) and ``__classdict__'' is its namespace.  Without this the read fell
	to the class-body branch below and answered the ENCLOSING class, or raised
	NameError at module scope -- test_listcomps
	test_references___class___nested_used / ___classdict___nested.

	The class is reached through the Smalltalk variable the body is building it
	in, which the lambda's block closes over.  One description,
	___emitClassBodyOwnCellWith___:, writes it for the text and for a
	method-local class helper built through IR (plan P3.5)."
	self ___readsAsClassBodyOwnCell___ ifTrue: [
		self ___emitClassBodyOwnCellWith___: (ClassBuildTextEmitter on: aStream).
		^ self].
	"Inside a doit too: an exec'd class has no module class, and its methods
	reach the class through the cell (CallAst >> ___printClassObjectOn___:
	cellSelector:)."
	((ctx isKindOf: LoadAst)
		and: [id asSymbol == #'__class__'
		and: [CallAst classBeingCompiled notNil
		and: [(CallAst moduleClassBeingCompiled notNil
			or: [ModuleAst compilingDoitScope notNil])
		and: [(CallAst inClassBodyValueEmit ~~ true
			or: [CallAst classBodyValueDefNode notNil])
		and: [(self ___declaredInEnclosingFunction___: id asSymbol) not
			or: [self ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__']]]]]])
		ifTrue: [
			CallAst printDefiningClassOn: aStream.
			^ self
		].
	"``__class__'' in a CLASS BODY is the ENCLOSING class, not the class being
	defined -- that class does not exist yet, which is precisely why the branch
	above stands down here.  But standing down let the read fall all the way
	through to the module, where it resolved to a BoundMethod for
	``builtins.__class__'': an object with no relationship to any class at all,
	so ``X.x is type(self)'' was false and nothing errored to say why
	(test_super's test_various___class___pathologies).

	CPython makes ``__class__'' a free variable of the enclosing scope here, so
	for a class nested in a method it is the class that method was defined in:

	    class Host:
	        def run(self):
	            class X:
	                x = __class__          # Host

	With NO enclosing class, CPython raises ``name '__class__' is not defined''.
	Two shapes have none: a class body at MODULE scope, and a class body nested
	directly inside another class body -- a class body is not a function scope,
	so the name does not resolve through it.  Both are raised explicitly here
	rather than left to fall through, because the fall-through does NOT raise:
	``__class__'' resolves as a builtins attribute and comes back as a
	BoundMethod, so the read quietly produced a non-class instead of the
	NameError CPython promises."
	((ctx isKindOf: LoadAst)
		and: [id asSymbol == #'__class__'
		and: [CallAst inClassBodyValueEmit == true
		and: [CallAst classBodyValueDefNode isNil
		and: [CallAst moduleClassBeingCompiled notNil
		and: [(self ___declaredInEnclosingFunction___: id asSymbol) not]]]]])
		ifTrue: [
			(CallAst printEnclosingClassOn: aStream) ifTrue: [^ self].
			aStream nextPutAll:
				'(NameError @env1:___signal___: ''name ''''__class__'''' is not defined'')'.
			^ self
		].
	"The bare name ``super'', where CallAst's call-shape rewrites did not
	already consume it.  ``super'' is a Smalltalk PSEUDO-VARIABLE, so the
	identifier can never be emitted as itself; until now nothing emitted
	anything for it, and every use that was not the zero-arg or
	2-arg-bare-NameAst call form raised ``name 'super' is not defined'' --
	``super(int, int, int)'', ``super(1, int)'', ``f = super'',
	``class mysuper(super)'', ``super.__init__(...)''.

	Resolve it to the Super class, which IS Python's ``super'' type here, so
	those uses see a real object: calling it runs Super class's argument
	checks, and ``super().__class__ is super'' holds because the proxy's
	class is that same object.

	Stood down when an enclosing function declares ``super'' itself, and when
	the MODULE binds the name -- a module is free to define ``class super:''
	or have the attribute patched, and then the binding wins over the builtin,
	exactly as for any other shadowed builtin.  And when exec()'s globals bring
	a ``__builtins__'' of their own, which is then where ``super'' is (#3677)."
	((ctx isKindOf: LoadAst)
		and: [id asSymbol == #'super'
		and: [(self ___declaredInEnclosingFunction___: #'super') not
		and: [(self isModuleVariableName: #'super') not
		and: [self ___builtinsAreOverridden___ not]]]])
		ifTrue: [
			"The bare name still counts: CPython creates the __class__ cell for
			any method that references ``super'', however it goes on to use it."
			CallAst classBeingCompiled notNil
				ifTrue: [CallAst classNeedsClassCell: true].
			"...but a name the module binds at RUN TIME still wins over the
			builtin, and the two guards above cannot see that: they read the
			parser's record of the module BODY, while mock.patch sets the
			attribute long after that body was compiled.  Answer the patched
			value when there is one and the Super class otherwise, so
			``super(1, 2)'' calls the replacement (test_shadowed_dynamic_two_arg)
			while every unpatched read still yields Super.

			Needs a module class to hang the probe off; without one nothing could
			have been patched, so emit Super directly."
			CallAst moduleClassBeingCompiled notNil
				ifTrue: [
					aStream
						nextPutAll: '((';
						nextPutAll: CallAst ___moduleInstanceSource___;
						nextPutAll: ' @env1:___grailShadowedSuper___)';
						nextPutAll: ' ifNil: [Super])'.
					^ self].
			aStream nextPutAll: 'Super'.
			^ self
		].
	(self isFastPathBuiltinName) ifTrue: [
		"``type'' as a VALUE is the CLASS, not a callable wrapper.  Every other
		builtin read here answers a BoundMethod on builtins, which is a callable
		and nothing more -- fine for ``len'' or ``abs'', wrong for ``type'',
		whose value Python code compares and inherits from: ``issubclass(Meta,
		type)'' and ``isinstance(x, type)'' take it as an ARGUMENT, and
		``class M(type)'' as a BASE.  While it was a BoundMethod, builtins >>
		___resolveClassRef___ had to map it to Behavior (``is it a class'') to
		keep those two answerable at all, which conflates them: ``is x a class''
		is right for isinstance and wrong for issubclass, where CPython asks
		whether the class inherits from type.  type answers both directly.
		It stays callable -- type class >> value:value: dispatches the 1-arg
		and 3-arg forms -- so a ``type'' passed as a function still works."
		(id asSymbol == #'type') ifTrue: [
			aStream nextPutAll: 'type'.
			^ self
		].
		self emitBuiltinFirstClassRead: id on: aStream.
		^ self
	].
	"CLASS-BODY LOAD_NAME.  CPython compiles every read in a class body to
	LOAD_NAME, which consults the body's NAMESPACE at runtime and only then the
	enclosing scopes.  Grail resolves the read statically instead, which is
	exact for a body whose bindings are all statements -- and wrong for one that
	writes through locals():

	    x = 42
	    class X:
	        locals()['x'] = 43
	        y = x               -- 43 in CPython; the static read answered 42

	So probe the class's own dynamically-bound names first (that write lands in
	the per-class holder, since no statement named ``x'' for an accessor to be
	compiled for) and fall back to whatever the read would otherwise have been.
	___classBodyDynamicRead___ deliberately does NOT walk the bases: LOAD_NAME
	sees the class body's namespace, never inherited attributes, so an inherited
	``x'' must not outrank the module global here.

	Gated on classBodyDynamicLocals, so a class body with no locals()/vars()
	call -- every class body in the corpus but a handful -- emits exactly what
	it did before.

	A class-body value or method-decorator read in a module never reaches
	here: ___readsAsClassBodyValue___ / ___readsAsMethodDecoratorValue___ take
	it first, and the description they share writes the same probe
	(___emitClassBodyDynamicReadWith___:, plan P3.6), which is how the
	IR-built method-local class helper writes it too.  What is left for this
	branch is a read those two do not admit, such as one in a doit or in a
	def built as a value.

	The fallback is THIS METHOD re-entered with the gate suppressed, so there is
	one description of how a class-body name resolves rather than a copy that
	can drift.  A plain flag suffices for the suppression: a NameAst emit is a
	leaf and never emits another NameAst, so nothing else is in flight."
	((ctx isKindOf: LoadAst)
		and: [CallAst classBodyDynamicLocals
		and: [CallAst classBeingCompiled notNil
		and: [CallAst inClassBodyValueEmit
		and: [self ___inNestedScopeWithinClassBody___ not]]]]) ifTrue: [
			| inner |
			inner := WriteStream on: String new.
			CallAst classBodyDynamicLocals: false.
			[self printSmalltalkOn: inner]
				ensure: [CallAst classBodyDynamicLocals: true].
			aStream
				nextPutAll: '((';
				nextPutAll: CallAst ___classBeingCompiledVar___;
				nextPutAll: ' @env1:___classBodyNameRead___: #''';
				nextPutAll: self ___mangledId___;
				nextPutAll: ''') @env0:ifNil: [';
				nextPutAll: inner contents;
				nextPutAll: '])'.
			^ self
		].
	"Class-method free-variable path: when compiling a Python class
	body, a free name that isn't a local or a class inst var still
	resolves through Python's LEGB rules to the enclosing module's
	globals.  Three sub-cases, in priority order:
	  (1) Module-level function name → emit BoundMethod pointing at
	      the module instance (no unary accessor exists; adding one
	      would shadow 0-arg call dispatch).
	  (2) Statically-declared module instVar → emit the unary
	      accessor for direct instVar read.
	  (3) Unknown name that doesn't resolve as a Smalltalk global
	      and isn't a local in any enclosing scope → emit a runtime
	      dict lookup on the module instance with a NameError on
	      miss.  Catches module globals injected after parse time
	      (e.g. by `globals().update(...)` in a helper called from
	      the source's body — the `re._constants._makecodes` idiom,
	      where opcodes like `IN` / `BRANCH` are referenced in class
	      methods on `SubPattern` but only added to the module's
	      namespace at module-init time).
	Detect all three BEFORE the UnboundLocalError wrap below —
	otherwise `isVariableIsDeclared:` walks up to the module body's
	BlockAst, sees the name declared there, and wraps it in a check
	that reads the name as a Smalltalk local (which fails at
	compile time because class methods don't have module inst vars
	in scope)."
	"Class-body read of a SIBLING-METHOD ALIAS (``wrapped = m'' earlier in this
	body, then ``wrapper = staticmethod(wrapped)'').  An alias is compiled as a
	delegating METHOD rather than kept as a class attribute -- see ClassDefAst
	>> ___classBodyMethodAliases___ for why -- so it appears in neither
	classFunctionNames nor classAttrNames, and this read fell through every
	class-body branch to the module, raising ``name 'wrapped' is not defined''
	at class-init time.  test_reprlib failed to IMPORT for exactly that.

	Answer the ORIGINAL's function object, not the alias's own forwarder: in
	CPython one function is bound under both names, so ``C.in_tuple[0] is
	C.m'' holds.  The forwarder would call correctly and compare unequal --
	the silent half of the same bug.

	Read through ___pyAttrLoad___ for the reason the attribute re-point in
	ClassDefAst gives: the class exists and its methods are compiled by the
	time attribute values run, and a plain ``Cls name'' send would look for a
	metaclass method that is not there.

	Placed ahead of the exec/eval and module class-body blocks so it covers
	both -- it names only the class under construction, which both have.
	Position-gated by classBodyBoundNames like the sibling-def branches, so a
	name aliased LATER in the body is still correctly unbound here."
	((ctx isKindOf: LoadAst)
		and: [CallAst classBeingCompiled notNil
		and: [CallAst inClassBodyValueEmit
		and: [self ___inNestedScopeWithinClassBody___ not
		and: [CallAst classMethodAliasTargets notNil
		and: [(CallAst classMethodAliasTargets includesKey: id asSymbol)
		and: [CallAst classBodyBoundNames isNil
			or: [CallAst classBodyBoundNames includes: id asSymbol]]]]]]])
		ifTrue: [
			aStream
				nextPutAll: '(';
				nextPutAll: CallAst ___classBeingCompiledVar___;
				nextPutAll: ' @env1:___pyAttrLoad___: #''';
				nextPutAll: (CallAst classMethodAliasTargets at: id asSymbol) asString;
				nextPutAll: ''')'.
			^ self
		].
	"EXEC/EVAL class body: same sibling-name reads as the block below, but
	there is no module class, so every one of that block's fallbacks --
	``<ModuleClass> @env0:___instance___ ...'' -- is unavailable.  Handled
	first, and separately, so the module path below stays untouched.

	Without this, a class-body value expression reading a name bound earlier
	in the SAME class body fell through to the generic emits and came out as a
	bare Smalltalk identifier.  The class attribute lives on the class, not as
	a doit temp, so the doit failed to compile: ``CompileError 1001, undefined
	symbol items'' for ``exec(''class C: items = [1,2]; y = [x for x in
	items]'')''.  That is 10 of test_listcomps' remaining 42 failures, whose
	_check_in_scopes harness execs every snippet in a class body.

	Python evaluates a comprehension's OUTERMOST ITERABLE in the enclosing
	scope -- the class body -- which is why it may see a class attribute at
	all; the element expression and inner clauses run in the comprehension's
	own scope and correctly do NOT (test_free_inner_cell_outer asserts
	NameError for that half)."
	((ctx isKindOf: LoadAst)
		and: [CallAst classBeingCompiled notNil
			and: [CallAst moduleClassBeingCompiled isNil
			and: [CallAst inClassBodyValueEmit
			and: [self ___inNestedScopeWithinClassBody___ not]]]])
		ifTrue: [
			| boundBefore |
			"Sibling method -> receiver-less BoundMethod (call protocol pops
			positional[1] as the receiver); sibling @staticmethod -> BoundMethod
			on the class; nested class -> the per-class dynamic store.  None of
			these needs a module instance, so they mirror the module block
			exactly.

			So does the POSITION GATE.  Every branch but the conditional one
			reads the name only once a statement BEFORE this one bound it; the
			conditional one reads the per-class dynamic store whenever it is
			set, because a loop target or an ``if'' binding is read inside the
			very statement that binds it -- ``for i in xs: j = i''.  The gate
			used to sit on this whole block, so that read fell through to a
			bare doit identifier and the exec failed to compile: ``undefined
			symbol i'' (#1683)."
			"``__module__'', ``__qualname__'', ``__firstlineno__'': the class's
			own binding, as ___emitClassBodyValueWith___: reads them (#2346)."
			self ___readsImplicitClassBodyName___ ifTrue: [
				aStream
					nextPutAll: '((';
					nextPutAll: CallAst ___classBeingCompiledVar___;
					nextPutAll: ' @env1:___classBodyDynamicRead___: #''';
					nextPutAll: id asString;
					nextPutAll: ''') @env0:ifNil: ['.
				self emitDoitEnclosingScopeLoad: id on: aStream.
				aStream nextPutAll: '])'.
				^ self].
			boundBefore := CallAst classBodyBoundNames isNil
				or: [CallAst classBodyBoundNames includes: self ___mangledId___ asSymbol].
			(boundBefore and: [CallAst classFunctionNames notNil
				and: [CallAst classFunctionNames includes: self ___mangledId___ asSymbol]]) ifTrue: [
				self ___printSiblingFunctionOn___: aStream.
				^self].
			(boundBefore and: [CallAst classStaticFunctionNames notNil
				and: [CallAst classStaticFunctionNames includes: self ___mangledId___ asSymbol]]) ifTrue: [
				"The staticmethod object (#2364), as ___emitClassBodyValueWith___."
				self ___classBodySiblingDescriptorClass___ ifNotNil: [:w |
					self ___printSiblingFunctionOn___: aStream.
					^ self].
				aStream
					nextPutAll: '(BoundMethod receiver: ';
					nextPutAll: CallAst ___classBeingCompiledVar___;
					nextPutAll: ' selector: #';
					nextPutAll: self ___mangledId___;
					nextPutAll: ')'.
				^self].
			(boundBefore and: [CallAst classNestedClassNames notNil
				and: [CallAst classNestedClassNames includes: self ___mangledId___ asSymbol]]) ifTrue: [
				aStream
					nextPutAll: '(';
					nextPutAll: CallAst ___classBeingCompiledVar___;
					nextPutAll: ' @env1:___dynamicClassAttr___: #''';
					nextPutAll: self ___classBodyKey___;
					nextPutAll: ''')'.
				^self].
			"Conditionally-bound sibling: what the class itself holds, then the
			enclosing scope."
			(CallAst classBodyConditionalNames notNil
				and: [CallAst classBodyConditionalNames includes: self ___mangledId___ asSymbol]) ifTrue: [
				aStream
					nextPutAll: '((';
					nextPutAll: CallAst ___classBeingCompiledVar___;
					nextPutAll: ' @env1:___classBodyDynamicRead___: #''';
					nextPutAll: self ___classBodyKey___;
					nextPutAll: ''') @env0:ifNil: ['.
				self emitDoitEnclosingScopeLoad: id on: aStream.
				aStream nextPutAll: '])'.
				^self].
			"Prior class attribute: the accessor pair is compiled just before
			each ``<Class> <attr>: value'' store, so a later value expression
			reads the earlier attr with a plain getter send.  nil means ``not
			bound yet'' (Grail's nil-as-absent rule) -> enclosing scope."
			(boundBefore and: [CallAst classAttrNames notNil
				and: [CallAst classAttrNames includes: self ___mangledId___ asSymbol]]) ifTrue: [
				aStream
					nextPutAll: '((';
					nextPutAll: CallAst ___classBeingCompiledVar___;
					nextPutAll: ' ';
					nextPutAll: self ___mangledId___;
					nextPutAll: ') @env0:ifNil: ['.
				self emitDoitEnclosingScopeLoad: id on: aStream.
				aStream nextPutAll: '])'.
				^self].
			"A name the body binds but has not bound by now, which the doit's
			scope does not bind either: LOAD_NAME's remaining path, the class
			namespace (a binding made behind codegen's back) and then the
			globals and builtins, else NameError.  It fell through to the bare
			doit identifier below, which names no slot here, so ``q = q'' or
			``q += 1'' in an exec'd class body failed to compile the whole
			exec (``undefined symbol q'') rather than raise when it ran."
			(self ___classBodyReadsPastDoitLocals___
				or: [(NameAst ___doitScopeBinds___: (NameAst doitScopeNameFor: id asSymbol)) not
				and: [(self isModuleVariableName: id) not
				and: [self ___classBodyBindsLocally___]]]) ifTrue: [
				aStream
					nextPutAll: '((';
					nextPutAll: CallAst ___classBeingCompiledVar___;
					nextPutAll: ' @env1:___classBodyDynamicRead___: #''';
					nextPutAll: self ___mangledId___;
					nextPutAll: ''') @env0:ifNil: ['.
				self emitDoitEnclosingScopeLoad: id on: aStream.
				aStream nextPutAll: '])'.
				^self].
		].
	((ctx isKindOf: LoadAst)
		and: [CallAst classBeingCompiled notNil
			and: [CallAst moduleClassBeingCompiled notNil]])
		ifTrue: [
			"Class-body reference to a sibling method (``def f();
			pair = (f,)'' or ``data = property(get_data, set_data)'').
			Emit a receiver-less BoundMethod — its call protocol pops
			positional[1] as the receiver at invocation time, matching
			CPython's unbound-function-from-class-dict semantics.

			Guard: only fires while ClassDefAst is emitting the class-
			attribute value expressions (CallAst inClassBodyValueEmit
			is true).  Method bodies share the same classBeingCompiled
			context but their bare-name references must follow Python's
			LEGB rule (skipping the class scope) — falling through to
			the existing module-scope / declared-local branches below."
			(CallAst inClassBodyValueEmit
				and: [self ___inNestedScopeWithinClassBody___ not
				and: [CallAst classFunctionNames notNil
				and: [(CallAst classFunctionNames includes: self ___mangledId___ asSymbol)
				and: [CallAst classBodyBoundNames isNil
					or: [CallAst classBodyBoundNames includes: self ___mangledId___ asSymbol]]]]])
				ifTrue: [
					"Record the defining class so a staticmethod-style call
					(a gnv: _generate_next_value_(name, ...), where name is a
					plain value, not a receiver) can still reach the method when
					the popped receiver's class does not implement it.  The pop
					protocol is otherwise unchanged (BoundMethod>>value:value:)."
					self ___printSiblingFunctionOn___: aStream.
					^self
				].
			"Class-body reference to a sibling @staticmethod (test_enum's
			``@staticmethod def _generate_next_value_(...)'' then
			``enum_type = Enum(..., {'_generate_next_value_':
			_generate_next_value_})'').  Static defs compile CLASS-side,
			so the reference is a BoundMethod on the class temp itself --
			calling it dispatches the metaclass method with the caller's
			full argument list (no receiver popping)."
			(CallAst inClassBodyValueEmit
				and: [self ___inNestedScopeWithinClassBody___ not
				and: [CallAst classStaticFunctionNames notNil
				and: [(CallAst classStaticFunctionNames includes: self ___mangledId___ asSymbol)
				and: [CallAst classBodyBoundNames isNil
					or: [CallAst classBodyBoundNames includes: self ___mangledId___ asSymbol]]]]])
				ifTrue: [
					"The staticmethod object CPython's namespace holds (#2364), as
					___emitClassBodyValueWith___ reads it."
					self ___classBodySiblingDescriptorClass___ ifNotNil: [:w |
						self ___printSiblingFunctionOn___: aStream.
						^ self].
					aStream
						nextPutAll: '(BoundMethod receiver: ';
						nextPutAll: CallAst ___classBeingCompiledVar___;
						nextPutAll: ' selector: #';
						nextPutAll: self ___mangledId___;
						nextPutAll: ')'.
					^self
				].
			"Class-body reference to a PRIOR class attribute (``ul = ...''
			then ``regex = '[a-z' + ul + ...'`` — django's URLValidator).
			The class under construction is in scope as ``___cls___''
			while attribute values emit; probe its dict first and fall
			back to the module global of the same name (Python reads the
			class-local if already bound, else the global)."
			"NESTED-class sibling reference (``class A: ...`` then
			``a = A()``): the nested class lives in the outer class's
			per-class DYNAMIC store -- read it there (the accessor
			send below would DNU)."
			(CallAst inClassBodyValueEmit
				and: [self ___inNestedScopeWithinClassBody___ not
				and: [CallAst classNestedClassNames notNil
				and: [(CallAst classNestedClassNames includes: self ___mangledId___ asSymbol)
				and: [CallAst classBodyBoundNames isNil
					or: [CallAst classBodyBoundNames includes: self ___mangledId___ asSymbol]]]]])
				ifTrue: [
					aStream
						nextPutAll: '(';
						nextPutAll: CallAst ___classBeingCompiledVar___;
						nextPutAll: ' @env1:___dynamicClassAttr___: #''';
						nextPutAll: self ___classBodyKey___;
						nextPutAll: ''')'.
					^self
				].
			"CONDITIONAL sibling reference — a name bound inside a class-body
			``if'' branch (``if c_functools: module = c_functools'' then
			``@module.lru_cache()'' on the next def, test_functools' TestLRUC).
			Same per-class dynamic store as a nested class, but the binding is
			conditional, so a nil slot means the branch did not run, and the
			read goes on to the module global.

			The store holds an unconditional binding too (``x = 1'' and then
			``if flag: x = 2''): a class attribute has no other home.  The
			class's OWN store: a class body never sees a base's attribute
			(___classBodyDynamicRead___:, #3639)."
			(CallAst inClassBodyValueEmit
				and: [self ___inNestedScopeWithinClassBody___ not
				and: [CallAst classBodyConditionalNames notNil
				and: [CallAst classBodyConditionalNames includes: self ___mangledId___ asSymbol]]])
				ifTrue: [
					aStream
						nextPutAll: '((';
						nextPutAll: CallAst ___classBeingCompiledVar___;
						nextPutAll: ' @env1:___classBodyDynamicRead___: #''';
						nextPutAll: self ___classBodyKey___;
						nextPutAll: ''') @env0:ifNil: ['.
					self emitModuleAttrLoad: id
						receiverExpr: CallAst ___moduleInstanceSource___
						on: aStream.
					aStream nextPutAll: '])'.
					^self
				].
			(CallAst inClassBodyValueEmit
				and: [self ___inNestedScopeWithinClassBody___ not
				and: [CallAst classAttrNames notNil
				and: [(CallAst classAttrNames includes: self ___mangledId___ asSymbol)
				and: [CallAst classBodyBoundNames isNil
					or: [CallAst classBodyBoundNames includes: self ___mangledId___ asSymbol]]]]])
				ifTrue: [
					"The attr accessor pair is compiled just before each
					``<Class> <attr>: value'' store, so a later value
					expression can read the earlier attr with a plain
					getter send.  nil (never a stored value — Grail's
					nil-as-absent rule) means ``not bound yet''; fall
					back to the module global of the same name, matching
					Python's class-body read semantics."
					aStream
						nextPutAll: '((';
						nextPutAll: CallAst ___classBeingCompiledVar___;
						nextPutAll: ' ';
						nextPutAll: self ___mangledId___;
						nextPutAll: ') @env0:ifNil: ['.
					self emitModuleAttrLoad: id
						receiverExpr: CallAst ___moduleInstanceSource___
						on: aStream.
					aStream nextPutAll: '])'.
					^self
				].
			"LEGB guard: a name that is a true Python local (parameter or
			genuine body binding) of an enclosing function, or the target of
			an enclosing comprehension, SHADOWS a same-named module-level
			function.  Divert those reads past this shortcut so they fall
			through to the regular declared-local emit at the bottom (the
			path every non-colliding local/param already takes).  Uses the
			precise ``writes''-based checks — NOT ``variables'', whose
			over-approximation (comprehension targets, f-string hints)
			would wrongly divert genuine module-function reads (e.g.
			django's receiver/match/url collisions with comprehension
			targets elsewhere in the same method)."
			(CallAst moduleFunctionNames notNil
				and: [(CallAst moduleFunctionNames includes: id asSymbol)
				and: [(self ___localBindingShadows___: id) not]])
				ifTrue: [
					"Probe the dynamic slot FIRST: a module-level decorator
					(``@functools.singledispatch def g'') rebinds g to a
					wrapper stored there, and this shortcut previously
					handed back the ORIGINAL compiled def as a BoundMethod
					regardless (g.dispatch(...) inside a same-module method
					read the stale function)."
					"Through ___resolvedGlobal___: a def whose statement has not run
					holds a GrailUnboundDef there (#2166), which answers the builtin
					or raises NameError."
					"A miss asks the module for the handle, which caches it in the
					slot only where that writes nothing committed (issue #851;
					module >> ___functionHandleFor___:).  Storing it here, as this
					read did, made a deployed module's first call to such a
					function a write of the committed module."
					aStream
						nextPutAll: '((((';
						nextPutAll: CallAst ___moduleInstanceSource___;
						nextPutAll: ') @env0:dynamicInstVarAt: #''';
						nextPutAll: id;
						nextPutAll: ''') @env0:ifNil: [(';
						nextPutAll: CallAst ___moduleInstanceSource___;
						nextPutAll: ') @env1:___functionHandleFor___: #''';
						nextPutAll: id;
						nextPutAll: ''']) @env0:___resolvedGlobal___)'.
					^self
				].
			(self isModuleScopeName: id) ifTrue: [
				"BUT: if the name is also declared as a local in an
				enclosing function (parameter or assignment target),
				the function's local shadows the module attribute —
				Python's LEGB lookup gives local priority.  Fall
				through to the regular declared-local branch in that
				case.  Without this guard, a function parameter named
				``x`` whose name happens to collide with a module-
				level loop variable (e.g. from a generator expression
				elsewhere in the file) would read the module instVar
				instead of the parameter."
				((self ___pythonLocalInEnclosingFunctions___: id)
					or: [self ___isEnclosingComprehensionTarget___: id]) ifFalse: [
					"Phase A: module globals live in dynamic instVar
					storage on the module instance.  Read through
					dynamicInstVarAt:ifAbsent: so `del` truly unbinds
					the name (probe returns absent → NameError)."
					self emitModuleAttrLoad: id
						receiverExpr: CallAst ___moduleInstanceSource___
						on: aStream.
					^self
				].
			].
			"Free name with no static binding.  Skip the runtime
			lookup when the name IS a local of some enclosing scope
			(parameter or assignment target — handled by the bare
			emit below) OR resolves as a Smalltalk global (class
			names, exception classes, etc. — emit bare so the
			compiler resolves them through the symbol list)."
			"A target of an enclosing comprehension counts as declared even
			though it is in no scope's ``variables'': ComprehensionAst emits
			it as a block-local temp of the comprehension's own block, so the
			bare emit below reaches it.  The parser deliberately keeps comp
			targets out of the enclosing variable set (see PythonParser >>
			declareWrite:), which without this guard sent every read inside a
			comprehension down the module-attribute path."
			((self isVariableIsDeclared: id) not
				and: [(self ___isEnclosingComprehensionTarget___: id) not
				and: [(self class isResolvableSymbol: id asSymbol) not]])
				ifTrue: [
					"Builtins names (``type``, ``len``, ``hasattr``, ...)
					aren't stored as module attributes — they live as
					methods on the ``builtins`` class.  Wrap as a
					BoundMethod so direct calls dispatch through env-1
					arity resolution."
					(self class isFastPathBuiltinName: id asSymbol) ifTrue: [
						self emitBuiltinFirstClassRead: id on: aStream.
						^self
					].
					"Phase A: probe module dynamic-instVar storage."
					self emitModuleAttrLoad: id
						receiverExpr: CallAst ___moduleInstanceSource___
						on: aStream.
					^self
				]
		].
	"Phase C-2 / Phase A: in load context, wrap reads of declared
	FUNCTION locals (parameter or assignment target inside an enclosing
	function/lambda) with a runtime nil-check that raises
	UnboundLocalError naming the variable.  Module-body declarations
	are NOT covered here — they route through the dynamicInstVarAt:
	branches below so `del` truly unbinds the name (a probe of an
	absent dynamic instVar raises NameError, the Python-correct
	exception for module-scope ``del x; x'')."
	"CLASS-METHOD CLOSURE CELL: a load of an enclosing-function local
	from inside a class METHOD body.  The method string-compiles onto
	the class with no home context, so the enclosing temp is
	unreachable (``class CustomInt(int)`` referencing its own name in
	a method, test_functools' sibling fixtures).  The classdef
	emission stores each captured VALUE on the class's per-class
	dynamic attrs at DEFINITION time; read it back from that class
	(Object >> ___classCell___:of:).  Attr-VALUE expressions
	(inClassBodyValueEmit), BASE expressions (inBasesEmit) and
	DECORATOR expressions (inDecoratorEmit) all emit inline in the
	enclosing method where the temps ARE reachable -- excluded.  A class
	decorator is the same kind of expression as a base: ``@mark class C:
	...'' inside a method evaluates ``mark'' in that method, so hijacking
	it into a cell read raised NameError for a name the method could see
	perfectly well."
	self ___readsThroughClassCell___ ifTrue: [
		CallAst addCapturedClassName: id.
		aStream nextPutAll: (CallAst ___classCellReadOf___: id).
		^self
	].
	"``ifNil:'' rather than a send of ___checkLocal:named:.  ifNil: is an
	OPTIMISED selector: the compiler inlines it and allocates no
	BlockClosure, in env-1 exactly as in env-0 (GemStone refuses to
	compile a method FOR #ifNil: at all, so no env-1 override can
	intercept it).  The bound case -- the overwhelming majority of these
	~12k guards -- therefore costs an inline nil test instead of a real
	message send, ~5x cheaper per read measured on 3.7.5.  Value
	semantics are unchanged: ifNil: yields the receiver when non-nil,
	which is what ___checkLocal:named: returned.

	The guard is OMITTED ENTIRELY when the name resolves to a parameter
	that no ``del'' can unbind -- see ___guardedLocalNeedsCheck___:.  Not
	emitting a check beats making one cheaper, and parameters are a large
	share of all guarded reads."
	"A name an enclosing scope declared ``global'', read inside a DOIT
	(exec/eval).  The bare identifier cannot be used here: the doit's scope
	dictionary and an enclosing def's local are both spelled ``x'', and
	Smalltalk resolves the identifier LEXICALLY, so the block temp wins and
	the global declaration does nothing:

	    exec('''x = 7
	    def f():
	        x = 1
	        def g():
	            global x
	            def h(): return x     # 7 in CPython, was f''s 1 here
	            return h()
	        return g()''')

	Naming the slot through the scope handle ensureModuleScope: parks in the
	dictionary is what no temp can shadow.  Outside a doit the module-level
	path already routes these correctly -- a module global is an attribute of
	the module instance, not an identifier -- so this is doit-only.

	A COMPREHENSION TARGET is excluded, and is the one shape that makes this
	branch's position matter.  A comprehension has its own scope, so its loop
	variable shadows the declaration for the length of the comprehension --
	``global g'' then ``[g for g in [1]]'' iterates over the comprehension's
	own g and leaves the global alone (test_listcomps test_explicit_global,
	test_explicit_global_3).  Without the exclusion this branch outranked the
	comprehension-target branch below and read the global instead."
	((ctx isKindOf: LoadAst)
		and: [ModuleAst compilingDoitScope notNil
		and: [(self ___isEnclosingComprehensionTarget___: id) not
		and: [(self ___globalDeclarationWinsFor___: id)
		and: [self ___readsDeclaredGlobalPastDoitLocals___ not]]]]) ifTrue: [
			aStream
				nextPutAll: '((___pyGlobals___ @env0:at: #''';
				nextPutAll: (NameAst doitScopeNameFor: id asSymbol) asString;
				nextPutAll: ''' otherwise: nil)';
				nextPutAll: ' ifNil: [NameError @env0:___resolveDoitGlobal___: ''';
				nextPutAll: (NameAst ___bindingKeyFor___: id);
				nextPutAll: ''' scope: ___pyGlobals___])'.
			^ self
		].
	"The same shape for a name a nested scope must not find in exec()'s separate
	locals (#3617)."
	self ___readsPastDoitLocals___ ifTrue: [
		aStream
			nextPutAll: '(NameError @env0:___resolveDoitGlobalPastLocals___: ''';
			nextPutAll: (NameAst ___bindingKeyFor___: id);
			nextPutAll: ''' scope: ___pyGlobals___)'.
		^ self
	].
	((ctx isKindOf: LoadAst) and: [self ___pythonLocalInEnclosingFunctions___: id]) ifTrue: [
		(self ___guardedLocalNeedsCheck___: id) ifFalse: [
			aStream nextPutAll: id.
			^ self
		].
		aStream
			nextPut: $(;
			nextPutAll: id;
			nextPutAll: ' ifNil: [';
			nextPutAll: self ___unboundReadSignal___;
			nextPutAll: '])'.
		^ self
	].
	"Phase A: comprehension loop variables (the target of any enclosing
	List/Dict/Set/Generator comprehension) are emitted as bare
	identifiers because ComprehensionAst's codegen binds them as
	Smalltalk block locals.  Without this check, a comprehension
	target name that also appears in moduleVariableNames (parser
	records it via declareWrite at parse time) would route through
	the module's dynamicInstVarAt: storage and miss the closure
	binding."
	((ctx isKindOf: LoadAst) and: [self ___isEnclosingComprehensionTarget___: id]) ifTrue: [
		aStream nextPutAll: id.
		^ self
	].
	"Late module-name binding.  In a module-body or module-method
	context (compiling `initialize` or a top-level def, NOT inside a
	user class), a load of a name that didn't resolve statically AND
	can't be resolved through the user's symbol list at compile time
	(so the bare identifier would CompileError as `undefined symbol`)
	falls back to a runtime lookup on the module instance.  module
	inherits from SymbolDictionary, so `self at:` finds names added
	dynamically — e.g. by `globals().update({...})` or decorators
	that mutate module globals (`@enum.global_enum`).  Misses raise
	Python NameError, matching CPython semantics."
	((ctx isKindOf: LoadAst)
		and: [CallAst moduleClassBeingCompiled notNil
		and: [(CallAst classBeingCompiled isNil
				or: [CallAst inClassBodyValueEmit])
		and: [(self class isResolvableSymbol: id asSymbol) not]]]) ifTrue: [
		"Builtins (``type``, ``len``, ...) are methods on the
		builtins class — emit a BoundMethod so direct call sites
		dispatch through env-1 arity resolution rather than a
		failing ``at:`` lookup.  Suppressed when this NameAst is
		the base of an enclosing ClassDefAst (a class needs the
		actual class object, not a callable wrapper).

		Class-body value-emit (inClassBodyValueEmit) takes the same
		fallback: a bare name that isn't a sibling method, module
		function, or static Smalltalk global still wants the
		``self at: #name'' lookup, otherwise it CompileErrors as
		``undefined symbol''.  This covers references like
		``__doc__'' at class body level (the module attribute, since
		Grail doesn't bind class-body locals to a class namespace)."
		(self isFastPathBuiltinName) ifTrue: [
			"``type'' answers the CLASS here too -- see the sibling emit above."
			(id asSymbol == #'type') ifTrue: [
				aStream nextPutAll: 'type'.
				^ self
			].
			self emitBuiltinFirstClassRead: id on: aStream.
			^self
		].
		"Phase A: module attribute load goes through dynamicInstVarAt:.
		The receiver expression is ``self'' (module body / top-level
		def) or ``<ModuleClass> @env0:___instance___'' (class-body
		value-emit, where ``self'' is the class being built and lacks
		the module dynamic-instVar storage)."
		CallAst inClassBodyValueEmit
			ifTrue: [
				self emitModuleAttrLoad: id
					receiverExpr: CallAst ___moduleInstanceSource___
					on: aStream.
			]
			ifFalse: [
				self emitModuleAttrLoad: id receiverExpr: 'self' on: aStream.
			].
		^ self
	].
	"Phase A: module-body load of a name declared in the module body
	(via assignment, for-target, etc.) — route through self's dynamic
	instVar storage so `del` truly unbinds.  We're here only when no
	earlier branch fired and we're compiling either the module-body
	initialize or a top-level def (CallAst classBeingCompiled is nil
	AND moduleClassBeingCompiled is not nil).  Skip when the name is
	a function-local (declared in an enclosing function scope) — that
	stays a Smalltalk temp and uses the UnboundLocalError check above."
	((ctx isKindOf: LoadAst)
		and: [CallAst moduleClassBeingCompiled notNil
		and: [CallAst classBeingCompiled isNil
		and: [(self isModuleVariableName: id)
		and: [((self ___pythonLocalInEnclosingFunctions___: id)
			or: [self ___isEnclosingComprehensionTarget___: id]) not]]]]) ifTrue: [
			self emitModuleAttrLoad: id receiverExpr: 'self' on: aStream.
			^ self
		].
	"DOIT (exec/eval) load of a name nothing can bind.  A bare identifier here
	is not merely wrong at run time -- the SMALLTALK COMPILER rejects it
	outright (CompileError 1001, 'undefined symbol'), so the whole exec dies
	before running, even when the name sits in a branch that never executes.
	CPython compiles such code happily and raises NameError only if the read is
	actually reached:

	    exec('out = a if False else None')    # fine in CPython; out is None

	Emit the NameError expression instead, which is valid Smalltalk that
	compiles, stays unevaluated in a dead branch, and raises the catchable
	Python error when it is reached.

	Deliberately the LAST resort, and narrow: every earlier branch has had its
	say, the name is declared in no enclosing scope, it is not a module
	variable or module function of the source being compiled, and it does not
	resolve as a permitted Smalltalk global.  Those conditions are exactly the
	ones under which the emitted bare identifier could not have compiled, so
	this can only convert a hard CompileError into the Python-correct error --
	it cannot change the meaning of anything that worked before.

	The doit test must be ModuleAst>>compilingDoit, a POSITIVE flag, and not
	``CallAst moduleClassBeingCompiled isNil''.  That proxy looks equivalent
	and is not: it also reads nil while compiling the methods of a class
	defined INSIDE a function, where a local class name is perfectly
	resolvable.  Using it turned ``class Base:'' in a function into
	``NameError: name 'Base' is not defined'' for every sibling reference --
	31 SUnit errors.

	Load context only: a store must keep the bare identifier so the surrounding
	``<name> := <value>'' stays well-formed."
	"``Bound in the doit'' means bound in a dictionary the DOIT brought -- its
	scope, seeded from the caller's globals and locals -- not anywhere on the
	symbol list.  The list goes on to Grail's own Python and PythonModules
	dictionaries, so the whole-list test counted every implementation class
	and module class as a doit binding: ``eval('module', {})'' answered
	Grail's module class and ``exec('json')'' the json module, where CPython
	raises NameError.  Module code already refused both (isResolvableSymbol:)."
	((ctx isKindOf: LoadAst)
		and: [ModuleAst compilingDoitScope notNil
		and: [(NameAst ___doitScopeBinds___: (NameAst doitScopeNameFor: id asSymbol)) not
		and: [(self ___isDeclaredForThisScope___: id asSymbol) not
		and: [(self isModuleVariableName: id) not
		and: [(CallAst moduleFunctionNames notNil
			and: [CallAst moduleFunctionNames includes: id asSymbol]) not
		and: [(NameAst isResolvableSymbol: id asSymbol) not]]]]]]) ifTrue: [
			self emitDoitEnclosingScopeLoad: id on: aStream.
			^ self
		].
	"A name that collides with a Smalltalk pseudo-variable cannot be carried
	by a doit's symbol-list scope under its own spelling -- see
	NameAst class >> doitScopeNameFor:.  Emit the mangled stand-in, which
	the scope seeding in builtins _exec: / _eval: binds to the real value.
	Load and store alike: ``self := x'' is no more legal than reading it.

	A LOAD is nil-guarded, because reaching here means the name has a
	symbol-list SLOT but the slot may not be bound yet.  ensureModuleScope:
	pre-creates one per body variable before a line runs, and nil is what
	``declared but unbound'' looks like everywhere in a doit scope, so a bare
	read handed Smalltalk nil to Python code as an UndefinedObject instead of
	raising.  A walrus inside a comprehension is how that surfaced -- PEP 572
	binds its target in the ENCLOSING scope, so the target has a slot, and when
	the comprehension's OUTERMOST ITERABLE reads that same name:

	    ((j := 1) for x in j)

	the iterable is evaluated first, before any walrus has run.  CPython raises
	NameError; Grail read nil and died in the iterator protocol with
	``TypeError: 'UndefinedObject' object is not iterable''
	(test_named_expressions
	test_named_expression_valid_rebinding_iteration_variable, whose whole point
	is that these snippets raise NameError rather than anything else).  The
	same read compiled correctly in a REAL module, where the name is a module
	attribute and ___moduleAttrLoad___ already raises -- this was the doit's
	missing half of that guard.

	The guard cannot misfire on a bound name: Python None is the None singleton,
	a distinct object, so Smalltalk nil is never a legitimate namespace value.

	What it runs asks the builtins before it raises: ``len'' with a slot whose
	global was deleted is the builtin again (#3794)."
	ModuleAst compilingDoitScope notNil ifTrue: [
		(ctx isKindOf: LoadAst) ifTrue: [
			aStream
				nextPut: $(;
				nextPutAll: (NameAst doitScopeNameFor: id) asString;
				nextPutAll: ' ifNil: [NameError @env0:___resolveBuiltinOrSignal___: ''';
				nextPutAll: id asString;
				nextPutAll: '''])'.
			^ self
		].
		aStream nextPutAll: (NameAst doitScopeNameFor: id) asString.
		^ self
	].
	aStream nextPutAll: id.

]

{ #category : 'other' }
NameAst >> ___emitSmalltalkOn___: aStream [
	"In code exec() compiled a builtin's name is the exec's global of that name,
	if it has one when the code runs (___builtinMayBeShadowed___, #3794)."

	((ctx isKindOf: LoadAst) and: [self ___builtinMayBeShadowed___])
		ifFalse: [^ self ___emitSmalltalkCoreOn___: aStream].
	aStream nextPutAll: '((___pyShadows___ @env0:== nil) ifTrue: ['.
	self ___emitSmalltalkCoreOn___: aStream.
	aStream
		nextPutAll: '] ifFalse: [(___pyShadows___ @env0:___globalNamed___: #''';
		nextPutAll: id asString;
		nextPutAll: ''') ifNil: ['.
	self ___emitSmalltalkCoreOn___: aStream.
	aStream nextPutAll: ']])'

]

{ #category : 'other' }
NameAst >> ___enclosingFuncDeclaresReservedParam___: aSymbol [
	"True iff aSymbol is a Smalltalk pseudo-variable (``self'', etc.)
	AND some enclosing FunctionDef/Lambda binds it as a PARAMETER or
	assigns it as a BODY LOCAL.  Drives the body rename: references to
	the original Python name emit the transport identifier ``_<name>''
	rather than Smalltalk's pseudo-variable, matching the temp the
	source generators declare (module defs, closures, @staticmethod
	bodies, and in-class methods that REBIND their self/cls parameter
	— ``self = None'' / ``self = tuple.__new__(cls, ...)'').

	The live receiver reference is NOT renamed: CallAst's
	isSelfReference: check fires before this method and emits
	Smalltalk ``self'' — except when the enclosing method rebinds it
	(CallAst selfParameterRebound), in which case isSelfReference:
	answers false and the walk below finds the parameter, landing on
	the ``_self'' temp the method generator initialised from the
	receiver."

	| node ivars idx argsNode argsIvars bodyIdx blockNode writesSet child |
	(NameAst isReservedSmalltalkIdentifier: aSymbol) ifFalse: [^ false].
	"A module compile, OR an exec()/eval() doit: a def compiled there declares
	its parameter under the same transport name, so its body must read it.
	Bailing out for the doit left ``def __init__(self, x): self.x = x'' run
	through exec() reading Smalltalk's self -- nil in a doit -- which is how
	every method CPython's dataclasses generates (it builds them with exec)
	failed with ``'UndefinedObject' object has no attribute 'x'''."
	(CallAst moduleClassBeingCompiled isNil
		and: [ModuleAst compilingDoitScope isNil]) ifTrue: [^ false].
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		"An enclosing INSTANCE METHOD whose self-param is aSymbol and is
		NOT rebound binds it to the Smalltalk RECEIVER -- no transport
		temp exists, and blocks capture ``self'' at any nesting depth,
		so the caller must emit plain ``self''.  (A @staticmethod inside
		a method-local class closing over the outer method's ``self'' --
		test_functools' lru_cache_weakrefable -- emitted an undeclared
		``_self'' before this check.)"
		"...UNLESS this is the class-body def currently being emitted in
		VALUE (block) form -- a conditional def, whose ``self'' is the
		transported temp rather than the receiver.  Anything nested inside
		it closes over that same temp, so the walk continues past this node
		and finds the parameter below."
		((node isKindOf: InstanceFunctionDefAst)
			and: [node ~~ CallAst classBodyValueDefNode
			and: [node allParameterNames notEmpty
			and: [node allParameterNames first asSymbol == aSymbol
			and: [(node ___rebindsParameterNamed___: aSymbol) not]]]])
			ifTrue: [^ false].
		(((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			and: [self ___defScopesName___: node enteredFrom: child])
			ifTrue: [
				ivars := node class allInstVarNames.
				idx := ivars indexOf: #args.
				argsNode := idx > 0 ifTrue: [node instVarAt: idx] ifFalse: [nil].
				argsNode ifNotNil: [
					argsIvars := argsNode class allInstVarNames.
					#(#args #posonlyargs #kwonlyargs) do: [:fld |
						| fldIdx list |
						fldIdx := argsIvars indexOf: fld.
						fldIdx > 0 ifTrue: [
							list := argsNode instVarAt: fldIdx.
							list ifNotNil: [
								(list anySatisfy:
									[:a | a name asSymbol == aSymbol asSymbol])
									ifTrue: [^ true]
							]
						]
					].
					#(#vararg #kwarg) do: [:fld |
						| fldIdx v |
						fldIdx := argsIvars indexOf: fld.
						fldIdx > 0 ifTrue: [
							v := argsNode instVarAt: fldIdx.
							(v notNil and: [v name asSymbol == aSymbol asSymbol])
								ifTrue: [^ true]
						]
					]
				].
				"Assigned-in-body check (FunctionDefAst only — lambdas
				can't assign).  body writes is the parser's record of
				assignment/for/with-as/walrus targets."
				(node isKindOf: FunctionDefAst) ifTrue: [
					bodyIdx := ivars indexOf: #body.
					blockNode := bodyIdx > 0 ifTrue: [node instVarAt: bodyIdx] ifFalse: [nil].
					(blockNode notNil and: [blockNode isKindOf: BlockAst]) ifTrue: [
						writesSet := blockNode writes.
						(writesSet notNil and: [writesSet includes: aSymbol asSymbol])
							ifTrue: [^ true]
					]
				]
			].
		child := node.
		node := node parent.
	].
	^ false

]

{ #category : 'Grail-other' }
NameAst >> ___evaluationIsInert___ [
	"The method's own receiver is always bound.  Any other name can raise
	NameError or UnboundLocalError, and when it does is observable."

	^ self ___irIsSelfReceiver___

]

{ #category : 'Grail-other' }
NameAst >> ___evaluationIsRepeatable___ [
	"A second read of a name answers what the first did, and a name that
	raises raises on the first."

	^ true

]

{ #category : 'other' }
NameAst >> ___generatorIterOf___: aComprehensionAst [
	"The `iter' expression of one ComprehensionAst clause (the ``in xs'' part),
	by instVar index."

	| idx |
	idx := aComprehensionAst class allInstVarNames indexOf: #iter.
	idx = 0 ifTrue: [^ nil].
	^ aComprehensionAst instVarAt: idx

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___inClassAnnotation___ [
	"Is this read in the annotation of a class-body ``x: T = v'' -- an
	expression PEP 649 evaluates in the class's ``__annotate__'' function,
	lazily, after the class exists?  That function is a scope of the class, as
	a method is, so its ``__class__'' is the class's own cell (``x: __class__''
	answers ``{'x': C}''), where a class-body value's is the enclosing class's
	(#2376).  Not under ``from __future__ import annotations'', which keeps
	the annotation as a string; and not in a lambda or comprehension of it, or
	any def, which are scopes of their own."

	| child node |
	CallAst futureAnnotations == true ifTrue: [^ false].
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: AnnAssignAst) and: [child == node annotation])
			ifTrue: [^ (node ___classBodyScope___ isKindOf: ClassDefAst)].
		((node isKindOf: FunctionDefAst) or: [(node isKindOf: LambdaAst)
			or: [(node isKindOf: ClassDefAst) or: [(node isKindOf: ListCompAst)
			or: [(node isKindOf: SetCompAst) or: [(node isKindOf: DictCompAst)
			or: [node isKindOf: GeneratorExpAst]]]]]]) ifTrue: [^ false].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'other' }
NameAst >> ___inFunctionScopeOfClassBody___ [
	"Whether a lambda BODY or a generator-expression BODY lies between this
	node and the nearest enclosing ClassDefAst.  A lambda's defaults and a
	genexp's outermost iterable are evaluated in the enclosing scope and do not
	count.  An inlined list/set/dict comprehension is not counted either: the
	class-body branches keep their existing answer for it."

	| child node |
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ false].
		((node isKindOf: LambdaAst)
			and: [self ___defScopesName___: node enteredFrom: child]) ifTrue: [^ true].
		((node isKindOf: GeneratorExpAst)
			and: [(child == node generators first
				and: [self ___reachedThroughIterOf___: child]) not]) ifTrue: [^ true].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'other' }
NameAst >> ___inNestedScopeWithinClassBody___ [
	"True when this NameAst sits inside a nested SCOPE -- a comprehension or a
	lambda -- that lies between it and the enclosing class body.

	Python's rule: a comprehension (like a lambda) is its own function scope,
	and a CLASS scope is NOT part of the enclosing-scope chain of a nested
	function.  So a free name read inside one skips the class namespace and
	resolves in the module/global scope:

	    y = 1
	    class C:
	        y = 2
	        vals = [(x, y) for x in range(2)]

	is [(0, 1), (1, 1)] in CPython -- the module's y, NOT the class's.  Grail
	read the class attribute and answered [(0, 2), (1, 2)] (test_listcomps
	test_in_class_scope_inside_function_1/_2).  It applies to every class-level
	name, methods included: ``class C: def f(self): pass;
	lst = [f for _ in range(1)]'' is a NameError in CPython.

	The ONE exception is the OUTERMOST ITERABLE of the outermost comprehension
	(``range(2)'' above, ``items'' in ``[x for x in items]''): CPython
	evaluates it in the ENCLOSING scope, which is precisely why it CAN see a
	class attribute.  A name reached through the first clause's ``iter'' is
	therefore not behind a scope boundary and the walk continues outward -- so
	an INNER comprehension's iterable is still inside the outer
	comprehension's scope and correctly answers true.

	Consulted ONLY by the class-SIBLING branches of printSmalltalkOn:, never by
	the whole class-body block: that block also holds the module-global,
	module-function and fast-path-builtin branches, and suppressing THOSE for a
	comprehension left every module global and builtin inside a class-body
	comprehension emitting a bare identifier -- which broke Django's import
	outright (4 DjangoTestCase failures) even though no Django class body
	matches the pattern this rule is about."

	| node child gens inClauseIter |
	child := self.
	node := parent.
	inClauseIter := false.
	[node notNil] whileTrue: [
		"A lambda's BODY is a function scope.  Its DEFAULTS are not: CPython
		evaluates them where the lambda is written, so in a class body
		``lambda v=label: v'' reads the class's ``label'' (#2293).  Arriving
		through the arguments node goes on outward, as a def's defaults do
		below."
		((node isKindOf: LambdaAst)
			and: [self ___defScopesName___: node enteredFrom: child]) ifTrue: [^ true].
		"Only a class BODY ends the walk.  A class's bases, keywords and
		decorators are evaluated in the scope around the class statement, so a
		read in one goes on outward: ``class D[T](make_base(T))'' in a class
		body reads the T of D's type-parameter scope, which an inline def holds
		(PythonParser >> ___rewriteTypeParamStatement___), and stopping at D
		read the enclosing class's attribute T instead."
		((node isKindOf: ClassDefAst) and: [child == node body]) ifTrue: [^ false].
		"A DEF's BODY is a function scope, so the class is not on its chain.
		This used to answer false at any def, on the reasoning that a def's
		body is never emitted during class-body value emit -- but a def in a
		CONDITIONAL class-body block is, inline, as a block value (ClassDefAst
		>> emitClassBodyIfDef:on:, FunctionDefAst >>
		printSmalltalkClassBodyRuntimeDefOn:).  Every free name in it then read
		the class namespace: a sibling method, a class attribute.  Grail wraps a
		def whose name GemStone reserves -- ``repeat'' -- in exactly such an
		``if True:'', so test_timeit's ``def repeat(self, ...)'' read the test
		class's own ``timeit'' method instead of the timeit module.  Arriving
		through the def's decorators, defaults or annotation is still the class
		body's own evaluation, and answers false as before."
		(node isKindOf: FunctionDefAst) ifTrue: [^ node ___bodyHolds___: child].
		"``iter'' hangs off the ComprehensionAst CLAUSE, one level below the
		comprehension node itself, so the ``did we come up through the
		iterable?'' test has to be made here and carried one step."
		(node isKindOf: ComprehensionAst) ifTrue: [
			inClauseIter := (self ___generatorIterOf___: node) == child].
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]]) ifTrue: [
			gens := self ___compGeneratorsOf___: node.
			"Only the FIRST clause's iterable is evaluated in the enclosing
			scope; a second ``for'' clause's iterable already runs inside the
			comprehension."
			(inClauseIter
				and: [gens notNil
				and: [gens notEmpty and: [gens first == child]]])
				ifFalse: [^ true].
			inClauseIter := false].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___inValueDefHeader___ [
	"Is this read in the HEADER -- a decorator or a parameter default -- of the
	def a class body is building as a value (CallAst classBodyValueDefNode: a
	def in a class-body ``if'', loop, ``try'' or ``with'')?  The class body
	evaluates the header, so a read there is a class-body read, while the
	window marks everything under the def as the def's own (#2376):

	    class C:
	        if True:
	            def m(self, c=__class__): ...     # NameError, as in CPython

	The IR's value read asks ___readsAsClassBodyValue___ with the window
	closed for such a read (plan P3.7); the ``__class__'' predicates ask this."

	^ CallAst classBodyValueDefNode notNil
		and: [CallAst classBodyValueDefNode ___valueDefHeaderContains___: self]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irClassContextLoadKind___ [
	"printSmalltalkOn:'s class-context block, for a METHOD body (the class-body
	VALUE branches never apply -- inClassBodyValueEmit is off while method
	sources are generated): a captured enclosing-function local reads through
	the class cell (#classCell, cut 81); a same-module top-level FUNCTION reads
	through the dynamic-slot-first BoundMethod shape (not emitted yet -- nil);
	a module variable, or a free name that resolves nowhere, loads through the
	module instance (#moduleInstance); a resolvable symbol is the bare
	identifier (#global).  Builtin functions were already refused above."

	self ___readsThroughClassCell___ ifTrue: [^ #classCell].
	"A same-module top-level FUNCTION: the dynamic-slot-first BoundMethod
	shape, emitted since cut 50 (___emitIRModuleFunctionReadOn___:)."
	(CallAst moduleFunctionNames notNil
		and: [(CallAst moduleFunctionNames includes: id asSymbol)
		and: [(self ___localBindingShadows___: id) not]]) ifTrue: [^ #moduleFunction].
	(self isModuleScopeName: id) ifTrue: [^ #moduleInstance].
	(NameAst isResolvableSymbol: id asSymbol) ifTrue: [^ #global].
	^ #moduleInstance

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irDunderClassLoadKind___ [
	"printSmalltalkOn:'s ``__class__'' read inside a METHOD of a module-scope
	class (cut 55) -- printDefiningClassOn:'s module-attribute route -- as
	#dunderClass; nil for every other spelling (a class-body value emit, a def
	that declares the name itself, a method-local class, no module).  The
	class-cell side effects of the text branch have already fired when the
	method's text twin was generated (see ___emitIRSuperZeroOn___:)."

	(ctx isKindOf: LoadAst) ifFalse: [^ nil].
	CallAst classBeingCompiled isNil ifTrue: [^ nil].
	"A class a DOIT defines is read out of its own cell, as a method-local
	class's is (plan P5.4)."
	(CallAst moduleClassBeingCompiled isNil and: [ModuleAst ___irBuildingDoit___ not])
		ifTrue: [^ nil].
	(CallAst inClassBodyValueEmit == true
		and: [CallAst classBodyValueDefNode isNil]) ifTrue: [^ nil].
	"Widened with printSmalltalkOn:'s twin: a method DECLARING the name
	``nonlocal'' shares the class's cell rather than owning a temp, so its read
	goes through the cell too.  A ``global __class__'' declaration still stands
	the branch down -- that names the module binding, which is not what the
	cell reads."
	((self ___declaredInEnclosingFunction___: #'__class__')
		and: [(self ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__') not])
		ifTrue: [^ nil].
	"A METHOD-LOCAL class is not a module attribute, so the class is recovered
	from the INJECTED cell instead -- printClassObjectOn:cellSelector:'s other
	branch, one send.  ___dunderClassCell___ rather than the plain
	___classCell___ because ``__class__'' wants what the cell HOLDS, and that
	read still answers the class when a metaclass has replaced the name binding
	with a non-class."
	CallAst classDefIsModuleScope == false ifTrue: [^ #dunderClassCell].
	^ #dunderClass

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irEligibleValueLocals___: localNames [
	"Three load shapes: a plain LOCAL (parameter or body-local temp); a MODULE
	name (variable or top-level def, loaded through the module instance so
	``del'' / rebinding behave); and a RESOLVABLE BARE GLOBAL (an exception
	class like TypeError -- a builtins-namespace name that resolves on the
	user's symbol list and is not a builtins METHOD, which would take the
	BoundMethod fast-path wrap instead).  Anything else -- the wrap, ``self''/
	reserved transport, super / __class__ / type, closure cells, doit scopes --
	stays on text.  Store-context names appear only on an Assign LHS."

	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	"A class-body value read (P3.3) is built by the class-body read both
	helpers share, which describes every such name."
	self ___readsAsClassBodyValue___ ifTrue: [^ true].
	"...and so is a read in a class-body method decorator (P3.3c)."
	self ___readsAsMethodDecoratorValue___ ifTrue: [^ true].
	self ___readsAsClassBodyClassCell___ ifTrue: [^ true].
	self ___readsAsClassBodyOwnCell___ ifTrue: [^ true].
	"A read in the body of a class a DOIT defines, built through IR, that the
	text's exec/eval class-body branches spell (plan P5.4): ___emitIRValueOn___:
	writes it with ___emitDoitClassBodyValueWith___:."
	(CallAst inClassBodyValueEmit == true and: [self ___doitClassBodyReadKind___ notNil])
		ifTrue: [^ true].
	"...and a PEP 695 annotation scope's read of the class namespace, inside
	a class build (plan P3.5): ___emitIRAnnotationScopeClassRead___:on:."
	(CallAst inClassBodyValueEmit == true and: [self ___annotationScopeClass___ notNil])
		ifTrue: [^ true].
	self ___irIsSelfReceiver___ ifTrue: [^ true].
	(localNames includes: id asString) ifTrue: [^ true].
	^ (self ___irNonLocalLoadKind___: localNames) notNil

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irFreeReadNeedsGuard___ [
	"Is this load, inside a nested def or lambda, a read of a FREE variable
	whose binding can be unbound -- so the emit must carry the text's
	UnboundLocalError guard?  Free: the innermost enclosing def / lambda does
	not bind the name (a comprehension target of an enclosing clause is bound
	by the clause, not free).  Unbindable: the text's own predicate,
	___guardedLocalNeedsCheck___: -- a body local of the binding scope, or a
	parameter that a ``del'' reaches; a plain parameter reads bare."

	| node |
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ false].
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [
			^ (self ___functionBindsPythonLocal___: node named: id asSymbol) not
				and: [self ___guardedLocalNeedsCheck___: id asSymbol]].
		node := node parent].
	^ false

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irIsSelfReceiver___ [
	"A load of the method's own receiver parameter ``self'' inside a class-body
	method -- the text emits Smalltalk ``self'' for it (the branch at the top
	of printSmalltalkOn:).  A nested def's own ``self'' parameter is that def's
	local, not the receiver, and is excluded as the text excludes it.

	So is an enclosing COMPREHENSION's target of the same spelling, again as
	the text excludes it (___emitSmalltalkOn___'s receiver branch): PEP 709
	inlines the comprehension, its target is the block temp ComprehensionAst
	registers, and every read inside -- directly, or from a lambda that closes
	over it -- is that temp, not the receiver.  Without the test, IR read the
	receiver for all of them, so ``def f(x): return [lambda: x for x in
	range(x)]'' answered the argument from every lambda, and even ``[x for x in
	range(x)]'' repeated the argument (#2256).  ___isEnclosingComprehensionTarget___:
	excludes the first clause's iterable, so ``range(x)'' -- and any read after
	the comprehension -- is still the receiver, as in CPython."

	^ (ctx isKindOf: LoadAst)
		and: [CallAst classBeingCompiled notNil
		and: [(((CallAst isSelfReference: id)
				and: [(self ___namesNoReceiver___: id) not])
			or: [self ___readsReceiverOfEnclosingMethod___: id])
		and: [(self ___isEnclosingComprehensionTarget___: id) not]]]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irNonLocalLoadKind___: localNames [
	"#module when printSmalltalkOn: would emit the ``self @env1:
	___moduleAttrLoad___: #name'' module-instance load -- for a module
	variable or top-level def, AND for a name that is neither of those and
	does not resolve on the symbol list either: the text's late module-name
	binding (a name a star import, globals().update or a decorator bound at
	run time), which is the same runtime lookup on the module instance and
	raises NameError on a miss.  #global when it would print the bare
	resolvable identifier; nil when an earlier text dispatcher branch would
	claim the name (super / __class__ / type, a reserved identifier, a builtin
	FUNCTION read as a value -- the BoundMethod wrap).  The census (batch 5)
	found the late-binding case blocking 32 stdlib defs, re._compiler's star
	import of _constants foremost.  Guarded: eligibility must never raise."

	"``nonlocal __class__'' is the ONE local that is not this frame's: popScope
	exempts the name from stripping, so a temp is declared and this
	short-circuit would answer nil for it -- leaving the read on the temp while
	the store goes to the class's shared cell.  The text read makes the same
	exception."
	^ [((localNames includes: id asString)
			and: [(id asSymbol == #'__class__'
				and: [self ___nearestEnclosingFunctionDeclaresNonlocal___: #'__class__']) not])
		ifTrue: [nil] ifFalse: [
		"The four special spellings below each have a branch of their own in
		the text, and each stands that branch down in some contexts -- where
		the text then resolves the name like any other.  Those fall-throughs are
		___irSpecialNameFallsThrough___, and they take the ordinary resolution
		(___irOrdinaryLoadKind___) exactly as the text's dispatcher does."
		id asSymbol == #'__class__' ifTrue: [
			self ___irDunderClassLoadKind___ ifNil: [
				self ___irSpecialNameFallsThrough___
					ifTrue: [self ___irOrdinaryLoadKind___] ifFalse: [nil]]] ifFalse: [
		id asSymbol == #'type' ifTrue: [
			self ___irTypeLoadKind___ ifNil: [
				self ___irSpecialNameFallsThrough___
					ifTrue: [self ___irOrdinaryLoadKind___] ifFalse: [nil]]] ifFalse: [
		id asSymbol == #'super' ifTrue: [
			self ___irSuperLoadKind___ ifNil: [
				self ___irSpecialNameFallsThrough___
					ifTrue: [self ___irOrdinaryLoadKind___] ifFalse: [nil]]] ifFalse: [
		(FunctionDefAst isSmalltalkReservedIdentifier: id asString)
			ifTrue: [
				"A reserved-name load THAT READS THROUGH THE CLASS CELL is a
				 captured enclosing-function local, not this method's receiver,
				 and the cell read is correct whatever the name is spelled --
				 ___classCell___:of: is name-agnostic.
				 The text says so itself: ___readsThroughClassCell___'s comment
				 records that its second caller is the reserved-name transport
				 rename, which ``must stand down for exactly the same reads''.
				 Refusing here was therefore WIDER than the text's own handling
				 -- 30 rows on the suite manifest, almost all of them ``self''
				 captured by a method-local class's __new__ (``class B1(self.
				 basetype): def __new__(cls, v): ... self.basetype.__new__ ...'',
				 which test_bytes and datetimetester are full of)."
				self ___readsThroughClassCell___
					ifTrue: [#classCell]
					ifFalse: [
						self ___irSpecialNameFallsThrough___
							ifTrue: [self ___irOrdinaryLoadKind___] ifFalse: [nil]]]
			ifFalse: [self ___irOrdinaryLoadKind___]]]]]]
		on: Error do: [:ex | nil]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irOrdinaryLoadKind___ [
	"The load kind of a name no special-spelling branch claims -- the tail of
	printSmalltalkOn:'s dispatcher: a builtin function read as a value (the
	BoundMethod wrap), the class-context resolution inside a method, and in a
	module def the module-instance load (a module variable or top-level def, or
	a late-bound free name) or the bare resolvable global; in a doit, the bare
	resolvable global or #doitGlobal.  nil with no module class outside a doit."

	self isFastPathBuiltinName ifTrue: [^ #builtinValue].
	CallAst classBeingCompiled notNil ifTrue: [
		| k |
		k := self ___irClassContextLoadKind___.
		"In a METHOD of a class a doit defines (plan P5.4) there is no module
		instance: a name the doit's scope binds is a leaf (PyMethodIRBuilder
		>> leafFor:), answered before this is asked, and any other is the
		doit's free-name read, as below."
		(ModuleAst compilingDoitScope notNil
			and: [k == #moduleInstance or: [k == #moduleFunction]]) ifTrue: [
				^ (NameAst isResolvableSymbol: id asSymbol) ifTrue: [#global] ifFalse: [#doitGlobal]].
		^ k].
	"In a DOIT (plan P5.1) a name its scope binds is a leaf, answered before
	this is asked.  Any other is the text's free-name read: a resolvable
	symbol is the bare global, as the text's bare identifier compiles; the rest
	resolve at run time through the exec's scope and globals, then builtins
	(#doitGlobal, emitDoitEnclosingScopeLoad:on:'s send)."
	ModuleAst compilingDoitScope notNil ifTrue: [
		^ (NameAst isResolvableSymbol: id asSymbol) ifTrue: [#global] ifFalse: [#doitGlobal]].
	CallAst moduleClassBeingCompiled isNil ifTrue: [^ nil].
	((self isModuleVariableName: id)
		or: [CallAst moduleFunctionNames notNil
			and: [CallAst moduleFunctionNames includes: id]])
		ifTrue: [^ #module].
	^ (NameAst isResolvableSymbol: id asSymbol) ifTrue: [#global] ifFalse: [#module]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	((ctx isKindOf: LoadAst) and: [localSet includes: id asString])
		ifTrue: [aSet add: id asString].
	^ self

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irRefusalDetail___: localSet [
	"___irNonLocalLoadKind___:'s nil exits, told apart for the census."

	"A special spelling whose own branch refused and that the text does NOT
	then resolve as an ordinary name (___irSpecialNameFallsThrough___) is named
	for its spelling; one that falls through refused in the ordinary
	resolution, and is named by the rows below it."
	id asSymbol == #'super' ifTrue: [
		(self ___declaredInEnclosingFunction___: #'super')
			ifTrue: [^ #'NameAst:super-declaredInFunction']].
	id asSymbol == #'__class__' ifTrue: [
		self ___irSpecialNameFallsThrough___ ifFalse: [^ #'NameAst:__class__-other']].
	"MIRRORS ___irNonLocalLoadKind___:'s order: the reserved-name test stands
	down for a read that goes through the class cell, so such a read must not
	be named for its spelling -- it is the #classCell kind, which admits it."
	((FunctionDefAst isSmalltalkReservedIdentifier: id asString)
		and: [self ___readsThroughClassCell___ not
		and: [self ___irSpecialNameFallsThrough___ not]])
			ifTrue: [^ #'NameAst:reservedIdentifier'].
	CallAst classBeingCompiled isNil ifTrue: [
		CallAst moduleClassBeingCompiled isNil ifTrue: [^ #'NameAst:noModule']].
	"Nothing else can answer nil, so what is left is an INVARIANT (P1.3).

	A non-special name in a method takes ___irClassContextLoadKind___, which
	has no nil exit; in a module def it takes ___irOrdinaryLoadKind___'s module
	tail, which has none either.  ``type'' always resolves (its own kind, or
	the ordinary one); ``super'' not declared by an enclosing function is
	#superClass / #superShadowed, or the ordinary kind when the module binds
	it; a reserved name or ``super'' read through the class cell is #classCell.
	So ___irNonLocalLoadKind___: answers nil past the rows above only when its
	``on: Error do: [nil]'' guard fired, or for a NameAst with no ctx.  Four
	rows used to stand here -- `NameAst:super-other', `NameAst:classCell',
	`NameAst:classContextOther' and `NameAst:other' -- each naming a load the
	predicate admits."
	^ #'invariant:NameAst-loadKindNil'

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irSpecialNameFallsThrough___ [
	"For a load of one of the specially-spelled names -- ``__class__'',
	``type'', ``super'', a Smalltalk reserved identifier -- whose own branch
	answered nil: does the TEXT then resolve it as an ordinary name?  Each is
	the condition under which the text's special branch stands down and its
	dispatcher reaches the ordinary module / class-context read:

	* ``__class__'' with NO class being compiled: a module-level def.  CPython
	  compiles it as a global read, NameError unless the module binds it
	  (module >> ___globalAt___:otherwise: says why the module object's own
	  __class__ is not a global).  A class-body value emit or a ``global
	  __class__'' in a method keep refusing (P3).
	* ``type'' whenever the fast-path branch does not claim it -- a module (or
	  class-cell) binding shadows the builtin.
	* ``super'' when the MODULE binds it (``class super: ...''), or the globals
	  of an exec bring their own ``__builtins__''; an enclosing
	  function's own ``super'' that is not read through the class cell keeps
	  refusing (the transport rename).
	* a reserved identifier (``nil = 3'' at module level) when it is a module
	  variable no enclosing function binds -- the module-instance load under
	  the Python name.  A reserved-named parameter or local is a local, answered
	  before any of this; a free one bound nowhere keeps refusing."

	| sym |
	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	sym := id asSymbol.
	sym == #'__class__' ifTrue: [
		"In the body of a class a DOIT defines, the text's own branches all
		need a module class or a method, so the read is an ordinary one there
		(plan P5.4)."
		(ModuleAst compilingDoitScope notNil
			and: [CallAst classBeingCompiled notNil
			and: [CallAst moduleClassBeingCompiled isNil
			and: [CallAst inClassBodyValueEmit == true
			and: [CallAst classBodyValueDefNode isNil]]]]) ifTrue: [^ true].
		^ CallAst classBeingCompiled isNil
			and: [CallAst inClassBodyValueEmit ~~ true]].
	sym == #'type' ifTrue: [^ true].
	sym == #'super' ifTrue: [
		^ (self ___declaredInEnclosingFunction___: #'super') not
			and: [(self isModuleVariableName: #'super')
				or: [self ___builtinsAreOverridden___]]].
	^ (self isModuleVariableName: id)
		and: [(self ___declaredInEnclosingFunction___: sym) not]

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irSuperLoadKind___ [
	"printSmalltalkOn:'s bare-``super'' branch (cut 86), which is ``super'' read
	as a VALUE -- everything the two call-shape rewrites do not consume:
	``super.__init__(x)'', ``f = super'', ``class mysuper(super)'',
	``super(int, int, int)''.  A super() CALL never reaches here; CallAst's
	#superZero / #superExplicit shapes claim those, and any other call spelling
	refuses the whole def, so this is only ever the value read.

	#superShadowed where the text emits its run-time shadow probe, #superClass
	where it emits the bare ``Super''.  The guards are the text's, in its order:
	an enclosing function declaring ``super'' itself, and a MODULE binding of
	the name, both stand the branch down -- a module may define ``class super:''
	or have the attribute patched, and then the binding wins over the builtin,
	as for any shadowed builtin.

	The class-cell side effect of the text branch (``CallAst
	classNeedsClassCell: true'', because CPython creates the __class__ cell for
	any method that so much as references ``super'') has already fired when the
	method's text twin was generated -- the same reasoning
	___irDunderClassLoadKind___ records, and the reason this method sets
	nothing."

	(ctx isKindOf: LoadAst) ifFalse: [^ nil].
	(self ___declaredInEnclosingFunction___: #'super') ifTrue: [
		"...and when that declaration is reached THROUGH THE CLASS CELL, the
		read is an ordinary captured enclosing-function local and the cell
		read spells it.  ``super'' is a Smalltalk reserved identifier, so it
		would have taken ___irNonLocalLoadKind___:'s reserved-name branch --
		which already answers #classCell for exactly this shape, and whose
		comment records that the cell read is
		NAME-AGNOSTIC -- except that the ``super'' test above it claims the
		name first and refused outright.

		test_super's test_shadowed_local is the shape: ``class super:'' in a
		test method, then a method-local class whose method calls
		``super()''.  The call is NOT the zero-argument rewrite -- CallAst's
		___superNameIsShadowed___ declines it -- so it is an ordinary call of
		whatever the name holds, and the name is a captured local.

		Without a cell the read is the text's reserved-name TRANSPORT rename,
		which is a different emit, so that keeps refusing."
		^ self ___readsThroughClassCell___ ifTrue: [#classCell] ifFalse: [nil]].
	(self isModuleVariableName: #'super') ifTrue: [^ nil].
	self ___builtinsAreOverridden___ ifTrue: [^ nil].
	"No module class means nothing could have been patched, so the text emits
	Super directly rather than probing for a shadow."
	CallAst moduleClassBeingCompiled isNil ifTrue: [^ #superClass].
	^ #superShadowed

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___irTypeLoadKind___ [
	"printSmalltalkOn:'s ``type'' read as a VALUE (cut 55): the bare global
	``type'' -- the class, not a BoundMethod wrapper -- whenever the fast-path
	builtin branch would claim it (not shadowed by a Python binding, not the
	function position of a call, not a class-def base); nil otherwise, where
	the text's own resolution (a captured cell, a module attribute) applies."

	(ctx isKindOf: LoadAst) ifFalse: [^ nil].
	self ___readsThroughClassCell___ ifTrue: [^ nil].
	"EXPERIMENT: admit the function position of a call too."
	self isFunctionPositionOfCall ifTrue: [
		(self ___pythonBindingShadows___: id) ifTrue: [^ nil].
		^ #global].
	self isFastPathBuiltinName ifFalse: [^ nil].
	^ #global

]

{ #category : 'Grail-IR' }
NameAst >> ___irUnboundReadSignalWith___: aBuilder [
	"The IR of an unbound read's failure arm: the text's
	___unboundReadSignalSource___, as a send.

	A DOIT's scope name is no local of anything: an empty slot is a name that
	is not defined.  A read is then the builtin of that name or raises NameError,
	as the text's doit read does (``(x ifNil: [NameError
	___resolveBuiltinOrSignal___: 'x'])''), at the top of the doit or in a def
	inside it; a ``del'' raises."

	(aBuilder isDoitScopeLeaf: (aBuilder leafFor: id asSymbol)) ifTrue: [
		^ aBuilder
			send: ((ctx isKindOf: LoadAst)
				ifTrue: [#'___resolveBuiltinOrSignal___:']
				ifFalse: [#'___signalUndefined___:'])
			to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: id asString } env: 0].
	^ self ___readsFreeVariable___
		ifTrue: [aBuilder
			send: #'___signalUnboundFree___:'
			to: (aBuilder globalNamed: #NameError)
			with: { aBuilder obj: self ___unboundReadSymbolName___ asSymbol } env: 0]
		ifFalse: [aBuilder
			send: #'___signalUnbound___:'
			to: (aBuilder globalNamed: #UnboundLocalError)
			with: { aBuilder obj: self ___unboundReadSymbolName___ asSymbol } env: 1]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___isAnnotationScopeLambda___: aLambda [
	"Is aLambda one PythonParser synthesized as an annotation scope -- a
	TypeVar's bound, constraints or default, or a generic alias's value -- and
	so an argument of ``___typing___._grail_type_param'' or
	``___typing___._grail_type_alias'' (PythonParser >> ___emitTypeParam:like:
	into:renaming:, ___rewriteTypeParamStatement___)?"

	| call function |
	call := aLambda parent.
	(call isKindOf: CallAst) ifFalse: [^ false].
	function := call function.
	^ (function isKindOf: AttributeAst)
		and: [(function value isKindOf: NameAst)
		and: [function value id asString = '___typing___'
		and: [#('_grail_type_param' '_grail_type_alias') includes: function attr asString]]]

]

{ #category : 'other' }
NameAst >> ___isDeclaredForThisScope___: aSymbol [
	"isVariableIsDeclared:, with the class body's own names invisible when this
	read sits in a nested scope inside it.

	isVariableIsDeclared: switches to the class-body-blind ``FromMethod'' walk
	when it climbs out of a FunctionDefAst or a LambdaAst, but not out of a
	COMPREHENSION -- which is equally a scope of its own in Python 3, and
	equally does not see the enclosing class namespace.  So a class-level
	``y'' counted as a declaration for a read inside a class-body
	comprehension, and the doit fallback above concluded that a bare ``y''
	would compile.  In a doit it does not: the name is in no symbol-list slot,
	so the SMALLTALK compiler rejects the whole exec with ``undefined symbol
	y'' before running a line of it.

	    exec('class _C:\\n    y = 1\\n    [x + y for x in range(2)]')

	is a plain NameError in CPython (the comprehension skips class scope and
	finds no global ``y''), which is what the fallback now emits.

	Only this guard consults it.  ___inNestedScopeWithinClassBody___ already
	encodes the same rule -- including its one exception, the outermost
	comprehension's outermost iterable, which CPython DOES evaluate in the
	enclosing scope -- for the class-sibling read branches above."

	self ___inNestedScopeWithinClassBody___
		ifTrue: [^ self isVariableIsDeclaredFromMethod: aSymbol].
	^ self isVariableIsDeclared: aSymbol

]

{ #category : 'other' }
NameAst >> ___isEnclosingComprehensionTarget___: aSymbol [
	"Phase A: true if aSymbol is the target (loop variable) of any
	enclosing ListComp / DictComp / SetComp / GeneratorExp.
	Comprehension targets are bound as Smalltalk block locals by
	ComprehensionAst codegen, so reads of them should emit the bare
	identifier instead of routing through module dynamicInstVarAt:.

	Walks the parent chain looking for a node whose class name
	includes ``Comp'' or ``GeneratorExp'', then checks that node's
	`generators' field (a sequence of ComprehensionAst, each with a
	`target' field that is either a NameAst or a TupleAst of NameAst).

	THE OUTERMOST ITERABLE IS NOT INSIDE THE COMPREHENSION.  CPython evaluates
	the FIRST for-clause's iterable in the ENCLOSING scope, so a name read
	there is not the comprehension's own target even when the target has the
	same spelling:

	    class _C:
	        x = 3
	        y = [x for [x ** x for x in range(x)][x - 1] in l]

	The ``x'' in ``range(x)'' is the enclosing scope's, and in a class body
	that means the comprehension skips the class namespace and finds no module
	global -- a NameError, which is what test_listcomps test_nested_2 asserts
	for its class scope.  Reporting it as a comp target instead emitted the
	BARE identifier, and a class body compiles as one method where that name is
	in no slot, so the Smalltalk compiler rejected the whole class with
	``undefined symbol x'' -- an uncatchable CompileError in place of a
	catchable NameError.

	ComprehensionAst >> emitGenerators:from:on:innerBody:outerSource: already
	hoists that iterable OUT of the block that declares the target temp, for
	the same reason; this is the name-resolution half of the same rule.

	The exception is only the first clause of each comprehension: a second
	``for'' clause's iterable already runs inside the comprehension, and an
	INNER comprehension's iterable is still inside the OUTER one's scope, so
	the walk continues outward and correctly answers true there.
	___inNestedScopeWithinClassBody___ carries the identical test, for the
	class-sibling read branches."

	| node child gens inClauseIter |
	child := self.
	node := parent.
	inClauseIter := false.
	[node notNil] whileTrue: [
		"``iter'' hangs off the ComprehensionAst CLAUSE, one level below the
		comprehension node itself, so the ``did we come up through the
		iterable?'' test has to be made here and carried one step."
		(node isKindOf: ComprehensionAst) ifTrue: [
			inClauseIter := (self ___generatorIterOf___: node) == child].
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]])
			ifTrue: [
				gens := self ___compGeneratorsOf___: node.
				((inClauseIter
					and: [gens notNil
					and: [gens notEmpty and: [gens first == child]]]) not
					and: [self ___compNodeBindsTarget___: node named: aSymbol])
						ifTrue: [^ true].
				inClauseIter := false].
		child := node.
		node := node parent.
	].
	^ false

]

{ #category : 'other' }
NameAst >> ___isFreeInScopeNestedInDoit___ [
	"Does this name sit in a function, lambda, generator expression or class
	body of a doit, with none of the scopes around it binding or declaring it?"

	^ self ___placeInDoit___ == #nested

]

{ #category : 'Grail-traceback' }
NameAst >> ___isImportedAtModuleScope___ [
	"Whether this name is bound by an import at module scope, anywhere in
	the module -- CPython's is_import_originated, which reads the module's
	own symbol table for the name's DEF_IMPORT flag.  A call on such a name's
	attribute is not compiled as a method call there, so its traceback
	position keeps its own start (CallAst >> ___startsAtMethodName___)."

	| module names |
	module := [self ___moduleAst___] on: Error do: [:ex | nil].
	module isNil ifTrue: [^ false].
	names := Set new.
	module ___collectModuleScopeImportNamesInto___: names.
	^ names includes: id asString

]

{ #category : 'other' }
NameAst >> ___isWithin___: aNode [
	"Is the receiver aNode, or somewhere below it?"

	| node |
	node := self.
	[node notNil] whileTrue: [
		node == aNode ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'other' }
NameAst >> ___localBindingShadows___: aSymbol [
	"True when a LOCAL Python binding visible from this node shadows
	module-level resolution of aSymbol: a true python-local (parameter
	or body binding) of an enclosing function, or the target of an
	enclosing comprehension.  This is the guard tier for module-level
	shortcuts (module-function BoundMethods, module self-sends) --
	module-scope bindings themselves do NOT count, since they are what
	those shortcuts resolve to."

	(self ___pythonLocalInEnclosingFunctions___: aSymbol) ifTrue: [^ true].
	^ self ___isEnclosingComprehensionTarget___: aSymbol

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___mangledId___ [
	"The name AS COMPILED: private-name mangled when this node sits inside a
	class body (see AbstractNode >> ___manglePrivate___:), so ``__x'' written
	in class C is _C__x.  The counterpart of AttributeAst >> ___mangledAttr___
	and FunctionDefAst >> ___mangledName___.

	Used ONLY on the class-body paths -- the name sets those consult
	(classFunctionNames, classAttrNames, classInferredSlotNames) are themselves filled
	with mangled names, so an unmangled probe simply missed.  The ENCLOSING-
	SCOPE fallbacks keep the raw name: CPython mangles there too and so raises
	NameError for a module-level ``__x'' read from a class body, but Grail has
	always resolved it and nothing is gained by breaking that."

	^ self ___manglePrivate___: id

]

{ #category : 'other' }
NameAst >> ___namesNoReceiver___: aSymbol [
	"True when aSymbol, spelled like the receiver parameter (CallAst >>
	isSelfReference:), is nonetheless not the receiver here: a nested def or
	lambda binds it (___boundInNestedFunction___:), or a class statement stands
	between it and the method (___classScopeHidesReceiver___:, #2363).  Every
	receiver fast path asks this, so the receiver READ and the receiver STORES
	and SENDS agree on what ``self'' is."

	^ (self ___boundInNestedFunction___: aSymbol)
		or: [self ___classScopeHidesReceiver___: aSymbol]

]

{ #category : 'Grail-declaration checks' }
NameAst >> ___noteNamesIn___: aScope [

	(ctx isKindOf: LoadAst) ifTrue: [aScope use: id] ifFalse: [aScope bind: id]

]

{ #category : 'other' }
NameAst >> ___onlyDoitLocalsBind___ [
	"Is this a name that, of the two namespaces exec() or eval() was given, only
	the LOCALS bind or may bind?  False with one mapping for both.  See
	___readsPastDoitLocals___."

	| list scope record |
	list := ModuleAst compilingDoitScope.
	list isNil ifTrue: [^ false].
	scope := list objectNamed: #'___pyGlobals___'.
	(scope isKindOf: SymbolDictionary) ifFalse: [^ false].
	(scope includesKey: #'___pyGlobalsView___') ifFalse: [
		((builtins ___instance___) @env1:___grailLiveLocals___) isNil ifTrue: [^ false].
		^ (self ___boundAtTopLevel___: id)
			or: [(NameAst ___doitScopeBinds___: (NameAst doitScopeNameFor: id asSymbol)) not]].
	record := scope dynamicInstVarAt: #'___grailDoitLocals___'.
	record isNil ifTrue: [^ false].
	^ (self ___boundAtTopLevel___: id)
		or: [((record at: 1) @env1:__contains__: (NameAst ___bindingKeyFor___: id) asString) == true]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___placeInDoit___ [
	"Where this name sits in a doit: #top at the source's top level, #nested in a
	function, lambda, generator expression or class body of it, and nil when one
	of the scopes around it binds or declares the name.

	One walk outward.  A default, a decorator, a base class and a generator
	expression's first iterable belong to the scope around them.  A list, set or
	dict comprehension is no scope of its own at the top level, where CPython
	inlines it, but one inside a class body hides that body's names."

	| child node nested hidesClass inClauseIter gens |
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ nil].
	nested := false.
	hidesClass := false.
	inClauseIter := false.
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			ifTrue: [
				(self ___climbEntersScopeOf___: node from: child) ifTrue: [
					((self ___functionDeclaresGlobal___: node named: id)
						or: [self ___functionBindsPythonLocal___: node named: id]) ifTrue: [^ nil].
					nested := true.
					hidesClass := true]].
		((node isKindOf: ClassDefAst) and: [child == node body]) ifTrue: [
			(hidesClass not and: [node body writes notNil
				and: [node body writes includes: id asSymbol]]) ifTrue: [^ nil].
			nested := true].
		(node isKindOf: ComprehensionAst) ifTrue: [
			inClauseIter := (self ___generatorIterOf___: node) == child].
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]]) ifTrue: [
				gens := self ___compGeneratorsOf___: node.
				(inClauseIter
					and: [gens notNil
					and: [gens notEmpty and: [gens first == child]]]) ifFalse: [
						hidesClass := true.
						(node isKindOf: GeneratorExpAst) ifTrue: [nested := true]].
				inClauseIter := false].
		child := node.
		node := node parent].
	^ nested ifTrue: [#nested] ifFalse: [#top]

]

{ #category : 'Grail-code generation' }
NameAst >> ___printSiblingFunctionOn___: aStream [
	"A class-body read of a sibling def's name answers THE FUNCTION -- the
	interned ``Cls.m'' handle, UnboundMethod definingClass:selector:, the very
	object a later ``Cls.m'' read and a class-body decorator's base both
	answer.

	It used to be a receiver-less BoundMethod minted per read.  That called
	correctly (both take the first argument as the receiver, and both resolve
	a foreign first argument from the defining class -- enum's
	``_generate_next_value_(name, ...)'') but it was a NEW object each time, so
	``f = __repr__'' and ``recursive_repr()(__repr__)'' in one class body held
	two different objects where CPython holds one (test_reprlib's
	test__wrapped__), and it printed as ``<bound method
	UndefinedObject.__repr__ of None>''.

	Through object class >> ___classBodySiblingValue___:, which answers the
	same function for a plain def, and what CPython's namespace holds for a
	decorated one or a @property (#1580)."

	self ___emitSiblingFunctionWith___: (ClassBuildTextEmitter on: aStream)

]

{ #category : 'other' }
NameAst >> ___pythonBindingShadows___: aSymbol [
	"True when ANY Python binding visible from this node shadows
	builtin-level resolution of aSymbol: a local binding (see
	___localBindingShadows___:), a module-body binding -- variable OR
	top-level def (re.py's own ``def compile'' must shadow the
	``compile'' builtin for the whole module) -- or, during class-body
	value emit, a class attribute of the same name (Python reads the
	class-local).  This is the guard tier for builtin fast paths and
	class-instantiation shortcuts.

	PRECISE by construction: built from params + the writes set + the
	parser-recorded module name sets, never from the over-approximating
	``variables'' walk (comprehension targets, f-string hints)."

	(self ___sourceBindingShadows___: aSymbol) ifTrue: [^ true].
	"A DOIT (exec/eval) compiles against CALLER-PROVIDED globals, and a name
	seeded from that dict shadows the builtin exactly as a module global
	would: eval('lambda: len([])', {'len': fake}) must read fake
	(test_dynamic's eval_gives_lambda_custom_globals).  The seeding runs
	before the compile, so membership is a compile-time fact here; both
	NameAst's first-class reads and every CallAst fast path consult THIS
	predicate, which is what makes the one clause cover load and call."
	(ModuleAst compilingDoitScope notNil
		and: [(ModuleAst compilingDoitScope
			objectNamed: (NameAst doitScopeNameFor: aSymbol)) notNil]) ifTrue: [^ true].
	^ false

]

{ #category : 'other' }
NameAst >> ___reachedThroughIterOf___: aComprehensionAst [
	"Whether this node sits under aComprehensionAst's ``iter''."

	| node |
	node := self.
	[node notNil and: [node ~~ aComprehensionAst]] whileTrue: [
		node == aComprehensionAst iter ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsAsClassBodyClassCell___ [
	"Is this a read of ``__class__'' directly in a class-body value -- not in
	a lambda or generator expression of it, not in a def emitted as a value,
	not in an annotation scope, not a name a method decorator's scope binds,
	and not where the enclosing function binds the name -- which
	___emitClassBodyClassCellWith___: describes?  ___emitSmalltalkOn___:'s
	earlier branches cannot claim such a read, so it is tested first there, as
	the class-body value read is.

	A method DECORATOR's ``__class__'' is one too (plan P3.7b): the decorator
	is evaluated in the class body, and the text's class-body ``__class__''
	branch, which this description is, wrote it -- unless the class body binds
	``__class__'' itself, which the decorator scope's own branch reads.

	Nor a body that binds ``__class__'' anywhere: the read is then the
	body's own, which ___readsAsClassBodyValue___ claims (#2375).  But a read
	in the HEADER of a def built as a value -- its decorators and defaults --
	is one, whatever the window says: the class body evaluates them (#2376)."

	^ (ctx isKindOf: LoadAst)
		and: [id asSymbol == #'__class__'
		and: [CallAst inClassBodyValueEmit == true
		and: [(CallAst classBodyValueDefNode isNil or: [self ___inValueDefHeader___])
		and: [CallAst moduleClassBeingCompiled notNil
		and: [ModuleAst compilingDoitScope isNil
		and: [self ___classBodyBindsSpecialSpelling___ not
		and: [self ___inClassAnnotation___ not
		and: [(CallAst classBodyDecoratorScope isNil
			or: [(CallAst classBodyDecoratorScope value includes: id asSymbol) not])
		and: [(self ___declaredInEnclosingFunction___: id asSymbol) not
		and: [self ___inFunctionScopeOfClassBody___ not
		and: [self ___readsDoitLiveMapping___ not
		and: [self ___readsMethodAnnotationClassScope___ not
		and: [self ___annotationScopeClass___ isNil]]]]]]]]]]]]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsAsClassBodyOwnCell___ [
	"Is this a read of ``__class__'' or ``__classdict__'' from a FUNCTION SCOPE
	written directly in a class body -- a lambda, a generator expression's body,
	a class-level annotation's ``__annotate__'' (___inClassAnnotation___) --
	which closes over the class's implicit cells as a method does, and which
	___emitClassBodyOwnCellWith___: describes?  Not in a def emitted as a
	value (but in a lambda in its header, which the class body evaluates:
	#2376), nor where an enclosing or nested function binds the name; and not
	in the reads ___emitSmalltalkOn___: claims before this one (a doit's live
	mapping, an annotation scope, a decorator scope's names), so the IR
	backend, which tests it earlier, claims the same reads."

	^ (ctx isKindOf: LoadAst)
		and: [(id asSymbol == #'__class__' or: [id asSymbol == #'__classdict__'])
		and: [CallAst inClassBodyValueEmit == true
		and: [(CallAst classBodyValueDefNode isNil or: [self ___inValueDefHeader___])
		and: [CallAst classBeingCompiled notNil
		and: [(self ___declaredInEnclosingFunction___: id asSymbol) not
		and: [(self ___boundInNestedFunction___: id asSymbol) not
		and: [(self ___inFunctionScopeOfClassBody___ or: [self ___inClassAnnotation___])
		and: [self ___readsDoitLiveMapping___ not
		and: [self ___readsMethodAnnotationClassScope___ not
		and: [self ___annotationScopeClass___ isNil
		and: [CallAst classBodyDecoratorScope isNil
			or: [(CallAst classBodyDecoratorScope value includes: id asSymbol) not]]]]]]]]]]]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsAsClassBodyValue___ [
	"Is this a class-body VALUE read that ___emitClassBodyValueWith___:
	describes -- in an attribute value, a default or a bare expression of a
	class body in a module, where nothing narrower claims the name?

	Not in a doit (no module class), not inside a lambda or comprehension of
	the body (a scope of its own, which skips the class), not in a def
	emitted as a VALUE (classBodyValueDefNode), not in a method decorator's
	or an annotation's scope, and not one of the spellings with branches of
	their own (``__class__'', ``__classdict__'', ``super'').  Every such read
	keeps ___emitSmalltalkOn___:'s own branches -- except ``super'' or
	``__class__'' in a body that binds the name, which reads its binding as
	any name does (___classBodyBindsSpecialSpelling___, #2375), in a value
	def's header too (#2376).  A body that calls locals() or vars() is
	included: the description writes its probe (plan P3.6)."

	^ (ctx isKindOf: LoadAst)
		and: [CallAst inClassBodyValueEmit == true
		and: [CallAst classBeingCompiled notNil
		and: [CallAst moduleClassBeingCompiled notNil
		and: [(CallAst classBodyValueDefNode isNil
			or: [self ___classBodyBindsSpecialSpelling___
				and: [self ___inValueDefHeader___]])
		and: [ModuleAst compilingDoitScope isNil
		and: [CallAst classBodyDecoratorScope isNil
		and: [((#(#'__class__' #'__classdict__' #'super') includes: id asSymbol) not
			or: [self ___classBodyBindsSpecialSpelling___])
		and: [self ___inNestedScopeWithinClassBody___ not
		and: [self ___readsDoitLiveMapping___ not
		and: [self ___readsMethodAnnotationClassScope___ not
		and: [self ___annotationScopeClass___ isNil]]]]]]]]]]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsAsMethodDecoratorValue___ [
	"Is this a read in a class-body METHOD DECORATOR's expression that
	___emitMethodDecoratorValueWith___: describes?  The decorator scope is
	announced (printMethodDecoratorsOn:decorators:className:siblingNames: and
	its marking and property-accessor siblings), the decorator is being
	emitted, and otherwise the conditions of ___readsAsClassBodyValue___: a
	class and a module being compiled, no doit, no def emitted as a value,
	not inside a lambda or comprehension of the
	decorator, not an annotation-scope read, and not ``__class__'',
	``__classdict__'' or ``super'', which keep ___emitSmalltalkOn___:'s own
	branches -- unless the class body binds the name, which the decorator
	scope reads off the class as it reads any other (plan P3.7b; the text's
	decorator-scope branch, which comes before those)."

	^ (ctx isKindOf: LoadAst)
		and: [CallAst classBodyDecoratorScope notNil
		and: [CallAst inDecoratorEmit == true
		and: [CallAst classBeingCompiled notNil
		and: [CallAst moduleClassBeingCompiled notNil
		and: [CallAst classBodyValueDefNode isNil
		and: [ModuleAst compilingDoitScope isNil
		and: [((#(#'__class__' #'__classdict__' #'super') includes: id asSymbol) not
			or: [CallAst classBodyDecoratorScope value includes: id asSymbol])
		and: [self ___inNestedScopeWithinClassBody___ not
		and: [self ___readsDoitLiveMapping___ not
		and: [self ___readsMethodAnnotationClassScope___ not
		and: [self ___annotationScopeClass___ isNil]]]]]]]]]]]

]

{ #category : 'other' }
NameAst >> ___readsDeclaredGlobalPastDoitLocals___ [
	"Is this a read of a name declared ``global'', in source exec() runs with
	separate locals (#3793)?

	The locals are laid over the globals in the one scope the source runs in, so
	the slot there may hold the locals' value, or nothing yet.  CPython reads such
	a name with LOAD_GLOBAL.  The function around the read may declare it, or any
	scope of the source, which makes it global at the top level too, and so in
	every scope that does not bind it."

	| list scope |
	list := ModuleAst compilingDoitScope.
	list isNil ifTrue: [^ false].
	scope := list objectNamed: #'___pyGlobals___'.
	(scope isKindOf: SymbolDictionary) ifFalse: [^ false].
	((scope includesKey: #'___pyGlobalsView___')
		or: [((builtins ___instance___) @env1:___grailLiveLocals___) notNil]) ifFalse: [^ false].
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ false].
	(self ___globalDeclarationWinsFor___: id) ifTrue: [^ true].
	^ (self ___separateLocalsSourceDeclaresGlobal___: id)
		and: [self ___placeInDoit___ notNil]

]

{ #category : 'other' }
NameAst >> ___readsDoitLiveMapping___ [
	"Is this a free-name LOAD in the top-level code of an exec()/eval() that
	was handed a LIVE mapping -- a locals (or globals) argument Grail reads
	through __getitem__ rather than copying into the doit's scope (builtins
	>> _eval:kw:, ___isPlainCopyableMapping___:)?

	CPython's LOAD_NAME asks the locals mapping FIRST, then globals, then
	builtins.  Grail bound builtins and the seeded plain-dict globals at
	compile time and consulted a live mapping only when both had missed, so
	a dict subclass as locals was the LAST place looked:

	    eval('len', {}, D())               # CPython asks D; Grail: builtin len
	    eval('a', {'a': 1}, D(a=2))        # CPython 2; Grail 1

	Such a read therefore compiles to NameError >> ___resolveDoitName___:,
	which runs the lookup in CPython's order as the code runs.  The live
	mapping is installed before the doit compiles, and a doit is compiled
	afresh for every call, so this is a compile-time fact.

	TOP-LEVEL only.  Inside a def, a lambda, a generator expression or a class
	body a free name is LOAD_GLOBAL (or the class namespace), which never
	consults the locals mapping -- ``eval('(lambda: len)()', {}, D())'' is the
	builtin in CPython too.  A list, set or dict comprehension is INLINED
	(PEP 709), so its body reads the mapping like the code around it -- except
	for its own loop variables, which are declared names, as is a walrus
	target: both keep their temp or scope slot."

	| temps node child |
	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	ModuleAst compilingDoitScope isNil ifTrue: [^ false].
	"The parser's own name for an f-string field's formatter, in no mapping."
	id asSymbol == #'___fformat___' ifTrue: [^ false].
	temps := SessionTemps current.
	((temps at: #'GrailLiveLocals' ifAbsent: [nil]) isNil
		and: [(temps at: #'GrailLiveGlobals' ifAbsent: [nil]) isNil]) ifTrue: [^ false].
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		"A type alias's value too: it is evaluated later, in a scope of its own,
		 where a free name is LOAD_GLOBAL."
		((node isKindOf: FunctionDefAst)
			or: [(node isKindOf: LambdaAst)
			or: [(node isKindOf: ClassDefAst)
			or: [node isKindOf: TypeAliasValueAst]]]) ifTrue: [^ false].
		"A generator expression is its own scope EXCEPT for its first
		iterable, which CPython evaluates in the enclosing scope and passes
		in: ``eval('(x for x in [len])', {}, D())'' reads len from D."
		(node isKindOf: GeneratorExpAst) ifTrue: [
			(node generators notEmpty
				and: [child == node generators first
				and: [self ___isWithin___: node generators first iter]]) ifFalse: [^ false]].
		child := node.
		node := node parent].
	(self ___isDeclaredForThisScope___: id asSymbol) ifTrue: [^ false].
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ false].
	(self isModuleVariableName: id) ifTrue: [^ false].
	(self ___boundAtTopLevel___: id asSymbol) ifTrue: [^ false].
	^ true

]

{ #category : 'Grail-IR Codegen' }
NameAst >> ___readsEnclosingDefPastDoitLeaf___: aBuilder [
	"Does this read name a local of an enclosing def that the builder only
	answers with its lazy DOIT leaf (PyMethodIRBuilder >> leafFor:, plan P5.4)?
	A method of a class in a def of a doit reads the def's ``x'' through the
	class's cell, as a method of a method-local class in a module does, even
	when the doit binds an ``x'' of its own: that one is a global the def's
	local shadows.  The lazy leaf would have read the doit's."

	^ ModuleAst compilingDoitScope notNil
		and: [(aBuilder isLocalNamed: id asSymbol) not
		and: [self ___declaredInEnclosingFunction___: id asSymbol]]

]

{ #category : 'other' }
NameAst >> ___readsFreeVariable___ [
	"Is this load a read of a FREE variable -- one the innermost scope around it
	does not bind, so it reaches an enclosing function's binding?  When that
	binding is empty CPython raises NameError, ``cannot access free variable'',
	where an empty LOCAL raises UnboundLocalError (#1712).

	The innermost scope is the nearest def, lambda or class whose BODY holds
	the read, or a generator expression.  A def's defaults and decorators, a
	class's bases and keywords, and a generator's first iterable are evaluated
	in the scope around them, so the walk goes past those.  A list, set or dict
	comprehension is no scope at all: PEP 709 inlines it into its function.

	A def's ANNOTATIONS are not among those any more.  PEP 649 evaluates them
	in the def's annotation scope, a function of its own that binds nothing,
	so a name they reach in an enclosing function is free there: ``def
	outer(): def f(x: format): ...'' with ``format'' bound later is
	CPython's NameError, where the annotate block said ``cannot access local
	variable'' (test_type_annotations test_name_clash_with_format).  The owner
	def is reached only from below its annotations -- see CallAst >>
	annotationOwnerDefNode."

	| child node |
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ false].
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		node == CallAst annotationOwnerDefNode ifTrue: [^ true].
		"So is a type alias's value, evaluated lazily in a scope of its own:
		 ``type MissingName = list[_My_X]'' with _My_X bound later in the
		 function is NameError, ``cannot access free variable'' (test_type_aliases
		 test_raising)."
		(node isKindOf: TypeAliasValueAst) ifTrue: [^ true].
		(((node isKindOf: FunctionDefAst) or: [(node isKindOf: LambdaAst)
			or: [node isKindOf: ClassDefAst]]) and: [child == node body])
				ifTrue: [^ (self ___functionBindsPythonLocal___: node named: id asSymbol) not].
		((node isKindOf: GeneratorExpAst)
			and: [(self ___isWithin___: node generators first iter) not])
				ifTrue: [^ true].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsImplicitClassBodyName___ [
	"Is this a read of one of the names CPython's class body binds before its
	first statement -- ``__module__ = __name__'', ``__qualname__ = '...''',
	``__firstlineno__ = N'' -- so that the body reads them as its own
	namespace's?  Asked of a class-body value read (___emitClassBodyValueWith___:).

	Grail stores all three on the class from outside the body, so codegen saw
	no binding and a read went to the module, which has none: NameError for
	``m = __module__'' (#2346).  The class's own binding is read at run time
	(object >> ___classBodyDynamicRead___:), which also sees the body rebind or
	delete one; a read the namespace cannot answer goes on to the enclosing
	scopes, as LOAD_NAME's does.

	And ``__name__'' or ``__new__'' in a body that binds it, which has no
	accessor pair to read (ClassDefAst class >> ___hasNoAccessorPair___:,
	#2838, #3763): the value the body stored in the class's holder once that
	has run, and the module's name before.

	Not one of the three in a body that declares it global or nonlocal: the
	value was stored to that binding and the class namespace has none
	(ClassDefAst >> ___emitImplicitStoreElsewhere___:value:on:, #3162,
	#3333), so the read is that binding's, as for any declared name."

	| cls |
	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	(#(#'__module__' #'__qualname__' #'__firstlineno__') includes: id asSymbol) ifTrue: [
		cls := self ___classBodyScope___.
		^ (cls notNil and: [cls ___classBodyDeclaresElsewhere___: id asSymbol]) not].
	^ (id asSymbol == #'__name__' or: [id asSymbol == #'__new__'])
		and: [CallAst classAttrNames notNil
		and: [CallAst classAttrNames includes: id asSymbol]]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsMethodAnnotationClassScope___ [
	"Is this a read, in an annotation of one of a class body's defs, of a name
	that class body binds?

	CPython evaluates such an annotation in an annotation scope that sees the
	class namespace: the scope gets a ``__classdict__'' free variable
	(Python/symtable.c:2872), a name the class binds is an implicit global of
	it (Python/symtable.c:731-751), and that is read from the class namespace
	FIRST, then from the globals and builtins -- LOAD_FROM_DICT_OR_GLOBALS
	(Python/codegen.c:3254).  Grail compiled these reads as if the class were
	not there, so ``def meth(self, x: Nested)'' with ``class Nested'' later in
	the body was a NameError, and a nested ``class format'' was the builtin
	(test_type_annotations test_class_scoping and
	test_name_clash_with_format).

	A name the class declares ``nonlocal'' is not one of these: it stays free,
	read through the enclosing function's cell as before, and ClassDefAst
	leaves it out of the set.

	A lambda or a comprehension INSIDE the annotation is a scope of its own,
	which does not see the class (test_listcomps' rule, and
	method_annotation_comprehension.py), so those reads stay as they were."

	| names |
	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	names := CallAst methodAnnotationClassScope.
	names isNil ifTrue: [^ false].
	^ (names includes: self ___mangledId___ asSymbol)
		and: [self ___inNestedScopeWithinClassBody___ not]

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___readsPastDoitLocals___ [
	"Is this a read, in a scope nested in exec'd or eval'd source, of a name only
	that source's own LOCALS bind (#3617)?

	With separate globals and locals the source runs in one scope, the locals
	laid over the globals, which is LOAD_NAME's order at its top level.  A def,
	a lambda, a generator expression and a class body inside it read a free
	name with LOAD_GLOBAL's: the globals, then the builtins.  The locals are the
	mapping handed in and whatever the top level binds.

	Only such a name is resolved at run time.  Any other in the scope came from
	the globals, and its slot is as fast to read as ever.

	A locals mapping read live (a dict subclass, or no dict at all) is never
	copied into the scope, so there every name the scope lacks is resolved.

	A name declared ``global'' is read past the locals from the top level as well
	(___readsDeclaredGlobalPastDoitLocals___)."

	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	ModuleAst compilingDoitScope isNil ifTrue: [^ false].
	(self ___isFreeInScopeNestedInDoit___ and: [self ___onlyDoitLocalsBind___])
		ifTrue: [^ true].
	^ self ___readsDeclaredGlobalPastDoitLocals___

]

{ #category : 'other' }
NameAst >> ___readsReceiverOfEnclosingMethod___: aSymbol [
	"True when aSymbol, read here past a class statement, is the receiver of
	the method that class statement stands in -- a class body, or a lambda or
	comprehension in it, reading the enclosing method's ``self'' or a
	classmethod's ``cls''.  That is Smalltalk ``self'' there, as it is in the
	method itself.

	CallAst >> isSelfReference: cannot say so: it compares with
	selfParameterName, which while a method-local class is emitted is that
	class's OWN methods' receiver name.  So the enclosing method's receiver
	was the receiver only when it happened to be spelled the same way --
	``self'' -- and a classmethod's ``cls'' was emitted as an undeclared
	variable, which cost the whole method (#2585)."

	^ self ___readsReceiverOfEnclosingMethod___: aSymbol pastClass: false

]

{ #category : 'other' }
NameAst >> ___readsReceiverOfEnclosingMethod___: aSymbol pastClass: aBoolean [
	"___readsReceiverOfEnclosingMethod___:, from a walk that has already
	crossed a class when aBoolean is true -- as the closure-cell store of a
	class statement asks it, from where the statement stands, on behalf of
	the class's methods (ClassDefAst >> ___enclosingScopeIdentifierFor___:).

	Walking out: a nested def or lambda that binds the name claims it
	(___boundInNestedFunction___:), and so does a class body that binds it,
	for a read in the body itself; the first method reached decides, by its
	receiver parameter's name, when a class lay between -- without one this
	is the method being compiled, whose receiver isSelfReference: already
	answers, including the cases where it must not be ``self'' (a receiver
	the body rebinds, a conditional def compiled as a block).  A static
	method has no receiver."

	| node child pastClass inFunction receiver |
	(self ___boundInNestedFunction___: aSymbol) ifTrue: [^ false].
	child := self.
	node := parent.
	pastClass := aBoolean.
	inFunction := false.
	[node notNil] whileTrue: [
		(node isKindOf: StaticFunctionDefAst) ifTrue: [^ false].
		((node isKindOf: InstanceFunctionDefAst)
			or: [node isKindOf: ClassFunctionDefAst]) ifTrue: [
				pastClass ifFalse: [^ false].
				receiver := node ___receiverParamName___.
				^ receiver notNil
					and: [receiver asSymbol == aSymbol asSymbol
					and: [(node ___rebindsParameterNamed___: aSymbol) not]]].
		(((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst])
			and: [self ___defScopesName___: node enteredFrom: child])
				ifTrue: [inFunction := true].
		((node isKindOf: ClassDefAst) and: [node body == child]) ifTrue: [
			(inFunction not
				and: [(node body writes ifNil: [#()]) includes: aSymbol asSymbol])
					ifTrue: [^ false].
			pastClass := true].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'other' }
NameAst >> ___readsThroughClassCell___ [
	"Does THIS read of ``id'' resolve through the class's closure cell rather
	than through a Smalltalk temp?

	True when the name belongs to a function OUTSIDE the nearest enclosing
	class: the method string-compiles onto that class with no lexical link to
	the enclosing method's temps, so the classdef stores the captured value on
	the class and the method reads it back.  False in the three places a class
	body emits INLINE in the enclosing method -- attribute values, base
	expressions, decorator expressions -- where the temp is reachable and no
	cell was ever stored.

	One predicate, two callers: the cell-read branch that acts on it, and the
	reserved-name transport rename that must stand down for exactly the same
	reads.  They were written as separate copies once; the copies disagreed."

	"Bases, keywords and decorators are evaluated where the statement stands,
	so they ask the header-aware question: a local of the enclosing method is
	a temp, a name from beyond that method's class is that class's cell
	(___headerLocalBeyondClass___ has the test_abc case)."

	(ctx isKindOf: LoadAst) ifFalse: [^ false].
	CallAst classBeingCompiled isNil ifTrue: [^ false].
	"A comprehension's own iteration variable is a block temp of the
	 comprehension (PEP 709 inlines it into the method), never a cell -- even
	 when an enclosing function or a type-parameter scope binds the same name.
	 The cell read answered that binding for every element: ``[X for X in [1,
	 2]]'' in a method of ``class C[X]'' was [X, X] (test_type_params
	 test_name_non_collision_08)."
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^ false].
	"Every INLINE class-body context asks the same header-aware question:
	attribute values, the sibling-def ``f.attr = v'' and runtime statements
	(classBodyRuntimeClass), bases, keywords and decorators.  A local of the
	method the class statement sits in stays a temp; a name from beyond that
	method's class is its cell -- where a bare name could never have compiled
	(``class G: x = M'' or ``bar.tag = marker'' in a method's class, test_abc
	test_descriptors_with_abstractmethod's NotBool)."
	((CallAst inClassBodyValueEmit == true
		or: [CallAst inBasesEmit == true
		or: [CallAst inDecoratorEmit == true]])
		or: [CallAst classBodyRuntimeClass notNil])
			ifTrue: [^ self ___headerLocalBeyondClass___: id].
	^ self ___enclosingFunctionLocalBeyondClass___: id

]

{ #category : 'Grail-codegen helpers' }
NameAst >> ___sourceBindingShadows___: aSymbol [
	"The part of ___pythonBindingShadows___: that the source alone decides,
	whatever the namespace it is to run in holds."

	(self ___localBindingShadows___: aSymbol) ifTrue: [^ true].
	(self isModuleVariableName: aSymbol) ifTrue: [^ true].
	"A name read through a live exec()/eval() mapping is whatever that mapping
	says, builtin or not, so no builtin fast path may claim it."
	((aSymbol asString = id asString) and: [self ___readsDoitLiveMapping___])
		ifTrue: [^ true].
	(CallAst moduleFunctionNames notNil
		and: [CallAst moduleFunctionNames includes: aSymbol asSymbol]) ifTrue: [^ true].
	"Not from inside a nested scope, where the class namespace is not visible
	-- see ___inNestedScopeWithinClassBody___.  A class attribute of the name
	anywhere in the body; and whatever else the body has bound by now
	(___classBodyHasBound___:): a sibling def, a @staticmethod, a method alias
	or a nested class once its statement has run (#2409), and a name bound in
	a loop, ``if'', ``try'', ``with'' or walrus (#2505), whose class-body read
	falls back to the builtin when the binding did not run."
	(CallAst inClassBodyValueEmit
		and: [self ___inNestedScopeWithinClassBody___ not
		and: [(CallAst classAttrNames notNil
				and: [CallAst classAttrNames includes: aSymbol asSymbol])
			or: [self ___classBodyHasBound___: aSymbol asSymbol]]]) ifTrue: [^ true].
	"Top-level (root) body binding.  Covers the EVAL path, where the
	module compile context (moduleVariableNames / moduleFunctionNames)
	is not set: ``abs = 42; abs'' evaluated via ModuleAst
	evaluateSource: binds abs in the root block's writes."
	^ self ___boundAtTopLevel___: aSymbol

]

{ #category : 'other' }
NameAst >> ___targetPattern___: targetNode bindsName: aSymbol [
	"True iff the given assignment-target pattern (a NameAst, or a
	Tuple/List/Starred nesting of them) binds aSymbol."

	| cls ivars idx elts inner |
	(targetNode isKindOf: NameAst) ifTrue: [
		^ targetNode id asSymbol == aSymbol asSymbol].
	cls := targetNode class name.
	((cls == #TupleAst) or: [cls == #ListAst]) ifTrue: [
		ivars := targetNode class allInstVarNames.
		idx := ivars indexOf: #elts.
		elts := idx > 0 ifTrue: [targetNode instVarAt: idx] ifFalse: [nil].
		elts ifNotNil: [
			elts do: [:e |
				(self ___targetPattern___: e bindsName: aSymbol) ifTrue: [^ true]]].
		^ false].
	cls == #StarredAst ifTrue: [
		ivars := targetNode class allInstVarNames.
		idx := ivars indexOf: #value.
		inner := idx > 0 ifTrue: [targetNode instVarAt: idx] ifFalse: [nil].
		inner ifNotNil: [^ self ___targetPattern___: inner bindsName: aSymbol].
		^ false].
	^ false

]

{ #category : 'other' }
NameAst >> ___unboundReadSignal___ [
	"The source of an unbound read's failure arm, symbol included: the name as
	the error quotes it (___unboundReadSymbolName___)."

	| name |
	name := self ___unboundReadSymbolName___.
	^ self ___unboundReadSignalSource___ ,
		(name = id asString ifTrue: [name] ifFalse: ['''' , name , ''''])

]

{ #category : 'other' }
NameAst >> ___unboundReadSignalSource___ [
	"The source of an unbound read's failure arm, up to the name's symbol:
	NameError for a free variable (___readsFreeVariable___), UnboundLocalError
	for a local."

	^ self ___readsFreeVariable___
		ifTrue: ['NameError @env0:___signalUnboundFree___: #']
		ifFalse: ['UnboundLocalError ___signalUnbound___: #']

]

{ #category : 'other' }
NameAst >> ___unboundReadSymbolName___ [
	"The name an unbound read's error quotes: as written, so ``_'' for every
	spelling the parser gives it.  CPython's ``cannot access local variable
	'_' ...'' read ``'___unused___''' in Grail (#2811).  The text arm quotes
	the symbol only for such a name, so every other guard reads as it did."

	^ NameAst ___writtenSpellingOf___: id

]

{ #category : 'other' }
NameAst >> assertContextIsLoad [

	ctx assertIsLoad.

]

{ #category : 'other' }
NameAst >> assertContextIsStore [

	ctx assertIsStore.

]

{ #category : 'other' }
NameAst >> ctx [

	^ ctx

]

{ #category : 'other' }
NameAst >> ctx: aContext [

	ctx := aContext.

]

{ #category : 'Grail-codegen helpers' }
NameAst >> emitBuiltinFirstClassRead: aName on: aStream [
	"A first-class READ of a builtin name (``f = len'', ``map(len, xs)'').

	Three emit sites shared one raw ``BoundMethod receiver: ... selector:''
	construction, which had two defects the ___globalAt___:otherwise: chain
	repairs at once: a FRESH wrapper per read (so ``len is len'' answered
	False where CPython's builtins have stable identity -- the chain caches
	the wrap in the module's dynamic slot), and blindness to a runtime
	rebinding (``builtins.len = fake'' stores into that same slot, which
	the chain probes FIRST -- test_dynamic's modify_builtins family reads
	the CURRENT value exactly as CPython's LOAD_GLOBAL does).

	The otherwise-block keeps the historical construction as the fallback;
	for a name the family probe cannot wrap it behaves exactly as every
	read did before."

	"UNDER A ``__builtins__'' OVERRIDE the chain below is the wrong namespace
	entirely: it reads the one real builtins singleton, which is exactly what
	the caller replaced.  Route to the runtime resolver instead, which
	consults the override and raises NameError when it has no such name."
	self ___emitBuiltinFirstClassRead___: aName with: (ClassBuildTextEmitter on: aStream)

]

{ #category : 'Grail-codegen helpers' }
NameAst >> emitDoitEnclosingScopeLoad: aSymbol on: aStream [
	"The ``fall back to the enclosing scope'' half of a class-body sibling read
	when the class body is compiled in a DOIT (exec/eval) rather than into a
	module class.  The module form -- ``<ModuleClass> @env0:___instance___
	@env1:___moduleAttrLoad___:'' -- has no receiver here: there is no module
	instance.

	What the enclosing scope IS, in a doit, is the SymbolDictionary
	ModuleAst>>evaluateSource:usingModuleScope:as: puts in the compiler's
	symbol list.  ensureModuleScope: pre-creates a slot for every module-body
	variable of the source being compiled, so a bare identifier for one of
	those names always resolves -- that is the same mechanism that lets
	``_C := ...'' compile at all.

	For any OTHER name a bare identifier would be a Smalltalk CompileError, so
	emit Python's NameError instead.  That is also the right answer: the name
	is bound neither on the class under construction nor in the enclosing
	scope of the compiled source."

	self ___classBodyReadsPastDoitLocals___ ifTrue: [
		aStream
			nextPutAll: '(NameError @env0:___resolveDoitGlobalPastLocals___: ''';
			nextPutAll: (NameAst ___bindingKeyFor___: aSymbol);
			nextPutAll: ''' scope: ___pyGlobals___)'.
		^ self].
	((self isModuleVariableName: aSymbol)
		or: [CallAst moduleFunctionNames notNil
			and: [CallAst moduleFunctionNames includes: aSymbol asSymbol]])
		ifTrue: [
			aStream nextPutAll: aSymbol.
			^ self].
	"Raised through ___signalUndefined___: so the exception carries CPython's
	``name''.  The MESSAGE is unchanged -- the helper builds the same
	``name 'x' is not defined'' text -- but the attribute is what traceback.py
	needs to offer ``Did you mean: ...?'' and the ``Did you forget to import'' hint,
	and what stdlib code reading ``e.name'' expects.  Emitting the raise inline
	left every bare-name miss compiled into a function body without it; only the
	MODULE-global path (module>>___moduleAttrLoad___:) had been converted.

	``___signalUndefined___:'' is an env-0 classmethod and generated code is env 1,
	hence the @env0: prefix.  Only the NAME is quoted now, so the doubled-quote
	gymnastics the old inline message needed are gone.

	``___resolveBuiltinOrSignal___:'' rather than ___signalUndefined___: so a
	name INJECTED into builtins at run time (``builtins.__dict__['_'] = ...'',
	which is how gettext.install() publishes ``_'') still resolves.  Compiling
	an unconditional raise made that idiom unusable: the name does not exist
	when the reader is compiled, and nothing later could be consulted.  On a
	miss the resolver raises the identical NameError, so this only converts a
	certain failure into a lookup.

	PARENTHESISED, which the emit was not.  This is an EXPRESSION, and when the
	unresolved name is CALLED -- ``spam(a=1)'' for an undefined spam -- the
	caller appends its own keyword parts to whatever this emitted.  Unbracketed,
	the two merged into a single selector: the generated source read
	``NameError @env0:___resolve...: 'spam' value: a value: b'', which is one
	keyword message ``___resolve...:value:value:'' that nothing implements, so
	the intended NameError surfaced as an uncatchable MessageNotUnderstood.
	Longstanding -- the previous ___signalUndefined___: emit had the same shape
	and merged the same way."

	"IN AN exec()'s SCOPE THE NAME IS RESOLVED THROUGH THAT SCOPE, at run time.
	A free name has no slot when it is compiled, and a function the exec
	defines keeps reading the doit's scope long after the exec returned -- so
	``def g(): return next(me)'' followed by ``me = g()'' in a SEPARATE exec
	(every doctest example is one) found nothing: the builtins-only resolver
	cannot see the exec's namespace at all once the exec is over.  CPython's
	LOAD_GLOBAL reads the globals dict as the function runs.  The scope is
	named by its ``___pyGlobals___'' handle, which ensureModuleScope: binds; a
	doit compiled against some other symbol list (a class body nested in a
	function) has none and keeps the builtins resolver."
	((ModuleAst compilingDoitScope) notNil
		and: [((ModuleAst compilingDoitScope) resolveSymbol: #'___pyGlobals___') notNil])
			ifTrue: [
				aStream nextPutAll: '(NameError @env0:___resolveDoitGlobal___: '; nextPut: $'.
				aStream nextPutAll: (NameAst ___bindingKeyFor___: aSymbol); nextPutAll: ''' scope: ___pyGlobals___)'.
				^ self].
	aStream nextPutAll: '(NameError @env0:___resolveBuiltinOrSignal___: '; nextPut: $'.
	aStream nextPutAll: (NameAst ___bindingKeyFor___: aSymbol); nextPut: $'.
	aStream nextPut: $)

]

{ #category : 'Grail-codegen helpers' }
NameAst >> emitModuleAttrLoad: aSymbol receiverExpr: receiverString on: aStream [
	"Phase A emit pattern for module attribute loads:
		(<receiver> @env0:dynamicInstVarAt: #'name' ifAbsent: [NameError ___signal___: ...])
	receiverString is the Smalltalk source for the receiver expression
	(``self'' from inside the module body / a top-level def, or
	``<ModuleClass> @env0:___instance___'' from inside a user class
	method that references a module global).

	Routes through ``module>>___moduleAttrLoad___:'' which probes
	dynamic-instVar storage, falls through to class-method lookup
	(lazy-wrapping top-level defs as BoundMethods), and raises
	NameError on miss.  The class-fallback step is what makes
	``def foo: ...; f = foo'' work without pre-storing a BoundMethod
	at def time — which would in turn block rebinding detection in
	CallAst's bare-call dispatch.

	The name is the binding KEY, which is ``_'' for every spelling the parser
	gave ``_'' (NameAst class >> ___bindingKeyFor___:, #2854)."

	aStream
		nextPutAll: '(';
		nextPutAll: receiverString;
		nextPutAll: ' @env1:___moduleAttrLoad___: #''';
		nextPutAll: (NameAst ___bindingKeyFor___: aSymbol);
		nextPutAll: ''')'.

]

{ #category : 'other' }
NameAst >> id [

	^id

]

{ #category : 'other' }
NameAst >> id: aSymbol [

	id := aSymbol

]

{ #category : 'other' }
NameAst >> injectSuperArguments: anArray scope: aScope [

	| type objectOrType |
	type := aScope superInfo
		at: #'type'
		ifAbsent: [].
	objectOrType := aScope superInfo
		at: #'objectOrType'
		ifAbsent: [].
	(((type isNil not) and: [objectOrType isNil not]) and: [id == #'super']) ifTrue: ["in case of calling super"
		anArray add: type.
		anArray add: objectOrType.
	].

]

{ #category : 'other' }
NameAst >> isBaseOfClassDef [
	"True if this NameAst is one of the `bases` of an enclosing
	ClassDefAst (i.e. ``class Markup(str):`` — `str` is the base).
	Used to suppress the BoundMethod fast-path so the bare class
	identifier (resolved through the symbol list to e.g. Unicode7)
	is emitted as the parent expression of the ``subclass:`` send."

	(parent isKindOf: ClassDefAst) ifFalse: [^false].
	parent bases isNil ifTrue: [^false].
	^ parent bases includes: self

]

{ #category : 'other' }
NameAst >> isFastPathBuiltinName [
	"True if this load-context read names a builtin that the codegen
	considers fast-path eligible (any arity), and is not shadowed by an
	enclosing-scope local.

	Returns false when this NameAst is the function position of a CallAst
	— in that case, CallAst>>printSmalltalkOn: has already decided whether
	to emit the fast path or fall through to the legacy varargs path. We
	must not wrap the function in a BoundMethod and force the legacy path
	through reflective dispatch."

	(self isFunctionPositionOfCall) ifTrue: [^false].
	(self isBaseOfClassDef) ifTrue: [^false].
	"Shadow check, PRECISE (see ___pythonBindingShadows___:).  Previously
	isVariableIsDeclared:, whose over-approximating `variables' walk made
	a mere comprehension target suppress the builtin for the whole
	function -- `vals = [len for len in xs]; len(s)' then raised
	UnboundLocalError on the second len."
	(self ___pythonBindingShadows___: id) ifTrue: [^false].
	"A comprehension loop variable shadows the builtin for both the
	store that binds it and every read in the comprehension body —
	``(cwd / to_path(dir) for dir in dirs)'' in django.template.
	autoreload names its target ``dir''.  Without this, the store
	emits ``(BoundMethod ...) := ...'', which doesn't parse."
	(self ___isEnclosingComprehensionTarget___: id) ifTrue: [^false].
	^ self class isFastPathBuiltinName: id

]

{ #category : 'other' }
NameAst >> isFunctionPositionOfCall [
	"True if this NameAst is the `function` of an enclosing CallAst (i.e.
	`name(...)`-style call site). Used to suppress the BoundMethod special
	case when the name is being called directly."

	(parent isKindOf: CallAst) ifFalse: [^false].
	^ parent function == self

]

{ #category : 'other' }
NameAst >> isModuleScopeName: aSymbol [
	"True if aSymbol was declared in the enclosing module body's
	scope (recorded by the parser into ``CallAst moduleVariableNames'').
	Python's LEGB free-variable lookup inside a class method body
	does NOT include the class scope — bare names skip past the
	class to the module's globals.  So we do not shadow on class
	inst vars or class method names; the only thing that takes
	precedence is the self parameter (a real local of the method).

	Phase A: module globals live in dynamicInstVarAt: storage rather
	than static instVars on the module class, so the discriminator
	queries ``CallAst moduleVariableNames'' rather than
	``modCls allInstVarNames''."

	(CallAst moduleClassBeingCompiled) ifNil: [^false].
	(self isModuleVariableName: aSymbol) ifFalse: [^false].
	(CallAst selfParameterName notNil
		and: [CallAst selfParameterName asSymbol = aSymbol asSymbol])
			ifTrue: [^false].
	^ true

]

{ #category : 'Grail-codegen helpers' }
NameAst >> isModuleVariableName: aSymbol [
	"Phase A: true if aSymbol was declared in the module body's scope
	(as recorded by the parser into ``CallAst moduleVariableNames'').
	Function names are tracked separately in ``moduleFunctionNames'' —
	this returns false for them."

	| names |
	names := CallAst moduleVariableNames.
	names ifNil: [^ false].
	^ names includes: aSymbol asSymbol

]

{ #category : 'other' }
NameAst >> printOn: aStream [

	super printOn: aStream.
	aStream nextPut: $(;
		nextPutAll: id;
		nextPut: $).

]

{ #category : 'other' }
NameAst >> printSmalltalkAssignmentOn: aStream [

	self printSmalltalkOn: aStream.
	aStream nextPutAll: 'value'.

]

{ #category : 'Grail-traceback' }
NameAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]

{ #category : 'other' }
NameAst >> setTo: aValue scope: aScope [

	self assertContextIsStore.
	aScope set: id to: aValue.

]

{ #category : 'Grail-name mangling' }
NameAst >> writtenId [
	"The name as it appears in the SOURCE -- differs from ``id'' only when the
	parser private-name mangled it (``__x'' in class Foo has id _Foo__x) or
	renamed the wildcard (``_'' has id ___unused___, or a numbered def's).

	For DIAGNOSTICS, never for resolution: every scope decision compares ``id'',
	the mangled spelling, because that is what CPython binds.  But some of
	CPython's compile-time messages quote the name as written -- measured:
	``[[(__x:=2) for _ in range(2)] for __x in range(2)]'' inside class Foo
	raises ``assignment expression cannot rebind comprehension iteration
	variable '__x''' (test_named_expressions
	test_named_expression_invalid_mangled_class_variables), where the collision
	itself is detected between two mangled names."

	^ writtenId ifNil: [id]

]

{ #category : 'Grail-name mangling' }
NameAst >> writtenId: aSymbol [
	writtenId := aSymbol

]
