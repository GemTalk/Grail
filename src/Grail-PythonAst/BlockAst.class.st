Class {
	#name : 'BlockAst',
	#superclass : 'SuiteAst',
	#instVars : [
		'variables',
		'tempCount',
		'writes',
		'hasReturnBlocking',
		'globalNames',
		'reads',
		'nonlocalNames',
		'cellNames'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-IR Codegen' }
BlockAst >> ___emitIRStatementsOn___: aBuilder [
	"Emit each statement into the current builder context; stop after an
	unconditional return (Smalltalk rejects statements after ^, and Python's
	dead code after return is dropped -- same rule as printSmalltalkOn:)."

	body do: [:stmt |
		stmt ___emitIRStatementOn___: aBuilder.
		stmt isUnconditionalReturn ifTrue: [^ self]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
BlockAst >> ___irEligibleStatementsWithLocals___: localNames [
	"Every statement in this block is IR-emittable."

	^ body allSatisfy: [:stmt | stmt ___irEligibleStatementLocals___: localNames]

]

{ #category : 'Grail-IR Codegen' }
BlockAst >> ___irFlowBound___: boundIn locals: localSet [
	"Walk the statements in order, each from the set the previous one left;
	nil as soon as one cannot be proven."

	| bound |
	bound := boundIn.
	body do: [:stmt |
		bound := stmt ___irFlowBound___: bound locals: localSet.
		bound isNil ifTrue: [^ nil]].
	^ bound

]

{ #category : 'Grail-IR Codegen' }
BlockAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	body do: [:stmt | stmt ___irReadLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-IR Codegen' }
BlockAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	body do: [:stmt | stmt ___irWriteLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-other' }
BlockAst >> allocateTemp [
	"Allocate a fresh, scoped temp name for codegen helpers (chained
	comparison cache, etc).  Prefix is ``___t_`` rather than bare
	``___N`` to avoid colliding with the numbered parameter
	placeholders FunctionDefAst emits for class-method headers
	(``foo: ___1 _: ___2 ...``).  A bare ``___1`` here would
	re-declare the placeholder as a block temp, shadowing the
	incoming argument with nil."

	| name |
	tempCount := (tempCount ifNil: [0]) + 1.
	name := ('___t_' , tempCount printString) asSymbol.
	variables add: name.
	^name

]

{ #category : 'Grail-other' }
BlockAst >> cellNames [
	"The names this scope binds that a scope nested in it reads as free --
	CPython's cell variables, as a set of Symbols (PythonParser >> popScope).
	Recorded for a def's body only; nil for any other block."

	^ cellNames

]

{ #category : 'Grail-other' }
BlockAst >> cellNames: aSetOrNil [
	cellNames := aSetOrNil

]

{ #category : 'Grail-other' }
BlockAst >> declareVariable: aSymbol [

	variables add: aSymbol.

]

{ #category : 'Grail-other' }
BlockAst >> globalNames [
	"Names declared ``global'' in this scope (parser-recorded from the
	globalStack at popScope time).  Python's rule: a global declaration
	makes the name refer to the module binding for the WHOLE declaring
	scope -- reads, stores, and del must all route to the module even
	when an intermediate enclosing function has a same-named local.
	May be nil for blocks built before this field existed; callers
	treat nil as empty."

	^ globalNames

]

{ #category : 'Grail-other' }
BlockAst >> globalNames: newValue [
	globalNames := newValue

]

{ #category : 'Grail-other' }
BlockAst >> hasReturnBlocking [
	"True iff parsing encountered a node within this scope whose
	codegen emits statements AFTER the inlined body content in the
	same Smalltalk block — currently ``with'' and ``try'' with a
	non-empty ``finally:'' clause.  When this is true, a Python
	``return X'' inside the body MUST compile to ``PythonReturn
	___signal___: X'' rather than Smalltalk ``^ X.'', because
	GemStone rejects unreachable statements after ``^'' at parse
	time and the post-body cleanup would be exactly that.

	Set by the parser bottom-up via ``markScopeReturnBlocking'' at
	each ``with'' / ``try-finally'' parse point; propagation stops
	at the enclosing function/lambda/class boundary because each
	pushScope starts a fresh stack frame.

	May be nil for hand-built BlockAst nodes that predate the
	flag; callers should treat nil as false."

	^ hasReturnBlocking

]

{ #category : 'Grail-other' }
BlockAst >> hasReturnBlocking: newValue [
	hasReturnBlocking := newValue

]

{ #category : 'Grail-other' }
BlockAst >> isVariableIsDeclared: aSymbol [
	"Return true if aSymbol is declared as a local in this scope, or in any
	enclosing scope. Used by NameAst/CallAst codegen to decide whether a
	bare name like `abs` resolves to a builtin (apply the fast-path
	special case) or has been shadowed by a local."

	(variables includes: aSymbol) ifTrue: [^true].
	^super isVariableIsDeclared: aSymbol

]

{ #category : 'Grail-other' }
BlockAst >> isVariableIsDeclaredFromMethod: aSymbol [
	"Same walk as isVariableIsDeclared: but Python class scope is
	invisible from inside method bodies — when transiting through a
	class body's BlockAst (parent is ClassDefAst), skip its own
	variables and continue at the enclosing scope (module body).
	NameAst / CallAst use this entry when the query originates
	inside a function def nested in a class."

	(parent notNil and: [parent isKindOf: ClassDefAst]) ifFalse: [
		(variables includes: aSymbol) ifTrue: [^true].
	].
	parent isNil ifTrue: [^false].
	^ parent isVariableIsDeclaredFromMethod: aSymbol

]

{ #category : 'Grail-other' }
BlockAst >> nonlocalNames [
	"Names declared ``nonlocal'' in this scope (parser-recorded from the
	nonlocalStack at popScope time).  They are stripped from ``variables''
	and ``writes'' so codegen does not declare a shadowing Smalltalk temp,
	which is exactly what makes them indistinguishable afterwards from a
	name the scope never mentioned -- hence this set.

	A CLASS BODY is where the distinction matters: ``nonlocal x; x += 1''
	there must write the enclosing function's binding, while an ordinary
	class-body assignment binds a class attribute.

	May be nil for BlockAst nodes built before this field existed (and for
	hand-built nodes); callers treat nil as empty."

	^ nonlocalNames

]

{ #category : 'Grail-other' }
BlockAst >> nonlocalNames: newValue [
	nonlocalNames := newValue

]

{ #category : 'Grail-other' }
BlockAst >> printSmalltalkOn: aStream [

	self printSmalltalkOn: aStream useTemps: true.

]

{ #category : 'Grail-other' }
BlockAst >> printSmalltalkOn: aStream useTemps: aBoolean [
	^ self printSmalltalkOn: aStream useTemps: aBoolean extraTemps: #()

]

{ #category : 'Grail-other' }
BlockAst >> printSmalltalkOn: aStream useTemps: aBoolean extraTemps: extraTemps [
	^ self printSmalltalkOn: aStream useTemps: aBoolean extraTemps: extraTemps
		preamble: nil

]

{ #category : 'Grail-other' }
BlockAst >> printSmalltalkOn: aStream useTemps: aBoolean extraTemps: extraTemps preamble: aBlockOrNil [
	"aBoolean gates whether the Python-level names bound in this scope are
	declared as Smalltalk block temps.  At module top level it is false
	because those names are module globals resolved through the symbol
	list, not block locals (declaring them would shadow the globals).

	Codegen HELPER temps (``___t_N'', allocated by allocateTemp to cache
	the shared middle operand of a chained comparison, etc.) are a
	different animal: they are genuine Smalltalk locals of THIS block and
	are never Python names, so they must be declared regardless of
	aBoolean.  Otherwise a chained comparison at module scope emits a
	reference to an undeclared ``___t_1'' and fails to compile."

	| toDeclare |
	toDeclare := aBoolean
		ifTrue: [variables]
		ifFalse: [variables select: [:each | each beginsWith: '___t_']].
	"``extraTemps'' are the CALLER's, not the scope's -- ModuleAst passes
	___curPos___ so the body's ``initialize'' has somewhere to record the
	statement in flight.  Declared here rather than prepended by the caller
	because a method may carry only one temps declaration, and this is the code
	that decides whether there is one at all."
	extraTemps isEmpty ifFalse: [
		toDeclare := toDeclare asOrderedCollection.
		extraTemps do: [:each |
			(toDeclare includes: each) ifFalse: [toDeclare add: each]]].
	toDeclare notEmpty ifTrue: [
		aStream nextPut: $|.
		toDeclare do: [:each | aStream space; nextPutAll: each].
		aStream nextPutAll: ' |'; lf.
	].
	"After the temps and before the first statement: the one place a caller can
	put a store that the statements themselves must not shadow."
	aBlockOrNil ifNotNil: [:blk | blk value: aStream].
	body do: [:each |
		self ___emitCurPosBefore: each on: aStream.
		each printSmalltalkOn: aStream.
		aStream lf.
		"Unreachable Python code after a top-level `return` must be
		dropped: Smalltalk rejects statements after ^ inside a block
		(test_fractions.Rat.__rmod__ has dead code after return)."
		each isUnconditionalReturn ifTrue: [^ self].
	].

]

{ #category : 'Grail-other' }
BlockAst >> reads [
	"Every name MENTIONED anywhere in this scope, including inside its
	nested scopes, that is not bound by the scope that mentioned it --
	the parser accumulates this on the way out of each scope (popScope).

	It is a superset of the scope's free variables: a name here may also
	be a module global or a builtin.  Callers narrow it by intersecting
	with the bound names of the enclosing FUNCTION scopes; that
	intersection is exactly Python's free-variable set, which is what
	``locals()'' has to include alongside the scope's own locals.

	May be nil for BlockAst nodes built before this field existed (and for
	hand-built nodes); callers treat nil as empty."

	^ reads

]

{ #category : 'Grail-other' }
BlockAst >> reads: newValue [
	reads := newValue

]

{ #category : 'Grail-other' }
BlockAst >> sortedVariables [
	"The scope's variables in name order, for code that DECLARES them.  ``variables''
	is an IdentitySet, which iterates in the Symbols' object-identifier order -- the
	order they happened to be created in this image -- so temps declared from it came
	out in a different order in two images holding the same Grail."

	^ (variables ifNil: [#()]) asSortedCollection: [:a :b | a asString <= b asString]

]

{ #category : 'Grail-other' }
BlockAst >> tempCount [
	^tempCount

]

{ #category : 'Grail-other' }
BlockAst >> tempCount: newValue [
	tempCount := newValue

]

{ #category : 'Grail-other' }
BlockAst >> variables [

	^variables

]

{ #category : 'Grail-other' }
BlockAst >> variables: newValue [
	variables := newValue

]

{ #category : 'Grail-other' }
BlockAst >> writes [
	"Names that are written in this scope — assignment targets,
	augmented-assign targets, for-loop targets, walrus targets,
	except-as / with-as targets, function/class definition names,
	and import alias names.  Distinct from ``variables'', which also
	includes parameters declared on this scope (parameters live on
	the enclosing FunctionDefAst's args; we'd double-count if writes
	included them too).

	Populated by the parser's declareWrite: calls at each binding
	site.  May be nil for blocks built without write tracking (e.g.
	hand-constructed ASTs in older tests); callers should treat nil
	as an empty set."

	^ writes

]

{ #category : 'Grail-other' }
BlockAst >> writes: newValue [
	writes := newValue

]
