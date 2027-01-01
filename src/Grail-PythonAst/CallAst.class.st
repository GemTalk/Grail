"https://docs.python.org/3/library/ast.html#ast.Call

A function call.

func is the function, which will often be a Name or Attribute object.
args holds a list of the arguments passed by position.
keywords holds a list of keyword objects representing arguments passed by keyword.

Example:
>>> print(ast.dump(ast.parse('func(a, b=c, *d, **e)', mode='eval'), indent=4))
Expression(
    body=Call(
        func=Name(id='func', ctx=Load()),
        args=[Name(id='a', ctx=Load()), Starred(...)],
        keywords=[keyword(arg='b', value=Name(id='c', ctx=Load())), ...]))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        CallAst(func args keywords)

"
Class {
	#name : 'CallAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'function',
		'arguments',
		'keywords'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___classBeingCompiledVar___ [
	"The Smalltalk IDENTIFIER that currently holds the class being defined --
	the receiver to emit when a class-body statement reads a sibling name off
	its own class.

	``classBeingCompiled'' itself stays the PYTHON name and must: it is
	compared against source identifiers (``super(C, self)'' matches the class
	by name), it keys the ``___cell_<name>___'' captured-class store, and it is
	the attribute selector on the module instance.  Only the uses where it
	appears as a Smalltalk VARIABLE go through here, so the six pseudo-
	variable names (``self'', ``super'', ``nil'', ``true'', ``false'',
	``thisContext'') travel under the same ``_<name>'' transport that
	ClassDefAst >> ___stVarName___ declares and NameAst already reads."

	| n stack |
	n := self classBeingCompiled.
	n == nil ifTrue: [^ nil].
	"The class node's own answer when it is the innermost class scope: a class
	bound to a local of the enclosing def is built in a temp of its own
	(ClassDefAst >> ___buildsIntoBlockTemp___), and a class-body statement has
	to name that temp, not the binding it has not been given yet."
	stack := self ___scopeStack___.
	stack == nil ifFalse: [
		stack reverseDo: [:frame |
			(frame at: 2) == #'class' ifTrue: [
				^ (frame at: 3) = n asString
					ifTrue: [(frame at: 1) ___stVarName___]
					ifFalse: [NameAst ___transportIdentifierFor___: n asSymbol]]]].
	^ NameAst ___transportIdentifierFor___: n asSymbol

]

{ #category : 'Grail-codegen helpers' }
CallAst class >> ___classBetween___: aNode and: aScope [
	"Is there a class statement between aNode and its enclosing aScope?"

	| node |
	node := aNode parent.
	[node notNil and: [node ~~ aScope]] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ true].
		node := node parent].
	^ false

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___classCellReadOf___: aName [
	"The text of the read of aName, a variable of a function enclosing the
	class whose method is being compiled (PyMethodIRBuilder >> classCell:
	builds the IR arm's)."

	^ '(self @env1:___classCell___: #''___cell_' , aName asString , '___'' of: '
		, PyMethodIRBuilder definingClassName , ')'

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___classCellSetterOf___: aName [
	"The text of the one-argument block that writes aName, a variable
	___classCellReadOf___: reads."

	^ '(self @env1:___classCellSetter___: #''___cellSetter_' , aName asString , '___'' of: '
		, PyMethodIRBuilder definingClassName , ')'

]

{ #category : 'Grail-codegen helpers' }
CallAst class >> ___closesOverClassCell___: aScope [
	"Does aScope -- a def or lambda NESTED in a method, at any depth -- close over the enclosing class's implicit
	``__class__'' cell, so that CPython lists ``__class__'' in its co_freevars
	and holds the cell in its __closure__ (#3151)?

	CPython's symbol table makes ``__class__'' a free variable of any
	function-like scope that loads ``super'' or ``__class__'' (PEP 3135), and
	the free variable goes on out through every enclosing function to the
	nearest class body, which provides the cell.  So a def nested in a method
	has it when it, or a scope nested in it, calls ``super()''; a method's own
	is stamped at run time instead (Behavior >>
	___grailStampClassCellFreevars___:owner:), from the names the class
	records as it emits the methods, so a def directly in a class body is not
	asked here.  Nor, for now, a lambda of the class body: its cell would be
	read in the class body, where Grail's build has no ``__class__'' to read.

	A use inside a nested CLASS is that class's cell, not this one, and a
	scope that binds ``__class__'' itself has an ordinary local."

	| node sawFunction own uses |
	node := aScope parent.
	sawFunction := false.
	[node notNil and: [(node isKindOf: ClassDefAst) not]] whileTrue: [
		(node isKindOf: ModuleAst) ifTrue: [^ false].
		(node isKindOf: FunctionDefAst) ifTrue: [sawFunction := true].
		node := node parent].
	(node isNil or: [sawFunction not]) ifTrue: [^ false].
	(aScope isKindOf: FunctionDefAst)
		ifTrue: [
			aScope body isNil ifTrue: [^ false].
			own := aScope body variables ifNil: [#()].
			(own includes: #'__class__') ifTrue: [^ false].
			uses := aScope body reads ifNil: [^ false].
			((uses includes: #'super') or: [uses includes: #'__class__']) ifFalse: [^ false]]
		ifFalse: [
			((aScope writes ifNil: [#()]) includes: #'__class__') ifTrue: [^ false]].
	(aScope isKindOf: FunctionDefAst)
		ifTrue: [
			aScope body body do: [:stmt |
				stmt ___descendantsDo___: [:n |
					((n isKindOf: NameAst)
						and: [(n ctx isKindOf: LoadAst)
						and: [(#(#'super' #'__class__') includes: n id asSymbol)
						and: [(self ___classBetween___: n and: aScope) not]]])
							ifTrue: [^ true]]].
			"A decorator, default or annotation of the def runs outside it."
			^ false]
		ifFalse: [
			aScope body ___descendantsDo___: [:n |
				((n isKindOf: NameAst)
					and: [(n ctx isKindOf: LoadAst)
					and: [(#(#'super' #'__class__') includes: n id asSymbol)
					and: [(self ___classBetween___: n and: aScope) not]]])
						ifTrue: [^ true]].
			^ false]

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> ___compileContext___ [
	"SESSION-LOCAL storage backing every compile-context accessor below.
	These were class instVars, but CallAst is a COMMITTED class: writing
	its class instVars during ANY module compile dirtied the class object
	in the session's transaction, so any two sessions that each compiled
	some Python and later committed -- unrelated application data, the
	canonical flag irrelevant -- took a write-write commit conflict on
	``CallAst class`` (measured by tests/scripts/
	run_concurrent_import_test.sh; the session-state refactor had
	deferred exactly this).  Compile context is inherently per-session:
	it is set and cleared around each compile and never belongs in the
	committed graph."

	| ctx |
	ctx := SessionTemps current at: #'GrailCompileContext' otherwise: nil.
	ctx isNil ifTrue: [
		ctx := KeyValueDictionary new.
		SessionTemps current at: #'GrailCompileContext' put: ctx].
	^ ctx

]

{ #category : 'Grail-IR Codegen' }
CallAst class >> ___compileContextSnapshot___ [
	"A copy of the session compile context every class-side accessor above
	reads, taken while a class body is being emitted so that a DEFERRED IR
	build -- importlib ___irInstallDef:on:or:category:, which runs when the
	emitted class-build code executes and the class finally exists -- can
	build the method under exactly the context its text twin was generated
	under (classBeingCompiled, selfParameterName, classFunctionNames, the
	slot / backing instVar sets, moduleClassBeingCompiled, ...).

	The lexical scope stack (___scopeStack___) is copied too, not shared: a
	shallow copy of the context would hand the deferred build the LIVE
	OrderedCollection, which ___restoreScopeDepth___: has truncated by the time
	the class-build statement runs -- so the arity messages a varargs method's
	prologue bakes in (``Gauge.advance() got an unexpected keyword argument'')
	lost their class prefix (cut 44)."

	| snap |
	snap := self ___compileContext___ copy.
	(snap at: #'scopeStack' otherwise: nil) ifNotNil: [:stack |
		snap at: #'scopeStack' put: stack copy].
	^ snap

]

{ #category : 'Grail-Class Body' }
CallAst class >> ___emitEnclosingClassRead___: aRead on: e [
	"Write the expression ___enclosingClassRead___ answered aRead for, through
	e, a ClassBuildEmitter.  For a method-local class this also registers the
	name in the ENCLOSING class's captured set, so its ClassDefAst emits the
	matching cell store -- the write and the registration go together."

	(aRead at: 1) == #module ifTrue: [
		^ e paren: [
			e send: (aRead at: 2) env: 1
				to: [e paren: [e send: #'___instance___' env: 0 to: [e var: (aRead at: 3)]]]]].
	(aRead at: 3) add: (aRead at: 2) asSymbol.
	^ e paren: [e classCell: (aRead at: 2)]

]

{ #category : 'Grail-other' }
CallAst class >> ___emitFreeVariableRead___: aSymbol parent: aNode on: aStream [
	"Emit the read of free variable aSymbol as it resolves AT aNode -- by
	building a NameAst there and letting it compile itself.

	Emitting the bare name instead is wrong often enough to break module
	loads.  NameAst resolves a name through a stack of cases that a raw
	identifier silently skips: the self/cls parameter of a class-body def IS
	Smalltalk ``self'' (fractions' ``_operator_fallbacks(monomorphic_operator,
	...)'' is exactly this -- its first parameter, captured by the nested
	``forward'', compiles to ``self''), a reserved-named parameter is renamed
	to its ``_<name>'' transport temp, an enclosing local reached past a class
	body comes from ``___classCell___'', and a module-level name is a module
	attribute load.  Emitting ``monomorphic_operator'' where the method has no
	such temp is CompileError 1001, which takes the whole module down.

	aNode fixes the resolution point, and the two callers differ: the closure
	cells are emitted at the DEF SITE, in the enclosing scope, while the
	locals() snapshot is emitted INSIDE the function body."

	(self ___freeVariableReadNode___: aSymbol parent: aNode) printSmalltalkOn: aStream

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___emitModuleInstanceOn___: e [
	"Write, through e (a ClassBuildEmitter), the module instance the code being
	emitted reads its module's names on: ``<Mod> @env0:___instance___'', or for
	a function-local class's code what moduleReceiver says (#2586).  ___irModuleInstanceNodeOn___: is the IR
	builder's copy, ___moduleInstanceSource___ the text's."

	self moduleReceiver == #self ifTrue: [^ e var: 'self'].
	self readsDefiningModule ifTrue: [
		^ e var: PyMethodIRBuilder definingModuleName asString].
	^ e send: #'___instance___' env: 0 to: [e var: self moduleClassBeingCompiled name asString]

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___emitsInlineInClassBuild___ [
	"Is the code being emitted part of a def the class build emits INLINE -- one
	in a class-body compound statement (classBodyValueDefNode), or a def nested
	in it with no class between -- rather than of a method string-compiled onto
	the class?  There Smalltalk ``self'' is the receiver of the function the
	class is built in, not an instance of the class, and the variable the class
	is built in is in reach (___classBeingCompiledVar___)."

	| valueDef node |
	valueDef := self classBodyValueDefNode.
	valueDef isNil ifTrue: [^ false].
	node := self functionBeingCompiled.
	[node notNil] whileTrue: [
		node == valueDef ifTrue: [^ true].
		(node isKindOf: ClassDefAst) ifTrue: [^ false].
		node := node parent].
	^ false

]

{ #category : 'Grail-Class Body' }
CallAst class >> ___enclosingClassRead___ [
	"How the class enclosing the class body being emitted is read, or nil when
	there is none -- printEnclosingClassOn:'s decision, asked before anything
	is written:  ``{#module. <read selector>. <module class name>}'' for a
	module-scope class (a module attribute), ``{#cell. <class name>. <captured
	set>}'' for a method-local one (its closure cell).  Nothing is registered
	until ___emitEnclosingClassRead___:on: writes it."

	| ctx clsName |
	ctx := self enclosingClassContext.
	ctx == nil ifTrue: [^ nil].
	clsName := ctx at: 1.
	clsName == nil ifTrue: [^ nil].
	(ctx at: 2) == true ifTrue: [
		self moduleClassBeingCompiled == nil ifTrue: [^ nil].
		^ {#module.
			(CallAst ___moduleClassReadSelector___: clsName asString) asSymbol.
			self moduleClassBeingCompiled name}].
	"Method-local: reached through the cell that holds the class object."
	(ctx at: 3) == nil ifTrue: [^ nil].
	^ {#cell. clsName. ctx at: 3}

]

{ #category : 'Grail-other' }
CallAst class >> ___fixedAritySelectorFits___: aName arity: nargs [
	"Whether the fixed-arity selector for ``aName'' with nargs arguments --
	``aName:'' then a ``_:'' per further argument -- fits in a Symbol, which
	GemStone caps at 1,024 characters.  It stops fitting near 512 arguments, and
	building it anyway raised an uncatchable ImproperOperation (error 2402) at
	compile time: ``f(0, 1, ..., 599)'' killed the session (#1540).

	Past the limit no method can have that selector, so there is no fixed-arity
	send to make: the builders answer nil and every fast path declines, which
	leaves the call to the array form (``value: {args} value: kw''), the one
	that already handles a call of any size."

	^ aName asString size + 1 + (2 * (nargs - 1)) <= 1024

]

{ #category : 'Grail-other' }
CallAst class >> ___freeVariableIsAssignable___: aSymbol for: aFunctionDefAst [
	"True when the enclosing scope that BINDS aSymbol holds it in a real
	Smalltalk TEMP, so ``aSymbol := value'' compiles there.

	Used by FunctionDefAst >> emitClosureCellsOn: to decide whether a closure
	cell gets a writer block.  It is not cosmetic: a Smalltalk block or method
	ARGUMENT is not assignable, so emitting ``[:v | arg := v]'' over a
	parameter the enclosing function never assigns is CompileError 1001,
	``expected an assignable variable'' -- which takes down the whole module
	load, not just that def.

	A name in the binding scope's WRITE set is assignable by construction: the
	scope assigns it somewhere, so codegen either declared it as a temp or
	transported the parameter into one (FunctionDefAst >>
	paramNeedsTemp:assigned:instVars:).  A parameter that is only ever read
	stays a bare argument, and its cell is read-only -- which loses nothing
	real, since nothing in that program writes the binding either."

	| node |
	node := aFunctionDefAst parent.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ false].
		((node isKindOf: FunctionDefAst) and: [node body notNil]) ifTrue: [
			(node body variables includes: aSymbol) ifTrue: [
				^ (node body writes ifNil: [#()]) includes: aSymbol].
			(node allParameterNames anySatisfy: [:p | p asSymbol == aSymbol]) ifTrue: [
				^ (node body writes ifNil: [#()]) includes: aSymbol]].
		node := node parent].
	^ false

]

{ #category : 'Grail-other' }
CallAst class >> ___freeVariableIsAssignableTemp___: aSymbol parent: aNode [
	"True when ``aSymbol := value'' actually COMPILES at aNode -- the name is a
	real, assignable Smalltalk temp there.

	Asked in a STORE context, and that is the whole point.  The obvious test is
	to render the name and require the bare identifier back, but rendering a
	LOAD wraps a plain local in its unbound-local guard:

	    (marker ifNil: [UnboundLocalError ___signalUnbound___: #marker])

	which is not the bare name -- so the test rejected a perfectly assignable
	temp.  That is why a ``nonlocal'' write in a CLASS BODY silently did
	nothing: the statement was dropped, the name stayed a class attribute, and
	the enclosing variable was never written.  A STORE renders the assignment
	TARGET, which is exactly the thing being asked about.

	The store render alone is not enough, though.  ``__class__'' also renders
	bare in a store context -- deliberately, so that ``__class__ = v'' inside a
	method stays well-formed -- and Grail has NO temp for it, because popScope
	keeps that one name local to the class body.  Emitting ``__class__ := 42''
	there is CompileError 1001, which replaces the whole enclosing method with a
	raising stub.  So the second question is asked too: does an enclosing
	FUNCTION actually bind this name?  That is the one which separates the two.

	Each half is asked in the context where it means something: one decides
	whether the assignment is well-formed, the other whether there is anything
	to assign to.

	The identifier the store must render is the name's TRANSPORT identifier,
	which is the name itself except for a Smalltalk pseudo-variable: a method
	that rebinds its receiver carries ``self'' in a ``___self___'' temp, so a
	class body's ``nonlocal self; self = v'' renders ``___self___ := v'' --
	assignable, and comparing with the bare ``self'' dropped the write (#2790)."

	| probe ws |
	probe := NameAst with: aSymbol.
	probe ctx: StoreAst basicNew.
	probe setParent: aNode.
	ws := WriteStream on: String new.
	probe printSmalltalkOn: ws.
	ws contents = (NameAst ___transportIdentifierFor___: aSymbol) ifFalse: [^ false].
	^ probe ___pythonLocalInEnclosingFunctions___: aSymbol

]

{ #category : 'Grail-other' }
CallAst class >> ___freeVariableNamesFor___: aFunctionDefAst [
	"The Python FREE VARIABLES of aFunctionDefAst, sorted: names it mentions
	but does not bind, which an enclosing FUNCTION scope does bind.  Used by
	printFunctionLocalsSnapshotOn: to complete the locals() snapshot.

	The mention set comes from the parser (BlockAst >> reads, accumulated
	outward at popScope so a name referenced only by a DEEPER nested def is
	still free here -- which is right, since this scope has to carry the
	binding down to it).  Intersecting it with the enclosing scopes' bound
	names is what separates a free variable from a module global or builtin,
	both of which are also mere mentions and neither of which belongs in
	locals().

	THE WALK SKIPS A CLASS BODY AND GOES ON PAST IT.  Python skips class scope
	when resolving a free variable -- a method does not see class attributes
	as closure names -- but a method of a class defined in a function DOES
	close over that function's variables: ``co_freevars'' lists them,
	``__closure__'' holds their cells and ``locals()'' reports them.  The walk
	used to STOP at the class, so a method answered () for all three (#2665).

	Stopping was also guarding emission: a class-body def compiles to a real
	Smalltalk METHOD, where the enclosing function's temps are not in lexical
	scope, so a bare temp read there is an undefined-variable COMPILE error.
	Every reader of a name from this list builds a NameAst at the def or in
	the body and lets it compile itself (___emitFreeVariableRead___:parent:on:),
	and NameAst reads an enclosing local reached past a class body through the
	class's closure cell, as the method's own reads of it do.

	Names declared ``global'' in this scope are excluded: they name the
	module binding, and CPython's locals() does not report them.  ``nonlocal''
	names need no special case -- the parser strips them from the scope's own
	variables, so they arrive here through the free-variable path, which is
	exactly where CPython puts them."

	| mentions bound node own globals free |
	mentions := aFunctionDefAst body reads ifNil: [^ #()].
	own := aFunctionDefAst body variables.
	globals := aFunctionDefAst body globalNames ifNil: [#()].
	bound := IdentitySet new.
	node := aFunctionDefAst parent.
	[node notNil] whileTrue: [
		"A class body binds nothing for a nested scope: skipped, not a stop."
		(node isKindOf: FunctionDefAst) ifTrue: [
			node body ifNotNil: [:b |
				b variables do: [:v | bound add: v].
				"Parameters live on the args node, not in body variables."
				node allParameterNames do: [:p | bound add: p asSymbol]]].
		node := node parent].
	"Sorted by CODE POINT, as CPython sorts co_freevars (Python/compile.c,
	dictbytype): GemStone's own String compare is a collation, which ignores
	case, so ('B', 'Z', '_b', 'a') came out ('_b', 'a', 'B', 'Z') (#2821)."
	"And ``__class__'' for a def nested in a method that calls ``super()'' or
	reads ``__class__'' (___closesOverClassCell___:, #3151): the cell is the
	class body's, which the walk above skips."
	free := (mentions select: [:n |
		(bound includes: n)
			and: [(own includes: n) not
			and: [(globals includes: n) not]]]) asOrderedCollection.
	((free includes: #'__class__') not
		and: [self ___closesOverClassCell___: aFunctionDefAst])
			ifTrue: [free add: #'__class__'].
	^ free asSortedCollection: [:a :b | (a asString @env1:___codePointCompare___: b asString) <= 0]

]

{ #category : 'Grail-codegen helpers' }
CallAst class >> ___freeVariableReadNode___: aSymbol parent: aNode [
	"A load of aSymbol as it resolves AT aNode: the NameAst
	___emitFreeVariableRead___:parent:on: compiles, and the class-body
	locals() description (___emitClassBodyLocalsWith___:) hands its emitter."

	| nameNode |
	nameNode := NameAst with: aSymbol.
	nameNode ctx: LoadAst basicNew.
	nameNode setParent: aNode.
	^ nameNode

]

{ #category : 'Grail-other' }
CallAst class >> ___freeVariableReadSource___: aSymbol parent: aNode [
	"___emitFreeVariableRead___:parent:on: rendered to a String, so a caller
	can compare it against the bare name -- the test for ``this free variable
	is a plain assignable temp here'' (see FunctionDefAst >>
	emitClosureCellsOn:)."

	| ws |
	ws := WriteStream on: String new.
	self ___emitFreeVariableRead___: aSymbol parent: aNode on: ws.
	^ ws contents

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___functionDeclaresNonlocal___: aSymbol [
	"Did the def currently being compiled declare aSymbol ``nonlocal''?

	For ``__class__'' this is the whole difference between two statements that
	look identical.  CPython treats a bare ``del __class__'' in a method as an
	ORDINARY LOCAL delete -- the name is local to the def, deleting it before
	binding it raises UnboundLocalError, and the class's cell is untouched.
	Only ``nonlocal __class__'' reaches past the def to the shared cell.  So
	the declaration is not decoration and the emit must not fire without it."

	| fn |
	fn := self functionBeingCompiled.
	fn == nil ifTrue: [^ false].
	fn body == nil ifTrue: [^ false].
	^ fn body nonlocalNames notNil
		and: [fn body nonlocalNames includes: aSymbol]

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___inferredSlotAccessorFor___: aNameAst attr: attrString [
	"The accessor selector (a String, without the trailing colon) when
	``<aNameAst>.<attrString>'' is a self-reference to one of the class's
	INFERRED slots -- else nil.  Shared by every emit site so the receiver
	guard and the spelling live in one place: the receiver must be the
	class's self parameter, spelled ``self'', not rebound, and not the
	captured ``self'' of a nested def (the same guard the __slots__ direct
	path applies); the attribute must be in classInferredSlotNames."

	| inferred |
	inferred := self classInferredSlotNames.
	inferred isNil ifTrue: [^ nil].
	(aNameAst isKindOf: NameAst) ifFalse: [^ nil].
	((self isSelfReference: aNameAst id)
		and: [self selfParameterName == #self
		and: [(aNameAst ___namesNoReceiver___: aNameAst id) not]]) ifFalse: [^ nil].
	(inferred includes: attrString asSymbol) ifFalse: [^ nil].
	^ '___pyattr_' , attrString asString , '___'

]

{ #category : 'Grail-IR Codegen' }
CallAst class >> ___irModuleClassCellKeyFor___: aBuilder [
	"The key of the ``__class__'' cell through which code built by aBuilder
	reads its MODULE-SCOPE defining class (moduleClassCellKey), or nil when it
	reads the class by name off the module instance, as it always did.

	Only a method of the class reads the cell, which the class it was written
	in holds (PyMethodIRBuilder >> definingClassNode).  Code the class helper
	builds -- a lambda, a default or a comprehension in the class BODY -- is a
	method of the module class, so it keeps the by-name read.  A builder whose
	target is the module class is that code."

	| key modClass target |
	key := self moduleClassCellKey.
	key isNil ifTrue: [^ nil].
	modClass := self moduleClassBeingCompiled.
	modClass isNil ifTrue: [^ nil].
	target := aBuilder targetClass.
	(target == modClass or: [target == modClass class]) ifTrue: [^ nil].
	^ key asSymbol

]

{ #category : 'Grail-IR Codegen' }
CallAst class >> ___irModuleInstanceNodeOn___: aBuilder [
	"The module instance the code aBuilder builds reads its module's names on,
	as an IR node: ``<Mod> @env0:___instance___'' -- the session's instance of
	the module class -- or, for a function-local class's code, what
	moduleReceiver says (#2586): in its methods the module instance its class
	statement ran in, a literal of the method (PyMethodIRBuilder >>
	definingModuleNode); in its body, ``self''.

	One reader, so that every read, store, delete and call of a module name in
	such a method agrees on its module: the text arm's twin is
	___moduleInstanceSource___ / ___emitModuleInstanceOn___:."

	| modClass target |
	self moduleReceiver == #self ifTrue: [^ aBuilder selfNode].
	modClass := self moduleClassBeingCompiled.
	target := aBuilder targetClass.
	"Code the class helper builds is a method of the module class (as in
	___irModuleClassCellKeyFor___:), not of the class: it keeps the by-name
	read, which in it answers its own receiver's module."
	(self readsDefiningModule
		and: [(target == modClass or: [target == modClass class]) not])
			ifTrue: [^ aBuilder definingModuleNode].
	^ aBuilder
		send: #'___instance___'
		to: (aBuilder globalNamed: modClass name asSymbol)
		with: { } env: 0

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___isGlobalDeclaredScope___: aNode [
	"Is aNode a def or class whose own name its ENCLOSING scope declares
	``global''?

	Such a name binds at module level, so CPython gives it the bare qualname it
	would have had at module scope -- test_funcattrs' test___qualname__ asserts
	``inner_global_function.__qualname__ == 'inner_global_function''' for a def
	nested two functions deep, and Grail answered
	``global_function.<locals>.inner_function.<locals>.inner_global_function''.

	THE ENCLOSING SCOPE IS THE ONE THAT DECLARES, not this one: ``global g''
	appears in the body that CONTAINS ``def g'', which is why this looks at the
	nearest enclosing def-or-class rather than at aNode's own body.  Reaching the
	module without finding one answers false, and correctly: at module level the
	qualname is already bare, so there is nothing for the rule to change.

	Answers false for any node without a name or body to ask about, so the caller
	can hand it every frame on the stack without screening first."

	| nm node |
	nm := [aNode name] on: MessageNotUnderstood do: [:e | e return: nil].
	nm == nil ifTrue: [^ false].
	node := aNode parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: ClassDefAst])
			ifTrue: [
				| names |
				names := [node body globalNames]
					on: MessageNotUnderstood do: [:e | e return: nil].
				^ names notNil and: [names includes: nm asSymbol]].
		node := node parent].
	^ false

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___isTypeParamScope___: aNode [
	"Is aNode the scope function PythonParser >> ___rewriteTypeParamStatement___
	builds for a PEP 695 class or type alias -- a def named
	``___generic_parameters_of_<name>___''?"

	| nm |
	(aNode isKindOf: FunctionDefAst) ifFalse: [^ false].
	nm := aNode name asString.
	^ (nm beginsWith: '___generic_parameters_of_') and: [nm endsWith: '___']

]

{ #category : 'Grail-other' }
CallAst class >> ___isValueAccessorCategory___: aCategory [
	"Whether a method in aCategory ANSWERS A VALUE rather than performing an
	action -- so a zero-argument call must load it and then call what it
	answers, instead of collapsing both into one unary send.

	Deliberately a short opt-in list rather than ``everything that is not a
	function'': see attributeCallFastPathSelector for why the inverse is
	unsound.  A module that has accessors of this shape says so by filing them
	here; a module that does not is unaffected.

	Guarded against a nil category (a selector whose category cannot be read
	is treated as ordinary, which is the pre-existing behaviour)."

	aCategory isNil ifTrue: [^ false].
	^ #('Grail-Type Accessors') includes: aCategory asString

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___localDunderClassCellKey___ [
	"The key a method-local class's ``__class__'' and zero-argument super()
	read: its statement cell (localClassCellKey) once the class statement has
	decided one, else the name-binding cell, as before."

	^ self localClassCellKey
		ifNil: ['___cell_' , self classBeingCompiled asString , '___']

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___localDunderClassCellRead___ [
	"A method of a method-local class is about to read the cell
	___localDunderClassCellKey___ names -- for ``__class__'', zero-argument
	super(), or the class itself that ``del __class__'' and a ``nonlocal
	__class__'' store act on.  Make the class statement store it.

	The statement cell is stored when a method needs ``__class__''
	(classNeedsClassCell), which each of those reads does in CPython too.  Not
	the name-binding cell, which these reads used to share: that one reads the
	enclosing variable the class statement assigns, which is the class only
	until the decorators or a later statement rebind it (#2400, #2426).  The
	name cell is the fallback only where no statement key was decided."

	self localClassCellKey isNil
		ifTrue: [self addCapturedClassName: self classBeingCompiled]
		ifFalse: [self classNeedsClassCell: true]

]

{ #category : 'Grail-Attr Accessors' }
CallAst class >> ___moduleClassReadSelector___: aNameString [
	"The selector codegen sends to the MODULE INSTANCE to read the module-level
	name aNameString (a class name: the lexical class for zero-arg super() and
	__class__, the two-arg super(C, self) form, a class-body read of a sibling
	class).  Today's shape is the bare unary ``(mod ___instance___) C'' --
	module's doesNotUnderstand READ protocol.  Under GRAIL_ATTR_ACCESSORS a bare
	unary send is a CALL (and with GRAIL_DIRECT_CALLS on, module's hook calls
	what it loads -- ``C'' would construct a C), so the read is spelled
	``___pyattr_C___'', served by the module class's read accessors
	(importlib compiles them after the module body)."

	importlib ___attrAccessorsEnabled___ ifFalse: [^ aNameString asString].
	^ '___pyattr_' , aNameString asString , '___'

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___moduleInstanceSource___ [
	"The text arm's ___irModuleInstanceNodeOn___:: the Smalltalk expression for
	the module instance the code being emitted reads its module's names on --
	``<Mod> @env0:___instance___'', or for a function-local class's code
	``___grailDefiningModule___'' or ``self'' (moduleReceiver, #2586).  Each is a
	primary a unary or keyword send can follow."

	self moduleReceiver == #self ifTrue: [^ 'self'].
	self readsDefiningModule ifTrue: [^ PyMethodIRBuilder definingModuleName asString].
	^ self moduleClassBeingCompiled name asString , ' @env0:___instance___'

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___printClassCellKey___: aKey selector: aCellSelector on: aStream [
	"The read of the cell aKey of the class whose method is being compiled, by
	the ``...of:'' form of aCellSelector (PyMethodIRBuilder >>
	definingClassNode builds the IR arm's)."

	aStream
		nextPutAll: '(self @env1:';
		nextPutAll: aCellSelector;
		nextPutAll: ': #''';
		nextPutAll: aKey asString;
		nextPutAll: ''' of: ';
		nextPutAll: PyMethodIRBuilder definingClassName;
		nextPut: $)

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___printClassCellReadOn___: aStream around: aBlock [
	"Emit the class expression aBlock writes, wrapped in the cell read when this
	class's cell can be rebound.

	One place, so the bare-name ``__class__'' read and the zero-argument
	``super()'' rewrite -- which build their class expressions in different
	methods -- cannot end up disagreeing about whether the cell matters."

	^ self ___printClassCellReadOn___: aStream
		selector: '___grailClassCellValue___'
		around: aBlock

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___printClassCellReadOn___: aStream selector: aSelectorString around: aBlock [
	"As above, but naming which cell READER to go through.

	A bare ``__class__'' and a zero-argument ``super()'' read the same cell and
	must part company on one state only: EMPTY.  CPython answers the bare read
	with NameError about an unbound free variable and the super() with
	RuntimeError naming the precondition, so one accessor cannot serve both.
	Everything else about the two reads stays shared, which is the point of
	routing them through one method."

	self classCellRebindable ifFalse: [^ aBlock value].
	aStream nextPutAll: '('.
	aBlock value.
	aStream nextPutAll: ' @env1:'; nextPutAll: aSelectorString; nextPutAll: ')'

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___printClassObjectOn___: aStream [
	"The CLASS OBJECT itself, for a caller that wants the container rather than
	what ``__class__'' reads out of it -- ``del __class__'', which empties the
	cell."

	^ self ___printClassObjectOn___: aStream cellSelector: '___classCell___'

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___printClassObjectOn___: aStream cellSelector: aCellSelector [
	"The class expression, by whichever of the two routes reaches it -- the
	inner half of printDefiningClassOn:, without the rebindable-cell wrapper.

	``aCellSelector'' names which method-local read to use.  ``__class__'' goes
	through ___dunderClassCell___, which recovers the class from the INJECTED
	cell when a metaclass has replaced the name binding with a non-class; ``del
	__class__'' goes through the plain ___classCell___, since it wants the class
	that OWNS the cell rather than the value in it.

	Split out because ``del __class__'' needs the class in order to empty its
	cell, and going through the wrapper would READ the cell first: on a second
	delete that read raises, turning a repeat of a legal statement into an
	error.  The delete targets the container, not the contents.

	A class an exec'd source defines takes the cell route too: a doit has no
	module class to read it from.

	Neither route is right in a def the class build emits INLINE -- one in a
	class-body ``if'', and the method a PEP 695 scope function there returns
	(PythonParser >> ___rewriteGenericFunctionAt___:typeParams:decorators:).  The cell read
	went to Smalltalk ``self'', which there is the receiver of the function the
	class is built in, so zero-argument super() in a class defined in a
	function saw None (test_type_params test_super).  The class's own build
	variable is in reach there, and holds the class once it exists."

	self ___emitsInlineInClassBuild___ ifTrue: [
		^ aStream nextPutAll: self ___classBeingCompiledVar___].
	(self classDefIsModuleScope == false or: [self moduleClassBeingCompiled isNil])
		ifTrue: [
			"The class statement's own cell, for ``__class__'' and for the class
			``del __class__'' empties alike (localClassCellKey says why it is not
			the name-binding cell)."
			self ___localDunderClassCellRead___.
			self
				___printClassCellKey___: self ___localDunderClassCellKey___
				selector: aCellSelector on: aStream]
		ifFalse: [
			self ___printClassCellKey___: self moduleClassCellKey
				selector: aCellSelector on: aStream]

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___pushScope___: aNode kind: aKindSymbol name: aName [
	"Push aNode's scope frame; answer the depth to restore to afterwards.

	The answer is the depth BEFORE the push, and ___restoreScopeDepth___:
	TRUNCATES rather than popping one frame.  An ensure: that popped blindly
	would leave the stack permanently wrong if any nested emit between the two
	ever went unbalanced, and the compile context is SESSION-local -- so the
	damage would follow the session into every later compile rather than ending
	with the module that caused it."

	| stack depth |
	stack := self ___scopeStack___.
	stack == nil ifTrue: [
		stack := OrderedCollection new.
		self ___compileContext___ at: #'scopeStack' put: stack].
	depth := stack size.
	stack addLast: (Array with: aNode with: aKindSymbol with: aName asString).
	^ depth

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___qualnameFor___: aNode name: aName [
	"aNode's CPython __qualname__: the enclosing-scope prefix, then its own name.

	One method for both ClassDefAst and FunctionDefAst.  They must agree by
	construction rather than by coincidence -- a class's qualname is the prefix
	its methods' qualnames are built from (BoundMethod >> __qualname__ reads the
	defining class's), and test_keywordonlyarg builds its expected arity-error
	text out of ``f.__qualname__''."

	| prefix written |
	"A ``def _'' or ``class _'' is named ``_'', not the spelling the parser gave
	it (``___unused___'', ``___unusedN___'' -- PythonParser >> underscoreDefName)
	to make it a Smalltalk identifier (#2854)."
	written := NameAst ___writtenSpellingOf___: aName.
	"Its own name declared ``global'' one scope out makes it a module-level
	binding, hence a bare qualname.  Checked HERE as well as in the prefix walk
	because at stamp time this node has not pushed its own frame yet, so the walk
	never reaches it -- the walk's copy of the rule is what roots the defs NESTED
	inside it, and this one is what names it."
	(self ___isGlobalDeclaredScope___: aNode) ifTrue: [^ written].
	prefix := self ___qualnamePrefixBefore___: aNode.
	^ prefix == nil
		ifTrue: [written]
		ifFalse: [prefix , '.' , written]

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___qualnamePrefixBefore___: aNode [
	"CPython's dotted __qualname__ prefix for the scopes lexically enclosing
	aNode, or nil when nothing does.

	CPython names each enclosing scope in turn, outermost first, and inserts
	``<locals>'' after any scope that is a FUNCTION.  A class body is not a
	function scope, which is exactly why ``class A: class B'' is ``A.B'' while
	``def f(): class B'' is ``f.<locals>.B''.

	Stops at aNode's OWN frame, so the answer is the same whether the caller runs
	before its node has pushed (the def-time __qualname__ stamp) or during its
	own body emit (the arity-error message baked into that body)."

	| stack out |
	stack := self ___scopeStack___.
	stack == nil ifTrue: [^ nil].
	out := nil.
	stack do: [:frame |
		(frame at: 1) == aNode ifTrue: [^ out].
		"A ``global''-declared def is a ROOT, so everything nested inside it is
		named from IT and not from the scopes it happens to be written in.
		``def f(): global g; def g(): def h()'' gives h the qualname
		``g.<locals>.h'' in CPython, never ``f.<locals>.g.<locals>.h'': the
		declaration binds g at module level, and a qualname describes where a
		name LIVES rather than where its source sits.  Dropping what came
		before is the whole content of that rule."
		(self ___isGlobalDeclaredScope___: (frame at: 1)) ifTrue: [out := nil].
		"A PEP 695 scope function names nothing: CPython's annotation scope
		for ``class C[T]'' is invisible in C.__qualname__, and so is the
		function the parser rewrites it into."
		"An enclosing ``def _'' or ``class _'' is ``_'' here too (#2854)."
		(self ___isTypeParamScope___: (frame at: 1)) ifFalse: [
			out := out == nil
				ifTrue: [NameAst ___writtenSpellingOf___: (frame at: 3)]
				ifFalse: [out , '.' , (NameAst ___writtenSpellingOf___: (frame at: 3))].
			(frame at: 2) == #function ifTrue: [out := out , '.<locals>']]].
	^ out

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> ___recordClassCellMethod___ [
	"Note that the def currently being emitted closes over the class cell.

	Recorded against the CLASS-BODY-LEVEL def, not the innermost one: a nested
	function that reads ``__class__'' makes the method containing it close over
	the cell too, which is what ``__closure__'' is asked about.  Silently does
	nothing outside a class body, where there is no method to attribute it to.

	Recorded under its code-table key (ClassDefAst >> ___codeTableKeyFor___:),
	the selector its function handle looks itself up by, which UnboundMethod >>
	___classCellOwnerFor___: and the co_freevars stamp (Behavior >>
	___grailStampClassCellFreevars___:owner:) match against.  For a property's
	setter (``___propSetter_x'') and deleter (``___propDeleter_x'') that is not
	the def's name, so neither reported the cell, and dataclass(slots=True)
	could not re-point it at the new class (test_dataclasses'
	test_slots_dunder_class_property_deleter).

	ONLY under that key, not the def's name as well.  A property's getter,
	setter and deleter are three defs with one name, and the getter's key IS
	that name, so recording the name too gave the getter the cell whichever
	accessor used it (#2445)."

	| names node last |
	names := self classCellMethodNames.
	names == nil ifTrue: [^ self].
	node := self functionBeingCompiled.
	last := nil.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [
			last == nil ifTrue: [^ self].
			names add: (node ___codeTableKeyFor___: last) asSymbol.
			^ self].
		(node isKindOf: FunctionDefAst) ifTrue: [last := node].
		node := node parent].
	^ self

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___restoreScopeDepth___: anInteger [
	"Drop every frame above anInteger.  See ___pushScope___:kind:name:."

	| stack |
	stack := self ___scopeStack___.
	stack == nil ifTrue: [^ self].
	[stack size > anInteger] whileTrue: [stack removeLast]

]

{ #category : 'Grail-Lexical Scope Stack' }
CallAst class >> ___scopeStack___ [
	"The chain of PYTHON LEXICAL SCOPES enclosing the node being emitted,
	outermost first, as { node. kind. name } triples whose kind is #class,
	#function or #genexpr.  nil until the first push.

	``classBeingCompiled'' and ``functionBeingCompiled'' hold ONE value each, so
	between them they can name at most the nearest enclosing class and the
	nearest enclosing def -- a one-level __qualname__ and no more, which is why
	``def a(): def b(): def c()'' reported ``b.<locals>.c'' where CPython says
	``a.<locals>.b.<locals>.c''.

	Worse for a CLASS, and not merely incomplete: ClassDefAst sets
	classBeingCompiled to ITSELF before its body is emitted, so a class asking
	``what encloses me?'' reads its own name.  The NODE IDENTITY in each frame is
	what fixes that -- a reader stops at its OWN frame instead of trusting the
	top of the stack to belong to someone else.

	Pushed exactly where those two slots are already saved and restored --
	ClassDefAst around both of its emit regions, FunctionDefAst around each body
	emit -- so the stack cannot come to disagree with them about what is in
	scope.  A LAMBDA pushes a #function frame around its body and a GENEXPR a
	#genexpr frame around its clauses, so a lambda or genexpr nested in one is
	named through it: ``<lambda>.<locals>.<lambda>'', ``<genexpr>.<lambda>''
	(#1522).  A #genexpr frame adds its name but no ``<locals>'', which is
	CPython's rule for a comprehension scope.  List, set and dict comprehensions
	push nothing: CPython 3.12+ inlines them (PEP 709), so they name nothing."

	^ self ___compileContext___ at: #'scopeStack' otherwise: nil

]

{ #category : 'Grail-other' }
CallAst class >> ___snapshotOrderOf___: aCollection [
	"aCollection, a function scope's names, in the order its locals()
	snapshot lists them (printFunctionLocalsSnapshotOn: and its IR twin):
	sorted by the name the program writes (NameAst class >>
	___writtenSpellingOf___:), which is the dict's key (#3087).

	A ``_'' can have more than one spelling in one scope -- ``___unused___'',
	then a ``___unusedN___'' for each later ``def _'' or ``class _''
	(PythonParser >> underscoreDefName) -- and each is a temp of its own, all
	keyed ``_''.  They are listed in the order the parser made them, so the
	one bound last comes last: ___buildLocals___: lets a later pair replace an
	earlier one and skips a pair whose value is still unbound."

	| ordinal |
	ordinal := [:aName | | s |
		s := aName asString.
		(s size > 12 and: [NameAst ___isUnderscoreBinding___: s])
			ifTrue: [(s copyFrom: 10 to: s size - 3) asNumber]
			ifFalse: [0]].
	^ aCollection asSortedCollection: [:a :b | | wa wb |
		wa := NameAst ___writtenSpellingOf___: a.
		wb := NameAst ___writtenSpellingOf___: b.
		wa = wb
			ifTrue: [(ordinal value: a) <= (ordinal value: b)]
			ifFalse: [wa <= wb]]

]

{ #category : 'Grail-IR Codegen' }
CallAst class >> ___withCompileContext___: aSnapshot do: aBlock [
	"Run aBlock with aSnapshot (a copy of it) installed as the session compile
	context, restoring whatever was there afterwards."

	| temps saved |
	temps := SessionTemps current.
	saved := temps at: #'GrailCompileContext' otherwise: nil.
	temps at: #'GrailCompileContext' put: aSnapshot copy.
	^ aBlock ensure: [
		saved isNil
			ifTrue: [temps removeKey: #'GrailCompileContext' ifAbsent: []]
			ifFalse: [temps at: #'GrailCompileContext' put: saved]]

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> addCapturedClassName: aSymbol [
	self classCapturedNames == nil ifTrue: [self classCapturedNames: IdentitySet new].
	self classCapturedNames add: aSymbol asSymbol

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> addCapturedWriteName: aSymbol [
	self classCapturedWriteNames == nil ifTrue: [self classCapturedWriteNames: IdentitySet new].
	self classCapturedWriteNames add: aSymbol asSymbol

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> annotationOwnerDefNode [
	"The FunctionDefAst whose ANNOTATIONS are currently being emitted by
	FunctionDefAst >> emitAnnotateBlockOn:, or nil.

	Python evaluates parameter and return annotations in the scope that
	ENCLOSES the def, not inside it -- so the def's own parameters must
	not shadow anything while they are emitted.  werkzeug's
	``def cache_control_property(key, empty, type, ...)'' annotates that
	very ``type'' parameter with the BUILTIN ``type'', and without this
	the annotation compiled as a read of the parameter: a temp that does
	not exist in the enclosing scope where the annotate function is
	built, i.e. CompileError 1001 ``undefined symbol type''.

	___pythonLocalInEnclosingFunctions___: skips this one node (and only
	this one -- a def nested INSIDE an annotation, or any enclosing def,
	still binds normally)."

	^ self ___compileContext___ at: #'annotationOwnerDefNode' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> annotationOwnerDefNode: aNodeOrNil [
	self ___compileContext___ at: #'annotationOwnerDefNode' put: aNodeOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> annotationScopeReadsSuppressed [
	"True while NameAst emits a read as it would be OUTSIDE any annotation
	scope's class namespace -- the fallback a class-namespace read wraps
	(NameAst >> ___emitOrdinaryReadOn___:)."

	^ self ___compileContext___ at: #'annotationScopeReadsSuppressed' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> annotationScopeReadsSuppressed: aBooleanOrNil [
	self ___compileContext___ at: #'annotationScopeReadsSuppressed' put: aBooleanOrNil

]

{ #category : 'Grail-other' }
CallAst class >> builtinsHasFastPathSelector: aSymbol [
	"Return true if the builtins class implements aSymbol as an env-1
	method (i.e. there is a real fast-path implementation installed).
	Used by codegen to decide whether to emit the fast path."

	^ (builtins methodDictForEnv: 1) includesKey: aSymbol

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classAttrNames [
	"Set of attribute names declared at class-body scope (``X = expr``
	or ``X: type = expr`` / bare ``X: type``).  Grail stores these as
	class-side instVars with their own getter/setter pair on the
	metaclass.  AttributeAst consults this set so a ``self.X`` read
	for a name with both an instance write site AND a class-body
	declaration routes through ___pyAttrLoad___ (which checks the
	instance __dict__ first, then the class-side accessor) instead
	of the AttributeError-checked instance instVar fast path.

	Without this, jinja2's
	  ``class CodeGenerator: _finalize: t.Optional[...] = None
	    def _make_finalize(self):
	        if self._finalize is not None: ...
	        self._finalize = ...``
	would have ``_finalize`` in BOTH classInstVarNames (from the
	``self._finalize =`` write) AND classAttrNames (from the class-
	body declaration), and the AttributeAst class-instvar-fast-path
	would read a nil instance slot instead of the class-side default."

	^ self ___compileContext___ at: #'classAttrNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classAttrNames: aSetOrNil [
	self ___compileContext___ at: #'classAttrNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBackingInstVarNames [
	"IdentitySet of the NAMED instance variables (Symbols) the class
	currently being compiled will have at run time — or nil when they
	cannot be known at codegen time.

	The class object does not exist while its method sources are
	generated (ClassDefAst emits ``___subclass___:'' as a RUNTIME send),
	so this is the only handle FunctionDefAst has on the instVar set it
	must not shadow: GemStone rejects a method temp that shadows an
	instance variable, while a BLOCK temp may shadow one freely.  Known
	exactly for a class rooted at PythonInstance (no bases, or ``object''
	alone) — its only named slots are the mangled ``___slot_x___'' ones
	__slots__ declares.  nil for every other base, whose Smalltalk root
	(dict, Exception, str, type, ...) brings instVars this compile cannot
	enumerate.

	nil is the CONSERVATIVE answer: generateMethodSourceOn: then keeps
	the outer ``^ [ ... ] value'' block whose temps are allowed to
	shadow.  See ClassDefAst >> ___backingInstVarNames___."

	^ self ___compileContext___ at: #'classBackingInstVarNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBackingInstVarNames: aSetOrNil [
	self ___compileContext___ at: #'classBackingInstVarNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBeingCompiled [
	^ self ___compileContext___ at: #'classBeingCompiled' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBeingCompiled: aClassOrNil [
	self ___compileContext___ at: #'classBeingCompiled' put: aClassOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyBoundNames [
	"While ClassDefAst emits class-attribute value expressions, the
	set of class-body names bound BEFORE the attr being emitted (in
	source order).  Python executes a class body sequentially, so
	``empty_values = list(validators.EMPTY_VALUES)'' must read the
	``validators'' MODULE when the class's ``def validators'' appears
	later (django's db.models Field).  nil outside the value emit."

	^ self ___compileContext___ at: #'classBodyBoundNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyBoundNames: aSetOrNil [
	self ___compileContext___ at: #'classBodyBoundNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyConditionalNames [
	"Names bound inside a class-body ``if'' branch (see ClassDefAst >>
	emitClassBodyIfBranch:on:).  Like nested-class names they live in the
	per-class DYNAMIC attr store rather than in an accessor pair, so
	NameAst reads them through ___dynamicClassAttr___.

	Unlike classAttrNames these are NOT position-gated by
	classBodyBoundNames: whether the binding ran is a RUNTIME fact (the
	branch may not have been taken), which is exactly why the read falls
	back to the module global when the slot is nil -- the same fallback
	Python's class-body name lookup performs."

	^ self ___compileContext___ at: #'classBodyConditionalNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyConditionalNames: aSetOrNil [
	self ___compileContext___ at: #'classBodyConditionalNames' put: aSetOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> classBodyDecoratorScope [
	"Set only while a CLASS-BODY METHOD DECORATOR expression is being
	emitted: an Association of the class's Smalltalk name -> the IdentitySet
	of names its class body binds as defs.

	A decorator can name a SIBLING of the def it decorates -- that is the
	whole shape of ``@t.register(int)'' under functools.singledispatchmethod,
	and of a hand-rolled registry decorator.  In CPython the class body is a
	namespace and ``t'' is a local in it; Grail has no class-body namespace,
	so a bare name there otherwise falls all the way through to the module
	and raises NameError.  The decorator application is wrapped in a handler
	(see FunctionDefAst >> printMethodDecoratorsOn:decorators:className:), so
	the failure was silent: the decorator simply never took effect.

	While this is set, NameAst resolves such a name off the CLASS instead,
	which is where the class body's bindings actually live.  Names that are
	not in the set are unaffected -- ``@functools.singledispatchmethod'' still
	resolves ``functools'' as the module global it is."

	^ self ___compileContext___ at: #'classBodyDecoratorScope' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> classBodyDecoratorScope: anAssociationOrNil [
	self ___compileContext___ at: #'classBodyDecoratorScope' put: anAssociationOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyDynamicLocals [
	"True while emitting a class body that can bind a name BEHIND codegen's
	back -- one that calls locals() or vars(), whose answer is a live
	ClassBodyLocals a write can go through.

	CPython compiles every class-body name read to LOAD_NAME, which consults
	the body's namespace at runtime.  Grail resolves such a read statically,
	which is exact for a body whose bindings are all statements -- and wrong
	for one where a locals() write bound a name no statement mentions.  This
	flag is what tells the two apart, so NameAst pays for the runtime probe
	only where the answer can actually differ.

	Set by ClassDefAst from ___classBodyCanBindDynamically___, an
	OVER-approximation (it reads the scope's mention set, which a nested
	method's own locals() call also lands in).  Over-triggering costs one nil
	probe per class-body read and changes no answer; under-triggering would
	lose the binding, so the imprecision is on the safe side deliberately."

	^ (self ___compileContext___ at: #'classBodyDynamicLocals' otherwise: nil) == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyDynamicLocals: aBoolean [
	self ___compileContext___ at: #'classBodyDynamicLocals' put: aBoolean

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyRuntimeClass [
	"The class temp NAME (a String) while ClassDefAst emits a class-body
	COMPOUND statement -- ``try'' / ``for'' / ``while'' / ``with'' -- verbatim
	through the statement's own printSmalltalkOn:, or nil outside that emit.

	Such a statement runs at class-DEFINITION time, so every name it binds is
	a class attribute; but it is emitted as ordinary Smalltalk, where a bare
	``x := v'' would bind an undeclared block temp and the binding would be
	lost the moment the statement finished.  The name says which class the
	store belongs to, so AssignAst / AnnAssignAst can route a bare-NAME target
	to ___classBodyDefinitionalStore___ instead -- the same runtime
	accessor-vs-holder dispatch a class-body ``if'' branch uses, and for the
	same reason: whether the binding ran is a runtime fact.

	Set only around the compound statement's own emit and restored after, so
	it never leaks into a nested def or class body, where ``x := v'' really is
	a local."

	^ self ___compileContext___ at: #'classBodyRuntimeClass' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyRuntimeClass: aStringOrNil [
	self ___compileContext___ at: #'classBodyRuntimeClass' put: aStringOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyValueDefNode [
	"The FunctionDefAst currently being emitted in VALUE (block) form by
	ClassDefAst >> emitClassBodyIfDef:on:, or nil.

	A class-body def normally compiles to a real Smalltalk method, so its
	``self'' parameter IS the receiver and NameAst must emit the plain
	pseudo-variable.  A conditional def compiles to a block instead, where
	``self'' is the transported ``_self'' temp -- so that early-out has to
	be suppressed for this node (and for anything nested inside it, which
	closes over the same temp)."

	^ self ___compileContext___ at: #'classBodyValueDefNode' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classBodyValueDefNode: aNodeOrNil [
	self ___compileContext___ at: #'classBodyValueDefNode' put: aNodeOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCapturedNames [
	"Enclosing-function locals referenced from the CLASS-METHOD bodies
	being generated (closure cells).  NameAst adds names as it emits
	___classCell___ reads; ClassDefAst emits the definition-time
	stores.  nil outside a class compile."

	^ self ___compileContext___ at: #'classCapturedNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCapturedNames: aSetOrNil [
	self ___compileContext___ at: #'classCapturedNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCapturedWriteNames [
	"Enclosing-function locals ASSIGNED (``nonlocal x; x = ...'') from the
	CLASS-METHOD bodies being generated.  A write needs a MUTABLE cell, so
	ClassDefAst emits, in addition to the ___cell_<name>___ reader, a
	___cellSetter_<name>___ one-arg block ``[:v | <name> := v]'' that writes
	the enclosing binding by reference.  AugAssignAst / AssignAst add names as
	they emit setter-cell stores.  nil outside a class compile."

	^ self ___compileContext___ at: #'classCapturedWriteNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCapturedWriteNames: aSetOrNil [
	self ___compileContext___ at: #'classCapturedWriteNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCellMethodNames [
	"The class-body defs whose bodies referenced ``__class__'' -- by name or
	through a zero-arg ``super()''.  The PER-METHOD companion of
	classNeedsClassCell, which answers the same question for the class as a
	whole.

	CPython gives a method a closure over the class cell only when that method
	asked for it: ``WithClassRef.f.__closure__'' is a one-tuple and
	``WithClassRef.g.__closure__'' is None, for two methods of the same class.
	The class-wide flag cannot tell them apart, so ``__closure__'' would have
	had to answer the same thing for both -- right for the test that motivated
	it and wrong for every other method on the class."

	^ self ___compileContext___ at: #'classCellMethodNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCellMethodNames: aSetOrNil [
	self ___compileContext___ at: #'classCellMethodNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCellRebindable [
	"Can the class being compiled have its ``__class__'' cell rebound?

	False for every class in the corpus but the ones test_super writes, and
	that is the point: when it is false, ``__class__'' and zero-argument
	``super()'' emit the class expression directly, exactly as before.  When it
	is true they read through the cell, which is one extra send on what is
	otherwise the hottest path Grail generates.

	Set by ClassDefAst from a subtree walk before any method source is
	generated -- see ___classCellIsRebindable___."

	^ (self ___compileContext___ at: #'classCellRebindable' otherwise: false) == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classCellRebindable: aBoolOrNil [
	self ___compileContext___ at: #'classCellRebindable' put: aBoolOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classDecoratedFunctionNames [
	"Subset of classFunctionNames whose def carries a WRAPPING decorator
	(@contextlib.contextmanager, a user decorator, ...).  For those the
	compiled selector is the RAW function while the class-dict entry is the
	decorator's result, so neither self-send fast path may be used -- the
	call has to go through ___pyAttrLoad___ to see the wrapper."
	^ self ___compileContext___ at: #'classDecoratedFunctionNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classDecoratedFunctionNames: aSetOrNil [
	self ___compileContext___ at: #'classDecoratedFunctionNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classDefIsModuleScope [
	"True/false while a class's methods are being compiled: whether the
	class is defined at module scope.  Governs how a bare zero-arg
	super() resolves its defining class -- a module-scope class is
	reachable by name through the module instance, a method-local one
	is not, so the latter routes through the closure-cell that holds
	the class object (see CallAst>>printSmalltalkOn:).  nil (the
	default) means ``not compiling a class'' and reads as module-scope
	for the existing path."
	^ self ___compileContext___ at: #'classDefIsModuleScope' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classDefIsModuleScope: aBooleanOrNil [
	self ___compileContext___ at: #'classDefIsModuleScope' put: aBooleanOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classFunctionNames [
	^ self ___compileContext___ at: #'classFunctionNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classFunctionNames: aSetOrNil [
	self ___compileContext___ at: #'classFunctionNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classInferredSlotNames [
	"IdentitySet of the SLOT names (Symbols) of the class currently being
	compiled: its own declared ``__slots__'' (always), plus the INFERRED ones
	-- the attributes its own instance methods assign through ``self''
	(ClassDefAst >> ___inferredSlotNames___) -- when GRAIL_INFERRED_SLOTS is
	on.  AttributeAst / AssignAst / AugAssignAst / AnnAssignAst consult this
	set so a ``self.<name>'' load or store compiles to the accessor SEND
	``self ___pyattr_<name>___'' / ``self ___pyattr_<name>___: v'' rather than
	to the generic attribute path -- a send, not an instVar bytecode, so a
	subclass @property / __setattr__ can override it through ordinary method
	lookup.  (A declared slot used to have its own set, classSlotNames, and a
	direct named-instVar access; both went when declared slots became
	positions in the indexed part.)  nil outside a class-body compile."

	^ self ___compileContext___ at: #'classInferredSlotNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classInferredSlotNames: aSetOrNil [
	self ___compileContext___ at: #'classInferredSlotNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classMethodAliasTargets [
	"Class-body SIBLING-METHOD ALIASES, as a Dictionary of alias name ->
	ORIGINAL def name (both Symbols), for the class whose attribute values are
	being emitted.  See ClassDefAst >> ___classBodyMethodAliases___.

	An alias is neither a def nor a class attribute in Grail's accounting -- it
	is compiled as a delegating METHOD, so operator dispatch can find it -- and
	so it matched none of NameAst's class-body read branches.  A later
	statement naming it fell through to the module and raised NameError at
	class-init time (``wrapped = m'' then ``wrapper = staticmethod(wrapped)'',
	which is why test_reprlib did not import).

	Mapped to the ORIGINAL name rather than collected as a bare set because
	that is what the read must answer: CPython binds ONE function object under
	both names, so ``C.in_tuple[0] is C.m'' holds, and answering the alias's
	own forwarder would call correctly while comparing unequal.

	Nil outside a class-body attribute-value emit."

	^ self ___compileContext___ at: #'classMethodAliasTargets' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classMethodAliasTargets: aDictionaryOrNil [
	self ___compileContext___ at: #'classMethodAliasTargets' put: aDictionaryOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classNeedsClassCell [
	"Did a method body in the class being compiled reference ``__class__'' --
	either by name or through a zero-arg ``super()''?

	This is CPython's rule for whether the compiler injects ``__classcell__''
	into the class namespace: the cell exists when at least one method needs
	it, and is omitted otherwise (test_super
	test___classcell___expected_behaviour asserts BOTH halves).

	Set by printDefiningClassOn:, which is the single point both spellings go
	through -- the bare name and the super() rewrite are deliberately the same
	code path there, so the flag cannot drift from what actually reads the
	class.  ClassDefAst saves and restores it around a class body, the way it
	does classCapturedNames, so a nested class gets its own answer."

	^ (self ___compileContext___ at: #'classNeedsClassCell' otherwise: false) == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classNeedsClassCell: aBoolean [
	self ___compileContext___ at: #'classNeedsClassCell' put: aBoolean == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classNeedsClassDict [
	"Did a lambda / genexp in the class body being compiled read
	``__classdict__''?  Set by NameAst; ClassDefAst then fills the namespace
	mapping once the class exists.  Saved and restored per class body, like
	classNeedsClassCell."

	^ (self ___compileContext___ at: #'classNeedsClassDict' otherwise: false) == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classNeedsClassDict: aBoolean [
	self ___compileContext___ at: #'classNeedsClassDict' put: aBoolean == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classNestedClassNames [
	"Names bound by NESTED classdefs in the class body being compiled.
	They live in the outer class's per-class DYNAMIC attr store (no
	accessor pair), so NameAst's prior-class-attr branch must read
	them via ___dynamicClassAttr___ rather than the accessor send."

	^ self ___compileContext___ at: #'classNestedClassNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classNestedClassNames: aSetOrNil [
	self ___compileContext___ at: #'classNestedClassNames' put: aSetOrNil

]

{ #category : 'Grail-Class-Call Fast Path' }
CallAst class >> classNewSelectorForArity: nargs [
	"Build the env-1 `__new__` selector for a class call with `nargs`
	positional arguments:
	  0 args → #__new__
	  1 arg  → #'__new__:'
	  N args → #'__new__:' followed by (N-1) `_:` keywords."

	| sb |
	nargs = 0 ifTrue: [^ #__new__].
	sb := AppendStream on: String new.
	sb nextPutAll: '__new__:'.
	2 to: nargs do: [:i | sb nextPutAll: '_:'].
	^ sb contents asSymbol

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classPropertyNames [
	"Names the class body declares as a @property (or one of its
	setter/getter/deleter halves).  classSelfSendSelector consults it so
	``self.kind(n)'' takes the attribute path instead of fusing into the
	property's setter selector."

	^ self ___compileContext___ at: #'classPropertyNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classPropertyNames: aSetOrNil [
	self ___compileContext___ at: #'classPropertyNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classStaticFunctionNames [
	^ self ___compileContext___ at: #'classStaticFunctionNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classStaticFunctionNames: aSetOrNil [
	self ___compileContext___ at: #'classStaticFunctionNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classVarargsFunctionNames [
	"Subset of classFunctionNames whose def shape compiles to the
	`_name:kw:` varargs form (defs with *args / **kwargs / defaults).
	classSelfSendSelector consults this so it doesn't emit a
	fixed-arity send for a method that only has the varargs entry."
	^ self ___compileContext___ at: #'classVarargsFunctionNames' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> classVarargsFunctionNames: aSetOrNil [
	self ___compileContext___ at: #'classVarargsFunctionNames' put: aSetOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> curPosLiteralInEffect [
	"The Smalltalk source text of the ``___curPos___ :='' store most recently
	EMITTED at the current point in the output, or nil before the first one.

	Grail recovers a frame's position by scanning the generated source backwards
	from the ip for the last such store (BaseException class >>
	___derivePythonSpanForMethod___:ip:), so the store in effect is a property of
	the TEXT, not of the runtime.  A node that emits a store INSIDE a Smalltalk
	block -- which is a separate frame, with its own position -- has to put the
	enclosing store back afterwards or every later ip in the enclosing frame
	scans back to the block's store instead.  LambdaAst is the one such emitter;
	this is what lets it restore what it displaced.

	Tracked here rather than recomputed from the parent chain because For, With
	and the ``except*'' finish all REFINE the statement's store with a narrower
	span, and the restore has to reinstate whichever of those is actually
	standing."

	^ self ___compileContext___ at: #'curPosLiteralInEffect' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> curPosLiteralInEffect: aStringOrNil [
	self ___compileContext___ at: #'curPosLiteralInEffect' put: aStringOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> enclosingClassContext [
	"The class LEXICALLY ENCLOSING the class body being emitted, as
	{ name. isModuleScope. capturedNames }, or nil when there is none.

	``__class__'' inside a class BODY is not the class being defined -- that
	class does not exist yet.  It is the enclosing scope's ``__class__'', which
	for a class nested in a method is the class that method was defined in:

	    class Host:
	        def run(self):
	            class X:
	                x = __class__      # Host, not X

	classBeingCompiled cannot answer that: ClassDefAst overwrites it with the
	INNER class before the body is emitted, and keeps the outer value only in a
	method-local.  This is that local, published for the duration of the body
	emit -- which is why it is set at the same point as inClassBodyValueEmit and
	restored beside it.

	The captured-names SET is carried too, and it is the enclosing class's own
	set object rather than a copy: a method-local enclosing class is reached
	through its closure cell, and the cell store is only emitted for names in
	that set, so the read has to be able to register itself there.  Registering
	in classCapturedNames instead would file it under the INNER class, whose
	stores are emitted at a point where the name means nothing."

	^ self ___compileContext___ at: #'enclosingClassContext' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> enclosingClassContext: anArrayOrNil [
	self ___compileContext___ at: #'enclosingClassContext' put: anArrayOrNil

]

{ #category : 'Grail-other' }
CallAst class >> fastPathSelectorForAttr: anAttrName arity: nargs [
	"Build the keyword-form selector for an attribute call.
	Convention is the same as `fastPathSelectorForName:arity:`:
	  0 args  →  #attr             (unary)
	  1 arg   →  #attr:
	  2 args  →  #attr:_:
	  N args  →  #attr: followed by (N-1) `_:` keywords.

	NIL when that selector cannot exist -- see
	___fixedAritySelectorFits___:arity:."

	| sb |
	nargs = 0 ifTrue: [^ anAttrName asSymbol].
	(self ___fixedAritySelectorFits___: anAttrName arity: nargs) ifFalse: [^ nil].
	sb := AppendStream on: String new.
	sb nextPutAll: anAttrName asString; nextPut: $:.
	2 to: nargs do: [:i | sb nextPutAll: '_:'].
	^ sb contents asSymbol

]

{ #category : 'Grail-other' }
CallAst class >> fastPathSelectorForName: aName arity: nargs [
	"Build the Smalltalk fixed-arity fast-path selector for a Python call
	`aName(...)` with `nargs` positional arguments. The convention is:
	  1 arg   →  #aName:
	  2 args  →  #aName:_:
	  3 args  →  #aName:_:_:
	(0 args is not handled by the fast path — see bareCallFastPathSelector.)

	NIL when that selector cannot exist -- see
	___fixedAritySelectorFits___:arity:."

	| sb |
	(self ___fixedAritySelectorFits___: aName arity: nargs) ifFalse: [^ nil].
	sb := AppendStream on: String new.
	sb nextPutAll: aName asString; nextPut: $:.
	2 to: nargs do: [:i | sb nextPutAll: '_:'].
	^ sb contents asSymbol

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> functionBeingCompiled [
	"The FunctionDefAst whose body is currently being emitted (nil at
	module body scope).  Set/restored by FunctionDefAst >> printBodyOn:
	so nested defs see their own scope.  Used by the locals() rewrite."

	^ self ___compileContext___ at: #'functionBeingCompiled' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> functionBeingCompiled: aFunctionDefAstOrNil [
	self ___compileContext___ at: #'functionBeingCompiled' put: aFunctionDefAstOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> futureAnnotations [
	"True while compiling a module that begins ``from __future__ import
	annotations''.  PEP 563 still governs such a module in 3.14: a class's and
	the module's __annotations__ are SOURCE STRINGS, stored eagerly, with
	__annotate__ None; a function's annotate function answers strings.
	Measured on CPython 3.14.6.  Grail treated the import as a no-op, which went
	unnoticed while class annotations were strings for every module."

	^ (self ___compileContext___ at: #'futureAnnotations' otherwise: false) == true

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> futureAnnotations: aBoolean [
	self ___compileContext___ at: #'futureAnnotations' put: aBoolean

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> inBasesEmit [
	^ self ___compileContext___ at: #'inBasesEmit' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> inBasesEmit: aBooleanOrNil [
	self ___compileContext___ at: #'inBasesEmit' put: aBooleanOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> inClassBodyValueEmit [
	"Boolean — true while ClassDefAst is emitting the class
	attribute value expressions, false otherwise (including while
	emitting method bodies that share the same classBeingCompiled
	context).  NameAst uses this flag to decide whether a bare
	reference to a sibling method should resolve to an unbound
	BoundMethod (class body — yes) or fall through to module-scope
	lookup (method body — no, matching Python's LEGB-skips-class)."

	^ (self ___compileContext___ at: #'inClassBodyValueEmit' otherwise: nil) == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> inClassBodyValueEmit: aBoolean [
	self ___compileContext___ at: #'inClassBodyValueEmit' put: aBoolean

]

{ #category : 'Grail-Compile Context' }
CallAst class >> inDecoratorEmit [
	"True while ClassDefAst emits a class DECORATOR expression (or the
	``boundary'' keyword value).  Like inBasesEmit: those expressions are
	emitted INLINE in the scope enclosing the class statement, where enclosing
	temps are reachable, so NameAst's class-method closure-cell branch must not
	hijack a bare name into a ___classCell___ read that was never stored."

	^ self ___compileContext___ at: #'inDecoratorEmit' otherwise: nil

]

{ #category : 'Grail-Compile Context' }
CallAst class >> inDecoratorEmit: aBooleanOrNil [
	self ___compileContext___ at: #'inDecoratorEmit' put: aBooleanOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> isInClassMethodContext [
	^ self classBeingCompiled notNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> isSelfReference: aSymbol [
	"The self/cls parameter of a class-body def IS the Smalltalk receiver --
	but only because such a def compiles to a real method.  A CONDITIONAL
	def compiles to a block (ClassDefAst >> emitClassBodyIfDef:on:), where
	the parameter is the transported ``_self'' temp and Smalltalk ``self''
	is the enclosing module instance.  Nothing but that def's own body emits
	while classBodyValueDefNode is set, so denying every receiver fast path
	for the whole window is exactly the right scope."

	self classBodyValueDefNode ifNotNil: [^ false].
	^ self classBeingCompiled notNil
		and: [aSymbol == self selfParameterName
		and: [self selfParameterRebound ~~ true]]

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> localClassCellKey [
	"The key of the ``__class__'' cell a METHOD-LOCAL class stores on itself
	(ClassDefAst >> ___moduleClassCellKey___, the same statement key a
	module-scope class's is), while that class's methods are being compiled,
	or nil.  ``__class__'' and zero-argument super() in those methods read it
	(___printClassObjectOn___:cellSelector:, ___localDunderClassCellKey___).

	It used to be the name-binding cell, ``___cell_<Name>___'', which is also
	what a method's read of the class's NAME goes through, and which follows
	the name: a class decorator's result is assigned to the variable the cell
	reads, and the class statement then stores the cell on that result too.
	So a decorator returning another class W gave the class's own methods W
	for ``__class__'', and zero-argument super() in them, run on a W instance,
	reached the very method it was called from and recursed.  CPython's
	``__class__'' is the class the statement built, whatever the decorators
	answer, while the name follows them: two cells, as here."

	^ self ___compileContext___ at: #'localClassCellKey' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> localClassCellKey: aSymbolOrNil [
	self ___compileContext___ at: #'localClassCellKey' put: aSymbolOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> methodAnnotationClassReceiver [
	"The Smalltalk identifier that holds the class while a def a class body
	builds as a VALUE emits its annotations, or nil (FunctionDefAst >>
	___withValueDefAnnotationScope___:do:).  A method's annotations table runs
	on the class, so its class-namespace reads are sent to ``self''; a value
	def's annotate block is a closure in the class build, where the class is
	this variable (#2998).  Read by NameAst >>
	___emitMethodAnnotationClassScopeReadOn___: and its IR twin."

	^ self ___compileContext___ at: #'methodAnnotationClassReceiver' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> methodAnnotationClassReceiver: aStringOrNil [
	self ___compileContext___ at: #'methodAnnotationClassReceiver' put: aStringOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> methodAnnotationClassScope [
	"The names a class body binds, while ClassDefAst >>
	emitMethodAnnotationsTableOn:className:moduleScope: emits that class's METHOD
	annotations, or while a def the body builds as a value emits its own
	(methodAnnotationClassReceiver), or nil.  CPython's annotation scope for a def in a class body
	sees the class namespace (Python/symtable.c:2872), so NameAst reads one of
	these names from the class first -- see NameAst >>
	___readsMethodAnnotationClassScope___."

	^ self ___compileContext___ at: #'methodAnnotationClassScope' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> methodAnnotationClassScope: aSetOrNil [
	self ___compileContext___ at: #'methodAnnotationClassScope' put: aSetOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleBodyBeingCompiled [
	"True while the MODULE BODY itself is being emitted, as opposed to a
	function compiled out of it.

	``functionBeingCompiled'' answers the enclosing def and is nil at module
	scope, which is exactly the test every traceback emit used for ``is there a
	___curPos___ temp to store into''.  There is one at module scope now -- the
	body's ``initialize'' declares it -- so the two questions have come apart,
	and this one answers the second."

	^ (self ___compileContext___ at: #'moduleBodyBeingCompiled' otherwise: false) == true

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleBodyBeingCompiled: aBoolean [
	self ___compileContext___ at: #'moduleBodyBeingCompiled' put: aBoolean

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleClassBeingCompiled [
	^ self ___compileContext___ at: #'moduleClassBeingCompiled' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleClassBeingCompiled: aClassOrNil [
	self ___compileContext___ at: #'moduleClassBeingCompiled' put: aClassOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> moduleClassCellKey [
	"The key of the ``__class__'' cell a MODULE-SCOPE class stores on itself
	(ClassDefAst >> ___moduleClassCellKey___), while that class's methods are
	being compiled, or nil.

	The class's methods read their defining class out of that cell, as a
	method-local class's read its closure cell, instead of reading the class's
	NAME off the module (#2388): a class decorator that returns another object,
	a later rebinding of the name, or a second class of the same name
	(``class B(B)'') changed what the by-name read answered."

	^ self ___compileContext___ at: #'moduleClassCellKey' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> moduleClassCellKey: aSymbolOrNil [
	self ___compileContext___ at: #'moduleClassCellKey' put: aSymbolOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleClassNames [
	"IdentitySet of the names bound by module-level ``class'' statements of the
	module being compiled (set by importlib next to moduleVariableNames), or nil.
	Read by ___directCallSelector___: a bare-name receiver that is one of these is
	a CLASS, whose class-side data-attribute accessors a direct keyword send must
	not reach."

	^ self ___compileContext___ at: #'moduleClassNames' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleClassNames: aSetOrNil [
	self ___compileContext___ at: #'moduleClassNames' put: aSetOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleFunctionNames [
	^ self ___compileContext___ at: #'moduleFunctionNames' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleFunctionNames: aSetOrNil [
	self ___compileContext___ at: #'moduleFunctionNames' put: aSetOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleImportNames [
	"IdentitySet of the names bound by import statements at module scope of the
	module being compiled (set by importlib), or nil.  Read by
	___receiverIsImportBound___: -- exclusion 6 of ___directCallSelector___."

	^ self ___compileContext___ at: #'moduleImportNames' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleImportNames: aSetOrNil [
	self ___compileContext___ at: #'moduleImportNames' put: aSetOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleNameBeingCompiled [
	"The Python name of the module being compiled ('collections.abc'), or nil
	outside a module compilation.

	The module CLASS alone does not answer this: its Smalltalk name is mangled
	from the dotted Python one.  FunctionDefAst stamps it onto a closure's
	__module__, which a closure otherwise cannot know -- a module-level def is a
	BoundMethod and gets its module by forwarding to the receiving module, and
	that route does not exist for a block."

	^ self ___compileContext___ at: #'moduleNameBeingCompiled' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleNameBeingCompiled: aStringOrNil [
	self ___compileContext___ at: #'moduleNameBeingCompiled' put: aStringOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> moduleReceiver [
	"How the code being emitted reaches the module instance it reads its
	module's names on, when that is not decided by the default rule (``self''
	outside any class, ``<Mod> @env0:___instance___'' -- the session's instance
	of the module class -- in a class's code), or nil.  Two answers, both for a
	FUNCTION-LOCAL class, one whose class statement stands in a def
	(ClassDefAst >> ___recordsDefiningModule___, #2586):

	  * #definingModule in its METHODS (readsDefiningModule): the module
	    instance its class statement ran in, which the statement records on the
	    class (ClassDefAst >> ___emitDefiningModuleRecordOn___:) and every
	    generation of the method binds as a literal (``___grailDefiningModule___'',
	    PyMethodIRBuilder >> definingModuleNode; Behavior >>
	    ___grailRuntimeCompileDictionaries___: on the text arm);
	  * #self in its BODY when the def it stands in is a module's own (a
	    module-level def, or one nested in it): the body runs as that def's
	    code -- inline, or in a helper performed on its receiver -- whose
	    ``self'' is the module instance.  A body in a method of a class keeps
	    what that method reads.

	A nested def reads its module through the module instance it closes over,
	so committed code that calls it from a session that never loaded the
	module still sees the module's globals.  A local class's code read the
	session's instance of the module class instead, which in such a session
	is an empty one -- and on the text arm, compiled there, the module class
	of whatever file is now that session's __main__.  These make it read like
	the nested def.  A module-level class keeps the session's instance: a
	script's globals are session state unless it runs in an app (#1662)."

	^ self ___compileContext___ at: #'moduleReceiver' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> moduleReceiver: aSymbolOrNil [
	self ___compileContext___ at: #'moduleReceiver' put: aSymbolOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleVariableNames [
	"Phase A: IdentitySet of Symbol names declared in the module body's
	BlockAst (excluding function names — those are in moduleFunctionNames).
	NameAst / AssignAst / DeleteAst consult this to discriminate
	module-scope names (route through dynamicInstVarAt:) from
	function-local names (emit bare identifier as a Smalltalk temp)."

	^ self ___compileContext___ at: #'moduleVariableNames' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> moduleVariableNames: aSetOrNil [
	self ___compileContext___ at: #'moduleVariableNames' put: aSetOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> printDefiningClassOn: aStream [
	"Emit the expression for the class lexically enclosing the method being
	compiled -- CPython's implicit ``__class__'' cell.

	This is the class half of the zero-arg ``super()'' rewrite, factored out
	so the bare name ``__class__'' resolves through exactly the same two
	paths and cannot drift from it:

	  * A METHOD-LOCAL class (defined in a function body) is not a module
	    attribute, so it is reached through the closure cell that holds the
	    class object.  ___classCell___ chain-walks by the name-specific key
	    ``___cell_<ClassName>___'', which only the defining class carries, so
	    it still resolves correctly when the method runs on a SUBCLASS
	    instance -- which is the whole point of the cell: ``__class__'' is
	    the class the method was DEFINED in, not type(self).
	  * Otherwise the class is a module attribute, read off the module
	    instance.

	Registering the captured class name is what makes ClassDefAst emit the
	cell store, so it must happen on the same branch that reads the cell."

	"CPython injects ``__classcell__'' into the class namespace exactly when a
	method needs the class -- and this method IS that condition, for both
	spellings, which is why the flag is set here rather than by a separate scan
	of the body.  Set on BOTH branches: a method-local class and a
	module-scope one differ in how the class is reached, not in whether the
	method referenced it."
	self classNeedsClassCell: true.
	"...and WHICH method asked, so __closure__ can answer per method rather
	than per class."
	self ___recordClassCellMethod___.
	self ___printClassCellReadOn___: aStream around: [
		self ___printClassObjectOn___: aStream
			cellSelector: '___dunderClassCell___']

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> printEnclosingClassOn: aStream [
	"Emit the expression for the class enclosing the class body being emitted.
	Mirrors printDefiningClassOn:'s two paths -- module attribute for a
	module-scope class, closure cell for a method-local one -- but reads the
	published enclosing context instead of the live one.

	Deliberately NOT printDefiningClassOn: with the context swapped: that method
	also sets classNeedsClassCell and registers a captured name, and at the point
	this runs both of those slots belong to the INNER class, so it would flag the
	wrong class on both counts.  Answers false when there is no enclosing class,
	so the caller can fall through.  Text on aStream; the class build asks
	___enclosingClassRead___ and writes through its emitter."

	| read |
	read := self ___enclosingClassRead___.
	read ifNil: [^ false].
	self ___emitEnclosingClassRead___: read on: (ClassBuildTextEmitter on: aStream).
	^ true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> readsDefiningModule [
	"Is the code being emitted a method of a function-local class, which reads
	its module's names on the module instance its class statement ran in
	(moduleReceiver says why)?"

	^ self moduleReceiver == #definingModule

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> redirectedAccessor [
	"def -> name while ClassDefAst registers a property accessor it compiles
	under a private name -- ``___propDeleter_x'', ``___propSetter_x'' -- for
	an IR build, or nil (FunctionDefAst >> privateAccessorName).  Keyed by the
	def, so a def nested in the accessor, which a method-local class's build
	compiles during the registration, keeps its own name."

	^ self ___compileContext___ at: #'redirectedAccessor' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> redirectedAccessor: anAssociationOrNil [
	self ___compileContext___ at: #'redirectedAccessor' put: anAssociationOrNil

]

{ #category : 'Grail-Class-Call Fast Path' }
CallAst class >> resolveClassForName: aReceiverName [
	"Return the GemStone class registered under `aReceiverName` in the
	Python dictionary that is eligible for class-call `__new__` dispatch,
	or nil. Excludes `module` subclasses (handled by the module-call
	paths). Non-Behavior values (like `True` → true, `None` → nil) and
	missing entries return nil."

	| candidate |
	candidate := Python at: aReceiverName ifAbsent: [^nil].
	(candidate isKindOf: Behavior) ifFalse: [^nil].
	(candidate inheritsFrom: module) ifTrue: [^nil].
	candidate == module ifTrue: [^nil].
	^ candidate

]

{ #category : 'Grail-other' }
CallAst class >> resolveModuleClassForName: aReceiverName [
	"Return the `module` subclass registered under `aReceiverName` in the
	Python dictionary, or nil if no such class exists. Used by codegen
	to determine whether an attribute-call receiver is a statically
	known module.

	Nil too when the module of that name is a .py file, as os is, over the
	module this class implements (posix).  ``os.getcwd()'' would compile to a
	send of the Smalltalk method, which the .py module has not got: with no
	arguments the send read the name and answered the function uncalled.
	sys.builtin_module_names lists the modules that are Smalltalk's."

	| candidate |
	candidate := Python at: aReceiverName ifAbsent: [^nil].
	(candidate isKindOf: Behavior) ifFalse: [^nil].
	(candidate inheritsFrom: module) ifFalse: [^nil].
	((sys @env1:instance) @env1:builtin_module_names)
		detect: [:each | each asString = aReceiverName asString]
		ifNone: [^ nil].
	^ candidate

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> returnEmitMode [
	"How ReturnAst should emit Python ``return value'' statements:

	  #direct    — emit ``^ value.''.  Used inside real Smalltalk
	               methods (top-level defs, class instance methods,
	               @classmethod/@staticmethod) where the enclosing
	               activation IS the function the return targets.
	               The Smalltalk non-local-return semantics escape
	               out of nested blocks (if/while/for) back to the
	               method, matching Python's return.

	  #exception — emit ``PythonReturn ___signal___: value.''.  Used
	               inside block-form bodies (nested def closures,
	               generator coroutines) where ``^'' would target
	               the wrong activation.  A surrounding
	               ``[ ... ] on: PythonReturn do: [...]'' handler
	               catches and yields the return value as the
	               block's value.

	Defaults to #exception when nil — preserves the historical
	behaviour for eval/exec doits and any caller that doesn't push
	a mode before invoking ReturnAst codegen."

	^ self ___compileContext___ at: #'returnEmitMode' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> returnEmitMode: aSymbolOrNil [
	self ___compileContext___ at: #'returnEmitMode' put: aSymbolOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> selfParameterName [
	^ self ___compileContext___ at: #'selfParameterName' otherwise: nil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> selfParameterName: aSymbolOrNil [
	self ___compileContext___ at: #'selfParameterName' put: aSymbolOrNil

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> selfParameterRebound [
	^ (self ___compileContext___ at: #'selfParameterRebound' otherwise: nil) == true

]

{ #category : 'Grail-Class Compile Context' }
CallAst class >> selfParameterRebound: aBooleanOrNil [
	"True while emitting the body of a method that ASSIGNS its
	self/cls parameter (CPython treats the receiver as an ordinary
	rebindable local — ``self = None'' to break reference cycles,
	``self = tuple.__new__(cls, ...)'' in __new__).  The method-source
	generator then carries the receiver in a ``_self'' block temp and
	isSelfReference: answers false, so every receiver fast path
	(instVar read/store, self-send) degrades to the generic object
	paths, which is exactly the semantics of a rebound local."

	self ___compileContext___ at: #'selfParameterRebound' put: aBooleanOrNil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> sourcePath [
	"The filesystem path of the module being compiled, or nil when there is no
	file behind it (exec / eval / the REPL doit path).

	Read by the emitters that stamp a PyCode, so ``co_filename'' can be the
	real path instead of the ``'<grail>''' placeholder.  A code object's
	filename is what linecache keys on, so a real path is what makes
	``FrameSummary.line'' -- the SOURCE TEXT of a traceback line -- possible at
	all; §9 of docs/Python_Traceback_Design.md has the reasoning.

	Set for the duration of ___buildModuleClass:name:, which is the single
	seam where a ModuleAst carrying a path reaches codegen.  Nil elsewhere, so
	the placeholder remains for genuinely file-less code."

	^ self ___compileContext___ at: #'sourcePath' otherwise: nil

]

{ #category : 'Grail-Module Compile Context' }
CallAst class >> sourcePath: aStringOrNil [
	self ___compileContext___ at: #'sourcePath' put: aStringOrNil

]

{ #category : 'Grail-other' }
CallAst class >> varargsSelectorForName: aName [
	"Build the Smalltalk varargs fast-path selector for a Python name.
	The convention is `_aName:kw:` — one-underscore prefix, the bare
	name, then two keywords for positional and kwargs."

	^ ('_' , aName asString , ':kw:') asSymbol

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___argumentIsUnobservable___: anArg in: aScope [
	"One argument of ___argumentsAreUnobservable___."

	| sym |
	(anArg isKindOf: ConstantAst) ifTrue: [^ true].
	(((anArg isKindOf: USubAst) or: [anArg isKindOf: UAddAst])
		and: [(anArg operand isKindOf: ConstantAst)
		and: [anArg operand value isKindOf: Number]]) ifTrue: [^ true].
	(anArg isKindOf: NameAst) ifFalse: [^ false].
	aScope == nil ifTrue: [^ false].
	sym := anArg id asSymbol.
	((self ___namesTheLookupCanRebindIn___: aScope) includes: sym) ifTrue: [^ false].
	(self ___functionBindsParameter___: aScope named: sym) ifTrue: [^ true].
	^ self ___name___: anArg isBoundOnEveryPathIn: aScope

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___argumentsAreUnobservable___ [
	"Does evaluating this call's arguments neither do anything the attribute
	lookup could see, nor read anything the lookup could change?  Then running
	the lookup after them (a direct send's miss) is indistinguishable from
	CPython's lookup-first order.  Each argument must be:

	  * a literal, or a numeric literal under unary minus or plus (CPython
	    folds ``-1'' to a constant);
	  * a name bound in the innermost def or lambda on every path to this call:
	    a parameter; a comprehension, ``for'' or ``with'' target the call sits
	    under; or a local an earlier statement of an enclosing block assigns.

	and the name must be one the lookup cannot rebind or unbind: never
	deleted, never an ``except ... as'' name (deleted when its handler ends),
	never rebound by a nested scope's ``nonlocal''.  A global, a builtin, an
	attribute read, a call or an operator (which can reach a user dunder)
	does not qualify.  A name that MIGHT be unbound does not either: when the
	attribute is also missing, CPython raises its AttributeError and a direct
	send would raise the UnboundLocalError first."

	| scope |
	arguments isEmpty ifTrue: [^ true].
	scope := self ___innermostFunctionScope___.
	^ (arguments anySatisfy: [:arg |
		(self ___argumentIsUnobservable___: arg in: scope) not]) not

]

{ #category : 'Grail-other' }
CallAst >> ___arityMismatchMessageFor___: aSymbol [
	"The message text alone, shared with the IR twin.

	SPLIT OUT so the two paths cannot drift.  The IR emit spells this same
	raise as one send carrying one literal, and the literal has to be the
	text's byte for byte -- test_asyncgen asserts on the TypeError's text, so
	a divergence here would be a wrong answer rather than a cosmetic one.

	A KEYWORD at such a call means the builtin takes none: every builtin that
	takes one has a ``_name:kw:'' entry, and a call reaching it never gets
	here.  CPython checks keywords before the count for these
	(Objects/methodobject.c:407-419, cfunction_check_kwargs), so ``len(obj=1)''
	is that refusal whatever the arity."

	keywords isEmpty ifFalse: [^ aSymbol asString , '() takes no keyword arguments'].
	^ aSymbol asString , '() takes wrong number of arguments ('
		, arguments size printString , ' positional, '
		, keywords size printString , ' keyword) - no matching method'

]

{ #category : 'Grail-scoping' }
CallAst >> ___classBodyEvalExecCall___ [
	"The call a bare ``eval(src)'' / ``exec(src)'' written directly in a class
	body stands for: ``eval(src, globals(), locals())''.

	CPython runs a class body as a namespace and its bare eval() and exec() take
	that namespace as their locals and the module's as their globals, so
	``b = eval('a + 1')'' reads the class attribute ``a'' and ``exec('c = 3')''
	binds a class attribute (#2341).  Grail's class body is no mapping, so the
	two arguments are the ones the class body's own ``globals()'' and
	``locals()'' already answer: the live module view, and the class-body
	mapping of the names bound so far whose writes bind the class
	(printClassBodyLocalsOn:, plan P3.6).  Built as a CALL rather than printed,
	so the text and the IR-built method-local class helper each emit it with
	the rewrites they already have for those two calls.

	Before, the rewrite for a FUNCTION body took this call too -- inside a
	method-local class the function being compiled is the enclosing def -- and
	injected that def's locals: an eval read the enclosing function's variables
	(which CPython's class body cannot see without a cell), and a name the
	class helper did not carry stopped the whole module compiling with
	``undefined symbol''.

	The source argument is shared, not copied: it stays this call's child, and
	is emitted once, by the new call.  The new nodes hang off this call's
	parent, so every scope walk from them says what it says from here."

	| call fn |
	fn := NameAst new id: function id asSymbol; ctx: LoadAst basicNew; yourself.
	call := CallAst new
		function: fn;
		arguments: {
			arguments at: 1.
			self ___syntheticFrameCallOf___: #'globals'.
			self ___syntheticFrameCallOf___: #'locals' };
		keywords: Array new;
		yourself.
	fn setParent: call.
	fn setPositionFrom: function.
	(call arguments at: 2) setParent: call.
	(call arguments at: 3) setParent: call.
	call setParent: parent.
	call setPositionFrom: self.
	^ call

]

{ #category : 'Grail-super' }
CallAst >> ___classBodyLambdaOfSuper___ [
	"The lambda whose first parameter a zero-argument ``super()'' here binds,
	when the call sits in a LAMBDA written in a class body -- or nil.

	CPython gives such a lambda the class's ``__class__'' cell, as it gives one
	to a method, and super() reads its two implicit arguments off the lambda's
	own frame: that cell, and the lambda's first positional argument (#2342).
	Grail had no branch for it.  At module level the call fell to the method
	rewrite and bound ``obj: self'' -- the module instance, not the lambda's
	argument -- and in a method-local class it read the class through a cell
	the module instance does not hold and raised ``super(): no arguments''.

	THE INNERMOST FUNCTION SCOPE MUST BE A LAMBDA (___frameScope___) and the
	scopes from it out to the class body lambdas too, or comprehensions, or the
	header of a def the body evaluates (a lambda default).  A def BODY between
	makes it a method's super(), which keeps its own rewrite.  Only while the
	class body itself is emitted -- the class is then in the variable the body
	builds it in, which the lambda's block closes over -- and not in a def the
	body builds as a value, whose own frame the method rewrite already
	describes."

	(CallAst inClassBodyValueEmit == true
		and: [CallAst classBodyValueDefNode isNil
		and: [CallAst classBeingCompiled notNil]]) ifFalse: [^ nil].
	^ self ___superLambdaInClassBody___

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> ___classContextRefusesModuleSend___ [
	"Is this call in a class's code where a bare name is not simply a module
	global?  Only a METHOD body sends straight to a function of its module
	(#3551): the class namespace is not on its chain, so the name is a module
	global whatever the class binds.  The class BODY, a value it builds inline,
	a decorator and a method's annotations each look the name up in the class
	first, so a call there reads its callee."

	| ctx |
	ctx := self class.
	ctx classBeingCompiled isNil ifTrue: [^ false].
	^ ctx functionBeingCompiled isNil
		or: [ctx inClassBodyValueEmit == true
		or: [ctx classBodyValueDefNode notNil
		or: [ctx classBodyDecoratorScope notNil
		or: [ctx methodAnnotationClassReceiver notNil]]]]

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___collectRebindableNamesIn___: aValue into: aSet nested: isNested [
	"Helper of ___namesTheLookupCanRebindIn___."

	| nested |
	((aValue isKindOf: SequenceableCollection) and: [(aValue isKindOf: CharacterCollection) not])
		ifTrue: [
			aValue do: [:each | self ___collectRebindableNamesIn___: each into: aSet nested: isNested].
			^ self].
	(aValue isKindOf: AbstractNode) ifFalse: [^ self].
	(aValue isKindOf: NonlocalAst) ifTrue: [
		isNested ifTrue: [aValue names do: [:n | aSet add: n asSymbol]].
		^ self].
	isNested ifFalse: [
		(aValue isKindOf: DeleteAst) ifTrue: [
			aValue targets do: [:t |
				self ___nameNodesIn___: t anySatisfy: [:n | aSet add: n id asSymbol. false]]].
		((aValue isKindOf: ExceptHandlerAst) and: [aValue name notNil])
			ifTrue: [aSet add: aValue name asSymbol]].
	nested := isNested or: [(aValue isKindOf: FunctionDefAst)
		or: [(aValue isKindOf: LambdaAst) or: [aValue isKindOf: ClassDefAst]]].
	2 to: aValue class instSize do: [:i |
		self ___collectRebindableNamesIn___: (aValue instVarAt: i) into: aSet nested: nested]

]

{ #category : 'Grail-compile warnings' }
CallAst >> ___compileWarningsDo___: aBlock [
	"A literal called -- ``[(1, 2) (3, 4)]'' -- where a comma was probably
	meant: CPython's check_caller, which warns for every literal it can type
	except a lambda."

	| typeName |
	typeName := function ___inferredTypeName___.
	(typeName notNil and: [(function isKindOf: LambdaAst) not]) ifTrue: [
		aBlock
			value: '''' , typeName , ''' object is not callable; perhaps you missed a comma?'
			value: function]

]

{ #category : 'Grail-traceback' }
CallAst >> ___curPosNarrowSpanNode___ [
	"Self, except for the displayhook call compile(..., 'single') wraps around
	an expression statement's value (ModuleAst >> ___displayValueOf___:), which
	answers the VALUE's span node.

	That call is not in the user's source: it is parsed from a template, so its
	positions describe the template, and asking for its columns fails.  The
	statement then fell back to a line-only store, and a traceback through an
	interactive statement drew no caret line -- ``1/0'' in a doctest example
	reported colno None where CPython underlines ``~^~''.  CPython compiles the
	value and the display as one statement whose span is the value's, so the
	value is what to blame: the same span the statement gets in exec mode."

	(self dynamicInstVarAt: #'___displayCall___') == true ifTrue: [
		(arguments notNil and: [arguments size = 1]) ifTrue: [
			^ (arguments at: 1) ___curPosNarrowSpanNode___]].
	^ self

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___directCallMayReadProperty___ [
	"Whether this direct call is ``self.m()'', whose selector is also the GETTER
	of a property ``m''.  The class's own properties take another path (exclusion
	10 of ___directCallSelector___), but one it inherits is not known until it
	runs: the send ran the getter and answered its value, never called.  Nor is
	one a SUBCLASS gives a name this class defines as a method: the class
	self-send of a sibling def asks the same question
	(printClassSelfSendOn:selector:).

	So the call asks first whether self answers ``m:'', which every property
	does, and only then looks closer (object >> ___directCallPaired___:).  The
	question costs about 12 ns, however deep the class; load-then-call for every
	such call would cost 4 us.  With arguments there is nothing to ask: ``m:'' of
	a property tells a call from a store itself (ClassDefAst >>
	___propertySetterStubSourceFor___:), and it has no ``m:_:''."

	^ arguments isEmpty
		and: [(function value isKindOf: NameAst)
		and: [self class isSelfReference: function value id]]

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___directCallSelector___ [
	"The fixed-arity env-1 selector for a direct attribute call, or nil when this
	call keeps the legacy load-then-call shape.  Behind GRAIL_DIRECT_CALLS; see
	the design note (scratchpad/direct-calls-design.md) for the measurements
	behind each exclusion.

	Exclusions, in order:
	  1. flag off; not an attribute call; keyword arguments; a *splat.  Keyword
	     and star calls keep today's shapes -- ``_foo:kw:'' is emitted only where
	     it already was (static module receivers, class self-sends).
	  2. a name starting with ``___'': Grail's internal protocol; a Python call
	     spelled that way must never become one of its selectors.
	  3. VM-special selectors.  Measured on this stone: an env-1 send of
	     ``yourself'' / ``isNil'' / ``notNil'' answers WITHOUT a method lookup, so
	     a miss could never reach the hook; ``value'' / ``value:'' on an ExecBlock
	     receiver ACTIVATE the block (the compiler's special block send), so
	     ``fn.value()'' would call fn instead of raising AttributeError.
	  4. a receiver that is a statically known MODULE: attrFixed / attrVarargs /
	     legacy already handle it, and a module's bare unary DNU is its Smalltalk
	     READ protocol (it answers the stored value, not a call).
	  5. a receiver that is statically CLASS-LIKE -- the ``cls'' self-parameter,
	     a nested or module-level class name, ``type(x)'', ``x.__class__''.  A
	     generated class carries CLASS-SIDE accessor pairs for its class-body
	     data attributes ('Grail-Class Attrs'), so ``Outer.Inner(1)'' would land
	     on the SETTER and store 1 (the class-side twin of the silent-setter
	     defect PythonInstance's hook guards against) and ``Outer.Inner()'' on
	     the getter, answering the class instead of constructing.
	  7. (below) a ``super()'' receiver: the proxy has env-1 methods of its own.
	  6. a ZERO-argument call on a bare NAME that is not a function local (a
	     parameter, an assigned local, a comprehension target), or that an
	     import statement binds anywhere in the module or the enclosing defs:
	     such a name holds a MODULE, whose unary DNU answers the attribute VALUE
	     -- a class, a lambda, an imported BoundMethod -- rather than calling it
	     (``result.TestResult()'' and a function-local ``import unittest;
	     unittest.TestResult()'' both answered the class).  Other locals,
	     ``self'' and non-name receivers get the direct send at every arity."

	| attrName attrSym recv |
	importlib ___directCallsEnabled___ ifFalse: [^ nil].
	(function isKindOf: AttributeAst) ifFalse: [^ nil].
	keywords isEmpty ifFalse: [^ nil].
	self hasStarredArgument ifTrue: [^ nil].
	"Exclusion 10: more arguments than a GemStone method takes.  A direct send
	 with 256 is a CompileError 1001, ``too many arguments'' (measured: 255
	 compiles), where load-then-call passes any number -- test_syntax's
	 doctest calls ``obj.meth'' with 300."
	arguments size > 255 ifTrue: [^ nil].
	attrName := function ___mangledAttr___ asString.
	(attrName size >= 3 and: [(attrName copyFrom: 1 to: 3) = '___']) ifTrue: [^ nil].
	(#('value' 'yourself' 'isNil' 'notNil') includes: attrName) ifTrue: [^ nil].
	"Exclusion 8: an EXPLICIT dunder call (``a.__le__(b)'', ``Base.__init__(self,
	 x)'', ``obj.__repr__()'') keeps the load-then-call shape.  The env-1
	 dunder selectors on object and the kernel classes are Grail's OPERATOR
	 entries (``__le__:'' raises the operator's TypeError where the Python
	 attribute -- e.g. total_ordering's derived function stored on the class --
	 answers NotImplemented), the binary dunders are deliberately outside the
	 dispatcher installer, and a class receiver needs the unbound binding the
	 loader gives.  Explicit dunder calls are rare and never hot."
	(attrName size > 4
		and: [(attrName copyFrom: 1 to: 2) = '__'
		and: [(attrName copyFrom: attrName size - 1 to: attrName size) = '__']])
			ifTrue: [^ nil].
	recv := function value.
	(recv isKindOf: NameAst) ifTrue: [
		| id |
		id := recv id.
		(self class resolveModuleClassForName: id) ifNotNil: [^ nil].
		((self class isSelfReference: id)
			and: [self class selfParameterName == #cls]) ifTrue: [^ nil].
		(self class classNestedClassNames notNil
			and: [self class classNestedClassNames includes: id asSymbol]) ifTrue: [^ nil].
		(self class moduleClassNames notNil
			and: [self class moduleClassNames includes: id asSymbol]) ifTrue: [^ nil].
		"Exclusion 9: a class defined in an ENCLOSING def (``class Slot: ...''
		 inside a test function, then ``Slot.go(1, 1)'').  Module-level and
		 class-nested class names are already excluded above; a function-local
		 one is found by scanning the enclosing defs' statements."
		(self ___receiverIsLocalClassName___: recv) ifTrue: [^ nil].
		"Exclusion 6 (tightened in the 11th cut): a ZERO-argument call is direct
		 only on ``self''.  A module's bare-unary DNU is its READ protocol, and a
		 module can sit behind any name or chain -- a function local assigned
		 from an attribute (``wmod = self.module; wmod.catch_warnings()'' gave
		 the CLASS to ``with'' in test_warnings), an instance attribute
		 (``self.module.merge()'' answered the function itself in test_heapq), a
		 class held in an attribute (``self.A.static()'' hit the class-attr
		 getter in test_functools).  Telling a read from a call at the module
		 needs a runtime disambiguation that is stage-3 work; until then the
		 0-arg shape on anything but self keeps load-then-call."
		"Lifted under GRAIL_ATTR_ACCESSORS (stage 3): a Python READ then has its
		 own spelling (``___pyattr_x___''), so a bare unary selector is always a
		 CALL -- module's hook calls what a unary miss loads, and the read-vs-call
		 ambiguity this exclusion guarded against no longer exists."
		(arguments isEmpty
			and: [importlib ___attrAccessorsEnabled___ not
			and: [(self class isSelfReference: id) not]]) ifTrue: [^ nil]].
	(arguments isEmpty
		and: [importlib ___attrAccessorsEnabled___ not
		and: [(recv isKindOf: NameAst) not]]) ifTrue: [^ nil].
	((recv isKindOf: AttributeAst) and: [recv attr asString = '__class__']) ifTrue: [^ nil].
	((recv isKindOf: CallAst)
		and: [(recv function isKindOf: NameAst)
		and: [recv function id = #'type']]) ifTrue: [^ nil].
	"7. ``super().m(args)'': the Super PROXY carries Python-level env-1 methods
	of its own -- ``__init__:_:'' is super(type, obj)'s constructor -- so a
	direct ``proxy __init__: x _: y'' re-initialises the proxy instead of
	running the parent's __init__.  Super>>___pyAttrLoad___: (the legacy
	load-then-call) resolves the MRO correctly for every arity and for
	classmethods; keep it."
	((recv isKindOf: CallAst)
		and: [(recv function isKindOf: NameAst)
		and: [recv function id = #'super']]) ifTrue: [^ nil].
	attrSym := attrName asSymbol.
	"10. ``self.p(args)'' where p is one of this class's OWN @property or
	decorated defs -- the exclusions classSelfSendSelector makes, for the same
	reasons.  A property's getter is the unary ``p'', so ``self.factory()''
	read the property instead of calling its value.  (An INHERITED property is
	not known here: its ``p:'' tells a call from a store as it runs, and a
	zero-argument call looks for one first, ___directCallMayReadProperty___.)
	A decorated def's selector is the RAW
	function, and the class-body store of a property over its own def installs
	no dispatcher to redirect it (object class >>
	___grailClassBodyStore___:name:shadowsIn:)."
	((recv isKindOf: NameAst) and: [self class isSelfReference: recv id]) ifTrue: [
		(self class classPropertyNames notNil
			and: [self class classPropertyNames includes: attrSym]) ifTrue: [^ nil].
		(self class classDecoratedFunctionNames notNil
			and: [self class classDecoratedFunctionNames includes: attrSym]) ifTrue: [^ nil]].
	"11. Python looks ``recv.m'' up BEFORE it evaluates the arguments; a direct
	send evaluates them first and looks up only on a miss.  The two orders
	differ only when the lookup and the argument evaluation can see each other
	-- a logging __getattr__ (test_decorators' test_eval_order), a property, an
	argument that rebinds recv.m.  So the direct send is taken only when no
	argument's evaluation can be observed or changed by the lookup."
	self ___argumentsAreUnobservable___ ifFalse: [^ nil].
	"12. A selector the compiler reserves -- the one test that keeps a class
	body's binding from compiling as a method (ModuleAst class >>
	___selectorIsReserved___:).  Sent, it is the same defect as exclusion 3's,
	which named only three of them.  An inlined control selector refuses to
	compile: ``m.ifTrue(1)'' is ``m ifTrue: 1'', and the text compiler fails
	the whole method with 'The object was not a block'.  The IR arm sends it
	as a real send.  A special-bytecode selector compiles to the VM's own
	answer in both arms: ``m.isKindOf(1)'' runs the kernel's isKindOf: and
	raises ArgumentTypeError, which no Python except catches.  So the call
	keeps the load-then-call, as it does with the flag off
	(tests/python/reserved_selector_names.py, reserved_methods_called)."
	^ (self class fastPathSelectorForAttr: attrSym arity: arguments size)
		ifNotNil: [:sel | (ModuleAst ___selectorIsReserved___: sel) ifTrue: [nil] ifFalse: [sel]]

]

{ #category : 'Grail-Global Shadow Probe' }
CallAst >> ___doitShadowProbeName___ [
	"The name of the builtin this calls, when a global of the exec() whose code
	this is may hide it at run time; else nil (NameAst >>
	___builtinMayBeShadowed___)."

	(function isKindOf: NameAst) ifFalse: [^ nil].
	^ function ___builtinMayBeShadowed___ ifTrue: [function id asString] ifFalse: [nil]

]

{ #category : 'Grail-super' }
CallAst >> ___emitClassBodyLambdaSuperProxyWith___: e lambda: aLambda [
	"The arm of a class-body lambda's ``super()'' inside the shadow probe,
	through a ClassBuildEmitter so the text and the IR-built method-local class
	helper share it:

	    (Super @env1:checkedCls: (<cls> @env1:___grailOwnClassCellValueForSuper___)
	        obj: <the lambda's first argument>)

	or, for a lambda with no positional parameter, CPython's precondition 1,
	``Super @env1:___noArguments___''.  The class is the class's OWN cell, read
	off the variable the body builds it in (as ``__class__'' in a lambda is,
	NameAst >> ___emitClassBodyOwnCellWith___:), so a lambda that runs on a
	subclass instance still names its defining class.  ``checkedCls:'' is
	CPython's supercheck, which a zero-argument super() applies when it is
	constructed.  The argument is read as a name read at this call, which is
	the lambda's parameter (its transport temp when the name is reserved)."

	| first |
	first := aLambda ___superArgumentName___.
	first isNil ifTrue: [
		^ e paren: [e send: #'___noArguments___' env: 1 to: [e var: 'Super']]].
	"CPython creates the cell for this read, so the class must bind one."
	CallAst classNeedsClassCell: true.
	^ e paren: [
		e send: #'checkedCls:obj:' env: 1 to: [e var: 'Super'] with: {
			[e paren: [
				e send: #'___grailOwnClassCellValueForSuper___' env: 1
					to: [e var: CallAst ___classBeingCompiledVar___]]].
			[e expressionNode: ((CallAst ___freeVariableReadNode___: first parent: self)
				setPositionFrom: self; yourself)]}]

]

{ #category : 'Grail-codegen helpers' }
CallAst >> ___emitClassBodyLocalsWith___: e [
	"The class-body ``locals()'' / zero-argument ``vars()'' (printClassBodyLocalsOn:,
	which says what it answers and why), written through a ClassBuildEmitter so
	the text and the IR-built method-local class helper (#classBodyLocals, plan
	P3.6) share one description:

	    (((Python @env0:at: #builtins) @env0:___instance___)
	        ___buildClassBodyLocals___: { { 'a'. [<read of a>] }. ... } forClass: <cls>)

	One pair per name the body has bound so far (CallAst classBodyBoundNames),
	each value read by a NameAst built here and compiled under the live
	class-body context (CallAst class >> ___emitFreeVariableRead___:parent:on:),
	so a sibling def, a prior attribute and a name bound behind codegen's back
	read as any other class-body read of them does.

	Each read is a BLOCK, which the runtime runs only for a name the class
	body has bound at the moment of the call (builtins >>
	___classBodyLocals___:forClass:, which is where the names and their order
	come from).  The static names are no longer the whole answer: a name a
	``try'', ``for'' or ``except'' binds, or one written through an earlier
	locals(), has no statement of its own (#2324, #2352).  And they are no
	longer certainly bound: after ``del x'' an eager read of ``x'' falls to the
	module's ``x'', or, for an attribute whose accessor the delete removed, does
	not compile into anything that can answer at all."

	| builtinsInstance pairs |
	builtinsInstance := [e paren: [
		e send: #'___instance___' env: 0 to: [e paren: [
			e send: #'at:' env: 0 to: [e var: 'Python'] with: {[e plainSymbol: 'builtins']}]]]].
	pairs := (CallAst classBodyBoundNames ifNil: [#()]) asArray collect: [:each |
		[e braceArray: {
			[e string: each asString].
			[e block: [
				e expressionNode: (CallAst ___freeVariableReadNode___: each asSymbol parent: self)]]}]].
	^ e paren: [
		e send: #'___classBodyLocals___:forClass:' env: nil to: builtinsInstance with: {
			[e terminatedBraceArray: pairs].
			[e var: CallAst ___classBeingCompiledVar___]}]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRArgumentsArrayOn___: aBuilder [
	"The positional arguments' Array, as ___emitIRElementsArrayOn___:elts:
	builds a display's -- except that a LONE ``*'' is checked as a CALL's,
	naming the callee when it refuses a non-iterable, as printArgumentsArrayOn:
	emits it (object >> ___pyStarArgumentsFor___:, ___passesItsSplatWhole___)."

	self ___passesItsSplatWhole___ ifFalse: [
		^ self ___emitIRElementsArrayOn___: aBuilder elts: arguments].
	^ self
		___emitIRElementsArrayOn___: aBuilder
		elts: arguments
		starRuns: [:starred | | operand |
			operand := starred value ___emitIRValueOn___: aBuilder.
			aBuilder atNode: starred.
			aBuilder
				send: #'___pyStarArgumentsFor___:'
				to: operand
				with: { self ___emitIRCalleeOrNilOn___: aBuilder }
				env: 0]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRArityMismatchErrorOn___: aBuilder [
	"printArityMismatchErrorOn:forName: -- ``(TypeError ___signal___: '<msg>')''.

	ONE send carrying ONE literal, because that is the whole of the text's
	emit.  The message is built by the shared
	___arityMismatchMessageFor___:, so the two paths cannot drift; the count
	of positional and keyword arguments is a compile-time property of the
	node, which is why no part of this is a run-time computation.

	THE ARGUMENT EXPRESSIONS ARE NOT EMITTED, and that is deliberate rather
	than an omission: the text does not emit them either, so ``aiter(gen(), 1)''
	raises without ever calling ``gen()''.  CPython would evaluate the
	arguments first, so this is a real divergence -- but it is the TEXT's
	divergence, shared by construction, and reproducing the text is what
	makes the two paths substitutable.  Emitting the arguments here would be
	a unilateral fix on one path and would show up as a behaviour difference
	between flag-on and flag-off."

	| name |
	name := self ___irArityMismatchName___.
	aBuilder atNode: self.
	^ aBuilder send: #'___signal___:' to: (aBuilder globalNamed: #TypeError)
		with: { aBuilder obj: (self ___arityMismatchMessageFor___: name) }

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRArityMismatchOn___: aBuilder [
	"The raise, unless a global of the exec's hides the builtin at run time
	(#3794), as printArityMismatchErrorOn:forName: has it."

	self ___doitShadowProbeName___ ifNotNil: [:shadow |
		^ self ___emitIRModuleSlotProbeOn___: aBuilder name: shadow then: [
			self ___emitIRArityMismatchErrorOn___: aBuilder]].
	^ self ___emitIRArityMismatchErrorOn___: aBuilder

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRBareEvalExecOn___: aBuilder [
	"``(builtins instance) _eval: { <expr>. (builtins instance)
	___evalGlobalsFor___: <moduleReceiver>. <locals> } kw: nil''
	-- the IR twin of printBareEvalExecOn:, printSmalltalkOn:'s step 0c.

	WHY THE REWRITE EXISTS AT ALL, because emitting the ordinary builtin call
	instead is not a smaller version of this, it is a wrong answer.  Grail's
	_eval/_exec run in an EMPTY scope unless a namespace is handed in, so
	``eval('val.split()[0]')'' referencing the local ``val'' raised ``undefined
	symbol'' until the text learned to inject the enclosing function's locals
	as the globals argument.  An IR path that skipped the rewrite would
	re-create exactly that.

	The source gets the enclosing MODULE's globals and the function's locals
	as two namespaces, as ``eval(expr, globals(), locals())'' does (#3584).
	The receiver is the one globals() uses (___emitIRGlobalsOnlyViewReceiverOn___:)
	and the locals are the snapshot locals() builds.

	The shape test guarantees a NameAst eval/exec, one positional, no keywords,
	and an innermost non-comprehension scope that is a def or a lambda
	(___irSnapshotScopeIsAFunction___).  A comprehension INSIDE such a def
	reaches here and needs nothing extra: the snapshot appends its targets, as
	the text's does.  A comprehension at module scope cannot: step 0c's other
	arm prints ___globalsViewReceiverExpr___ with the comprehension's own
	targets, which this path has no twin for, and module scope outside one is
	kept out by ___irIsBareEvalExecRewrite___ itself."

	| argVal globals locals |
	argVal := (arguments at: 1) ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	globals := aBuilder
		send: #'___evalGlobalsFor___:'
		to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { self ___emitIRGlobalsOnlyViewReceiverOn___: aBuilder }
		env: 1.
	locals := self ___emitIRLocalsSnapshotOn___: aBuilder.
	"At MODULE scope the call is in a comprehension, and its locals() is the
	module's names with the targets over them."
	(CallAst functionBeingCompiled isNil and: [(self ___frameScope___ isKindOf: LambdaAst) not
		and: [(self ___frameScope___ isKindOf: ClassDefAst) not]]) ifTrue: [
			aBuilder atNode: self.
			locals := aBuilder
				send: #'___evalScopeFor___:locals:'
				to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
				with: { self ___emitIRLocalsViewReceiverOn___: aBuilder. locals }
				env: 1].
	aBuilder atNode: self.
	^ aBuilder
		send: ('_' , function id asString , ':kw:') asSymbol
		to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { aBuilder arrayOf: { argVal. globals. locals }. aBuilder nilLit }
		env: 1

]

{ #category : 'Grail-Global Shadow Probe' }
CallAst >> ___emitIRBuiltinReceiver___: aBlock on: aBuilder [
	"___printBuiltinReceiver___:on: as IR.  aBlock answers a new node for the
	receiver each time."

	| shadows |
	(self ___doitShadowProbeName___) isNil ifTrue: [^ aBlock value].
	shadows := [aBuilder var: (GsComVarLeaf new
		literalVariable: ModuleAst compilingDoitShadowsAssociation)].
	^ aBuilder
		ifValue: (aBuilder send: #== to: shadows value with: { aBuilder nilLit } env: 0)
		then: [aBuilder add: aBlock value]
		else: [aBuilder add: (aBuilder
			send: #'___calleeNamed___:else:' to: shadows value
			with: { aBuilder obj: function id asSymbol. aBlock value } env: 0)]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRBuiltinShadowProbeOn___: aBuilder varargs: isVarargs name: aName [
	"printGlobalShadowProbeOn:name:then: -- the IR twin:

	  ___bs<d>___ := <module> dynamicInstVarAt: #name.
	  ___bs<d>___ == nil
	      ifTrue:  [((Python at: #builtins) @env0:___instance___) name: a _: b]   -- or _name:kw:
	      ifFalse: [___bs<d>___ ___pyCallValue___: { args } kw: kw]

	THE PROBE GOES IN A TEMP, NOT A BLOCK PARAMETER, for the reason
	___emitIRModuleSelfSendOn___:varargs: records at length: the IR generator
	builds a REAL ExecBlock where the source compiler would have inlined the
	literal-block value:, so a block here would cost two frames on every builtin
	call -- the hottest emit in the language.  ``ifValue:then:else:'' is inlined,
	so a temp plus the conditional is the same shape at no frame cost.

	The argument nodes are built once PER BRANCH because IR nodes cannot be
	shared; only one branch runs, so each argument is still evaluated at most
	once.  The text twin duplicates its argument SOURCE for the same reason."

	^ self ___emitIRModuleSlotProbeOn___: aBuilder name: aName then: [
		isVarargs
			ifTrue: [| a k binst |
				a := self ___emitIRArgumentsArrayOn___: aBuilder.
				k := self ___emitIRKeywordsOn___: aBuilder.
				aBuilder atNode: self.
				binst := self ___emitIRBuiltinsInstanceOn___: aBuilder.
				aBuilder send: self bareCallVarargsSelector to: binst with: { a. k } env: 1]
			ifFalse: [| argVals binst |
				argVals := (arguments collect: [:a | a ___emitIRValueOn___: aBuilder]) asArray.
				aBuilder atNode: self.
				binst := self ___emitIRBuiltinsInstanceOn___: aBuilder.
				aBuilder send: self bareCallFastPathSelector to: binst with: argVals env: 1]]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRBuiltinsInstanceOn___: aBuilder [
	"(((Python @env0:at: #builtins) @env0:___instance___)) -- both sends in
	env 0, as printBareCallFastPathOn: spells it.  ___instance___ is module's
	env-0 entry to the env-1 singleton accessor ``instance''; sending that
	directly would put a Python-shaped selector in env 1 (issue #1155)."

	| builtinsCls |
	builtinsCls := aBuilder
		send: #at: to: (aBuilder globalNamed: #Python)
		with: { aBuilder obj: #builtins } env: 0.
	^ aBuilder send: #'___instance___' to: builtinsCls with: { } env: 0

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRCalleeOrNilOn___: aBuilder [
	"printCalleeOrNilOn:'s operand: a NAME callee, else nil."

	(function isKindOf: NameAst) ifFalse: [^ aBuilder nilLit].
	^ function ___emitIRValueOn___: aBuilder

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRCallKeywords___: aKeywordsValue on: aBuilder [
	"printKeywordsDictOn:'s ``@env1:___asCallKeywords___'' of a keyword dict
	that holds a ``**m'''s keys, send for send."

	aBuilder atNode: self.
	^ aBuilder send: #'___asCallKeywords___' to: aKeywordsValue with: { } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRClassBodyLambdaSuperOn___: aBuilder [
	"The #classBodyLambdaSuper shape: printClassBodyLambdaSuperOn:'s probe and
	arm.  The probe is built as ___emitIRSuperZeroOn___: builds it; the arm is
	the shared description, through the helper's class build emitter, which
	is the only place the class's build variable is in reach."

	| lam probeBlk probeVal |
	aBuilder classBuildEmitter isNil ifTrue: [
		^ self error: 'CallAst: a class-body lambda super() outside a class helper built through IR'].
	lam := self ___classBodyLambdaOfSuper___.
	aBuilder atNode: self.
	probeBlk := aBuilder blockWithArg: #'___sup___' do: [:supLeaf |
		| cond |
		cond := aBuilder send: #== to: (aBuilder var: supLeaf) with: { aBuilder nilLit } env: 0.
		aBuilder
			if: cond
			then: [aBuilder add: (aBuilder classBuildEmitter valueOf: [
				self ___emitClassBodyLambdaSuperProxyWith___: aBuilder classBuildEmitter lambda: lam])]
			else: [aBuilder add: (aBuilder
				send: #value:value: to: (aBuilder var: supLeaf)
				with: { aBuilder arrayOf: #(). aBuilder nilLit } env: 1)]].
	probeVal := aBuilder
		send: self ___superProbeSelector___
		to: (self ___irModuleInstanceOn___: aBuilder) with: { } env: 1.
	^ aBuilder send: #value: to: probeBlk with: { probeVal } env: 0

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRClassBodyLocalsOn___: aBuilder [
	"The #classBodyLocals shape: the class-body locals() / vars() the text
	writes (___emitClassBodyLocalsWith___:), through the helper's class build
	emitter.  Reached only in a class body's emit window, so only by a
	method-local class helper built through IR."

	aBuilder classBuildEmitter isNil ifTrue: [
		^ self error: 'CallAst: a class-body locals() outside a class helper built through IR'].
	^ aBuilder classBuildEmitter valueOf: [
		self ___emitClassBodyLocalsWith___: aBuilder classBuildEmitter]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRClassBodySiblingCallOn___: aBuilder [
	"The #classBodySiblingCall shape: ``((UnboundMethod @env1:definingClass:
	<cls> selector: #'f') @env1:value: { args } value: kw)'', the text's
	class-body call of a sibling def, with the class under construction read
	through the helper's class build emitter as the text arm's compile of the
	class build reads it."

	| cls um argsArray kw |
	cls := aBuilder classBuildEmitter valueOf: [
		aBuilder classBuildEmitter var: CallAst ___classBeingCompiledVar___].
	um := aBuilder
		send: #'definingClass:selector:'
		to: (aBuilder globalNamed: #UnboundMethod)
		with: { cls. aBuilder obj: function id asSymbol }
		env: 1.
	argsArray := self ___emitIRArgumentsArrayOn___: aBuilder.
	kw := self ___emitIRKeywordsOn___: aBuilder.
	aBuilder atNode: self.
	^ aBuilder send: #'value:value:' to: um with: { argsArray. kw } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRDefiningClassReadOn___: aBuilder cellSelector: aCellSelector [
	"The DEFINING class, by whichever of the two routes reaches it -- the IR
	twin of ___printClassObjectOn___:cellSelector:.

	A module-scope class is a module attribute, read off the module instance.
	A METHOD-LOCAL class is not, so it comes out of the cell its class statement
	stored on it (localClassCellKey) -- or, for ``super(C, obj)'', the cell C's
	name is read through.  Read from the class the method was written in
	(``...of:''), so the read still answers correctly when
	the method runs on a SUBCLASS instance.  `__class__' is the class the method
	was DEFINED in, not type(self), and a read of type(self) would agree with it
	on every flat test and diverge the moment a subclass inherits the method.

	aCellSelector is the caller's, because the two readers want different rules:
	zero-arg super() uses ___classCellForSuper___:, which applies CPython's
	supercheck and raises TypeError at construction when the receiver is not an
	instance of the defining class; `super(C, obj)' uses the plain
	___classCell___:, since its text twin puts the check on `Super checkedCls:'
	instead.

	The text branch also registers the read (___localDunderClassCellRead___,
	or addCapturedClassName: for ``super(C, obj)''), which is what makes
	ClassDefAst emit the cell STORE.  Not repeated here, for the reason
	___emitIRSuperZeroOn___ gives about the other compile-time side effects: the
	text twin of every seam method is generated first, so the registration has
	already fired under the same context by the time this build runs.  That is
	load-bearing rather than incidental -- if it were ever false the cell would
	not exist to read -- so the fixture asserts a value THROUGH the cell rather
	than merely that the call compiles."

	"In a def a method-local class helper builds INLINE -- one in a class-body
	``if'', or the method a PEP 695 scope function there returns -- Smalltalk
	``self'' is the enclosing function's receiver, and the text reads the
	class's build variable instead (___printClassObjectOn___:cellSelector:);
	so does this, through the helper's class build emitter (plan P3.5)."
	(CallAst ___emitsInlineInClassBuild___ and: [aBuilder classBuildEmitter notNil]) ifTrue: [
		^ aBuilder classBuildEmitter valueOf: [
			aBuilder classBuildEmitter var: CallAst ___classBeingCompiledVar___]].
	"A MODULE-SCOPE class's method reads the class its statement built out of
	the cell that statement stored on it (CallAst class >>
	___irModuleClassCellKeyFor___:), with the same reader, and so the same
	supercheck on the miss path, as a method-local class's (#2388, #2176).
	Elsewhere -- in the class body -- the class is read by name off the module
	instance."
	(CallAst ___irModuleClassCellKeyFor___: aBuilder) ifNotNil: [:key |
		"Out of the class the method was written in, whatever it runs on
		(PyMethodIRBuilder >> definingClassNode)."
		^ aBuilder
			send: (aCellSelector == #'___classCellForSuper___:'
				ifTrue: [#'___classCellForSuper___:of:']
				ifFalse: [#'___classCell___:of:'])
			to: aBuilder selfNode
			with: { aBuilder obj: key. aBuilder definingClassNode }
			env: 1].
	CallAst classDefIsModuleScope == false ifFalse: [
		^ aBuilder
			send: CallAst classBeingCompiled asSymbol
			to: (self ___irModuleInstanceOn___: aBuilder) with: { } env: 1].
	"Zero-argument super() reads the class statement's own cell, as the text
	does; ``super(C, obj)'' names C and reads the name-binding cell
	(CallAst class >> localClassCellKey)."
	^ aBuilder
		send: (aCellSelector , 'of:') asSymbol
		to: aBuilder selfNode
		with: {
			aBuilder obj: (aCellSelector == #'___classCellForSuper___:'
				ifTrue: [CallAst ___localDunderClassCellKey___]
				ifFalse: ['___cell_' , CallAst classBeingCompiled asString , '___']) asSymbol.
			aBuilder definingClassNode }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRDirOfScopeOn___: aBuilder [
	"``((Python @env0:at: #builtins) @env0:___instance___) @env1:___dirOfNamespace___: (<ns>)''
	-- the IR twin of printSmalltalkOn:'s step 0b' rewrite of a bare dir().
	Python defines dir() with no argument as the names in the current scope,
	so the text routes it through the SAME machinery locals() uses rather than
	inventing a second way to find the scope; this does likewise, which is why
	it is a thin wrapper over ___emitIRScopeNamespaceOn___: and not a shape of
	its own.  The one-argument form dir(x) is an ordinary builtins call and
	never reaches here.

	Stamp last: the namespace emit re-stamps the builder for its own sends, so
	atNode: has to come after it and before the send it labels."

	| ns |
	ns := self ___emitIRScopeNamespaceOn___: aBuilder.
	aBuilder atNode: self.
	^ aBuilder
		send: #'___dirOfNamespace___:'
		to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { ns }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRGeneralCallOn___: aBuilder [
	"``(callee) @env1:value: { args } value: kw'' -- the text's fallback for an
	attribute call no fast path claims (``((obj) ___pyAttrLoad___: #m)'' is the
	callee there) and for any other callee: a local holding a function, a call
	result, a subscript.  Python semantics is load THEN call; value:value:
	routes BoundMethods, classes and callable attributes through one protocol."

	| callee argsArray kw |
	callee := function ___emitIRValueOn___: aBuilder.
	"printArgumentsArrayOn:: the brace literal, or the splat concatenation."
	argsArray := self ___emitIRArgumentsArrayOn___: aBuilder.
	kw := self ___emitIRKeywordsOn___: aBuilder.
	aBuilder atNode: self.
	^ aBuilder send: #'value:value:' to: callee
		with: { argsArray. kw } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRGlobalsOnlyViewReceiverOn___: aBuilder [
	"AbstractNode >> ___globalsOnlyViewReceiverExpr___ in IR: what globals() is a
	view of.  Code an exec() compiled has no module instance, and its globals are the
	mapping it was handed."

	| scope |
	(ModuleAst compilingDoitScope isNil or: [(scope := aBuilder doitGlobalsVar) isNil])
		ifTrue: [^ self ___emitIRModuleStoreReceiverOn___: aBuilder].
	^ aBuilder
		send: #'___doitGlobalsView___:'
		to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { scope } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRGlobalsViewOn___: aBuilder [
	"``(PyModuleDict @env0:on: <recv>)'' -- both sends env 0, and the receiver
	is the text's ___moduleStoreReceiverExpr___ choice: ``self'' in the module
	body and its top-level defs, where self IS the module instance; the module
	SINGLETON inside a class method, where self is the Python instance instead.
	The doit spelling is refused by the shape test, so
	___globalsViewReceiverExpr___ reduces to this pair.

	Its own method because bare dir() reaches the same view through
	___emitIRScopeNamespaceOn___: (cut 85)."

	| recv |
	recv := self ___emitIRModuleStoreReceiverOn___: aBuilder.
	aBuilder atNode: self.
	^ aBuilder
		send: #'on:'
		to: (aBuilder globalNamed: #PyModuleDict)
		with: { recv }
		env: 0

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRKeywordsOn___: aBuilder [
	"printKeywordsDictOn:'s value: nil with no keywords, else a PyDict built in
	source order -- ``((PyDict @env0:new) @env0:at: 'k' put: v; ...; yourself)''
	with Python-str (Smalltalk String) keys, exactly as the text.  (PyDict, an
	ordered dict, so **kwargs / dict(**kw) preserve keyword order.)  A dict that
	holds a ``**m'''s keys goes through ___asCallKeywords___, as the text's
	does."

	| specs afterSplat dict |
	keywords isEmpty ifTrue: [^ aBuilder nilLit].
	"A lone ``**m'' is the mapping itself, no wrapping dict (cut 56)."
	(keywords size = 1 and: [keywords first name isNil]) ifTrue: [
		"The text's mapping check, send for send (object >> ___pyKwargsSplat___)."
		^ self
			___emitIRCallKeywords___: (self ___emitIRKwargsSplat___: keywords first value on: aBuilder)
			on: aBuilder].
	"A keyword given twice is refused as the text refuses it -- see
	printKeywordsDictOn:."
	afterSplat := false.
	specs := keywords collect: [:k |
		k name isNil
			ifTrue: [
				"``**m'' among named keywords: the text's env-1
				``___pyMergeKeywords___:for:'' of the mapping, in source order."
				afterSplat := true.
				{ #'___pyMergeKeywords___:for:'.
					{ self ___emitIRKwargsSplat___: k value on: aBuilder. self ___emitIRCalleeOrNilOn___: aBuilder }. 1 }]
			ifFalse: [
				afterSplat
					ifTrue: [
						{ #'___pyKeyword___:put:for:'.
							{ aBuilder obj: k name asString. k value ___emitIRValueOn___: aBuilder.
								self ___emitIRCalleeOrNilOn___: aBuilder }. 1 }]
					ifFalse: [
						{ #'at:put:'. { aBuilder obj: k name asString. k value ___emitIRValueOn___: aBuilder }. 0 }]]].
	specs := specs asOrderedCollection.
	specs add: { #yourself. { }. 0 }.
	aBuilder atNode: self.
	dict := aBuilder
		cascade: (aBuilder send: #new to: (aBuilder globalNamed: #PyDict) with: { } env: 0)
		specs: specs.
	afterSplat ifFalse: [^ dict].
	^ self ___emitIRCallKeywords___: dict on: aBuilder

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRKwargsSplat___: anExpr on: aBuilder [
	"printKwargsSplatCheckOn:'s check, send for send: a NAME callee is handed
	over (___irEligibleValueLocals___: has already required that it be one the
	IR can load)."

	(function isKindOf: NameAst) ifFalse: [
		^ aBuilder send: #'___pyKwargsSplat___'
			to: (anExpr ___emitIRValueOn___: aBuilder) with: { } env: 1].
	^ aBuilder send: #'___pyKwargsSplatFor___:'
		to: (anExpr ___emitIRValueOn___: aBuilder)
		with: { function ___emitIRValueOn___: aBuilder } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRLambdaLocalsSnapshotOn___: aBuilder lambda: aLambda [
	"printLambdaLocalsSnapshotOn:lambda:, through IR: the same names in the same
	order, each read as a name read at this call."

	| pairs |
	pairs := (aLambda ___snapshotLocalNamesAt___: self) collect: [:each |
		aBuilder arrayOf: {
			aBuilder obj: (NameAst ___writtenSpellingOf___: each).
			(aLambda ___bindsByWalrusOnly___: each)
				ifTrue: [aBuilder localVar: each]
				ifFalse: [self ___emitIRFreeVariableRead___: each parent: self on: aBuilder] }].
	aBuilder atNode: self.
	^ aBuilder
		send: #'___buildLocals___:'
		to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { aBuilder arrayOf: pairs asArray }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRLocalsSnapshotOn___: aBuilder [
	"``(builtins instance) ___buildLocals___: { {'name'. <read>}. ... }'' -- the
	IR twin of printFunctionLocalsSnapshotOn:, in the same ORDER, which is
	load-bearing: free variables first, then the function's own names sorted,
	then comprehension targets last so they shadow a same-named local.
	___buildLocals___: drops the entries whose value is still nil, which is how
	a not-yet-bound name stays out of the dict.

	Each name resolves as the text resolves it: a self/cls parameter is
	Smalltalk ``self'', a reserved name (a parameter or a body local) is its
	transport temp, anything else is the plain local.  Each is keyed by the
	name the program writes, ``_'' and not ``___unused___'' (#3087).

	A name with no registered leaf RAISES out of ``localVar:'', which the seam
	turns into a fallback to the whole method's text.  That is the wanted
	behaviour and not a bug to guard: the text would emit the bare identifier
	and rely on it being a temp of the generated method, and if this builder
	has no leaf for it the two paths would disagree about what the dict holds.
	Better to fall back than to answer a different dict."

	| fn names pairs scope |
	"A lambda's own frame (#2326), not the def it is written in."
	scope := self ___frameScope___.
	(scope isKindOf: LambdaAst) ifTrue: [
		^ self ___emitIRLambdaLocalsSnapshotOn___: aBuilder lambda: scope].
	"A comprehension in a CLASS body: its own targets, as printBareEvalExecOn:
	writes them there (___printCompTargetLocalsOn___:names:), never the def
	the class is written in.  At MODULE scope (P4.3c), where there is no
	function to snapshot, the same: printBareEvalExecOn:'s ``fn isNil'' arm."
	((scope isKindOf: ClassDefAst) or: [CallAst functionBeingCompiled isNil]) ifTrue: [
		pairs := self ___enclosingComprehensionTargetNames___ collect: [:each |
			aBuilder arrayOf: {
				aBuilder obj: (NameAst ___writtenSpellingOf___: each).
				aBuilder localVar: each asSymbol }].
		aBuilder atNode: self.
		^ aBuilder
			send: #'___buildLocals___:'
			to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
			with: { aBuilder arrayOf: pairs asArray }
			env: 1].
	fn := CallAst functionBeingCompiled.
	names := CallAst ___snapshotOrderOf___: fn body variables.
	pairs := OrderedCollection new.
	(CallAst ___freeVariableNamesFor___: fn) do: [:each |
		pairs add: (aBuilder arrayOf: {
			aBuilder obj: (NameAst ___writtenSpellingOf___: each).
			self ___emitIRFreeVariableRead___: each asSymbol parent: fn body on: aBuilder })].
	names do: [:each |
		"A reserved name's leaf is registered under the PYTHON name and only
		NAMED ``___self___'' (tempNamed:leafName:), a parameter and a body local
		alike, so it is asked for by the Python name, as any other local is.  The
		text prints the transport identifier instead.  A reserved body local used
		to be left out (#3143)."
		pairs add: (aBuilder arrayOf: {
			aBuilder obj: (NameAst ___writtenSpellingOf___: each).
			(CallAst isSelfReference: each)
				ifTrue: [aBuilder selfNode]
				ifFalse: [aBuilder localVar: each asSymbol] })].
	self ___enclosingComprehensionTargetNames___ do: [:each |
		pairs add: (aBuilder arrayOf: {
			aBuilder obj: (NameAst ___writtenSpellingOf___: each).
			aBuilder localVar: each asSymbol })].
	aBuilder atNode: self.
	^ aBuilder
		send: #'___buildLocals___:'
		to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { aBuilder arrayOf: pairs }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRLocalsViewReceiverOn___: aBuilder [
	"AbstractNode >> ___localsViewReceiverExpr___ in IR: what locals() in a
	comprehension at the top level lays the comprehension's targets over."

	ModuleAst compilingDoitScope isNil
		ifTrue: [^ self ___emitIRModuleStoreReceiverOn___: aBuilder].
	ModuleAst compilingDoitNames notNil ifTrue: [^ aBuilder doitNamesVar].
	^ aBuilder doitGlobalsVar ifNil: [self ___emitIRModuleStoreReceiverOn___: aBuilder]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRModuleInstanceOn___: aBuilder [
	"The module singleton as an IR node -- ``self'' in the module body and its
	top-level defs, ``<ModuleClass> @env0:___instance___'' inside a user class
	method where self is the Python instance.  The IR twin of
	___moduleStoreReceiverExpr___, and wrong in the SILENT direction if confused:
	``dynamicInstVarAt:'' on a Python instance answers nil rather than raising, so
	a probe built on the wrong receiver never fires and never complains."

	self class classBeingCompiled isNil ifTrue: [^ aBuilder selfNode].
	^ CallAst ___irModuleInstanceNodeOn___: aBuilder

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRModuleSelfSendOn___: aBuilder varargs: isVarargs [
	"printModuleSelfSendOn: / printModuleSelfSendVarargsOn::

	  ([:___f___ | (___f___ == nil
	        or: [___f___ @env0:___isHandleOf___: #name in: self])
	      ifTrue: [self name: arg1 _: arg2]      -- or, varargs: self _name: {args} kw: kw
	      ifFalse: [___f___ @env1:___pyCallValue___: { args } kw: kw]]
	      value: (self @env0:dynamicInstVarAt: #name))

	The probe reads the module's dynamic-instVar storage: absent (nil) -> fast
	self-send to the def's compiled method; the def's own handle, which a read
	of the name as a value leaves there -> the same; anything else -> the name
	was rebound at runtime, call whatever it holds via ___pyCallValue___:kw:.
	Without the second test, one ``g = f'' made every later call of f cost 8
	times as much and take 6 times the stack (#3933).  As in the text,
	the argument expressions appear ONCE PER BRANCH (only one branch runs, so
	each is still evaluated at most once); the two branches get separate node
	trees since IR nodes cannot be shared.  #== and #value: are REAL env-0 sends
	(kernel Object>>== is identity, ExecBlock>>value: the block invoke) --
	GsComSelectorLeaf newSelector:env:, which would inline their special
	opcodes, needs a SystemUser-only lazily-initialized table (SecurityError
	per-user), and a real env-0 dispatch is semantically identical, just not
	inlined."

	| sel fLeaf instance receiver probeVal cond |
	sel := isVarargs
		ifTrue: [self moduleSelfSendVarargsSelector]
		ifFalse: [self moduleSelfSendSelector].
	"THE PROBE GOES IN A TEMP, NOT A BLOCK PARAMETER.  The text writes
	 ``[:___f___ | ...] value: probe'' and GemStone's SOURCE compiler inlines a
	 literal-block ``value:'' to no activation at all.  The IR generator cannot:
	 it builds a real ExecBlock, so the send costs TWO REAL FRAMES
	 (``ExecBlock>>value:'' and ``ExecBlock>>valueWithArguments:'') on every
	 module-function call.  Measured on a self-recursive def: 8 Smalltalk frames
	 per Python call against the text path's 6, which is a third of the
	 recursion depth given away at the hottest emit in the language.
	 ``ifValue:then:else:'' is already inlined (COMPAR_IF_TRUE_IF_FALSE), so a
	 temp plus that conditional is the same shape at no frame cost."
	fLeaf := aBuilder tempNamed: self ___irProbeTempSymbol___.
	"EVERY BRANCH STAMPS IMMEDIATELY BEFORE ITS SEND, and the arguments are
	 built into temps first rather than inline in the argument list.  A stamp
	 set before the arguments are emitted does not survive them: each argument's
	 own emit stamps the builder, so the call inherited the LAST argument's
	 position -- ``_boom(lambda: 1 + 1)'' reported the lambda's span for the
	 frame that was calling _boom.  The stamp has to be the last thing before
	 the send it labels."
	"In a METHOD the module instance is looked up (#3551), so it is held in a
	 temp of the probe's kind for the send that follows."
	instance := self ___emitIRModuleInstanceOn___: aBuilder.
	receiver := [aBuilder selfNode].
	self class classBeingCompiled isNil ifFalse: [
		| mLeaf |
		mLeaf := aBuilder tempNamed: self ___irProbeInstanceTempSymbol___.
		instance := aBuilder assign: mLeaf from: instance.
		receiver := [aBuilder var: mLeaf]].
	probeVal := aBuilder
		send: #'dynamicInstVarAt:'
		to: instance
		with: { aBuilder obj: function id asSymbol } env: 0.
	"The assignment is the comparison's receiver, not a statement of its own:
	 a statement runs before the whole expression the call stands in, so in
	 ``f(rebinds_f()), f(3)'' the second call probed before the first ran."
	cond := aBuilder
		send: #==
		to: (aBuilder assign: fLeaf from: probeVal)
		with: { aBuilder nilLit } env: 0.
	cond := aBuilder
		ifValue: cond
		then: [aBuilder add: aBuilder trueLit]
		else: [aBuilder add: (aBuilder
			send: #'___isHandleOf___:in:'
			to: (aBuilder var: fLeaf)
			with: { aBuilder obj: function id asSymbol. receiver value } env: 0)].
	^ aBuilder
			ifValue: cond
			then: [
				isVarargs
					ifTrue: [| a k |
						a := self ___emitIRArgumentsArrayOn___: aBuilder.
						k := self ___emitIRKeywordsOn___: aBuilder.
						aBuilder atNode: self.
						aBuilder add: (aBuilder
							send: sel to: receiver value with: { a. k } env: 1)]
					ifFalse: [| argVals |
						argVals := (arguments collect: [:a | a ___emitIRValueOn___: aBuilder]) asArray.
						aBuilder atNode: self.
						aBuilder add: (aBuilder
							send: sel to: receiver value with: argVals env: 1)]]
			else: [| a k |
				a := self ___emitIRArgumentsArrayOn___: aBuilder.
				k := self ___emitIRKeywordsOn___: aBuilder.
				aBuilder atNode: self.
				aBuilder add: (aBuilder
					send: #'___pyCallValue___:kw:'
					to: (aBuilder var: fLeaf)
					with: { a. k }
					env: 1)]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRModuleSlotProbeOn___: aBuilder name: aName then: aBlock [
	"printGlobalShadowProbeOn:name:then: -- the IR twin, around whatever IR aBlock
	answers for the unshadowed call:

	  ___bs<d>___ := <module> dynamicInstVarAt: #name.
	  ___bs<d>___ == nil
	      ifTrue:  [<aBlock's value>]
	      ifFalse: [___bs<d>___ ___pyCallValue___: { args } kw: kw]

	Shared by the builtin calls (___emitIRBuiltinShadowProbeOn___:varargs:name:)
	and the scope-reading rewrites (___emitIRScopeCallShape___:on:, #2374)."

	| bLeaf probeVal cond |
	bLeaf := aBuilder tempNamed: self ___irShadowProbeTempSymbol___.
	probeVal := self ___doitShadowProbeName___ isNil
		ifTrue: [aBuilder
			send: #'dynamicInstVarAt:'
			to: (self ___emitIRModuleInstanceOn___: aBuilder)
			with: { aBuilder obj: (NameAst ___bindingKeyFor___: aName) } env: 0]
		ifFalse: [ | shadows |
			shadows := [aBuilder var: (GsComVarLeaf new
				literalVariable: ModuleAst compilingDoitShadowsAssociation)].
			aBuilder
				ifValue: (aBuilder send: #== to: shadows value with: { aBuilder nilLit } env: 0)
				then: [aBuilder add: aBuilder nilLit]
				else: [aBuilder add: (aBuilder
					send: #'___globalNamed___:' to: shadows value
					with: { aBuilder obj: aName asSymbol } env: 0)]].
	"Not a statement of its own: see ___emitIRModuleSelfSendOn___:varargs:."
	cond := aBuilder
		send: #==
		to: (aBuilder assign: bLeaf from: probeVal)
		with: { aBuilder nilLit } env: 0.
	^ aBuilder
			ifValue: cond
			then: [aBuilder add: aBlock value]
			else: [| a k |
				a := self ___emitIRArgumentsArrayOn___: aBuilder.
				k := self ___emitIRKeywordsOn___: aBuilder.
				aBuilder atNode: self.
				aBuilder add: (aBuilder
					send: #'___pyCallValue___:kw:'
					to: (aBuilder var: bLeaf)
					with: { a. k }
					env: 1)]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRModuleStoreReceiverOn___: aBuilder [
	"AbstractNode >> ___moduleStoreReceiverExpr___ as an IR node: ``self'' in
	the module body and its top-level defs, where self IS the module instance,
	and ``<Module> @env0:___instance___'' inside a class method, where self is
	the Python instance instead.

	Its own method because two emits want the same receiver and only one of
	them wraps it: ___emitIRGlobalsViewOn___: puts a PyModuleDict around it,
	___emitIRBareEvalExecOn___: hands it to ___evalGlobalsFor___: raw."

	^ CallAst classBeingCompiled notNil
		ifTrue: [CallAst ___irModuleInstanceNodeOn___: aBuilder]
		ifFalse: [aBuilder selfNode]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRScopeCallShape___: aShape on: aBuilder [
	"A bare ``globals()'', ``locals()'' / ``vars()'' or ``dir()'', or a bare
	``eval(src)'' / ``exec(src)'', whose name is the builtin here
	(___scopeCallNameIsBound___ false): the rewrite aShape names, inside the
	probe of the module's slot when the name may be a module global at run time
	(___scopeCallProbeName___, #2374, #2408) -- the text's
	___printScopeCallProbedOn___:then: around the same rewrite."

	| probe emit |
	emit := [
		aShape == #localsSnapshot ifTrue: [self ___emitIRLocalsSnapshotOn___: aBuilder]
		ifFalse: [aShape == #globalsView ifTrue: [self ___emitIRGlobalsViewOn___: aBuilder]
		ifFalse: [aShape == #dirOfScope ifTrue: [self ___emitIRDirOfScopeOn___: aBuilder]
		ifFalse: [aShape == #moduleComprehensionLocals
			ifTrue: [self ___emitIRScopeNamespaceOn___: aBuilder]
		ifFalse: [aShape == #bareEvalExec ifTrue: [self ___emitIRBareEvalExecOn___: aBuilder]
		ifFalse: [aShape == #classBodyEvalExec
			ifTrue: [self ___classBodyEvalExecCall___ ___emitIRValueOn___: aBuilder]
			ifFalse: [self ___emitIRClassBodyLocalsOn___: aBuilder]]]]]]].
	probe := self ___scopeCallProbeName___.
	probe isNil ifTrue: [^ emit value].
	^ self ___emitIRModuleSlotProbeOn___: aBuilder name: probe then: emit

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRScopeNamespaceOn___: aBuilder [
	"The namespace printLocalsCallOn: would print HERE, as an IR node: the
	function's locals snapshot in function scope -- a lambda's own when the
	call is in one (#2326) -- the live module view at module scope.  Those are the only two of its five cases the IR path
	spells; the shape tests that reach this (#localsSnapshot, #globalsView,
	#dirOfScope) each exclude a class body and a MODULE-scope comprehension
	already, so this method needs no test for them -- it must not be called
	from a shape that admits one.  A comprehension inside a FUNCTION is the
	snapshot arm, which appends its targets."

	| scope |
	scope := self ___frameScope___.
	(scope isKindOf: LambdaAst) ifTrue: [^ self ___emitIRLocalsSnapshotOn___: aBuilder].
	"A class body (plan P3.7b): printLocalsCallOn:'s class-body case -- a
	comprehension's own targets, or the names the body has bound so far."
	(CallAst inClassBodyValueEmit == true and: [scope isKindOf: ClassDefAst]) ifTrue: [
		^ self ___enclosingComprehensionTargetNames___ isEmpty
			ifTrue: [self ___emitIRClassBodyLocalsOn___: aBuilder]
			ifFalse: [self ___emitIRLocalsSnapshotOn___: aBuilder]].
	CallAst functionBeingCompiled notNil ifTrue: [^ self ___emitIRLocalsSnapshotOn___: aBuilder].
	"A comprehension at module scope (P4.3c): printLocalsCallOn:'s module arm
	inside one -- ``___evalScopeFor___: <module> locals: <its targets>'', a
	copy of the globals with the targets laid over them."
	self ___enclosingComprehensionTargetNames___ isEmpty ifFalse: [
		| recv targets |
		recv := self ___emitIRLocalsViewReceiverOn___: aBuilder.
		targets := self ___emitIRLocalsSnapshotOn___: aBuilder.
		aBuilder atNode: self.
		^ aBuilder
			send: #'___evalScopeFor___:locals:'
			to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
			with: { recv. targets }
			env: 1].
	^ self ___emitIRGlobalsViewOn___: aBuilder

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRSuperExplicitOn___: aBuilder [
	"printSmalltalkOn:'s ``super(C, obj)'' inside a method of a module-scope
	class (cut 55): ``(Super @env1:checkedCls: <cls> obj: <obj>)''.  A first
	argument the MODULE binds (the class's own name, or any module-level class)
	reads through the module instance's class accessor, ``((<Mod>
	@env0:___instance___) @env1:C)'', because a bare class name is not
	reliably in scope inside that class's own method; a parameter holding a
	class, or a builtin type, is the argument's own value emit."

	| first cls obj |
	first := arguments at: 1.
	cls := ((CallAst classDefIsModuleScope == false)
		and: [first id asSymbol == CallAst classBeingCompiled asSymbol])
		ifTrue: [
			"A method-local class naming ITSELF: the cell, as the text writes it.
			 ___classCell___: and not the ForSuper variant -- the text uses
			 `Super checkedCls:' here, so the supercheck rides on the
			 CONSTRUCTOR rather than on the cell read, and reading through
			 ForSuper as well would apply it twice.

			 NAMING ITSELF is now part of the test.  This branch used to be
			 taken for ANY first argument inside a method-local class, so it
			 would have read the class's own cell where the source named
			 something else entirely -- which is what ___irSuperStaysOnText___
			 was keeping off the IR path (`CallAst:super-explicitNamesOtherClass').
			 The cell key ``___cell_<ClassName>___'' exists only under the
			 class's own name, so there is nothing to read for another; the two
			 branches below are what the text falls through to, and they are
			 correct here for the same reason they are correct there.

			 test_super's test_supercheck_fail is the shape: ``super(type_,
			 obj)'' where type_ is the method's own PARAMETER, so the first
			 argument is a plain local read and no cell is involved at all."
			aBuilder atNode: first.
			self ___emitIRDefiningClassReadOn___: aBuilder
				cellSelector: #'___classCell___:']
		ifFalse: [((first isModuleVariableName: first id asSymbol)
				and: [(first ___localBindingShadows___: first id asSymbol) not])
			ifTrue: [
				aBuilder atNode: first.
				aBuilder send: first id asSymbol to: (self ___irModuleInstanceOn___: aBuilder) with: { } env: 1]
			ifFalse: [first ___emitIRValueOn___: aBuilder]].
	obj := (arguments at: 2) ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	^ aBuilder send: #checkedCls:obj: to: (aBuilder globalNamed: #Super) with: { cls. obj } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRSuperProxyOn___: aBuilder [
	"``(Super @env1:cls: <classRead> obj: self)'' -- the zero-arg super proxy,
	factored out because the argument-0 guard needs it in one arm of a
	conditional and the unguarded case needs the identical node."

	| classRead objName |
	classRead := self ___emitIRDefiningClassReadOn___: aBuilder
		cellSelector: #'___classCellForSuper___:'.
	CallAst classCellRebindable ifTrue: [
		classRead := aBuilder
			send: #'___grailClassCellValueForSuper___' to: classRead with: { } env: 1].
	objName := self ___superObjTempName___.
	"A def built as a value binds its first parameter, read by its PYTHON name:
	the builder keys the leaf by it and only names it after the transport
	(``___self___'' for ``self''), so the Smalltalk spelling found no local
	(plan P3.5, a generic method inside its scope function)."
	^ aBuilder
		send: #cls:obj: to: (aBuilder globalNamed: #Super)
		with: { classRead.
			objName isNil
				ifTrue: [aBuilder selfNode]
				ifFalse: [aBuilder localVar:
					CallAst functionBeingCompiled ___receiverParamName___ asSymbol] } env: 1

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRSuperZeroOn___: aBuilder [
	"printSmalltalkOn:'s zero-argument ``super()'' inside a method of a
	module-scope class (cut 55), wrapped in the run-time shadow probe exactly as
	___printShadowableSuperOn___:arm: writes it:

	    ([:___sup___ | ___sup___ == nil
	            ifTrue: [(Super @env1:cls: <classRead> obj: self)]
	            ifFalse: [___sup___ @env1:value: { } value: nil]]
	        @env0:value: ((<Mod> @env0:___instance___) @env1:___grailShadowedSuper___))

	where <classRead> is ``((<Mod> @env0:___instance___) @env1:<ClassName>)'',
	wrapped in ``@env1:___grailClassCellValueForSuper___'' when the class's
	``__class__'' cell can be rebound (classCellRebindable, the compile-context
	flag ClassDefAst set before any method source was generated).

	The proxy is only ONE of four arms inside the probe, as it is in the text:
	a def with no positional parameter raises ``no arguments''; a def with NO
	ENCLOSING CLASS raises ``arg[0] deleted'' or ``__class__ cell not found''
	(the text's no-class arm, which ___irSuperShape___ admits since the
	`CallAst:super-noClass' refusal went); a def nested in a method tests its
	own argument 0 before building the proxy.

	The compile-time side effects of the text branch -- classNeedsClassCell:
	and ___recordClassCellMethod___, which ClassDefAst reads to inject
	__classcell__ and answer __closure__ -- are NOT repeated here: the text
	twin of every seam method is generated first (methodSources), so they have
	already fired under the same context by the time the deferred IR build
	runs.  A real one-argument block, as in the text, so the probe is evaluated
	once and in the order the enclosing expression evaluates its parts."

	| probeBlk probeVal |
	aBuilder atNode: self.
	probeBlk := aBuilder blockWithArg: #'___sup___' do: [:supLeaf |
		| cond |
		cond := aBuilder send: #== to: (aBuilder var: supLeaf) with: { aBuilder nilLit } env: 0.
		aBuilder
			if: cond
			then: [
				| guardName |
				"CPython'S PRECONDITION 1, and it is a COMPILE-TIME fact: the
				enclosing def declares no positional parameter, so there is no
				argument 0 to take the receiver from and no run-time state that
				could make ``def f(): super()'' work.  The text emits
				``Super @env1:___noArguments___'' unconditionally here; this arm
				is its twin, and it has to come FIRST because the proxy below
				would otherwise answer a working super where CPython raises --
				which is precisely what FunctionDefAst's `method:noSelfSuper'
				refusal was standing in for, and what
				SuperPreconditionErrorsTestCase caught the last time it was
				widened.

				Inside the shadow probe, not around it: a replacement ``super''
				is entitled to take the call even where the builtin would have
				refused it, which is the rule ___printShadowableSuperOn___:arm:
				records for all four emits."
				"No def at all is the same fact: a zero-argument super() directly
				in a CLASS BODY, which a module-level class's IR helper builds
				(P4.4b) -- CPython's RuntimeError, where the proxy below read
				the class by name before it was bound and raised TypeError
				(#2375)."
				"And a class body's frame is the same fact wherever the class
				sits: a method-local class's body is no frame of the def that
				encloses it, whose receiver the proxy would have bound."
				(CallAst functionBeingCompiled isNil
					or: [(self ___frameScope___ isKindOf: ClassDefAst)
					or: [CallAst functionBeingCompiled ___receiverParamName___ isNil]])
					ifTrue: [
						aBuilder add: (aBuilder
							send: #'___noArguments___' to: (aBuilder globalNamed: #Super)
							with: { } env: 1)]
					ifFalse: [
				CallAst classBeingCompiled isNil
					ifTrue: [
						"PRECONDITIONS 2 AND 3 WITH NO CLASS AT ALL -- ``def h(x):
						 super()'' at module scope, or in a def nested in one.  The
						 text's second precondition arm, send for send:

						     (<arg0> == nil
						         ifTrue: [Super @env1:___argZeroDeleted___]
						         ifFalse: [Super @env1:___noClassCell___])

						 There is no proxy to build: nothing in scope is a class, so
						 the call can only raise, and WHICH message is the run-time
						 question -- a ``del'' of the first parameter (DeleteAst's
						 ``x := nil'') outranks the missing cell, as in CPython.
						 The test reads argument 0 by its PYTHON name, not by
						 ___superArgZeroGuardName___'s Smalltalk spelling: the
						 builder registers a parameter's leaf under the Python name
						 and only NAMES the leaf after its transport
						 (``___self___'' for a parameter called self), so asking
						 for the transport spelling raised ``no local named
						 #___self___'' on ``def f(self): super()'' -- the trap
						 ___emitIRLocalsSnapshotOn___: records for reserved names.
						 ___receiverParamName___ is not nil here: that case is the
						 arm above."
						aBuilder
							if: (aBuilder
								send: #== to: (aBuilder localVar:
									CallAst functionBeingCompiled ___receiverParamName___ asSymbol)
								with: { aBuilder nilLit } env: 0)
							then: [aBuilder add: (aBuilder
								send: #'___argZeroDeleted___' to: (aBuilder globalNamed: #Super)
								with: { } env: 1)]
							else: [aBuilder add: (aBuilder
								send: #'___noClassCell___' to: (aBuilder globalNamed: #Super)
								with: { } env: 1)]]
					ifFalse: [
				"CPython's precondition 2: a ``del'' of the enclosing def's first
				 parameter makes super() raise rather than bind.  Only a def
				 NESTED in a method can be in that state -- a method's own first
				 parameter is the Smalltalk receiver, which no del can nil, and
				 ___superArgZeroGuardName___ answers nil there so no test is
				 emitted.  Note the test reads the INNER def's temp while the
				 proxy binds the OUTER receiver (``obj: self''), which looks
				 inconsistent and is what CPython does: it reports the deletion
				 from the innermost frame even though the method around it has a
				 perfectly good receiver."
				guardName := self ___superArgZeroGuardName___.
				guardName isNil
					ifTrue: [aBuilder add: (self ___emitIRSuperProxyOn___: aBuilder)]
					ifFalse: [
						"The test reads argument 0 by its PYTHON name, as the no-class
						arm above does: the builder registers the leaf under it and
						only NAMES the leaf after the transport, so the transport
						spelling raised ``no local named #___self___'' for a def whose
						first parameter is ``self'' -- a generic method's def inside
						its PEP 695 scope function in a class body (plan P3.5)."
						aBuilder
							if: (aBuilder
								send: #== to: (aBuilder localVar:
									CallAst functionBeingCompiled ___receiverParamName___ asSymbol)
								with: { aBuilder nilLit } env: 0)
							then: [aBuilder add: (aBuilder
								send: #'___argZeroDeleted___' to: (aBuilder globalNamed: #Super)
								with: { } env: 1)]
							else: [aBuilder add: (self ___emitIRSuperProxyOn___: aBuilder)]]]]]
			else: [
				aBuilder add: (aBuilder
					send: #value:value: to: (aBuilder var: supLeaf)
					with: { aBuilder arrayOf: #(). aBuilder nilLit } env: 1)]].
	probeVal := aBuilder
		send: self ___superProbeSelector___
		to: (self ___irModuleInstanceOn___: aBuilder) with: { } env: 1.
	^ aBuilder send: #value: to: probeBlk with: { probeVal } env: 0

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___emitIRValueOn___: aBuilder [
	"Dispatch on ___irCallShape___ (see there for the nine text shapes)."

	| shape argVals |
	shape := self ___irCallShape___.
	shape isNil ifTrue: [
		Error signal: 'IR codegen: call shape not emittable (' , self printString , ')'].
	shape == #classSelfSend ifTrue: [
		"``self.m(a, b)'' for a sibling def inside a method: the text's direct
		self-send ``(self m: a _: b)''.  With no argument it asks first whether a
		subclass's property has the name (printClassSelfSendOn:selector:)."
		argVals := arguments collect: [:a | a ___emitIRValueOn___: aBuilder].
		aBuilder atNode: self.
		self ___directCallMayReadProperty___ ifTrue: [
			| name |
			name := self classSelfSendSelector.
			^ aBuilder
				ifValue: (aBuilder
					send: #'___respondsTo___:' to: aBuilder selfNode
					with: { aBuilder obj: (name , ':') asSymbol } env: 1)
				then: [
					aBuilder atNode: self.
					aBuilder add: (aBuilder
						send: #'___directCallPaired___:' to: aBuilder selfNode
						with: { aBuilder obj: name } env: 1)]
				else: [
					aBuilder atNode: self.
					aBuilder add: (aBuilder send: name to: aBuilder selfNode with: #() env: 1)]].
		^ aBuilder send: self classSelfSendSelector to: aBuilder selfNode with: argVals env: 1].
	shape == #classSelfSendVarargs ifTrue: [
		"printClassSelfSendVarargsOn:selector: -- ``(self _m: { args } kw: kw)'':
		the varargs selector sent to the receiver with the positional Array and
		the keyword dict (nil when there are none), as the module twin's
		then-branch emits them."
		| argsArray kw |
		argsArray := self ___emitIRArgumentsArrayOn___: aBuilder.
		kw := self ___emitIRKeywordsOn___: aBuilder.
		aBuilder atNode: self.
		^ aBuilder send: self classSelfSendVarargsSelector to: aBuilder selfNode
			with: { argsArray. kw } env: 1].
	shape == #moduleSelfSend ifTrue: [^ self ___emitIRModuleSelfSendOn___: aBuilder varargs: false].
	shape == #moduleSelfSendVarargs ifTrue: [^ self ___emitIRModuleSelfSendOn___: aBuilder varargs: true].
	(#(#localsSnapshot #globalsView #dirOfScope #moduleComprehensionLocals #classBodyLocals
		#bareEvalExec #classBodyEvalExec)
		includes: shape) ifTrue: [^ self ___emitIRScopeCallShape___: shape on: aBuilder].
	shape == #superZero ifTrue: [^ self ___emitIRSuperZeroOn___: aBuilder].
	shape == #arityMismatch ifTrue: [^ self ___emitIRArityMismatchOn___: aBuilder].
	shape == #superExplicit ifTrue: [^ self ___emitIRSuperExplicitOn___: aBuilder].
	shape == #builtinFixed ifTrue: [
		| builtinsInst shadow |
		"The runtime-globals probe, when this call is inside a user module --
		see printGlobalShadowProbeOn:name:then: and its IR twin below.  Without
		this arm the IR would emit the bare send and GRAIL_IR_CODEGEN=1 would
		reintroduce test_globals_shadow_builtins' defect while the text path had
		it fixed."
		shadow := self ___moduleGlobalShadowName___.
		shadow notNil ifTrue: [
			^ self ___emitIRBuiltinShadowProbeOn___: aBuilder varargs: false name: shadow].
		argVals := arguments collect: [:a | a ___emitIRValueOn___: aBuilder].
		aBuilder atNode: self.
		builtinsInst := self
			___emitIRBuiltinReceiver___: [self ___emitIRBuiltinsInstanceOn___: aBuilder]
			on: aBuilder.
		^ aBuilder send: self bareCallFastPathSelector to: builtinsInst with: argVals env: 1].
	shape == #builtinVarargs ifTrue: [
		| builtinsInst argsArray kw shadow |
		"printBareCallVarargsOn: prints the arguments through
		printArgumentsArrayOn:, so a ``*x'' splat rides this shape too."
		shadow := self ___moduleGlobalShadowName___.
		shadow notNil ifTrue: [
			^ self ___emitIRBuiltinShadowProbeOn___: aBuilder varargs: true name: shadow].
		argsArray := self ___emitIRArgumentsArrayOn___: aBuilder.
		kw := self ___emitIRKeywordsOn___: aBuilder.
		aBuilder atNode: self.
		builtinsInst := self
			___emitIRBuiltinReceiver___: [self ___emitIRBuiltinsInstanceOn___: aBuilder]
			on: aBuilder.
		^ aBuilder send: self bareCallVarargsSelector to: builtinsInst
			with: { argsArray. kw } env: 1].
	shape == #classNew ifTrue: [
		"(Cls @env1:__new__: a _: b) -- the receiver is the bare class name, the
		compile-time symbol-list binding the text resolves it to."
		argVals := arguments collect: [:a | a ___emitIRValueOn___: aBuilder].
		aBuilder atNode: self.
		^ aBuilder
			send: (self ___irFixedAritySelector___: self bareCallClassNewSelector)
			to: (self
				___emitIRBuiltinReceiver___: [aBuilder globalNamed: function id asSymbol]
				on: aBuilder)
			with: argVals env: 1].
	shape == #attrFixed ifTrue: [
		| recv |
		recv := function value ___emitIRValueOn___: aBuilder.
		argVals := arguments collect: [:a | a ___emitIRValueOn___: aBuilder].
		aBuilder atNode: self.
		^ aBuilder
			send: (self ___irFixedAritySelector___: self attributeCallFastPathSelector)
			to: recv with: argVals env: 1].
	shape == #attrVarargs ifTrue: [
		| recv argsArray kw |
		recv := function value ___emitIRValueOn___: aBuilder.
		argsArray := self ___emitIRArgumentsArrayOn___: aBuilder.
		kw := self ___emitIRKeywordsOn___: aBuilder.
		aBuilder atNode: self.
		^ aBuilder send: self attributeCallVarargsSelector to: recv
			with: { argsArray. kw } env: 1].
	shape == #attrDirect ifTrue: [
		"printDirectAttributeCallOn:selector: -- ``((recv) foo: a _: b)'' for a
		receiver nothing could resolve at compile time (GRAIL_DIRECT_CALLS)."
		| recv |
		recv := function value ___emitIRValueOn___: aBuilder.
		argVals := arguments collect: [:a | a ___emitIRValueOn___: aBuilder].
		aBuilder atNode: self.
		self ___directCallMayReadProperty___ ifTrue: [
			| name |
			name := self ___directCallSelector___.
			^ aBuilder
				ifValue: (aBuilder
					send: #'___respondsTo___:' to: recv
					with: { aBuilder obj: (name , ':') asSymbol } env: 1)
				then: [ | again |
					again := function value ___emitIRValueOn___: aBuilder.
					"Reading self again labels the builder with it, and a
					traceback pointed at ``self'' rather than the call
					(test_with testExceptionLocation)."
					aBuilder atNode: self.
					aBuilder add: (aBuilder
						send: #'___directCallPaired___:' to: again
						with: { aBuilder obj: name } env: 1)]
				else: [ | again |
					again := function value ___emitIRValueOn___: aBuilder.
					aBuilder atNode: self.
					aBuilder add: (aBuilder send: name to: again with: #() env: 1)]].
		^ aBuilder send: self ___directCallSelector___ to: recv with: argVals env: 1].
	shape == #classBodySiblingCall ifTrue: [^ self ___emitIRClassBodySiblingCallOn___: aBuilder].
	shape == #classBodyLambdaSuper ifTrue: [^ self ___emitIRClassBodyLambdaSuperOn___: aBuilder].
	"#attrLegacy and #general: load THEN call through the unified protocol --
	the loaded value might be a BoundMethod, a class, or any callable."
	^ self ___emitIRGeneralCallOn___: aBuilder

]

{ #category : 'Grail-other' }
CallAst >> ___emitSmalltalkOn___: aStream [
	"Call dispatch — see docs/Rewrite_Dispatch_Model.md.

	Six forms, in priority order:

	  1. Bare-name fixed-arity fast path. If `builtins` has a method
	     whose selector and arity match the call (e.g. `abs:` for
	     `abs(x)`, `pow:_:` for `pow(x, y)`), emit a direct keyword send:
	         ((builtins instance) name: arg1 _: arg2 _: arg3)

	  2. Bare-name varargs fast path. If `builtins` has a varargs method
	     matching the name (e.g. `_print:kw:`), emit a direct varargs send:
	         ((builtins instance) _name: { arg1. arg2. } kw: kwargDict)

	  3. Bare-name known-builtin arity error. If neither bare-name fast
	     path matched but the name IS a known builtin (some env-1
	     selector matches the base name), emit a TypeError raise
	     directly. Catches calls like `abs(1, 2)` and produces a clean
	     Python TypeError instead of a GemStone `undefined symbol`
	     compile error from the legacy fallback.

	  4. Attribute-call fast path. For attribute calls like
	     `module.method(args)` where the receiver is a statically known
	     module, emit a direct keyword send to the receiver:
	         ((module) method: arg1 _: arg2)
	     The discriminator is per-receiver introspection: the module
	     class implements the keyword-form selector (`method:`,
	     `method:_:`, etc.). See `attributeCallFastPathSelector`.

	  5. Class-call fast path. If the bare name resolves (via the Python
	     dictionary) to a GemStone class with a matching env-1 `__new__`
	     selector for the call's arity, emit a direct send:
	         (cls @env1:__new__: arg1 _: arg2 _: ...)
	     Used for `bool(x)`, `int(x)`, `str(x)`, `object()`, etc. — names
	     that map (via install.gs Step 3) to GemStone classes such as
	     Boolean, Integer, Unicode7. A class-call arity mismatch on a
	     known class emits a TypeError raise (analogous to form 3).

	  6. Legacy fallback. Otherwise emit the historical block-call form:
	         <func> value: { <args> } value: <kw>
	     Used for unconverted attribute calls (`math.cos(0)`,
	     `html.escape(s)` before conversion) and for first-class function
	     calls through a local (`f = foo; f(x)`).

	Bare-name forms (1, 2, 3) also require:
	  * `function` is a `NameAst` (bare name, not `obj.method`).
	  * The name is not shadowed by any enclosing-scope local.

	The attribute-call form (4) requires:
	  * `function` is an `AttributeAst` whose `value` is a `NameAst`.
	  * The receiver name resolves to a `module` subclass in the Python
	    dictionary at compile time.
	  * The receiver class implements the candidate keyword-form selector
	    for the attribute name and arity.
	  * No keyword arguments at the call site (kwargs calls use the
	    varargs form instead)."

	| fastSelector knownBuiltinName |
	"0 / 0b / 0b'. A bare ``globals()'', ``locals()'' / ``vars()'' or ``dir()'':
	the compile-time rewrite of a call that reads the calling scope
	(___printScopeCallRewriteOn___:, where each of the three is described) --
	but only where the NAME is the builtin (#2374).  A name the program binds
	ahead of the module's globals -- a local, a closure, a comprehension
	target, a class-body binding -- makes this an ordinary call, which the
	forms below emit (___scopeCallNameIsBound___).  A module global comes and
	goes as the module runs, so the rewrite is wrapped in the probe of the
	module's slot every builtin call makes (___scopeCallProbeName___)."
	(self ___isScopeReadingCall___ and: [self ___scopeCallNameIsBound___ not]) ifTrue: [
		^ self ___printScopeCallProbedOn___: aStream
			then: [self ___printScopeCallRewriteOn___: aStream]].

	"0c. Bare `eval(expr)` / `exec(src)` INSIDE A FUNCTION with NO explicit
	globals/locals — compile-time rewrite that injects the enclosing
	function's locals as the evaluation namespace, so an expression can see
	enclosing locals (CPython evaluates in the caller's namespace).  Grail's
	_eval/_exec otherwise run in an EMPTY scope, so ``eval('val.split()[0]')''
	referencing the local ``val'' raised ``undefined symbol'' (test_bytes
	BytearrayPEP3137Test.test_returns_new_copy).  Only the bare-name
	single-positional shape is rewritten, in function scope or inside a
	comprehension: at module scope OUTSIDE a comprehension locals() IS globals()
	and the empty-scope form already resolves module names, and an explicit
	globals/locals argument, kwargs, or an aliased
	`eval` is left to the normal dispatch (same V1 limitation as
	globals()/locals()/super()).  Module globals are NOT injected -- reading a
	module global (vs a local) from a bare in-function eval is an accepted
	gap; injecting the live module view here is unsafe when eval runs outside
	a real module instance (the eval()/exec() harness passes a nil receiver)."
	"In a CLASS BODY the namespace is the class's (#2341): the bare call stands
	for ``eval(src, globals(), locals())'' there, and each of those has its
	class-body rewrite already (___classBodyEvalExecCall___)."
	"Both only where the NAME is the builtin (#2408): a binding named eval or
	exec ahead of the module's globals makes this an ordinary call of the
	binding, and a module global is probed at run time -- step 0's predicate
	and probe, ___scopeCallNameIsBound___ and ___scopeCallProbeName___."
	(self ___isBareEvalExecCall___ and: [self ___scopeCallNameIsBound___ not]) ifTrue: [
		self ___isClassBodyBareEvalExec___ ifTrue: [
			^ self ___printScopeCallProbedOn___: aStream
				then: [self ___classBodyEvalExecCall___ printSmalltalkOn: aStream]].
		((CallAst functionBeingCompiled notNil
			or: ["INSIDE A LAMBDA at module level, which has a frame of its own
			to inject (printLambdaLocalsSnapshotOn:lambda:)."
			self ___frameScope___ isKindOf: LambdaAst])
			or: ["INSIDE A COMPREHENSION AT MODULE SCOPE the rewrite is needed for
			the same reason: the comprehension's target is a block temp, so the
			empty-scope form cannot resolve it and ``[eval('x') for x in l]''
			raised NameError even though CPython evaluates it in the caller's
			namespace.  Guarded on there being a target to inject, so a
			module-scope bare eval OUTSIDE a comprehension keeps the empty-scope
			behaviour that already resolved module names."
			self ___enclosingComprehensionTargetNames___ notEmpty
			"AT THE TOP LEVEL OF A DOIT the caller's namespaces are the doit's own,
			which the source knows and the frame search at run time does not find
			(#3616)."
			or: [ModuleAst compilingDoitScope notNil]])
				ifTrue: [
					^ self ___printScopeCallProbedOn___: aStream
						then: [self printBareEvalExecOn: aStream]]].

	"A zero-argument ``super()'' in a LAMBDA written in a class body takes its
	two arguments off the lambda's frame: the class's own cell and the lambda's
	first parameter (#2342).  Ahead of the method rewrites below, which would
	bind the Smalltalk receiver instead."
	self ___classBodyLambdaOfSuper___ ifNotNil: [:lam |
		^ self printClassBodyLambdaSuperOn: aStream lambda: lam].

	"A zero-argument ``super()'' whose frame is a CLASS BODY -- ``class D: s =
	super()'' -- has no argument 0, so CPython raises ``super(): no
	arguments'' whatever surrounds the class (#2375).  The arms below ask the
	def being compiled instead, which is the ENCLOSING one for a method-local
	class, or none for a module-level class: they built a proxy over the
	enclosing method's receiver, or read the class by name before it was
	bound and raised TypeError.  Inside the shadow probe, as every arm is."
	((function isKindOf: NameAst)
		and: [function id = #'super'
		and: [arguments isEmpty
		and: [keywords isEmpty
		and: [self ___superCallIsShadowed___ not
		and: [self ___frameScope___ isKindOf: ClassDefAst]]]]])
		ifTrue: [
			self ___printShadowableSuperOn___: aStream arm: [
				aStream nextPutAll: 'Super @env1:___noArguments___'].
			^ self].

	"CPYTHON'S PRECONDITIONS, ahead of the rewrite that assumes they hold.
	``super()'' with no arguments does not guess -- it inspects the running
	frame and reports which of four things was missing, in a fixed order that
	puts BOTH argument checks before the class cell is consulted at all (see
	Super's ``Grail-Errors'' category, where the four messages live).

	Grail answered ``no arguments'' for all of them, which names the wrong
	precondition for three: ``def h(x): super()'' HAS an argument and lacks a
	class, and ``def f(x): del x; super()'' has neither an argument left nor a
	class -- CPython reports the deletion, because that check runs first.

	Precondition 1 is settled HERE, at compile time, because it is a compile-time
	fact: a def declaring no positional parameter can never satisfy super(), so
	no run-time state is worth emitting a test for.  ___receiverParamName___ is
	the same accessor ClassDefAst's signature table uses, and it already answers
	nil for the ``def f(*args)'' shape that CPython also rejects (co_argcount
	counts positionals only).

	Still routed through the shadow probe: ``super'' can be replaced on the
	module after its body compiled (test_shadowed_dynamic), and a replacement
	takes the call whatever the source's parameters look like."
	((function isKindOf: NameAst)
		and: [function id = #'super'
			and: [arguments isEmpty
				and: [keywords isEmpty
					and: [self ___superCallIsShadowed___ not
						and: [CallAst moduleClassBeingCompiled notNil
							and: [CallAst functionBeingCompiled notNil
								and: [CallAst functionBeingCompiled
									___receiverParamName___ == nil]]]]]]])
		ifTrue: [
			"CPython still closes such a def over the class cell -- a
			@staticmethod that calls super() lists ``__class__'' in its
			co_freevars, though the call raises (#3151) -- so the class
			injects the cell and records the method, as for any other."
			CallAst classBeingCompiled notNil ifTrue: [
				CallAst classNeedsClassCell: true.
				CallAst ___recordClassCellMethod___].
			self ___printShadowableSuperOn___: aStream arm: [
				aStream nextPutAll: 'Super @env1:___noArguments___'].
			^ self].

	"Preconditions 2 and 3, for a ``super()'' with NO enclosing class: the def
	has a positional parameter, so the answer turns on whether that parameter is
	still bound.

	The parameter test is exact rather than analogous.  CPython tests
	``localsplus[0] == NULL''; Grail's def copies each parameter into a temp
	(``x := _x'') and DeleteAst compiles ``del x'' to ``x := nil'', which is the
	very state NameAst's load guard tests to raise UnboundLocalError.  So
	``<param> == nil'' asks the same question.

	Only the no-class case gets the test.  In a METHOD the first parameter IS
	the Smalltalk receiver, which no ``del'' can nil, so the test would be dead
	code there; a def NESTED in a method does have a temp, but Grail binds such
	a super() to the outer receiver rather than to the inner def's parameter, so
	testing one and using the other would be worse than leaving it."
	((function isKindOf: NameAst)
		and: [function id = #'super'
			and: [arguments isEmpty
				and: [keywords isEmpty
					and: [self ___superCallIsShadowed___ not
						and: [CallAst moduleClassBeingCompiled notNil
							and: [CallAst functionBeingCompiled notNil
								and: [CallAst classBeingCompiled == nil]]]]]]])
		ifTrue: [
			self ___printShadowableSuperOn___: aStream arm: [
				aStream
					nextPutAll: '(';
					nextPutAll: self ___superArgZeroGuardName___;
					nextPutAll: ' == nil ifTrue: [Super @env1:___argZeroDeleted___] ';
					nextPutAll: 'ifFalse: [Super @env1:___noClassCell___])'].
			^ self].

	"Bare zero-arg ``super()`` inside a class method.  Rewrite to a
	Super proxy bound to (lexical class, first-arg-of-method).  The
	lexical class is reachable via the module instance's class-name
	instVar; the first arg is conventionally `self` or `cls`, both
	of which emit as Smalltalk `self` (see NameAst >> printSmalltalkOn:).
	Outside class-method context, fall through to the normal call
	dispatch (super will resolve to whatever the surrounding scope
	binds it to, typically NameError).

	Also stood down when the program BINDS the name ``super'' -- see
	___superNameIsShadowed___ -- because then this is not the builtin at all
	and the normal call dispatch is the whole of the right answer."
	((function isKindOf: NameAst)
		and: [function id = #'super'
			and: [arguments isEmpty
				and: [keywords isEmpty
					and: [self ___superCallIsShadowed___ not
						and: [CallAst classBeingCompiled notNil
							and: [CallAst moduleClassBeingCompiled notNil
								or: [ModuleAst compilingDoitScope notNil]]]]]]])
		ifTrue: [
			"A METHOD-LOCAL class (defined in a function body) is not a
			module attribute, so the module-instance-by-name lookup below
			returns nil and Super walks nil's superClass.  Resolve the
			defining class through the cell its class statement stored on
			it (localClassCellKey), read from the class the method was
			written in, so it resolves correctly even when the method runs
			on a subclass instance, and register the read so ClassDefAst
			emits the cell store (___localDunderClassCellRead___)."
			"A zero-arg ``super()'' needs ``__class__'', so CPython's compiler
			injects __classcell__ for it exactly as it does for the bare name.
			Flagged HERE and not in printDefiningClassOn:, which this path does
			not go through -- it emits the Super proxy itself.  The EXPLICIT
			``super(C, self)'' form below is deliberately not flagged: it names
			its class, so CPython creates no cell for it."
			CallAst classNeedsClassCell: true.
			"...and WHICH method, for __closure__.  Same reason this path sets
			the flag itself: it does not go through printDefiningClassOn:."
			CallAst ___recordClassCellMethod___.
			"The RUNTIME half of the shadow rule.  ___superNameIsShadowed___
			above reads the parser's record of the module BODY, so it cannot see
			a name set on the module AFTER that body was compiled --
			``mock.patch(f'{__name__}.super', MySuper)'', which is test_super's
			test_shadowed_dynamic.  Probe for it and call the replacement with
			the zero arguments the source wrote; fall back to the proxy, which
			is what every unpatched call in the corpus takes.

			Written as ``[:___sup___ | ...] @env0:value: <probe>'' so the probe
			is evaluated ONCE and the arms can both refer to it.  The arms use
			``== nil ifTrue:ifFalse:'' rather than ifNil:ifNotNil: because that
			is the form the generated env-1 code already relies on being
			compiler-inlined."
			self ___printShadowableSuperOn___: aStream arm: [
			| argZero |
			"``___classCellForSuper___'' rather than ``___classCell___'': CPython's
			zero-argument super() applies the ``supercheck'' and raises TypeError
			at CONSTRUCTION when the receiver is not an instance of the defining
			class.  That is the whole of test_super's test_cell_as_self, whose
			method body never touches the proxy, so nothing later could raise
			instead -- while a bare ``__class__'' read of the same cell applies no
			such rule and must keep answering the class.  Two behaviours, so the
			two reads go to different entry points and the check rides with the
			one that wants it, rather than being bolted onto the Super
			constructor here where it would fire for both.

			Deliberately NOT ``Super checkedCls:'', which would check EVERY
			zero-arg call.  Cost was never the objection (measured at ~1.4% of a
			~10.9 us call); correctness was.  Grail can hold two distinct class
			objects for one Python class across a metaclass dispatch, and an
			unconditional check rejected super() inside a metaclass __new__
			against its own class -- six InheritedMetaclassDispatchTestCase
			errors, none of which the CPython corpus reaches."
			"Precondition 2 again, for a def NESTED in a method.  CPython reads
			the INNERMOST frame, so ``def g(x): del x; super()'' written inside a
			method reports the deletion even though the method around it has a
			perfectly good receiver.  That is the shape test_super needs, since
			its whole test body is one method -- and it is why this test cannot
			live only on the no-class path, where the fixture first found it.

			___superArgZeroGuardName___ answers nil for a method's OWN parameter,
			which is the Smalltalk receiver and cannot be nil, so the test is
			emitted only where a ``del'' could actually have cleared something."
			argZero := self ___superArgZeroGuardName___.
			argZero == nil ifFalse: [
				aStream
					nextPutAll: '(';
					nextPutAll: argZero;
					nextPutAll: ' == nil ifTrue: [Super @env1:___argZeroDeleted___] ifFalse: ['].
			aStream nextPutAll: '(Super @env1:cls: '.
			CallAst ___printClassCellReadOn___: aStream
				selector: '___grailClassCellValueForSuper___'
				around: [
				"A class an exec'd source defines is no module's attribute either:
				a doit compiles with no module class at all, so this arm used to
				be skipped and every zero-argument super() in exec'd code reached
				the run-time ``super(): no arguments''.  pytest imports test
				modules and conftests through exec, so each test class and
				conftest class that called super() failed (pygments' 1,508
				collection errors).  The cell knows the class without a module."
				"In a def the class build emits INLINE, Smalltalk ``self'' is not
				 the instance, so the cell read found nothing; the build variable
				 holds the class (CallAst class >> ___printClassObjectOn___:
				 cellSelector: says why).  The supercheck rides on the cell read,
				 so it is not made there."
				CallAst ___emitsInlineInClassBuild___
					ifTrue: [aStream nextPutAll: CallAst ___classBeingCompiledVar___]
					ifFalse: [
				(CallAst classDefIsModuleScope == false
						or: [CallAst moduleClassBeingCompiled isNil])
					ifTrue: [
						"The class statement's own cell, as ``__class__'' reads
						 (CallAst class >> localClassCellKey)."
						CallAst ___localDunderClassCellRead___.
						CallAst ___printClassCellKey___: CallAst ___localDunderClassCellKey___
							selector: '___classCellForSuper___' on: aStream]
					ifFalse: [
						CallAst ___printClassCellKey___: CallAst moduleClassCellKey
							selector: '___classCellForSuper___' on: aStream]]].
			aStream nextPutAll: ' obj: ';
				nextPutAll: (self ___superObjTempName___ ifNil: ['self']);
				nextPutAll: ')'.
			argZero == nil ifFalse: [aStream nextPutAll: '])']].
			^self].

	"Explicit ``super(Cls, obj)`` inside a class method.  Mirror the
	zero-arg rewrite but take the class + bound object from the call's
	own arguments.  The class name resolves through the module
	instance's class accessor (the same path the zero-arg form uses) —
	a bare class-name reference isn't reliably bound inside the class's
	own compilation scope.  Only the common ``NameAst-class,
	positional-2'' form is rewritten; anything else falls through (and
	``super'' raises NameError as it did before)."
	"Referencing the NAME ``super'' inside a method is enough for CPython's
	symbol table to create the implicit ``__class__'' cell -- it does not wait
	to see the zero-argument form.  So the EXPLICIT ``super(C, self)'' gets a
	__classcell__ too, which was measured rather than assumed: the fixture
	predicted no cell here and CPython disagreed.  The method closes over that
	cell too, so it is recorded for its co_freevars and __closure__ (#3151)."
	((function isKindOf: NameAst)
		and: [function id = #'super'
			and: [CallAst classBeingCompiled notNil
				and: [CallAst classNeedsClassCell: true. true]]]) ifTrue: [
					CallAst ___recordClassCellMethod___].
	((function isKindOf: NameAst)
		and: [function id = #'super'
			and: [arguments size = 2
				and: [keywords isEmpty
					and: [self ___superCallIsShadowed___ not
						and: [((arguments at: 1) isKindOf: NameAst)
							and: [CallAst classBeingCompiled notNil
								and: [CallAst moduleClassBeingCompiled notNil]]]]]]])
		ifTrue: [
			"A METHOD-LOCAL class is not a module attribute, so the
			module-instance accessor below answers NIL for it -- and every
			Super consumer walks ``cls superClass'', which nil does not
			understand.  The zero-arg form already resolves this through the
			class's closure cell; the two-arg form did not, so
			``super(Sub, self)'' inside a function-local Sub raised an
			uncatchable env-0 MessageNotUnderstood that took down the whole
			module run (test_functools' test_cache_invalidation, plus
			test_enum and django's related_descriptors).
			Only when the named class IS the one being compiled: that is the
			shape the cell key ``___cell_<ClassName>___'' is stored under,
			and it covers every corpus occurrence (each names its own class).
			Naming a DIFFERENT method-local class keeps the old path."
			((CallAst classDefIsModuleScope == false)
				and: [(arguments at: 1) id asSymbol == CallAst classBeingCompiled asSymbol])
				ifTrue: [
					CallAst addCapturedClassName: CallAst classBeingCompiled.
					aStream
						nextPutAll: '(Super @env1:checkedCls: ';
						nextPutAll: (CallAst ___classCellReadOf___: CallAst classBeingCompiled);
						nextPutAll: ' obj: '.
					(arguments at: 2) printSmalltalkWithParenthesisOn: aStream.
					aStream nextPutAll: ')'.
					^self].
			"The module-instance accessor is only right when the first argument
			NAMES A MODULE-LEVEL CLASS.  It was applied to every NameAst, so
			any other kind of name silently became a module-attribute miss --
			nil -- and Super reported ``argument 1 must be a type, not
			NoneType''.  That is a diagnosis of the wrong thing entirely, and
			it hid two ordinary shapes:

			    def method(self, type_, obj):   super(type_, obj).method()
			    sp = super(float, 1.0)

			-- a PARAMETER holding a class (test_supercheck_fail, where the
			bogus message displaced the real one the test matches on) and a
			BUILTIN type (test_super_init_leaks).  Neither is a module
			attribute.

			Emit the argument's own codegen instead, which resolves a local, a
			parameter, a builtin or a module global correctly by construction.
			The accessor is kept only for a name the module really does bind,
			which is the case the comment above is about: inside a class's own
			compiled method a bare reference to that class is not reliably in
			scope.

			A name a LOCAL binds is that local, even when the module binds it too
			-- including when a ``global D'' in some other function is all that
			makes the module know the name, which is enough for
			isModuleVariableName: (test_descr's test_pickle_slots declares one,
			and test_classmethods' ``super(D, D)'' read the module's unbound D)."
			(((arguments at: 1) isModuleVariableName: (arguments at: 1) id asSymbol)
				and: [((arguments at: 1) ___localBindingShadows___: (arguments at: 1) id asSymbol) not])
				ifTrue: [
					aStream
						nextPutAll: '(Super @env1:checkedCls: ((';
						nextPutAll: CallAst ___moduleInstanceSource___;
						nextPutAll: ') @env1:';
						nextPutAll: (CallAst ___moduleClassReadSelector___: (arguments at: 1) id asString);
						nextPutAll: ') obj: ']
				ifFalse: [
					aStream nextPutAll: '(Super @env1:checkedCls: '.
					(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
					aStream nextPutAll: ' obj: '].
			(arguments at: 2) printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ')'.
			^self].

	fastSelector := self bareCallFastPathSelector.
	fastSelector ifNotNil: [
		^ self printBareCallFastPathOn: aStream selector: fastSelector
	].

	(self bareCallVarargsSelector) ifNotNil: [:varargsSel |
		^ self printBareCallVarargsOn: aStream selector: varargsSel
	].

	"Class-call fast path runs BEFORE the knownBuiltinName arity-
	mismatch check below.  Without this, ``str(b, encoding)'' — which
	matches a 2-arg ``__new__:_:'' on Unicode7's metaclass — would
	get caught by the ``builtins has str:'' arity check and emit a
	bogus TypeError instead of dispatching to the class constructor.
	Names that ARE valid class calls take precedence over their
	builtin-shorthand counterpart."
	(self bareCallClassNewSelector) ifNotNil: [:newSel |
		^ self printBareCallClassNewOn: aStream selector: newSel
	].

	"Both fast paths missed. If the name is a known builtin (some method
	on builtins matches the base name), the call has wrong arity or kwarg
	shape — emit a clean TypeError instead of falling through to the
	legacy form. Without this branch, calls like `abs(1, 2)` would
	produce a confusing `undefined symbol` compile error from the
	bare-name fallback (since `builtins` is no longer in the symbol list).

	BUT: if the name ALSO resolves to a class with a varargs ``_new:kw:''
	(or ``___new__:kw:'') entry, defer to the legacy ``value:value:''
	form so kwargs-bearing class calls reach the constructor.  Without
	this, ``property(fget, fset, doc=...)'' would trip the builtin arity
	error even though PropertyDescriptor has a varargs constructor."
	"NOT UNDER A ``__builtins__'' OVERRIDE.  This branch exists because the
	fast paths above failed to find a matching selector, and it concludes the
	CALL is malformed.  When the two gates above declined on purpose -- the
	doit's builtins were replaced, so no builtin may be bound at compile time
	-- that conclusion is wrong, and it turned ``exec(\'print(1)\', {'__builtins__': {}})''
	into a TypeError about print's arity where CPython raises NameError for
	print itself."
	knownBuiltinName := self ___builtinsAreOverridden___
		ifTrue: [nil]
		ifFalse: [self knownBuiltinName].
	knownBuiltinName ifNotNil: [
		"If the name ALSO resolves to a class with a varargs
		``_new:kw:'' / ``___new__:kw:'' constructor, skip the arity
		error and fall through to the legacy ``value:value:'' form so
		the class's varargs entry receives the call.  knownClassName
		returns nil in this case (it defers to the legacy form
		exactly when kwargs are present and a varargs entry exists);
		check the class lookup directly.

		A ``*args'' splat likewise defers to the generic form: the arity is
		unknown at compile time, so the fixed-arity mismatch check would raise a
		bogus TypeError (test_slice test_indices: ``range(*slice.indices(n))'')."
		((self ___hasVarargsClassConstructor___) or: [self hasStarredArgument]) ifFalse: [
			^ self printArityMismatchErrorOn: aStream forName: knownBuiltinName
		].
	].

	"Module self-send: `name(args)` → `(self name: args)` when
	compiling a user module and `name` is a top-level def in that module."
	(self moduleSelfSendSelector) ifNotNil: [:modSel |
		^ self printModuleSelfSendOn: aStream selector: modSel
	].
	(self moduleSelfSendVarargsSelector) ifNotNil: [:modVarSel |
		^ self printModuleSelfSendVarargsOn: aStream selector: modVarSel
	].

	"Class self-send: `self.method(args)` → `(self method: args)`
	when compiling a class method and `method` is a known class function."
	(self classSelfSendSelector) ifNotNil: [:clsSel |
		^ self printClassSelfSendOn: aStream selector: clsSel
	].
	(self classSelfSendVarargsSelector) ifNotNil: [:clsVarSel |
		^ self printClassSelfSendVarargsOn: aStream selector: clsVarSel
	].

	"Attribute-call fast path: `module.method(args)` →
	`(module) method: args` when the module class implements `method:`."
	(self attributeCallFastPathSelector) ifNotNil: [:attrSel |
		^ self printAttributeCallFastPathOn: aStream selector: attrSel
	].

	"Attribute-call varargs: `module.method(args, kw=val)` →
	`((module) _method: { args } kw: kwargDict)` when the module has
	a `_method:kw:` varargs method."
	(self attributeCallVarargsSelector) ifNotNil: [:varargsSel |
		^ self printAttributeCallVarargsOn: aStream selector: varargsSel
	].

	"Class-call fast path: `cls(args)` where `cls` is a bare name resolving
	to a GemStone class with a matching env-1 `__new__` selector. Emits
		(cls @env1:__new__: arg1 _: arg2 ...)
	Used for `bool(x)`, `int(x)`, `str(x)`, `object()`, etc. where the
	name maps (via install.gs Step 3) to a Smalltalk class such as
	Boolean, Integer, Unicode7, Object."
	(self bareCallClassNewSelector) ifNotNil: [:newSel |
		^ self printBareCallClassNewOn: aStream selector: newSel
	].

	"Attribute-call fallback: for any attribute call `obj.method(args)` where
	the receiver's class isn't a statically-resolvable module, emit a direct
	send instead of the legacy `(obj) method value: {args} value: kw`
	block-fetch form.

	No keyword args → fixed-arity `(obj) method: arg1 _: arg2` (matches the
	shape of class methods, which have only fixed-arity forms).
	Keyword args present → varargs `(obj) _method: { args } kw: kwargs`.

	Converted wrapper classes (`SrePattern`, `SreMatch`) and dynamically
	loaded C extension modules expose both shapes — fixed-arity for the hot
	no-kw path and `_method:kw:` for keyword argument call sites.

	If the receiver has no matching selector, MessageNotUnderstood is raised —
	the correct Python AttributeError analog for an unknown method.

	Exclusions, both falling through to the legacy form below:

	1. ``self.X(args)`` / ``cls.X(args)`` inside a class method where X
	   isn't a known instance method — routes through AttributeAst's
	   ``___pyAttrLoad___:`` emit so class-side attrs (e.g.
	   ``set_class: type = list``) reach the metaclass-side accessor.

	2. Any-arity attribute calls (``obj.X()`` / ``obj.X(a, b)``) —
	   Python semantics is *load then call*: ``X`` might resolve to
	   an instance method (the direct keyword send was correct), to
	   a class (the direct send fails — class doesn't have an
	   ``X:_:`` method, only the underlying ``__new__:`` family), or
	   to a callable value held in an attribute.  The legacy form
	   ``(obj.___pyAttrLoad___ #X) @env1:value: { args } value: kw``
	   routes all three through the unified call protocol — instance
	   methods return a BoundMethod that ``value:value:`` invokes;
	   classes go through ``Object class value:value:`` to
	   ``__new__``; non-callable values surface a clean DNU.

	The carve-out for ``self.method(args)`` inside a class method
	(case 1) still applies — that path goes through
	``classSelfSendSelector`` which emits a direct fast-path send,
	bypassing this fallback entirely.  All other attribute calls
	fall through to the legacy form below."

	"Class-call arity mismatch: bare name resolves to a class that has at
	least one env-1 `__new__` selector, but none match this call's arity
	or kwarg shape. Emit a clean Python TypeError instead of falling
	through to the broken `cls value: { args } value: kw` form, which
	signals MessageNotUnderstood on plain GemStone classes."
	"A ``*args'' splat has no compile-time arity, so this fixed-arity mismatch
	check must not fire -- defer to the generic ``value: {args} value: kw''
	form, whose printArgumentsArrayOn: splices the splat and reaches the
	class's __new__ with the real argument count (test_slice test_indices:
	``range(*slice.indices(n))'')."
	(self hasStarredArgument) ifFalse: [
		(self knownClassName) ifNotNil: [:knownCls |
			^ self printArityMismatchErrorOn: aStream forName: knownCls
		].
	].

	"AttributeAst's printSmalltalkOn emits ``(value) @env1:___pyAttrLoad___:
	#'attr'`` — a keyword message.  SubscriptAst emits
	``(value) __getitem__: idx'' — also a keyword.  Without surrounding
	parens the following ``value:value:`` keywords merge into one
	selector (e.g. ``___pyAttrLoad___:value:value:'' or
	``__getitem__:value:value:''), dispatching the wrong message.
	Wrap the function expression in parens so the load / index
	is a complete unit before value:value: is sent to its result.
	NameAst (a plain identifier) needs no parens — bare name reads
	don't emit a keyword message."
	"Class-body call to a class-body function (``__add__, __radd__ =
	_operator_fallbacks(_add, operator.add)`` in vendored fractions.py):
	the bare-name reference would emit a receiver-nil BoundMethod whose
	value:value: dispatches on the FIRST ARGUMENT's class -- wrong for a
	direct call.  Emit an UnboundMethod on ``___cls___`` (the class
	under construction, in scope during attr-value emit): its
	value:value: resolves the compiled selector on the class and runs
	it non-virtually with the first argument as the receiver, which is
	exactly Python's plain-function-in-class-namespace semantics under
	Grail's first-param-is-receiver compilation."
	"Direct attribute call (GRAIL_DIRECT_CALLS, stage 2 of the object-model
	refactor): ``recv.foo(a, b)'' with a receiver no branch above could resolve
	compiles to the plain env-1 keyword send ``((recv) foo: a _: b)'' -- the same
	shape a proven self-send takes -- instead of the load-then-call below.  A
	receiver that has no such method reaches the doesNotUnderstand:args:envId:
	hooks, which recover by loading the attribute and calling it (see
	object>>___directCallRecover___:args: for the semantics of a miss).
	___directCallSelector___ lists the exclusions; nil means legacy."
	(self ___directCallSelector___) ifNotNil: [:directSel |
		^ self printDirectAttributeCallOn: aStream selector: directSel].

	self ___readsAsClassBodySiblingCall___
		ifTrue: [
			aStream
				nextPutAll: '((UnboundMethod @env1:definingClass: ';
				nextPutAll: CallAst ___classBeingCompiledVar___;
				nextPutAll: ' selector: #''';
				nextPutAll: function id asString;
				nextPutAll: ''') @env1:value: '.
			self printArgumentsArrayOn: aStream.
			aStream nextPutAll: ' value: '.
			self printKeywordsDictOn: aStream.
			aStream nextPut: $).
			^ self
		].
	(function isKindOf: NameAst)
		ifTrue: [function printSmalltalkOn: aStream]
		ifFalse: [
			aStream nextPut: $(.
			function printSmalltalkOn: aStream.
			aStream nextPut: $)
		].

	"Dispatch via ``@env1:value:value:`` so BoundMethod, ``Object
	class >> value:value:``, etc. resolve consistently."
	aStream nextPutAll: ' @env1:value: '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' value: '.
	self printKeywordsDictOn: aStream.

]

{ #category : 'Grail-Class-Call Fast Path' }
CallAst >> ___hasVarargsClassConstructor___ [
	"True if the call's bare-name receiver resolves to a class with
	a varargs ``_new:kw:'' or ``___new__:kw:'' entry on its metaclass.
	Used by the knownBuiltinName deferral path: if the name is BOTH a
	builtin (with a fixed-arity selector that doesn't match the call's
	arity) AND a class with a varargs constructor, defer to the legacy
	``value:value:'' form so the call reaches the constructor."

	| funcName cls metacls |
	(function isKindOf: NameAst) ifFalse: [^ false].
	funcName := function id.
	cls := self class resolveClassForName: funcName.
	cls ifNil: [^ false].
	metacls := cls class.
	^ (metacls whichClassIncludesSelector: #'_new:kw:' environmentId: 1) notNil
		or: [(metacls whichClassIncludesSelector: #'___new__:kw:' environmentId: 1) notNil
		or: [(metacls whichClassIncludesSelector: #'value:value:' environmentId: 1) notNil]]

]

{ #category : 'Grail-compile warnings' }
CallAst >> ___inferredTypeName___ [
	"An f-string's replacement field is parsed to a call of ___fformat___,
	which no Python name can spell (PythonParser >> ___wrapFStringExpr:...), and
	it is a str, as CPython infers a FormattedValue."

	^ ((function isKindOf: NameAst) and: [function id == #'___fformat___'])
		ifTrue: ['str']
		ifFalse: [nil]

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___innermostFunctionScope___ [
	"The innermost FunctionDefAst or LambdaAst enclosing this call, or nil when
	a class body or the module is reached first (their names are not locals:
	a lookup side effect can rebind them) or the parent chain is broken."

	| node |
	node := self parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [^ node].
		((node isKindOf: ClassDefAst) or: [node isKindOf: ModuleAst]) ifTrue: [^ nil].
		node := node parent].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irArityMismatchName___ [
	"WHICH name printArityMismatchErrorOn:forName: would be handed here.

	The precedence is ___irCallShapeUnguarded___'s own: the builtin arm is
	tested first and returns before the class arm is reached, so a name that
	is both takes the builtin spelling -- which is what the text does too,
	its builtin branch standing earlier in printSmalltalkOn:."

	(self knownBuiltinName notNil and: [
		(self ___hasVarargsClassConstructor___ or: [self hasStarredArgument]) not])
			ifTrue: [^ self knownBuiltinName].
	^ self knownClassName

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irCallShape___ [
	"The printSmalltalkOn: branch this call takes, as a Symbol, walking the SAME
	probes in the SAME order the text dispatcher does -- or nil when the text
	takes a branch the IR does not emit (the special ids, class-context sends,
	the arity-mismatch TypeErrors, splats).  Exactness comes from the order: a
	call any earlier branch would claim never reaches a later shape here.

	  #builtinFixed        ((builtins instance) name: a _: b)
	  #builtinVarargs      ((builtins instance) _name: {args} kw: kw)
	  #classNew            (Cls __new__: a _: b)   [bool -> ___truthOf___:]
	  #moduleSelfSend      the rebinding-probe block, fixed arity
	  #moduleSelfSendVarargs  the same probe, _name: {args} kw: kw
	  #attrFixed           ((recv) name: a _: b)      [module receiver]
	  #attrVarargs         ((recv) _name: {args} kw: kw)
	  #attrDirect          ((recv) name: a _: b)       [GRAIL_DIRECT_CALLS, any receiver]
	  #attrLegacy          (((obj) ___pyAttrLoad___: #m) value: {args} value: kw)
	  #general             ((callee) value: {args} value: kw)

	Guarded: the probes read dictionaries and method dicts, and eligibility
	must never raise."

	^ [self ___irCallShapeUnguarded___] on: Error do: [:ex | nil]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irCallShapeUnguarded___ [

	"A ``*x'' splat (cut 56) takes no fixed shape -- every selector probe below
	declines it, as the text's do -- and lands on #general / #attrLegacy, whose
	argument Array is the text's concatenation; a ``**m'' keyword splat rides
	the keyword dict (___emitIRKeywordsOn___:) into whichever shape the probes
	pick, as printKeywordsDictOn: does."
	(function isKindOf: NameAst) ifTrue: [
		"``super()'' / ``super(C, obj)'': the text's two Super-proxy rewrites."
		(self ___irSuperShape___) ifNotNil: [:sup | ^ sup].
		"A scope-reading call of a NAME the program binds is not the builtin
		(#2374).  printSmalltalkOn: skips its steps 0 / 0b / 0b' for it, so none
		of the scope shapes below may claim it: it goes on to the ordinary probes
		after them, as the text goes on to its later forms.  Both ask the one
		predicate, ___scopeCallNameIsBound___; a MODULE global is not one of its
		bindings, and the emit probes for it (___scopeCallProbeName___)."
		self ___scopeCallNameIsBound___ ifFalse: [
			"A frame call in a LAMBDA, wherever the lambda is written: the lambda's
			own snapshot (printLambdaLocalsSnapshotOn:lambda:, #2326), which
			___emitIRLocalsSnapshotOn___: and ___emitIRScopeNamespaceOn___: build
			for it.  Ahead of the scope cases below, none of which is a lambda's."
			((#(#'locals' #'vars' #'dir') includes: function id)
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [self ___frameScope___ isKindOf: LambdaAst]]])
					ifTrue: [^ function id = #'dir' ifTrue: [#dirOfScope] ifFalse: [#localsSnapshot]].
			"``globals()'' (cut 83): the text's step-0 COMPILE-TIME rewrite to a live
			PyModuleDict view.  Despite the census row's name this is not
			frame-sensitive at all -- the receiver is chosen at compile time by
			___globalsViewReceiverExpr___ -- so the IR path can spell it.  The
			match is the text's exactly: the BARE NAME with no arguments and no
			keywords.  ``globals'' reached through a local alias is not a NameAst
			function at all and never gets here, and a binding NAMED globals never
			gets this far (___scopeCallNameIsBound___, above).
			A DOIT is excluded: there the text's receiver is ``___pyGlobals___'',
			a symbol-list scope the IR builder has no leaf for, and IR refuses
			doits everywhere else already."
			((function id = #'globals'
				or: [(function id = #'locals' or: [function id = #'vars'])
					and: [CallAst inClassBodyValueEmit not
					and: [CallAst functionBeingCompiled isNil
					and: [self ___enclosingComprehensionTargetNames___ isEmpty]]]])
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [ModuleAst compilingDoitScope isNil
				and: [CallAst moduleClassBeingCompiled notNil]]]])
					ifTrue: [^ #globalsView].
			"``locals()'' / zero-arg ``vars()'' (cut 84), in FUNCTION scope only.
			printLocalsCallOn: has five scope cases; this takes the one that is a
			plain snapshot of the enclosing function's names.  The other four stay
			on text and are named for the census:
			  * a CLASS BODY reports the names bound so far, through a different
			    helper (printClassBodyLocalsOn:);
			  * inside a COMPREHENSION, in a class body or at module scope, the
			    scope is the comprehension's own targets;
			  * at MODULE scope outside a comprehension locals() IS globals(),
			    which #globalsView above already emits -- so that case is admitted
			    there rather than here.
			A comprehension in a FUNCTION is not among them, and used to be refused
			as if it were (`CallAst:frameSensitive-locals' / `-vars'): the text
			takes the plain function snapshot there too, and that snapshot appends
			the enclosing comprehensions' targets (PEP 709 inlines the
			comprehension, so CPython's locals() shows both).
			___emitIRLocalsSnapshotOn___: appends the same names, read through
			the clause block's temps."
			((function id = #'locals' or: [function id = #'vars'])
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [(CallAst inClassBodyValueEmit not or: [self ___isInADefOfTheClassBody___])
				and: [CallAst functionBeingCompiled notNil
					or: [self ___irSnapshotScopeIsAFunction___]]]]])
					ifTrue: [^ #localsSnapshot].
			"...and in a CLASS BODY (plan P3.6): printLocalsCallOn:'s class-body
			case, the names the body has bound so far, connected to the class
			(printClassBodyLocalsOn:), outside a comprehension, whose own targets
			are its scope.  Only a method-local class helper built through IR
			emits inside the class body's window; a lambda's and a
			comprehension's own frame calls take the shapes above."
			((function id = #'locals' or: [function id = #'vars'])
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [CallAst inClassBodyValueEmit == true
				and: [self ___isInADefOfTheClassBody___ not
				and: [CallAst classBeingCompiled notNil
				and: [ModuleAst compilingDoitScope isNil
				and: [self ___enclosingComprehensionTargetNames___ isEmpty]]]]]]])
					ifTrue: [^ #classBodyLocals].
			"...and in a COMPREHENSION of a class body (plan P3.7b): the
			comprehension's own targets, as printLocalsCallOn: writes them there
			(___printCompTargetLocalsOn___:names:) -- ___emitIRLocalsSnapshotOn___:'s
			ClassDefAst branch, which a bare eval/exec there already takes."
			((#(#'locals' #'vars' #'dir') includes: function id)
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [CallAst inClassBodyValueEmit == true
				and: [CallAst classBeingCompiled notNil
				and: [ModuleAst compilingDoitScope isNil
				and: [(self ___frameScope___ isKindOf: ClassDefAst)
				and: [self ___enclosingComprehensionTargetNames___ notEmpty]]]]]]])
					ifTrue: [^ function id = #'dir' ifTrue: [#dirOfScope] ifFalse: [#localsSnapshot]].
			"...and a bare ``dir()'' in the CLASS BODY itself (plan P3.7b): the
			text's ___dirOfNamespace___: over the class-body locals() P3.6 writes
			(#classBodyLocals), which ___emitIRScopeNamespaceOn___: builds."
			(function id = #'dir'
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [CallAst inClassBodyValueEmit == true
				and: [CallAst classBeingCompiled notNil
				and: [ModuleAst compilingDoitScope isNil
				and: [self ___enclosingComprehensionTargetNames___ isEmpty]]]]]])
					ifTrue: [^ #dirOfScope].
			"Bare ``dir()'' (cut 85): the text's step-0b' rewrite, which is
			___dirOfNamespace___: applied to whatever printLocalsCallOn: would
			print here.  So this admits EXACTLY the two scopes cut 83 and cut 84
			taught the IR path to spell -- a function body (a comprehension inside
			one included, as #localsSnapshot now admits it), and module scope --
			and refuses the other cases (class body, and a comprehension at module
			scope) for the same reasons those cuts refuse them.  ``dir(x)'' is an
			ordinary builtins call and takes a different route entirely."
			(function id = #'dir'
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [CallAst inClassBodyValueEmit not
				and: [(CallAst functionBeingCompiled notNil
						or: [self ___irSnapshotScopeIsAFunction___])
					or: [self ___enclosingComprehensionTargetNames___ isEmpty
						and: [ModuleAst compilingDoitScope isNil
						and: [CallAst moduleClassBeingCompiled notNil]]]]]]])
					ifTrue: [^ #dirOfScope].
			"locals/vars/dir/eval/exec/super have rewrite semantics the text
			special-cases BEFORE any fast path -- but ONLY IN THE SHAPES IT
			REWRITES, and this used to refuse the NAME at any arity.  That is why
			the census family reads so much larger than the rewrites it is named
			for: every refusing `frameSensitive-dir' site in the stdlib is
			``dir(obj)'', the ONE-ARGUMENT form, which the text does not rewrite at
			all -- it falls through to the ordinary builtins dispatch, exactly like
			``len(obj)''.  Same for ``vars(obj)'', and for eval/exec given an
			explicit globals/locals argument.

			So refuse only what the text's step 0 actually claims and the shapes
			above could not spell; anything else carries on to the probes below and
			compiles as the ordinary call it is.  The conditions here are copied
			from those step-0 tests, and must stay in step with them: if the text
			rewrites a shape the IR path cannot spell, the answer must be a refusal
			and not a plain call to a builtin that never sees the frame."
			"...and in a COMPREHENSION AT MODULE SCOPE (plan P4.3c): printLocalsCallOn:'s
			module arm inside a comprehension, the module's globals with the
			comprehension's own targets laid over them, as a copy -- and bare
			dir() the same namespace through ___dirOfNamespace___:, as step 0b'
			routes it.  ___emitIRScopeNamespaceOn___: builds that namespace."
			((#(#'locals' #'vars' #'dir') includes: function id)
				and: [arguments isEmpty
				and: [keywords isEmpty
				and: [CallAst inClassBodyValueEmit not
				and: [ModuleAst compilingDoitScope isNil
				and: [CallAst moduleClassBeingCompiled notNil
				and: [self ___irIsModuleComprehensionScope___]]]]]])
					ifTrue: [^ function id = #'dir' ifTrue: [#dirOfScope] ifFalse: [#moduleComprehensionLocals]].
			(#(#'globals' #'locals' #'vars' #'dir') includes: function id) ifTrue: [
				(arguments isEmpty and: [keywords isEmpty]) ifTrue: [^ nil]]].
		"eval/exec refuse at EVERY arity, unlike the four above, and the
		reason is a RUNTIME one that no shape test can see.  ``eval(e, g, l)''
		whose g and l hold None means, in CPython, ``use the caller's
		namespaces'', and Grail honours that by finding the calling Python
		frame at run time -- PyFrame >> ___namesIncludeCodegenMarker___:
		identifies it by the ``___curPos___'' temp that TEXT-generated methods
		carry.  An IR-built method carries ``___grailPython___'' instead, so
		the walk does not recognise it and the expression is evaluated with no
		caller namespace at all.

		Compiling those calls through IR therefore turned
		``eval('args[1] is not None', globals, locals)'' -- test_decorators'
		dbcheck shape -- into ``NameError: name 'args' is not defined'', 13
		errors in EvalCallerNamespaceTestCase, caught by the flag-on gate.
		The values decide, so no compile-time test can tell the frame-reading
		call from the ordinary one; the honest answer is to refuse the name.

		Unifying the two marker spellings is the real fix and is a cut of its
		own: it changes the shared frame walk that the traceback path also
		uses.  Until then this refusal is what keeps the two paths agreeing,
		and it is why the frameSensitive-eval / -exec census rows survive this
		cut while -dir and -vars go to zero.

		SINCE WRITTEN, AND CORRECTED BY MEASUREMENT: #906 widened
		___namesIncludeCodegenMarker___: to answer to either spelling (for an
		independent reason -- a NameError in an IR method was losing its
		``self.<name>'' suggestion).  On reading that, this note claimed the
		blocker was gone.  IT IS NOT, and the refusal below still earns its
		place: with eval/exec narrowed on top of #906, loading
		tests/python/eval_caller_namespace.py under a forced flag still raises
		``NameError: name 'args' is not defined'' -- 19 compiled, 0 fallbacks,
		while the text path loads it.

		What #906 DID fix is most of the shapes.  Measured one by one, the IR
		path now agrees with text and CPython on a plain parameter, a plain
		local, a module global, a top-level ``*args'' def and a method.  The
		divergence is a NESTED DEF, and it goes BOTH ways:
		  * ``def outer(n): def inner(): return eval('n + 100', None, None)''
		    -- IR answers 101, text and CPython raise NameError (CPython's
		    compiler never makes a cell for a name that appears only inside the
		    eval string, so it is genuinely not in scope).  IR is too
		    PERMISSIVE: it is seeing the enclosing method's locals.
		  * the dbcheck shape -- a nested def taking ``*args'' -- cannot see
		    ``args'' at all.
		A nested def compiles to a BLOCK inside the enclosing method, so the
		frame the snapshot walk finds is not the one whose temps it wants.  That
		is the cut, and it is a frame-machinery cut rather than a codegen one.

		THAT CUT HAS NOW BEEN MADE, and it was a declared temp and a store to
		it in each of two emits rather than a change to the walk.  The walk was
		already right; what the IR path owed it was a frame to stop at.  A nested def's
		body block (FunctionDefAst>>___emitIRNestedBlockOn___:) and a lambda's
		(LambdaAst>>___emitIRLambdaBlockOn___:) now each declare and STORE a
		``___grailPython___'' of their own, which is what the text has always
		had in those two blocks -- it declares ``| ___curPos___ q |'' inside the
		lambda block and inside the nested def's, and stores a position into it
		before every statement.  With that, both bullets above close: the walk
		stops AT the nested frame instead of running past it to the enclosing
		method, so the too-permissive read is gone, and the nested def's own
		parameters -- ``*args'' included -- are the temps it reads.

		MEASURED, on tests/python/eval_caller_namespace.py under a forced flag:
		it loads, 20 compiled, 0 fallbacks, where the note above records it
		still raising ``NameError: name 'args' is not defined''.

		The text path wraps a nested def's body in a block of its own, so its
		walk landed on a block without the def's PARAMETERS.  Both paths now read
		the whole call (PyFrame class >> ___innermostPythonCall___, #3625).

		SO THE REFUSAL IS NOW THE BARE REWRITE ALONE.  Nothing above is a reason
		to refuse the shapes that were measured to agree.  The one refusing
		condition is read off the parent chain, which makes it context-free --
		see ___irEvalExecRefusalReason___, and see the ``eval'' half of the note
		there for why a compile-context read would not do."
		"A bare one whose NAME the program binds is an ordinary call of the
		binding (#2408), as for the scope-reading calls above: printSmalltalkOn:'s
		step 0c stands down for it on the same predicate, and so do these."
		((#(#'eval' #'exec') includes: function id)
			and: [self ___scopeCallNameIsBound___ not]) ifTrue: [
			"A bare eval()/exec() directly in a class body: the call it stands
			for, ``eval(src, globals(), locals())'' (#2341)."
			self ___isClassBodyBareEvalExec___ ifTrue: [^ #classBodyEvalExec].
			"...and in a COMPREHENSION of a class body: the comprehension's
			own scope, step 0c's comprehension arm (the targets over the
			module's globals)."
			self ___isClassBodyComprehensionBareEvalExec___ ifTrue: [^ #bareEvalExec].
			self ___irEvalExecRefusalReason___ notNil ifTrue: [^ nil].
			"Step 0c's rewrite, in the two scopes the IR path can spell it
			(cut: the bare rewrite).  Anything else eval/exec reaches here as
			an ordinary builtin call and takes the probes below."
			self ___irIsBareEvalExecRewrite___ ifTrue: [^ #bareEvalExec]].
		"...and every OTHER spelling of ``super'' carries on to the probes below,
		because that is what the text does with it.  This used to refuse the
		NAME outright, which is the same mistake the eval/exec note above
		records: printSmalltalkOn:'s super branches are guarded by ``arguments
		size = 2 and: [(arguments at: 1) isKindOf: NameAst]'', and ANY call that
		fails those guards falls through there to the ordinary call path, where
		``super'' is read as a value and applied --
		``((<Mod> ___grailShadowedSuper___) ifNil: [Super]) value: { ... }''.
		NameAst already emits that read (its #superShadowed / #superClass
		kinds), so the IR path spells the fall-through by construction.

		Refusing it instead cost more than eligibility: those spellings are
		mostly ERROR cases -- ``super(1, 2)'', ``super(int, int, int)'' -- whose
		whole point is the TypeError, plus the one real-code shape, a DOTTED
		first argument (``super(_SubParsersAction._ChoicesPseudoAction, self)''
		in argparse).

		Two spellings are exceptions and keep refusing -- a ZERO-ARGUMENT
		super(), whose no-class arms are precondition ERRORS with their own
		messages, and an explicit two-argument super naming a DIFFERENT
		method-local class.  See ___irSuperStaysOnText___."
		self ___irSuperStaysOnText___ ifTrue: [^ nil].
		self bareCallFastPathSelector notNil ifTrue: [^ #builtinFixed].
		self bareCallVarargsSelector notNil ifTrue: [^ #builtinVarargs].
		self bareCallClassNewSelector notNil ifTrue: [^ #classNew].
		"A known builtin whose arity matched no fast path: the text emits its
		arity-mismatch TypeError, and so does this path now (cut: the arity
		mismatch).  The text's whole emit is ONE send of a CONSTANT message --
		printArityMismatchErrorOn:forName: writes no argument expression at
		all -- so the IR twin is that same send and nothing else.
		The exceptions are the text's own: a splat (arity unknown at compile
		time) or a name that is also a class with a varargs constructor, where
		the text defers to the generic form and so must this."
		"Not under a ``__builtins__'' override, where the text binds no builtin
		at compile time and the call is the generic one (plan P5.2, D2)."
		(self ___builtinsAreOverridden___ not and: [self knownBuiltinName notNil]) ifTrue: [
			(self ___hasVarargsClassConstructor___ or: [self hasStarredArgument])
				ifFalse: [^ #arityMismatch]].
		self moduleSelfSendSelector notNil ifTrue: [^ #moduleSelfSend].
		self moduleSelfSendVarargsSelector notNil ifTrue: [^ #moduleSelfSendVarargs].
		"Class self-sends need classBeingCompiled, which a module def lacks.
		A known class whose __new__ arity matched nothing: the text's TypeError
		again, through the SAME printArityMismatchErrorOn:forName:, so it takes
		the same shape -- unless a splat makes the arity unknowable, when the
		text defers too.  No corpus def reaches this arm today (the census row
		`CallAst:classArityMismatch' is empty); it is here because refusing it
		while admitting the builtin arm would split one text emit across two
		answers."
		(self knownClassName notNil and: [self hasStarredArgument not])
			ifTrue: [^ #arityMismatch].
		"A class-body call of a def the same body binds (plan P3.5): the text's
		UnboundMethod on the class under construction, reached only inside the
		class body's emit window, so only by a method-local class helper built
		through IR (___readsAsClassBodySiblingCall___)."
		self ___readsAsClassBodySiblingCall___ ifTrue: [^ #classBodySiblingCall].
		^ #general].
	(function isKindOf: AttributeAst) ifTrue: [
		"Inside a method, ``self.m(args)'' for a sibling def m is the text's
		direct self-send; its keyword / arity-mismatch varargs twin is not
		emitted yet.  Any other ``self.x(...)'' takes the attribute paths
		(load through the self-receiver shape, then value:value:)."
		self classSelfSendSelector notNil ifTrue: [^ #classSelfSend].
		"Its keyword / arity-mismatch twin (cut 49): ``self.m(a, k=v)'', or a
		positional call to a sibling that compiles as varargs -- the text's
		``(self _m: { a } kw: kwDict)''."
		self classSelfSendVarargsSelector notNil ifTrue: [^ #classSelfSendVarargs].
		self attributeCallFastPathSelector notNil ifTrue: [^ #attrFixed].
		self attributeCallVarargsSelector notNil ifTrue: [^ #attrVarargs].
		"GRAIL_DIRECT_CALLS: the text's direct keyword send for an unresolved
		receiver (___directCallSelector___), one send node."
		self ___directCallSelector___ notNil ifTrue: [^ #attrDirect].
		^ #attrLegacy].
	^ #general

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irEligibleValueLocals___: localNames [
	"Emittable when the text branch is one the IR reproduces and every piece --
	arguments, keyword values, and (for the shapes that evaluate it) the callee
	expression -- is emittable.  The fixed-selector shapes name the callee at
	compile time and never evaluate it as a value."

	| shape |
	shape := self ___irCallShape___.
	shape isNil ifTrue: [^ false].
	(arguments allSatisfy: [:a | a ___irEligibleValueLocals___: localNames])
		ifFalse: [^ false].
	(keywords allSatisfy: [:k | k value ___irEligibleValueLocals___: localNames])
		ifFalse: [^ false].
	"A ``**'' hands a NAME callee to its mapping check (___emitIRKwargsSplat___:on:),
	so that name must be one the IR can load as a value; one it cannot stays on
	text, which can print any name."
	((function isKindOf: NameAst)
		and: [(keywords anySatisfy: [:k | k name isNil])
		and: [(function ___irEligibleValueLocals___: localNames) not]])
			ifTrue: [^ false].
	(#(#attrFixed #attrVarargs #attrDirect) includes: shape) ifTrue: [
		^ function value ___irEligibleValueLocals___: localNames].
	"#classSelfSend names its callee at compile time (a sibling def) and sends
	to the receiver: nothing else to judge."
	(#(#attrLegacy #general) includes: shape) ifTrue: [
		^ function ___irEligibleValueLocals___: localNames].
	^ true

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irEvalExecRefusalReason___ [
	"Why this ``eval''/``exec'' call cannot go through IR, as a census Symbol,
	or nil when it can.  ONE reason, since the frame-machinery cut:

	#bareRewrite -- ``eval(expr)'' / ``exec(src)'' with ONE positional argument
	and no keywords, in function scope or inside a comprehension.  The text
	does not dispatch that to the builtin at all: step 0c rewrites it into
	printBareEvalExecOn:, injecting the enclosing scope's locals as the
	evaluation namespace.  The IR path has no spelling for that rewrite, and
	emitting the ordinary builtin call instead would run the expression in an
	empty scope -- a wrong answer, not a missing feature.  The guard here
	mirrors step 0c's, with its ``functionBeingCompiled notNil'' replaced by
	the context-free chain test (see ___irEvalScopeKinds___); a comprehension
	counts because step 0c's second arm admits one at module scope.

	#nested USED TO BE THE SECOND, and is gone.  It refused any eval/exec
	inside a nested def, a lambda or a comprehension, because eval with
	globals/locals holding None means ``use the CALLER's namespaces'', found at
	run time by walking to the innermost frame carrying a codegen marker temp,
	and a nested def compiles to a BLOCK whose frame carried no marker -- so the
	walk ran past it to the enclosing method and read the wrong temps, measured
	diverging in both directions.  The fix was to give those two blocks the
	marker the text has always put in them; see the long note in
	___irEligibleValueLocals___: for what it closed.  A nested BARE eval still refuses, under #bareRewrite, which is a
	different gap.

	EVERY OTHER SHAPE COMPILES.  Nothing above is a reason to refuse
	``eval(e, g, l)'' in a top-level def, in a method, or at module scope: #906
	taught ___namesIncludeCodegenMarker___: both marker spellings, and those
	three were each measured to agree with text and CPython afterwards.  The
	row used to refuse the NAME at every arity in every scope, which is why it
	read 129 while naming a divergence that needs a nested def to happen."

	| shape |
	"A binding named eval or exec is called as the binding (#2408): no rewrite
	to refuse."
	self ___scopeCallNameIsBound___ ifTrue: [^ nil].
	shape := self ___irEvalScopeShape___.
	"A comprehension at MODULE scope (P4.3c) is step 0c's other arm, the
	globals with the comprehension's targets, which ___emitIRBareEvalExecOn___:
	now spells (___emitIRLocalsSnapshotOn___:'s targets-only arm)."
	(self ___irIsBareEvalExecRewrite___
		and: [self ___irSnapshotScopeIsAFunction___ not
		and: [self ___irIsModuleComprehensionScope___ not]])
			ifTrue: [^ #bareRewrite].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irEvalScopeKinds___ [
	"Every lexical scope this node sits inside, innermost first, as Symbols:
	#def, #lambda, #comprehension, #class.

	READ FROM THE PARENT CHAIN, never from the compile context.  The
	eligibility probe runs in a different frame from the emit -- the trap that
	cost cut 76 a session -- so ``CallAst functionBeingCompiled'', which is the
	test the TEXT's step-0 rewrite makes, answers about someone else's def
	while a probe is walking this one.  The chain is a property of the tree and
	says the same thing in both frames."

	| node kinds |
	kinds := OrderedCollection new.
	node := parent.
	[node notNil] whileTrue: [
		(node isKindOf: FunctionDefAst) ifTrue: [kinds add: #def].
		(node isKindOf: LambdaAst) ifTrue: [kinds add: #lambda].
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]])
				ifTrue: [kinds add: #comprehension].
		(node isKindOf: ClassDefAst) ifTrue: [kinds add: #class].
		node := node parent].
	^ kinds asArray

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irEvalScopeShape___ [
	"___irEvalScopeKinds___ classified: #moduleScope, #topLevelDef, #method or
	#nested.  #topLevelDef and #method are the only two
	___emitIRLocalsSnapshotOn___: can take a snapshot in, which is the one
	thing this answer still decides: the BARE rewrite is refused outside those
	two, and nothing else reads it.

	It is no longer a refusal in its own right.  #nested once meant ``this call
	would read the wrong frame''; the marker cut made the frame right, and the
	shapes with explicit namespaces never read a frame at all.

	#nested is everything else, deliberately including a class BODY (kinds
	#(#class)) and a comprehension at module scope (kinds #(#comprehension)):
	each is a scope printLocalsCallOn: spells through a different helper that
	the IR path has no twin for, so a bare rewrite in either would snapshot the
	wrong names -- which is exactly what #bareRewrite still refuses."

	| kinds |
	kinds := self ___irEvalScopeKinds___.
	kinds isEmpty ifTrue: [^ #moduleScope].
	kinds = #(#def) ifTrue: [^ #topLevelDef].
	kinds = #(#def #class) ifTrue: [^ #method].
	^ #nested

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irFixedAritySelector___: aSelector [
	"The text prints a fixed-arity fast-path selector from its BASE plus the
	arity: ``name'' (0 args), ``name:'' (1), ``name: _: _:'' (N).  Rebuild that
	Symbol from the probe's answer (whose colon tail already encodes the arity,
	except that bareCallClassNewSelector answers a base like ___truthOf___: for
	bool) so the send node carries exactly what the text compiles."

	| base ws |
	base := aSelector asString.
	(base indexOf: $:) > 0 ifTrue: [base := base copyFrom: 1 to: (base indexOf: $:) - 1].
	arguments isEmpty ifTrue: [^ base asSymbol].
	ws := WriteStream on: String new.
	ws nextPutAll: base; nextPut: $:.
	2 to: arguments size do: [:i | ws nextPutAll: '_:'].
	^ ws contents asSymbol

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irIsBareEvalExecRewrite___ [
	"Whether printSmalltalkOn:'s step 0c claims this call: a single positional
	``eval(expr)'' / ``exec(src)'', no keywords, in function scope or inside a
	comprehension.

	The STATIC twin of that guard.  Step 0c asks ``CallAst
	functionBeingCompiled notNil or: [enclosing comprehension targets
	notEmpty]''; the first half is a compile-context read and answers about
	another frame's def during an eligibility probe, so both halves are read
	off the parent chain here instead.  The chain is a property of the tree and
	says the same thing in the probe and in the emit."

	(arguments size = 1 and: [keywords isEmpty]) ifFalse: [^ false].
	^ self ___irEvalScopeKinds___ anySatisfy: [:k |
		k == #def or: [k == #lambda or: [k == #comprehension]]]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irIsModuleComprehensionScope___ [
	"Is this call inside a comprehension's own scope -- past its first
	iterable, which the enclosing scope evaluates -- with no def, lambda or
	class around it: a comprehension at MODULE scope (plan P4.3c)?  Read off
	the parent chain, as ___irEvalScopeKinds___ reads it, so the eligibility
	probe and the emit agree.  There the text's locals(), vars(), dir() and
	bare eval / exec take the module's globals with the comprehension's own
	targets over them."

	| kinds |
	kinds := self ___irEvalScopeKinds___.
	^ kinds notEmpty
		and: [(kinds allSatisfy: [:k | k == #comprehension])
		and: [self ___enclosingComprehensionTargetNames___ notEmpty]]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irModuleInstanceOn___: aBuilder [
	"``(<ModuleClass> @env0:___instance___)'' -- the module singleton, the
	receiver every module-attribute read inside a method goes through."

	^ CallAst ___irModuleInstanceNodeOn___: aBuilder

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irProbeInstanceTempSymbol___ [
	"The temp holding the module instance beside the probe temp, one per
	nesting depth for the same reason (___irProbeTempSymbol___)."

	^ ('___m' , self ___irProbeTempSymbol___ asString) asSymbol

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irProbeTempSymbol___ [
	"The per-NESTING-DEPTH name of the module-function probe temp, derived the way
	ForAst>>___irIterTempSymbol___ derives ``___iter<d>___'': walk the parent
	chain and count enclosing calls.

	THE DEPTH IS WHAT MAKES A TEMP SAFE HERE, and it is the whole reason the
	probe was a block parameter before.  A block activation gives every call its
	own ___f___; one shared temp would not, and the emit assigns the temp and
	THEN builds the argument list -- so in ``f(g(1))'' the inner call would
	overwrite the outer's probe between its assignment and its use, and the outer
	send would call g.  Counting enclosing CallAsts separates exactly that case.

	SIBLINGS AT THE SAME DEPTH SHARE A TEMP AND THAT IS SOUND: ``f(1) + g(2)''
	emits one call completely before the other begins, and each assignment
	immediately precedes its own use, so the two never interleave.  Over-counting
	(a call inside a nested def's body sees the enclosing def's calls) costs an
	unused temp name, never correctness -- only SHARING where nesting occurs is
	dangerous, and that is what this prevents."

	| depth p |
	depth := 0.
	p := parent.
	[p notNil] whileTrue: [
		(p isKindOf: CallAst) ifTrue: [depth := depth + 1].
		p := p parent].
	^ ('___f' , depth printString , '___') asSymbol

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"The callee expression (a local is a read; a compile-time-named builtin or
	class is not in localSet and adds nothing), every argument, every keyword
	value."

	function ___irReadLocalNamesInto___: aSet locals: localSet.
	arguments do: [:a | a ___irReadLocalNamesInto___: aSet locals: localSet].
	keywords do: [:k | k value ___irReadLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irRefusalDetail___: localSet [
	"___irCallShapeUnguarded___'s nil exits, told apart for the census."

	(function isKindOf: NameAst) ifTrue: [
		function id = #'super' ifTrue: [
			"IN ___irSuperShape___'S ORDER, which is the order the refusal
			actually happens in.  This used to test SCOPE second and so reported
			`super-methodLocalClass' for any method-local class, whatever had
			really refused it.  That was harmless while scope itself refused;
			once the cell read made method-local classes eligible it became a
			lie -- 35 rows still named the scope while the blocker was an
			argument-0 guard or an explicit call naming another class.  A row
			must name what to fix."
			"ONLY the shapes the text's super branch actually claims get a
			super-specific reason now.  A call that fails those guards falls
			through to the ordinary call path on BOTH paths, so if it refuses at
			all it refuses for an ordinary reason -- an inemittable argument,
			say -- and naming ``super'' would send the next reader after a cut
			that is already made.  That is the lesson the argument-0 note below
			records, applied one level up."
			"NO `super-shadowed' ROW ANY MORE (P1.3).  A shadowed ``super'' is not
			the rewrite on either path -- ___irSuperStaysOnText___ answers false
			for it first, and ___irCallShapeUnguarded___ takes the ordinary call
			shapes -- so when such a call refuses it refuses for an ordinary
			reason, and a row naming super sent its reader after a super cut
			that does not exist.  It falls to `CallAst:other' below."
			"NO ARGUMENT-0 TEST HERE ANY MORE.  It used to answer
			`super-argZeroDeletable' whenever ___superArgZeroGuardName___ was
			non-nil, mirroring a refusal ___irSuperShape___ has since dropped.
			Leaving it would re-create exactly the lie the comment above warns
			about: the shape now ACCEPTS, so a method that reaches this walk
			refused somewhere else entirely, and naming argument 0 would send
			the next reader after a cut that is already made."
			"NO `super-keywords' OR `super-noClass' ROW ANY MORE: both shapes
			compile.  A keyword super() is the ordinary call on both paths (see
			___irSuperStaysOnText___), so if it refuses it refuses for an
			ordinary reason and falls to the rows below; a classless zero-argument
			super() is ___irSuperShape___'s #superZero, the text's precondition
			arms.  What is left to refuse is a doit."
			"An unshadowed zero-argument super() with a module class is
			___irSuperShape___'s #superZero -- in a method always, and outside
			one whenever the call sits in a def, which every call this walk
			judges does -- so past the doit row only the shape probe's ``on:
			Error'' guard can have refused it: an INVARIANT (P1.3).  The
			`super-explicitNamesOtherClass' row that followed is gone: with
			arguments or keywords ___irSuperStaysOnText___ answers false
			(``REASON 2 IS GONE''), so it could not be reached."
			((arguments isEmpty and: [keywords isEmpty])
				and: [self ___superCallIsShadowed___ not]) ifTrue: [
					CallAst moduleClassBeingCompiled isNil
						ifTrue: [^ #'CallAst:super-doitScopeClass'].
					^ #'invariant:CallAst-superZeroShape']].
		"eval/exec name WHICH of the two conditions refused, because they are
		different cuts: -bareRewrite wants the text's compile-time locals
		injection spelled in IR, -nested wants the frame walk to find a block
		frame's enclosing method.  A row that named only the builtin would put
		them in one bucket and send the next reader after the wrong one.  When
		neither refuses, the call is an ordinary builtin dispatch and falls
		through to the rows below, as any other name would."
		(#(#'eval' #'exec') includes: function id) ifTrue: [
			self ___irEvalExecRefusalReason___ ifNotNil: [:r |
				^ ('CallAst:frameSensitive-' , function id asString , '-' , r asString)
					asSymbol]].
		(#(#'globals' #'locals' #'vars' #'dir') includes: function id)
			ifTrue: [^ ('CallAst:frameSensitive-' , function id asString) asSymbol].
		"NO ARITY-MISMATCH ROWS HERE ANY MORE.  Both shapes -- a known builtin
		and a known class whose arity matched no selector -- now compile (cut:
		the arity mismatch), so neither can reach this walk, and a name that
		cannot fire is worse than no name: the next call to refuse for an
		unrelated reason would have been labelled `builtinArityMismatch' and
		sent its reader after a cut already made.  That is the lie the super
		note above records, so it is not re-created here.  An unclassified
		refusal falls to `CallAst:other', which is honest about being one."].
	^ #'CallAst:other'

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irShadowProbeTempSymbol___ [
	"The per-NESTING-DEPTH name of the builtin runtime-globals probe temp, derived
	exactly as ___irProbeTempSymbol___ derives ``___f<d>___'' and sound for the
	same reason -- see there for why depth, and not one shared name, is what makes
	a temp safe when calls nest.

	A SEPARATE PREFIX from the module self-send's: a given CallAst takes exactly
	one shape, so the two could in principle share, but builtin calls nest inside
	module self-sends constantly (``foo(len(x))'') and a reader tracing one probe
	through generated IR should not have to prove which shape owns ``___f2___''."

	| depth p |
	depth := 0.
	p := parent.
	[p notNil] whileTrue: [
		(p isKindOf: CallAst) ifTrue: [depth := depth + 1].
		p := p parent].
	^ ('___bs' , depth printString , '___') asSymbol

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irSnapshotScopeIsAFunction___ [
	"Is the scope a locals snapshot would describe HERE a function's -- read off
	the parent chain, so the eligibility probe and the emit agree?

	Two families ask it.  ___emitIRBareEvalExecOn___: (step 0c's rewrite) and
	the bare ``locals()'' / ``vars()'' / ``dir()'' shapes, which all hand the
	same ___emitIRLocalsSnapshotOn___: to the builtin.  The shapes used to test
	only ``CallAst functionBeingCompiled notNil'', a compile-context read that
	does not describe this def while the eligibility probe walks it (the trap
	___irEvalScopeKinds___ records).  A plain locals() in a def got past that
	anyway -- #globalsView's module-scope arm takes it in the probe, and the
	emit, with the context set, picks #localsSnapshot -- but #globalsView
	declines a call inside a comprehension, so that one refused
	(`CallAst:frameSensitive-locals' / `-vars' / `-dir') although the emit
	spells it.  Measured: adding this test is the whole of what admits it.
	This answers the same in both frames.

	THE ORIGINAL QUESTION, for eval/exec -- can ___emitIRBareEvalExecOn___:
	spell step 0c's rewrite for THIS scope?

	It used to be ``#topLevelDef or #method'' -- the two ___irEvalScopeShape___
	names -- which also refused a bare eval inside a NESTED def, and that was
	one scope too many.  printSmalltalkOn: emits the SAME rewrite there:
	measured on ``def f(): def inner(): x = 20; return eval('x + 1')'', the
	generated text is character for character the top-level def's shape,
	``(builtins) _eval: { src. (builtins) ___evalGlobalsFor___: self.
	((builtins) ___buildLocals___: { { 'x'. x } }) } kw: nil''.  Step 0c's
	first arm claims both -- its test is ``functionBeingCompiled notNil'' --
	and ___emitIRLocalsSnapshotOn___: reads the SAME
	``CallAst functionBeingCompiled'', which inside a nested block emit is the
	nested def itself.  So the snapshot gathers that def's own names with no
	change at all.

	A COMPREHENSION IN A DEF IS NOW ADMITTED.  It used to refuse
	(`CallAst:frameSensitive-eval-bareRewrite') on the belief that step 0c
	prints a comprehension's targets through a different helper.  It does so
	only at MODULE scope, where there is no function to snapshot.  Inside a
	def it takes the same first arm and the same printFunctionLocalsSnapshotOn:,
	which appends the targets of every comprehension the call sits in --
	PEP 709's inlined scope -- after the def's own names.
	___emitIRLocalsSnapshotOn___: appends the same names in the same order,
	each read through ``localVar:'', which resolves to the clause block's temp
	because ComprehensionAst binds the targets with ``withLocals:do:''.  So
	``def f(xs): return [eval('x') for x in xs]'' is the existing emit
	unchanged.

	WHAT STAYS REFUSED is a scope whose locals the snapshot cannot build: a
	comprehension at MODULE scope, whose targets step 0c prints through
	___globalsViewReceiverExpr___, and a CLASS BODY, which is not a namespace
	the snapshot models (bucket P3).

	A LAMBDA is admitted by the same rule, since a lambda's own scope is a
	def's: step 0c does rewrite a bare eval() in one, and both paths hand it
	the LAMBDA's own snapshot (CallAst >> printLambdaLocalsSnapshotOn:lambda:,
	#2326), not the def it is written in."

	| kinds |
	"Comprehensions are skipped: they are inlined into whatever encloses them,
	and the question is what THAT is."
	kinds := self ___irEvalScopeKinds___ reject: [:k | k == #comprehension].
	kinds isEmpty ifTrue: [^ false].
	"The innermost NON-comprehension scope must be a def or a lambda.  A #class
	first means the call sits directly in a class BODY (or in a comprehension
	in one), which is not a namespace the snapshot models; a #class further out
	is just the class a METHOD belongs to, and that case was always admitted
	(___irEvalScopeShape___'s #method)."
	^ (kinds at: 1) == #def or: [(kinds at: 1) == #lambda]

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irStampChild___ [
	^ function

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irSuperShape___ [
	"#superZero for the text's in-method zero-argument rewrite, #superExplicit
	for its ``super(C, obj)'' rewrite, nil for every other spelling of
	``super'' -- walking the SAME guards printSmalltalkOn: walks, in the same
	order, so a call the text hands to an error arm or to the closure-cell path
	never reaches an IR shape.

	Both need a class being compiled and a module class; the explicit form's
	first argument must be a bare name.

	The zero-argument form used to need NO guardable argument-0 temp, which
	refused every ``super()'' written in a def NESTED in a method
	(``CallAst:super-argZeroDeletable'', 32 on the suite manifest).  That was
	again a missing emit rather than an obstacle: such a def copies argument 0
	into an ordinary temp, ``del'' compiles to ``x := nil'', and the text wraps
	its proxy in a test for exactly that.  ___emitIRSuperZeroOn___ now emits the
	same wrapper, so the shape comes in.

	A METHOD-LOCAL CLASS IS NOW ADMITTED.  It used to refuse here because such
	a class reads itself through the closure cell rather than off the module
	instance, and that read was not emitted -- the refusal named a missing
	emit, not a semantic obstacle.  Both emitters now branch on
	classDefIsModuleScope and produce the cell read the text produces, so the
	79 `CallAst:super-methodLocalClass' methods of the suite manifest come in.

	For the EXPLICIT form the admission is narrower than the refusal was: only
	a first argument naming the class being compiled, because that is the one
	shape the text routes to the cell and the only key
	``___cell_<ClassName>___'' is stored under.  ``super(SomeOtherLocal, obj)''
	still refuses."

	((function isKindOf: NameAst) and: [function id = #'super']) ifFalse: [^ nil].
	keywords isEmpty ifFalse: [^ nil].
	self ___superCallIsShadowed___ ifTrue: [^ nil].
	"In a lambda written in a class body (#2342): printSmalltalkOn: takes it
	before any of the shapes below."
	self ___classBodyLambdaOfSuper___ ifNotNil: [:lam | ^ #classBodyLambdaSuper].
	CallAst moduleClassBeingCompiled isNil ifTrue: [^ nil].
	"A ZERO-ARGUMENT super() WITH NO CLASS -- ``def h(x): return super()'' at
	module scope.  CPython compiles it and raises at the call; the text's two
	precondition arms (no positional parameter, then argument 0 deleted / no
	__class__ cell) spell exactly that, and ___emitIRSuperZeroOn___: now emits
	both inside the same shadow probe.  This used to answer nil and the
	refusal walk named it `CallAst:super-noClass'.

	Both arms need a def to ask for its parameters, which every call the IR
	path emits sits in: the seam only ever compiles a def's body.  The parent
	chain says so independently of the compile context, so a call outside
	any def -- not an IR emit -- still answers nil."
	CallAst classBeingCompiled isNil ifTrue: [
		^ (arguments isEmpty
			and: [self ___irEvalScopeKinds___ includes: #def])
				ifTrue: [#superZero]
				ifFalse: [nil]].
	arguments isEmpty ifTrue: [^ #superZero].
	(arguments size = 2 and: [(arguments at: 1) isKindOf: NameAst]) ifTrue: [
		"A method-local class is admitted only when the first argument names
		THAT class, which is the shape the text routes to the cell -- and the
		only shape the key ``___cell_<ClassName>___'' exists under.  Naming a
		DIFFERENT method-local class keeps the text's other path, so it must
		keep refusing here."
		"A method-local class naming a DIFFERENT class, or a parameter, or any
		other local: admitted now that ___emitIRSuperExplicitOn___: takes the
		cell only for the class naming itself and otherwise emits what the
		text emits."
		^ #superExplicit].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___irSuperStaysOnText___ [
	"Does the text rewrite this ``super'' into something the IR path has no twin
	for?  True for exactly two spellings; every OTHER call ___irSuperShape___
	declines is one printSmalltalkOn: declines as well, and both then emit the
	ordinary call.

	1. A ZERO-ARGUMENT ``super()''.  printSmalltalkOn: has three arms for it
	   beyond the in-method rewrite, and two are precondition ERRORS raised for
	   a def with NO enclosing class -- ``super(): arg[0] deleted'' when the
	   first parameter has been deleted, ``super(): __class__ cell not found''
	   otherwise.  Falling through instead emits the generic builtin call,
	   whose message is ``super(): no arguments'': a WRONG message, measured, by
	   SuperPreconditionErrorsTestCase in the flag-on suite.  So a zero-argument
	   super the shapes decline keeps refusing, whatever declined it.  Those
	   no-class arms are themselves emitted now (___irSuperShape___'s classless
	   #superZero), so what the shapes still decline is a doit's super().

	2. ``super(Other, obj)'' inside a METHOD-LOCAL class, where ``Other'' is a
	   bare name that is not the class being compiled.  The text carries on into
	   its module-instance accessor branch (or the plain argument emit) and
	   produces a ``Super checkedCls:'', which has no IR twin -- and the cell key
	   ``___cell_<ClassName>___'' the method-local path needs is stored only
	   under the class's OWN name, so there is nothing to read for another."

	((function isKindOf: NameAst) and: [function id = #'super']) ifFalse: [^ false].
	"THE SHADOW TEST COMES FIRST, because a shadowed ``super'' is not the
	rewrite at all.  printSmalltalkOn: declines to rewrite it -- the name
	holds whatever the user bound, a class or a function -- and emits the
	ordinary call, so there is no precondition arm to get wrong and nothing
	for the zero-argument rule below to protect.  It used to be tested
	AFTER, so ``arguments isEmpty'' claimed a shadowed ``super()'' as well
	and kept it on text (`CallAst:super-shadowed'); test_super's
	test_shadowed_local -- ``class super:'' in the enclosing method, then a
	method-local class calling ``super()'' -- is that shape."
	self ___superCallIsShadowed___ ifTrue: [^ false].
	"ZERO POSITIONALS AND NO KEYWORDS.  A keyword -- ``super(x=1)'' -- is not
	the rewrite: every one of printSmalltalkOn:'s zero-argument arms tests
	``keywords isEmpty'', so the text emits the ordinary call and the builtin
	raises CPython's ``super() takes no keyword arguments''.  This used to
	claim it anyway, through ``arguments isEmpty'' alone, and the walk named
	it `CallAst:super-keywords'; the ordinary call is what both paths emit
	now.  (``super(**{})'' is the same shape on both paths and so raises where
	CPython, seeing no keywords, binds a proxy -- a text divergence, not one
	this path introduces.)"
	"AT MODULE SCOPE -- no def and no class around the call, at most a lambda
	or a comprehension (P4.3c) -- the text has no super arm: each of its
	zero-argument arms needs a function or a class being compiled, so it
	falls through to the ordinary call, and the builtin raises CPython's
	``super(): no arguments''.  The ordinary call is what this path emits
	there too."
	(arguments isEmpty and: [keywords isEmpty]) ifTrue: [
		^ self ___irEvalScopeKinds___ anySatisfy: [:k | k == #def or: [k == #class]]].
	"REASON 2 IS GONE: the emit no longer assumes the first argument names
	the class being compiled.  It takes the cell only for a method-local
	class naming ITSELF, and otherwise falls through to the module-instance
	accessor or the plain argument emit -- which is exactly what the text
	does, so there is no longer a spelling here without a twin."
	^ false

]

{ #category : 'Grail-scoping' }
CallAst >> ___isBareEvalExecCall___ [
	"Is this a bare ``eval(src)'' / ``exec(src)'' -- the NAME, one positional, no
	keywords -- the shape printSmalltalkOn:'s step 0c and the class-body rewrite
	(___classBodyEvalExecCall___) take, and the IR's #bareEvalExec /
	#classBodyEvalExec spell?  Whether the name is the builtin there is
	___scopeCallNameIsBound___'s question (#2408), as for the four
	scope-reading calls."

	^ (function isKindOf: NameAst)
		and: [(function id = #'eval' or: [function id = #'exec'])
		and: [arguments size = 1
		and: [keywords isEmpty]]]

]

{ #category : 'Grail-scoping' }
CallAst >> ___isClassBodyBareEvalExec___ [
	"Is this a bare ``eval(src)'' / ``exec(src)'' -- one positional, no keywords
	-- written directly in a class body, outside any lambda or comprehension of
	it, while that body is emitted?  It stands for ___classBodyEvalExecCall___.

	Inside a comprehension of the body the scope is the comprehension's own
	(PEP 709 does not inline one in a class body), so step 0c's comprehension
	arm takes the call there, as it does at module scope."

	^ (function isKindOf: NameAst)
		and: [(function id = #'eval' or: [function id = #'exec'])
		and: [arguments size = 1
		and: [keywords isEmpty
		and: [CallAst inClassBodyValueEmit == true
		and: [(self ___frameScope___ isKindOf: ClassDefAst)
		and: [self ___enclosingComprehensionTargetNames___ isEmpty]]]]]]

]

{ #category : 'Grail-scoping' }
CallAst >> ___isClassBodyComprehensionBareEvalExec___ [
	"Is this a bare ``eval(src)'' / ``exec(src)'' in a COMPREHENSION of a class
	body, outside any lambda?  The comprehension is a scope of its own there,
	so step 0c gives the call its targets over the module's globals
	(printBareEvalExecOn:), and ___emitIRLocalsSnapshotOn___: builds the same
	targets.  Read off the tree, so the IR class helper's refusal walk can ask
	it too."

	^ (function isKindOf: NameAst)
		and: [(function id = #'eval' or: [function id = #'exec'])
		and: [arguments size = 1
		and: [keywords isEmpty
		and: [ModuleAst compilingDoitScope isNil
		and: [(self ___frameScope___ isKindOf: ClassDefAst)
		and: [self ___enclosingComprehensionTargetNames___ notEmpty]]]]]]

]

{ #category : 'Grail-scoping' }
CallAst >> ___isInADefOfTheClassBody___ [
	"Does this call run in the frame of a def that the class body's emit window
	holds?  A def under a class-body ``if'', ``try'', loop or ``with'' is
	emitted inline there, so the window being open does not say that the class
	body is the scope (#3576)."

	^ CallAst inClassBodyValueEmit
		and: [self ___frameScope___ isKindOf: FunctionDefAst]

]

{ #category : 'Grail-scoping' }
CallAst >> ___isScopeReadingCall___ [
	"Is this a bare call, with no arguments, of one of the four builtins that read
	the calling scope -- ``globals()'', ``locals()'', ``vars()'', ``dir()'' -- the
	shape printSmalltalkOn:'s steps 0, 0b and 0b' rewrite, and
	___irCallShapeUnguarded___'s scope shapes spell for IR?  Whether the NAME is
	the builtin there is ___scopeCallNameIsBound___'s question."

	^ (function isKindOf: NameAst)
		and: [(#(#'globals' #'locals' #'vars' #'dir') includes: function id asSymbol)
		and: [arguments isEmpty
		and: [keywords isEmpty]]]

]

{ #category : 'Grail-Global Shadow Probe' }
CallAst >> ___moduleGlobalShadowName___ [
	"The module-global name a bare BUILTIN call must probe before falling back to
	the direct builtins send -- or nil when no probe is needed.

	CPython's LOAD_GLOBAL reads the module's OWN globals first and only then
	builtins, so ``globals()['len'] = f'' at run time shadows the builtin for
	every function in that module.  Grail classified the name at COMPILE time and
	emitted a direct send to the builtins singleton, so a name the module did not
	assign statically could never be shadowed afterwards: the write landed in the
	namespace (``'len' in globals()'' answered true) and nothing ever consulted
	it.  test_dynamic's test_globals_shadow_builtins is exactly that case, and it
	was the one test of its family to fail -- ``builtins.len = f'' already worked,
	through builtins >> ___syncBuiltinOverride___:, which recompiles the builtins
	class's own selector surface.  That mechanism cannot serve here: the shadow
	belongs to ONE module and the builtins singleton is shared by all of them.

	A STATIC shadow needs no probe and never did: when the module assigns the
	name at top level, the name is a module global at compile time and the call
	never takes the builtin path at all.

	Declines where a probe would be wrong or redundant:
	  * outside a user module -- there is no module instance to probe, and a doit
	    has no module class at all,
	  * a top-level def of the same name, which takes the moduleSelfSend path and
	    already probes this very slot,
	  * a genuine local binding, which shadows the global outright.

	A CLASS BODY IS NOT EXCLUDED, and excluding it was this fix's first mistake.
	The module self-send twin declines there because a class method's ``self'' is
	the Python instance, not the module -- but that is an argument about the
	RECEIVER, not about whether the shadow applies, and
	___moduleStoreReceiverExpr___ already answers it.  The test that prompted all
	this, test_dynamic's test_globals_shadow_builtins, defines its function inside
	a TestCase METHOD, so a module-only probe left the real case broken while a
	module-level fixture passed."

	| nm |
	self class moduleClassBeingCompiled ifNil: [^ nil].
	(function isKindOf: NameAst) ifFalse: [^ nil].
	nm := function id.
	(self class moduleFunctionNames includes: nm) ifTrue: [^ nil].
	(function ___localBindingShadows___: nm) ifTrue: [^ nil].
	^ nm asString

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___name___: aNameAst isBoundOnEveryPathIn: aScope [
	"Walk up from aNameAst to aScope.  True when, on the way, the name is the
	target of a comprehension generator the expression sits in (not in that
	generator's own iterable), of a ``for'' whose BODY holds it, of a ``with''
	whose body holds it, or is assigned by a statement that comes EARLIER in a
	statement list holding the path.  The last three need the name to be a
	Python local of aScope: a global-declared name is the module's, which the
	lookup can rebind.  Conservative: anything else answers false."

	| sym isLocal node par |
	sym := aNameAst id asSymbol.
	isLocal := self ___functionBindsPythonLocal___: aScope named: sym.
	node := aNameAst.
	[node ~~ aScope] whileTrue: [
		par := node parent.
		par == nil ifTrue: [^ false].
		(((par isKindOf: ListCompAst) or: [(par isKindOf: SetCompAst)
			or: [(par isKindOf: DictCompAst) or: [par isKindOf: GeneratorExpAst]]])
			and: [(par generators includesIdentical: node) not
			and: [par generators anySatisfy: [:g | self ___target: g target binds: sym]]])
				ifTrue: [^ true].
		((par isKindOf: ComprehensionAst)
			and: [node ~~ par iter
			and: [self ___target: par target binds: sym]]) ifTrue: [^ true].
		isLocal ifTrue: [
			((par isKindOf: ForAst)
				and: [(self ___node: node isIn: par body)
				and: [self ___target: par target binds: sym]]) ifTrue: [^ true].
			((par isKindOf: WithAst)
				and: [(self ___node: node isIn: par body)
				and: [par items anySatisfy: [:item |
					item optional_vars notNil
						and: [self ___target: item optional_vars binds: sym]]]]) ifTrue: [^ true].
			(self ___statementsBefore: node in: par anySatisfy: [:stmt |
				self ___statement: stmt assigns: sym]) ifTrue: [^ true]].
		node := par].
	^ false

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___namesTheLookupCanRebindIn___: aScope [
	"The names of aScope that code running during the lookup could unbind or
	rebind even though aScope binds them: any ``del''-ed name and any ``except
	... as'' name of aScope's own body, and any name a nested def or class
	declares ``nonlocal''.  Cached for the last scope asked about -- the call
	sites of one def are emitted together."

	| cache names |
	cache := SessionTemps current at: #'GrailUnobservableArgsScope' otherwise: nil.
	(cache notNil and: [(cache at: 1) == aScope]) ifTrue: [^ cache at: 2].
	names := IdentitySet new.
	2 to: aScope class instSize do: [:i |
		self ___collectRebindableNamesIn___: (aScope instVarAt: i) into: names nested: false].
	SessionTemps current at: #'GrailUnobservableArgsScope' put: (Array with: aScope with: names).
	^ names

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___node: aNode isIn: aBody [
	"Is aNode the body itself, or one of its statements?"

	aNode == aBody ifTrue: [^ true].
	^ (aBody isKindOf: SequenceableCollection) and: [aBody includesIdentical: aNode]

]

{ #category : 'Grail-other' }
CallAst >> ___passesItsSplatWhole___ [
	"Are the positional arguments one ``*x'' and nothing else?  That is the
	one shape CPython hands to the call as it stands (Python/codegen.c:4305),
	so the call refuses a non-iterable and names the callee; any other is
	first built as a tuple display, which refuses it as a display does --
	``h(1, *1)'' says ``Value after *''."

	^ arguments size = 1 and: [arguments first isKindOf: StarredAst]

]

{ #category : 'Grail-other' }
CallAst >> ___printArityMismatchErrorOn___: aStream forName: aSymbol [
	"The raise itself, as printArityMismatchErrorOn:forName: says."

	aStream nextPutAll: '(TypeError ___signal___: '''.
	aStream nextPutAll: (self ___arityMismatchMessageFor___: aSymbol).
	aStream nextPutAll: ''')'

]

{ #category : 'Grail-Global Shadow Probe' }
CallAst >> ___printBuiltinReceiver___: aSource on: aStream [
	"Print aSource, the receiver of a direct send to a builtin.  In code exec()
	compiled, a global that hides the builtin takes its place
	(PyExecNamespace >> ___calleeNamed___:else:, #3794)."

	(self ___doitShadowProbeName___) isNil ifTrue: [
		aStream nextPutAll: aSource.
		^ self].
	aStream
		nextPutAll: '((___pyShadows___ @env0:== nil) ifTrue: [';
		nextPutAll: aSource;
		nextPutAll: '] ifFalse: [___pyShadows___ @env0:___calleeNamed___: #''';
		nextPutAll: function id asString;
		nextPutAll: ''' else: ';
		nextPutAll: aSource;
		nextPutAll: '])'

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> ___printModuleSendProbeEndOn___: aStream [
	"The tail: close the rebound branch, and probe the module's slot."

	self class classBeingCompiled isNil ifTrue: [
		aStream
			nextPutAll: ']] @env0:value: (self @env0:dynamicInstVarAt: #';
			nextPutAll: function id asString;
			nextPutAll: '))'.
		^ self].
	aStream
		nextPutAll: ']] @env0:value: (___m___ @env0:dynamicInstVarAt: #';
		nextPutAll: function id asString;
		nextPutAll: ')] @env0:value: ';
		nextPutAll: self ___moduleStoreReceiverExpr___;
		nextPut: $)

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> ___printModuleSendProbeOn___: aStream [
	"The head of printModuleSelfSendOn:selector: and its varargs twin, up to
	the receiver of the direct send.  In a method the module instance is looked
	up (#3551), once, in a block of its own:

	  ([:___m___ | [:___f___ | (___f___ == nil
	      or: [___f___ @env0:___isHandleOf___: #name in: ___m___]) ifTrue: [___m___ ..."

	| receiver |
	receiver := self class classBeingCompiled isNil ifTrue: ['self'] ifFalse: ['___m___'].
	aStream nextPutAll: (self class classBeingCompiled isNil
		ifTrue: ['([:___f___ | ']
		ifFalse: ['([:___m___ | [:___f___ | ']);
		nextPutAll: '(___f___ == nil or: [___f___ @env0:___isHandleOf___: #';
		nextPutAll: function id asString;
		nextPutAll: ' in: ';
		nextPutAll: receiver;
		nextPutAll: ']) ifTrue: [';
		nextPutAll: receiver

]

{ #category : 'Grail-other' }
CallAst >> ___printScopeCallProbedOn___: aStream then: aBlock [
	"Print aBlock's compile-time rewrite of a scope-reading call or a bare
	eval / exec whose NAME is the builtin here (___scopeCallNameIsBound___
	false), inside the probe of the module's slot when the name may be a module
	global at run time (___scopeCallProbeName___, #2374, #2408)."

	| probe |
	probe := self ___scopeCallProbeName___.
	probe isNil ifTrue: [^ aBlock value].
	^ self printGlobalShadowProbeOn: aStream name: probe then: aBlock

]

{ #category : 'Grail-other' }
CallAst >> ___printScopeCallRewriteOn___: aStream [
	"printSmalltalkOn:'s steps 0, 0b and 0b': the compile-time rewrite of a bare
	``globals()'', ``locals()'' / ``vars()'' or ``dir()'' into the scope it reads.
	The caller has established that the name is the builtin here
	(___scopeCallNameIsBound___) and probes the module's slot around this when
	it may not be at run time (___scopeCallProbeName___)."

	"0. `globals()` — return the enclosing module's namespace as a LIVE
	dict view (PyModuleDict).  The raw module instance is incoherent as a
	Python dict — user globals live in dynamic instVars while the
	inherited SymbolDictionary slot is empty, so `g['x']` missed real
	globals and `g.keys()` executed the inherited kernel method
	(docs/LEGB.md).  The view reads through the same
	___globalAt___:otherwise: chain bare-name loads use and writes create
	real globals.  ___moduleStoreReceiverExpr___ picks the receiver:
	`self` in the module body / top-level defs, the module singleton
	inside a user class method (where `self` is the Python instance).
	Still only matches the bare-name 0-arg call shape at compile time —
	`globals` aliased through a local is not rewritten."
	((function isKindOf: NameAst)
		and: [function id = #'globals'
			and: [arguments isEmpty and: [keywords isEmpty]]])
				ifTrue: [
					aStream
						nextPutAll: '(PyModuleDict @env0:on: ';
						nextPutAll: self ___globalsOnlyViewReceiverExpr___;
						nextPutAll: ')'.
					^self].

	"0b. `locals()` / zero-arg `vars()` — compile-time rewrite.  Inside
	a function body (CallAst functionBeingCompiled is set by
	FunctionDefAst >> printBodyOn:), emit a pair-array of every name in
	the function scope; builtins ___buildLocals___: filters the
	still-unbound ones (Smalltalk nil ≡ unbound — Python None is the
	None singleton) and answers a dict.  At module body scope locals()
	IS globals(), so emit the PyModuleDict live view like the globals()
	case above.
	vars() with no argument is locals() by definition (the 1-arg form
	dispatches to builtins vars: normally).  Same caveat as globals():
	only the bare-name 0-arg call shape is rewritten."
	((function isKindOf: NameAst)
		and: [(function id = #'locals' or: [function id = #'vars'])
			and: [arguments isEmpty and: [keywords isEmpty]]])
				ifTrue: [^ self printLocalsCallOn: aStream].

	"0b'. Zero-arg ``dir()'' -- the names in the CURRENT scope, sorted.  Python
	defines it as exactly that, so it rewrites through the same machinery
	locals() uses rather than inventing a second way to find the scope: the
	one-argument form ``dir(x)'' is an ordinary builtins call and is untouched.
	Without this a bare dir() had no receiver to inspect at all and raised
	TypeError (test_listcomps test_code_replace)."
	((function isKindOf: NameAst)
		and: [function id = #'dir'
			and: [arguments isEmpty and: [keywords isEmpty]]])
				ifTrue: [
					aStream nextPutAll: '((Python @env0:at: #builtins) @env0:___instance___) @env1:___dirOfNamespace___: ('.
					self printLocalsCallOn: aStream.
					aStream nextPutAll: ')'.
					^ self].

]

{ #category : 'Grail-Class Compile Context' }
CallAst >> ___printShadowableSuperOn___: aStream arm: aBlock [
	"Wrap a zero-argument ``super()'' emit in the run-time shadow probe.

	``___superNameIsShadowed___'' reads the parser's record of the module BODY,
	so it cannot see a name bound on the module AFTER that body compiled --
	``mock.patch(f'{__name__}.super', MySuper)'', which is test_super's
	test_shadowed_dynamic.  Probing for it and calling the replacement with the
	zero arguments the source wrote is the run-time half of the same rule.

	Written as ``[:___sup___ | ...] @env0:value: <probe>'' so the probe is
	evaluated ONCE and both arms can name it; the arms use
	``== nil ifTrue:ifFalse:'' rather than ifNil:ifNotNil: because that is the
	form the generated env-1 code already relies on being compiler-inlined.

	Shared by all four emits -- the proxy and the three precondition errors --
	because a replacement ``super'' is entitled to take the call even where the
	builtin would have refused it.  Raising past the probe would make patching
	work only for the calls that were going to succeed anyway.

	Not inside a doit, which has no module to probe: exec'd source compiles
	with no module class, so the probe's receiver was nil and the compile died
	with an uncatchable MessageNotUnderstood.  The compile-time half --
	___superNameIsShadowed___, a ``super'' the source binds -- still applies."

	CallAst moduleClassBeingCompiled isNil ifTrue: [^ aBlock value].
	aStream nextPutAll: '([:___sup___ | ___sup___ == nil ifTrue: ['.
	aBlock value.
	aStream
		nextPutAll: '] ifFalse: [___sup___ @env1:value: { } value: nil]] @env0:value: ((';
		nextPutAll: CallAst ___moduleInstanceSource___;
		nextPutAll: ') @env1:';
		nextPutAll: self ___superProbeSelector___;
		nextPutAll: '))'

]

{ #category : 'Grail-IR Codegen' }
CallAst >> ___readsAsClassBodySiblingCall___ [
	"Is this a call, in a class body's emit window, of a def the body has
	bound by now -- which the class build makes as an UnboundMethod on the
	class under construction, run non-virtually with the first argument as
	the receiver (``__add__, __radd__ = _operator_fallbacks(_add, ...)'')?
	Both the text and the IR backend (#classBodySiblingCall) test it here.

	Not from a function scope inside the class body, which does not see the
	class's names: a def under a class-body ``if'', ``try'', ``for'' or ``with''
	is emitted inline, inside this window, and so are a lambda and a
	comprehension (#3564)."

	^ (self class inClassBodyValueEmit)
		and: [(function isKindOf: NameAst)
		and: [function ___inNestedScopeWithinClassBody___ not
		and: [self class classFunctionNames notNil
		and: [(self class classFunctionNames includes: function id asSymbol)
		and: [self class classBodyBoundNames isNil
			or: [self class classBodyBoundNames includes: function id asSymbol]]]]]]

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___receiverIsFunctionLocal___: aNameAst [
	"Is aNameAst a local of an enclosing function (parameter, assigned local) or
	a comprehension target -- i.e. a name that cannot be a module bound at
	module scope by ``import x'' / ``from . import x''?  Exclusion 6 of
	___directCallSelector___ admits a ZERO-argument direct send only for these:
	the first ON-suite run showed ``from . import result; ... result.TestResult()''
	compiled to the bare unary ``result TestResult'', whose module DNU answers
	the CLASS (its read protocol), so a positive test for ``module-scope name''
	was not enough -- every non-local name is treated as possibly a module.
	Mirrors the tests NameAst>>___emitSmalltalkOn___ makes before routing a bare
	name to a Smalltalk temp."

	| id |
	id := aNameAst id.
	(aNameAst ___pythonLocalInEnclosingFunctions___: id) ifTrue: [^ true].
	(aNameAst ___isEnclosingComprehensionTarget___: id) ifTrue: [^ true].
	^ false

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___receiverIsImportBound___: aNameAst [
	"Is aNameAst a name bound by an import statement -- at module level (the
	set importlib computes once per module, CallAst moduleImportNames) or in an
	enclosing def (scanned here; defs are small)?  Such a name holds a MODULE,
	whose bare unary DNU answers the stored attribute rather than calling it, so
	a zero-argument call through it keeps load-then-call.  The first ON-suite
	run found the function-local case at once: ``import unittest'' inside a def,
	then ``unittest.TestResult()'' answered the class."

	| id node names |
	id := aNameAst id asSymbol.
	(self class moduleImportNames notNil
		and: [self class moduleImportNames includes: id]) ifTrue: [^ true].
	node := self parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [
			names := node ___importBoundNamesInto___: IdentitySet new.
			(names includes: id) ifTrue: [^ true]].
		node := node parent].
	^ false

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___receiverIsLocalClassName___: aNameAst [
	"Is aNameAst the name of a class defined by a ``class'' statement in an
	enclosing def or lambda?  Such a receiver is a CLASS object: a direct send
	would reach the class-side compiled method and skip a class-side descriptor
	stored over it in the class body (singledispatchmethod over @classmethod /
	@staticmethod), so the call keeps load-then-call like module-level classes.
	Only the defs' own statement lists are scanned (no descent)."

	| id node stmts |
	id := aNameAst id asSymbol.
	node := self parent.
	[node notNil] whileTrue: [
		((node isKindOf: FunctionDefAst) or: [node isKindOf: LambdaAst]) ifTrue: [
			stmts := node body.
			(stmts isKindOf: Collection) ifFalse: [
				stmts := [stmts body] on: MessageNotUnderstood do: [:ex | ex return: #()]].
			(stmts isKindOf: Collection) ifTrue: [
				stmts do: [:stmt |
					((stmt isKindOf: ClassDefAst) and: [stmt name asSymbol == id])
						ifTrue: [^ true]]]].
		node := node parent].
	^ false

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___receiverRootName___: aNode [
	"The bare NameAst at the root of an attribute chain (``a.b.c'' -> ``a''), the
	node itself when it is a name, or nil for any other expression.  Exclusion 6
	of ___directCallSelector___ applies its module test to the root: a
	zero-argument ``http.client.HTTPMessage()'' is a call through a MODULE
	reached by attribute, and its unary DNU would answer the class."

	| node |
	node := aNode.
	[node isKindOf: AttributeAst] whileTrue: [node := node value].
	^ (node isKindOf: NameAst) ifTrue: [node] ifFalse: [nil]

]

{ #category : 'Grail-scoping' }
CallAst >> ___scopeCallNameIsBound___ [
	"Does the program bind this scope-reading call's name where the call reads it
	BEFORE the module's globals (#2374)?  Then the name is not the builtin, the
	call is an ordinary call of whatever it holds, and neither path may rewrite
	it.

	CPython has no ``globals()'' form.  Its compiler loads the NAME, exactly as
	for ``len(x)'', and only the builtin function, once called, reads the frame
	that called it.  Grail does that reading at compile time instead -- the
	rewrites of printSmalltalkOn:'s steps 0, 0b and 0b' and their IR shapes --
	and used to do it before asking what the name was, so a def's
	``dir = lambda: ...'' or a class body's ``globals = ...'' still answered
	the scope.

	Answered from compile-time facts, in the order a read resolves the name:
	  * a binding of an enclosing def or lambda -- a local, a parameter, an
	    import, a def or class, a ``for'' / ``with'' / ``except'' / walrus or
	    match target, an enclosing def's (a closure, ``nonlocal'' included) --
	    or a comprehension target: ___localBindingShadows___:, the guard tier
	    the builtin fast paths use, which leaves a ``global''-declared name to
	    the module;
	  * in the class body's own emit window, and not from a lambda, comprehension
	    or def inside it (whose reads skip the class namespace), a binding the
	    class body has made by now (NameAst >> ___classBodyHasBound___:);
	  * a def of the module, which the module self-send calls (and probes);
	  * in a doit, a name the caller's namespace seeded or its top level binds.

	A MODULE GLOBAL is deliberately not among them.  It is bound and unbound as
	the module runs -- before its statement, after ``del'', by a def's
	``global'' declaration, through ``globals()[name]'' -- and CPython calls the
	builtin whenever the module does not hold it.  So the rewrite stays, and
	___scopeCallProbeName___ wraps it in the run-time probe of the module's
	slot every builtin call already makes.

	ONE predicate, asked by printSmalltalkOn: and by ___irCallShapeUnguarded___,
	so the two paths stand down for the same calls.

	A bare ``eval(src)'' / ``exec(src)'' is the same question (#2408): step 0c
	and the class-body rewrite read the calling scope at compile time too, so a
	binding named eval or exec -- ``eval = lambda s: ...'' in a def, a
	comprehension target, a class attribute -- made the call evaluate its
	argument instead of calling the binding."

	| nm |
	(self ___isScopeReadingCall___ or: [self ___isBareEvalExecCall___])
		ifFalse: [^ false].
	nm := function id asSymbol.
	(function ___localBindingShadows___: nm) ifTrue: [^ true].
	(CallAst inClassBodyValueEmit == true
		and: [function ___inNestedScopeWithinClassBody___ not
		and: [function ___classBodyHasBound___: nm]]) ifTrue: [^ true].
	(CallAst moduleFunctionNames notNil
		and: [CallAst moduleFunctionNames includes: nm]) ifTrue: [^ true].
	ModuleAst compilingDoitScope notNil ifTrue: [
		(ModuleAst compilingDoitScope objectNamed: (NameAst doitScopeNameFor: nm))
			notNil ifTrue: [^ true].
		(function ___boundAtTopLevel___: nm) ifTrue: [^ true].
		(function ___doitMappingsBind___: nm) ifTrue: [^ true]].
	^ false

]

{ #category : 'Grail-scoping' }
CallAst >> ___scopeCallProbeName___ [
	"The module-global slot to probe before a scope-reading rewrite runs, or nil
	for none: the run-time half of ___scopeCallNameIsBound___ (#2374), and the
	same probe, for the same reason, as a builtin call's
	(___moduleGlobalShadowName___, test_dynamic's test_globals_shadow_builtins).

	CPython's ``dir()'' in a def is LOAD_GLOBAL: the module's own ``dir'' if it
	holds one at that moment, the builtin otherwise.  So the rewrite runs when
	the module's slot is empty and the slot's value is called when it is not --
	which covers a module that binds the name before or after the call, deletes
	it, binds it from a def's ``global'' declaration, or through its namespace
	where no statement names it at all.  One dynamicInstVarAt: per call, inlined
	(printGlobalShadowProbeOn:name:then:).

	Nil where no module slot can be the binding: a doit, a module def's name, a
	local binding -- ___moduleGlobalShadowName___'s own exclusions."

	(self ___isScopeReadingCall___ or: [self ___isBareEvalExecCall___])
		ifFalse: [^ nil].
	^ self ___moduleGlobalShadowName___ ifNil: [self ___doitShadowProbeName___]

]

{ #category : 'Grail-traceback' }
CallAst >> ___startsAtMethodName___ [
	"Whether a traceback position for this call starts at its method's NAME,
	as the attribute's own does (AttributeAst >> ___startsAtItsName___):
	``(h\n    .meth())'' blames ``meth()'' on the second line when meth raises,
	where Grail blamed everything from ``(h'' on.

	CPython moves the CALL's start only for a call it compiles as a method
	call (maybe_optimize_method_call, Python/codegen.c): the callee is an
	attribute whose receiver is not a name imported at module scope, with
	no ``*'' or ``**'' argument and fewer than 30 arguments counting one for
	the keywords.  Any other call keeps its own span."

	| count |
	(function isKindOf: AttributeAst) ifFalse: [^ false].
	(beginLine notNil and: [function endLine notNil]) ifFalse: [^ false].
	beginLine = function endLine ifTrue: [^ false].
	(arguments notNil and: [(arguments detect: [:each | each isKindOf: StarredAst] ifNone: [nil]) notNil])
		ifTrue: [^ false].
	(keywords notNil and: [(keywords detect: [:each | each arg isNil] ifNone: [nil]) notNil])
		ifTrue: [^ false].
	count := (arguments isNil ifTrue: [0] ifFalse: [arguments size])
		+ (keywords isNil ifTrue: [0] ifFalse: [keywords size]).
	(keywords notNil and: [keywords notEmpty]) ifTrue: [count := count + 1].
	count >= 30 ifTrue: [^ false].
	^ ((function value isKindOf: NameAst) and: [function value ___isImportedAtModuleScope___]) not

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___statement: aStmt assigns: aSymbol [
	"Does aStmt, having completed, leave aSymbol bound?  A plain, augmented or
	annotated (with a value) assignment whose target names it."

	(aStmt isKindOf: AssignAst) ifTrue: [
		^ aStmt targets anySatisfy: [:t | self ___target: t binds: aSymbol]].
	(aStmt isKindOf: AugAssignAst) ifTrue: [
		^ (aStmt target isKindOf: NameAst) and: [aStmt target id asSymbol == aSymbol]].
	(aStmt isKindOf: AnnAssignAst) ifTrue: [
		^ aStmt value notNil
			and: [(aStmt target isKindOf: NameAst) and: [aStmt target id asSymbol == aSymbol]]].
	^ false

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___statementsBefore: aNode in: aParent anySatisfy: aBlock [
	"Does a statement that precedes aNode in one of aParent's statement lists
	satisfy aBlock?  A SuiteAst holds its list in ``body''; a compound
	statement may hold one directly.  Reflective over the instVars, skipping
	the ``parent'' back-pointer, like ___nameNodesIn___:anySatisfy:."

	2 to: aParent class instSize do: [:i |
		| v idx |
		v := aParent instVarAt: i.
		((v isKindOf: SequenceableCollection) and: [(v isKindOf: CharacterCollection) not])
			ifTrue: [
				idx := v indexOfIdentical: aNode.
				1 to: idx - 1 do: [:j | (aBlock value: (v at: j)) ifTrue: [^ true]]]].
	^ false

]

{ #category : 'Grail-Class Compile Context' }
CallAst >> ___superArgZeroGuardName___ [
	"The Smalltalk temp holding argument 0 of the def this ``super()'' sits in,
	or nil when there is nothing a ``del'' could have cleared.

	CPython's precondition 2 tests ``localsplus[0] == NULL''.  Grail's equivalent
	is exact rather than analogous: a def copies each parameter into a temp
	(``x := _x'') and DeleteAst compiles ``del x'' to ``x := nil'', which is the
	very state NameAst's load guard tests to raise UnboundLocalError.

	Answers nil in the one case where the parameter is NOT a temp: a method's own
	first parameter is the Smalltalk RECEIVER, which no ``del'' can nil, so
	testing it would be dead code.  ``isSelfReference:'' is the same predicate
	NameAst uses to decide that rather than a copy of the rule -- and a def NESTED
	in a method has an ordinary temp, so it DOES get the test."

	| fn nm |
	fn := CallAst functionBeingCompiled.
	fn == nil ifTrue: [^ nil].
	nm := fn ___receiverParamName___.
	nm == nil ifTrue: [^ nil].
	(CallAst isSelfReference: nm asSymbol) ifTrue: [^ nil].
	^ NameAst ___transportIdentifierFor___: nm asSymbol

]

{ #category : 'Grail-super' }
CallAst >> ___superCallIsShadowed___ [
	"Does a program binding of ``super'' stand this call's rewrites down?

	For every spelling but a zero-argument call, that is
	___superNameIsShadowed___.  A zero-argument ``super()'' in a module whose
	BODY binds the name is the exception: CPython reads the global when the
	call RUNS, so a method calling it before ``class super:'' has run, or after
	``del super'', still gets the builtin -- where declining the rewrite at
	compile time called the builtin with no frame and raised ``super(): no
	arguments'' (#2375).  That call keeps the rewrite and asks the module at
	run time instead (___superModuleBindingIsProbed___)."

	(arguments isEmpty and: [keywords isEmpty]) ifFalse: [^ self ___superNameIsShadowed___].
	^ self ___superNameIsShadowed___
		and: [self ___superModuleBindingIsProbed___ not]

]

{ #category : 'Grail-super' }
CallAst >> ___superLambdaInClassBody___ [
	"___classBodyLambdaOfSuper___'s answer read off the tree alone, the half
	that needs no emit window."

	| lam scope |
	((function isKindOf: NameAst)
		and: [function id = #'super'
		and: [arguments isEmpty
		and: [keywords isEmpty]]]) ifFalse: [^ nil].
	self ___superCallIsShadowed___ ifTrue: [^ nil].
	lam := self ___frameScope___.
	(lam isKindOf: LambdaAst) ifFalse: [^ nil].
	"Out through enclosing lambdas, which pass the cell down, to the class
	body (#2357's ___classBodyScope___, which stops at any function BODY); a
	def body on the way makes it a method's."
	scope := lam.
	[scope isKindOf: LambdaAst] whileTrue: [
		scope ___classBodyScope___ ifNotNil: [:cls | ^ lam].
		scope := scope ___frameScope___].
	^ nil

]

{ #category : 'Grail-super' }
CallAst >> ___superModuleBindingIsProbed___ [
	"Is this ``super'' shadowed ONLY by its MODULE's binding of the name, in a
	module compile -- so a zero-argument call asks the module for its current
	binding when it runs (module >> ___grailBoundSuper___) rather than being
	declined at compile time?  An enclosing function's binding still declines
	it: that one is the function's local, which the call reads as it reads
	any other.  A doit has no module to ask, so it keeps the static rule."

	^ (function isKindOf: NameAst)
		and: [function id = #'super'
		and: [CallAst moduleClassBeingCompiled notNil
		and: [(function ___declaredInEnclosingFunction___: #'super') not
		and: [function isModuleVariableName: #'super']]]]

]

{ #category : 'Grail-other' }
CallAst >> ___superNameIsShadowed___ [
	"True when the name in this call's function position is ``super'' AND the
	program itself binds that name, so the call must NOT be rewritten into a
	Super proxy.

	``super()'' is not a syntactic form in CPython.  The compiler emits an
	ordinary LOAD of the name and the zero-argument magic lives in
	super.__init__, which inspects the calling frame -- so a program that binds
	``super'' shadows the builtin exactly as it would shadow ``len'', and
	``super()'' then calls whatever it bound:

	    class super: msg = 'truly super'      # module scope
	    class C:
	        def method(self): return super().msg    # -> 'truly super'

	NameAst's bare-name ``super'' handler already stood down on both shadow
	forms; the call-shape rewrites below did not, so the two disagreed for the
	one shape that actually occurs -- a CALL -- and a shadowing module got the
	builtin proxy anyway (test_super's test_shadowed_global, test_shadowed_local,
	and the two test_shadowed_dynamic tests).  Sharing ONE predicate is what
	keeps them from drifting apart again; the two tests either move together or
	not at all.

	Both checks are STATIC -- the parser's record of what the module body and
	the enclosing functions bind.  A name patched onto the module at RUNTIME
	(unittest.mock.patch) is therefore still missed; see
	docs/Class_Body_Namespace.md.

	Note what this deliberately does NOT guard: the ``__class__'' cell.  CPython
	creates that cell from the NAME ``super'' appearing in a method, shadowed or
	not -- measured, not assumed:

	    freevars with module shadow: ('__class__',)
	    freevars with local shadow:  ('__class__', 'super')

	so the unconditional classNeedsClassCell: below stays unconditional.

	exec()'s source with a ``__builtins__'' of its own takes ``super'' from
	there, as it takes ``len'' (#3677)."

	^ (function isKindOf: NameAst)
		and: [function id = #'super'
			and: [(function ___declaredInEnclosingFunction___: #'super')
				or: [(function isModuleVariableName: #'super')
				or: [self ___builtinsAreOverridden___]]]]

]

{ #category : 'Grail-Class Compile Context' }
CallAst >> ___superObjTempName___ [
	"The Smalltalk temp a zero-argument ``super()'' binds as its OBJECT, or nil
	for the Smalltalk receiver.

	A class-body def compiles to a METHOD, whose first parameter IS the
	receiver, so the proxy binds ``self''.  A def inside a class-body ``if'' /
	``for'' / ``try'' / ``with'' compiles to a BLOCK instead (ClassDefAst >>
	emitClassBodyIfDef:on:, FunctionDefAst's class-body value form), and there
	Smalltalk ``self'' is the MODULE INSTANCE running the class body.  Binding
	that made every such super() a proxy over the module: ``super().f()'' ran
	P.f with ``type(self) is <module>'', and annotated_types' Protocol
	``__init_subclass__'' -- defined under ``if not TYPE_CHECKING:'' -- raised
	``obj (instance of annotated_types) is not an instance or subtype of type
	(Generic)''.  The first parameter's temp is what CPython binds.

	Only for the value-form def ITSELF, and for the method a PEP 695 scope
	function in that position returns, which is the method the class body
	binds (PythonParser >> ___rewriteGenericFunctionAt___:typeParams:decorators:).  Any
	other def nested inside it keeps the outer-receiver rule the method case
	has (see printSmalltalkOn:'s precondition-2 comment), which this does not
	change."

	| valueDef compiledDef |
	valueDef := CallAst classBodyValueDefNode.
	valueDef == nil ifTrue: [^ nil].
	compiledDef := CallAst functionBeingCompiled.
	(compiledDef == valueDef
		or: [(CallAst ___isTypeParamScope___: valueDef)
			and: [compiledDef notNil and: [valueDef ___bodyHolds___: compiledDef parent]]])
				ifFalse: [^ nil].
	^ self ___superArgZeroGuardName___

]

{ #category : 'Grail-super' }
CallAst >> ___superProbeSelector___ [
	"The module selector a zero-argument ``super()'' asks, at run time, for a
	binding of ``super'' that displaces the builtin: ___grailShadowedSuper___,
	the one-slot probe for a name patched on after the body compiled, or --
	in a module whose body binds the name (___superModuleBindingIsProbed___)
	-- ___grailBoundSuper___, which reads the binding wherever the module holds
	it.  The full read costs more on a miss, and only such a module pays it."

	^ self ___superModuleBindingIsProbed___
		ifTrue: [#'___grailBoundSuper___']
		ifFalse: [#'___grailShadowedSuper___']

]

{ #category : 'Grail-scoping' }
CallAst >> ___syntheticFrameCallOf___: aSymbol [
	"A zero-argument call of the builtin aSymbol (``globals'' / ``locals''),
	positioned at this call, for ___classBodyEvalExecCall___ to parent."

	| fn call |
	fn := NameAst new id: aSymbol; ctx: LoadAst basicNew; yourself.
	"The builtin's, whatever the program binds to the name (#2374)."
	call := BuiltinScopeCallAst new function: fn; arguments: Array new; keywords: Array new; yourself.
	fn setParent: call.
	fn setPositionFrom: self.
	call setPositionFrom: self.
	^ call

]

{ #category : 'Grail-Direct Calls' }
CallAst >> ___target: aTarget binds: aSymbol [
	"Does the assignment target aTarget bind the bare name aSymbol -- a name, or
	a tuple / list / starred nesting of names?  ``d[k] = v'' and ``o.a = v''
	bind nothing, even though they mention names."

	(aTarget isKindOf: NameAst) ifTrue: [^ aTarget id asSymbol == aSymbol].
	(aTarget isKindOf: StarredAst) ifTrue: [^ self ___target: aTarget value binds: aSymbol].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		^ aTarget elts anySatisfy: [:e | self ___target: e binds: aSymbol]].
	^ false

]

{ #category : 'Grail-traceback' }
CallAst >> ___tracebackBeginLine___ [
	"The method name's line when the position starts there
	(___startsAtMethodName___), else the call's own first line."

	^ self ___startsAtMethodName___
		ifTrue: [function ___tracebackBeginLine___]
		ifFalse: [beginLine]

]

{ #category : 'Grail-traceback' }
CallAst >> ___tracebackColumn___ [
	"The method name's column when the position starts there, else the
	call's own."

	^ self ___startsAtMethodName___
		ifTrue: [function ___tracebackColumn___]
		ifFalse: [self column]

]

{ #category : 'Grail-Accessing' }
CallAst >> arguments [

	^arguments

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> arguments: newValue [
	arguments := newValue

]

{ #category : 'Grail-other' }
CallAst >> attributeCallFastPathSelector [
	"Return the keyword-form Smalltalk selector to use for an
	attribute-call fast path, or nil if this call is not eligible.

	Eligibility requires all of:
	  * `function` is an `AttributeAst` (the `obj.method` shape).
	  * `function value` is a `NameAst` (the receiver is a static name,
	    not a chained expression).
	  * The receiver name resolves to a class in the Python dictionary
	    that is a subclass of `module`.
	  * No keyword arguments at the call site.
	  * The receiver class implements the candidate keyword-form selector
	    for the attribute name and arity (`attr`, `attr:`, `attr:_:`, …).

	Note: a local variable that shadows the receiver name (e.g.
	`import gemstone` binds `gemstone` as a local pointing at the
	gemstone instance) does NOT disable the fast path. At runtime the
	local holds the same instance the class would return, so the
	dispatch is identical. If the local is rebound to something else
	entirely (`gemstone = 5; gemstone.commit()`), the runtime send
	produces a `MessageNotUnderstood`, which is the correct
	`AttributeError`-equivalent behavior."

	| receiverName receiverClass candidate |

	self hasStarredArgument ifTrue: [^nil].
	(function isKindOf: AttributeAst) ifFalse: [^nil].
	(function value isKindOf: NameAst) ifFalse: [^nil].
	keywords isEmpty ifFalse: [^nil].
	receiverName := function value id.
	receiverClass := self class resolveModuleClassForName: receiverName.
	receiverClass ifNil: [^nil].
	candidate := self class fastPathSelectorForAttr: function ___mangledAttr___ arity: arguments size.
	((receiverClass methodDictForEnv: 1) includesKey: candidate) ifFalse: [^nil].
	"AT ZERO ARITY THE ``CALL'' AND THE ``READ'' ARE THE SAME SEND.

	``m.f(a)'' compiles to ``(m) f: a'', which no read could be confused with.
	With NO arguments the selector is the bare unary ``f'' -- exactly what
	``m.f'' emits -- so the two collapse, and whether that is right depends
	entirely on what the Smalltalk method DOES:

	  * a FUNCTION (os.getcwd, hashlib.md5, time.time) performs the work
	    and answers the result, so performing it IS calling it.  The collapse
	    is harmless and this path stays;
	  * a VALUE ACCESSOR answers something the caller then means to call, and
	    the collapse silently DROPS the call.  ``io.BufferedIOBase()'' answered
	    the CLASS where ``C := io.BufferedIOBase. C()'' answered an instance --
	    the same expression, two spellings, two answers.

	CATEGORY IS THE ONLY SIGNAL, AND IT IS OPT-IN ON PURPOSE.  An allowlist of
	function categories was tried first and is UNSOUND: real functions live in
	ad-hoc categories (os.getcwd in ``Grail-File and Directory Operations'',
	hashlib.md5 in ``Grail-Constructors''), so declining the fast path for
	everything unlisted broke them -- measured, not guessed.  The categories
	simply do not encode the distinction today.

	So a module DECLARES the accessors that answer a value, and only those
	decline.  Everything else compiles exactly as before, which makes this
	change additive rather than a reinterpretation of every module method.

	The cost of the collapse was 65 tests in test_sax alone: saxutils builds an
	``io.BufferedIOBase()'' by hand, and the class it got back reported a
	truthy ``closed'', so XMLGenerator over a BytesIO died with ``write to
	closed file'' about a stream that was open."
	(arguments isEmpty and: [self class ___isValueAccessorCategory___:
			(receiverClass categoryOfSelector: candidate environmentId: 1)])
		ifTrue: [^ nil].
	^ candidate

]

{ #category : 'Grail-other' }
CallAst >> attributeCallVarargsSelector [
	"Return the varargs selector `_name:kw:` for an attribute call
	on a module, or nil if not eligible.

	Same eligibility as `attributeCallFastPathSelector` except:
	  * Keywords ARE allowed (that's the whole point of varargs).
	  * The receiver class must have `_name:kw:` in env 1."

	| receiverName receiverClass candidate |
	(function isKindOf: AttributeAst) ifFalse: [^nil].
	(function value isKindOf: NameAst) ifFalse: [^nil].
	receiverName := function value id.
	receiverClass := self class resolveModuleClassForName: receiverName.
	receiverClass ifNil: [^nil].
	candidate := self class varargsSelectorForName: function ___mangledAttr___.
	((receiverClass methodDictForEnv: 1) includesKey: candidate) ifFalse: [^nil].
	^ candidate

]

{ #category : 'Grail-Class-Call Fast Path' }
CallAst >> bareCallClassNewSelector [
	"Return the env-1 `__new__` selector to use for a class-call fast path,
	or nil if not eligible.

	Eligibility:
	  * `function` is a `NameAst` (bare name like `bool`, not `obj.method`).
	  * No keyword arguments (kwargs class calls are not yet supported here
	    — none of the installed `__new__` methods take a `:kw:` form).
	  * The name is not shadowed by an enclosing-scope local.
	  * The name resolves in the Python dictionary to a class that is NOT
	    a `module` subclass (those use the module/attribute-call paths).
	  * The class implements the env-1 selector matching the call arity:
	      0 args → #__new__
	      1 arg  → #'__new__:'
	      N args → #'__new__:' followed by (N-1) `_:` keywords."

	| funcName cls candidate |
	(function isKindOf: NameAst) ifFalse: [^nil].
	keywords isEmpty ifFalse: [^nil].
	"A ``*args'' splat makes the arity unknown at compile time, so a fixed-arity
	``__new__:_:…'' selector cannot represent the call -- decline (like
	bareCallFastPathSelector) so it falls through to the generic
	``value: {args} value: kw'' form, whose printArgumentsArrayOn: splices the
	splat.  Without this ``range(*slice.indices(n))'' emitted the StarredAst
	stub's ``*-unpack not supported'' TypeError (test_slice test_indices)."
	self hasStarredArgument ifTrue: [^nil].
	funcName := function id.
	"Precise LEGB shadow check (see NameAst>>___pythonBindingShadows___:)
	 rather than the over-approximating isVariableIsDeclared: variables
	 walk -- a mere comprehension target elsewhere in the function must
	 not suppress this dispatch (the fallback emits a bare temp that is
	 nil outside the comprehension)."
	(function ___pythonBindingShadows___: funcName) ifTrue: [^nil].
	cls := self class resolveClassForName: funcName.
	cls ifNil: [^nil].
	"``bool(x)'' is TRUTH TESTING, and stays so even when x is a class
	object -- ``bool(dict)'' is True (test_bool.py test_types).  But
	Grail names constructor selectors by arity, so the emitted
	``__new__:'' would be the very selector CPython's allocation form
	``bool.__new__(bool)'' uses, where a leading ``bool'' IS the target
	class and the result is False (test_bool.py test_bool_new).  The two
	readings are indistinguishable once both are one-argument sends, so
	split them here: a literal call site emits the unambiguous
	``___truthOf___:'', leaving ``__new__:'' to mean allocation.
	Boolean class>>value:value: makes the same split for the indirect
	``f = bool; f(x)'' form."
	(cls == Boolean and: [arguments size = 1]) ifTrue: [^ #'___truthOf___:'].
	"The same split for a class that takes no arguments at all: its
	``__new__:'' is object's allocation form, so ``object(5)'' would send it
	with 5 as the class.  The generic form refuses (Object class >>
	___grailTakesNoArguments___)."
	(arguments notEmpty and: [cls ___grailTakesNoArguments___]) ifTrue: [^ nil].
	candidate := self class classNewSelectorForArity: arguments size.
	"Walk the metaclass chain so inherited __new__ methods are found
	(e.g. `set` inherits __new__ from frozenset). Direct method-dict
	lookup misses inherited selectors."
	(cls class whichClassIncludesSelector: candidate environmentId: 1)
		ifNil: [^nil].
	^ candidate

]

{ #category : 'Grail-other' }
CallAst >> bareCallFastPathSelector [
	"Return the Smalltalk selector to use for fixed-arity fast-path
	dispatch of this call, or nil if no fixed-arity match exists.

	Eligibility requires:
	  * `function` is a `NameAst` (a bare name like `abs`, not `obj.method`).
	  * No keyword arguments at the call site (kwargs go through varargs).
	  * `arguments size >= 1` (0-arg calls fall through to legacy or
	    varargs — the unary `name` selector is reserved for the legacy
	    block getter and cannot be repurposed as a 0-arg fast path
	    without confusing it with `f = name` block-fetch reads).
	  * The name is not shadowed by any enclosing-scope local.
	  * `builtins` has an env-1 method whose Smalltalk selector matches
	    the name and arity:
	      1 arg   → `name:`
	      2 args  → `name:_:`
	      N args  → `name:` followed by `(N-1)` `_:` keywords."

	| funcName nargs candidate memo |

	"While an IR doit is judged and built (ModuleAst >> ___irDoitRun:as:), the
	answer is kept per call: the walk and the build each ask it, more than
	once, and nothing it reads changes in between -- outside a class body,
	whose attribute names and class are the state that could.  Not for
	module or class code, which are judged and built as before."
	memo := SessionTemps current at: #'___grailIRDoitCallShapes___' otherwise: nil.
	"true until the doit's first bare call: most doits have none."
	memo == true ifTrue: [
		memo := IdentityKeyValueDictionary new.
		SessionTemps current at: #'___grailIRDoitCallShapes___' put: memo].
	(memo notNil and: [CallAst inClassBodyValueEmit not
		and: [CallAst classAttrNames isNil and: [CallAst classBeingCompiled isNil]]]) ifTrue: [
			| known |
			known := memo at: self otherwise: memo.
			known == memo ifFalse: [^ known].
			SessionTemps current removeKey: #'___grailIRDoitCallShapes___'.
			[known := self bareCallFastPathSelector]
				ensure: [SessionTemps current at: #'___grailIRDoitCallShapes___' put: memo].
			memo at: self put: known.
			^ known].

	"A doit under a ``__builtins__'' override must not bind a builtin at
	compile time -- see AbstractNode >> ___builtinsAreOverridden___."
	self ___builtinsAreOverridden___ ifTrue: [^nil].
	self hasStarredArgument ifTrue: [^nil].
	(function isKindOf: NameAst) ifFalse: [^nil].
	keywords isEmpty ifFalse: [^nil].
	funcName := function id.
	"Precise LEGB shadow check (see NameAst>>___pythonBindingShadows___:)
	 rather than the over-approximating isVariableIsDeclared: variables
	 walk -- a mere comprehension target elsewhere in the function must
	 not suppress this dispatch (the fallback emits a bare temp that is
	 nil outside the comprehension)."
	(function ___pythonBindingShadows___: funcName) ifTrue: [^nil].

	nargs := arguments size.
	nargs = 0 ifTrue: [^nil].
	candidate := self class fastPathSelectorForName: funcName arity: nargs.
	(self class builtinsHasFastPathSelector: candidate) ifFalse: [^nil].
	^ candidate

]

{ #category : 'Grail-other' }
CallAst >> bareCallVarargsSelector [
	"Return the Smalltalk selector to use for varargs fast-path dispatch
	of this call, or nil if no varargs match exists.

	The varargs selector convention is `_name:kw:` (one-underscore prefix
	plus the bare name with two keywords for positional + kwargs). Used
	for builtins that take a variable number of positional args (`print`,
	`zip`), or that need access to kwargs (`round(x, ndigits=2)`), or
	that have multiple supported arities (`pow(2, 3)` vs `pow(2, 3, 5)`).

	Eligibility requires:
	  * `function` is a `NameAst`.
	  * The name is not shadowed by an enclosing-scope local.
	  * `builtins` has an env-1 method `_name:kw:`."

	| funcName candidate |
	"See bareCallFastPathSelector -- same reason, same gate."
	self ___builtinsAreOverridden___ ifTrue: [^nil].
	(function isKindOf: NameAst) ifFalse: [^nil].
	funcName := function id.
	"Precise LEGB shadow check (see NameAst>>___pythonBindingShadows___:)
	 rather than the over-approximating isVariableIsDeclared: variables
	 walk -- a mere comprehension target elsewhere in the function must
	 not suppress this dispatch (the fallback emits a bare temp that is
	 nil outside the comprehension)."
	(function ___pythonBindingShadows___: funcName) ifTrue: [^nil].
	candidate := self class varargsSelectorForName: funcName.
	(self class builtinsHasFastPathSelector: candidate) ifFalse: [^nil].
	^ candidate

]

{ #category : 'Grail-Class Self-Send' }
CallAst >> classSelfSendSelector [
	"Return the selector for a self.method(args) call in class method context, or nil.

	Eligibility:
	  * classBeingCompiled is non-nil
	  * function is an AttributeAst whose value is a NameAst matching selfParameterName
	  * No keyword arguments (kwargs use varargs form)
	  * The attribute name is in classFunctionNames
	  * The attribute is NOT one of the varargs-shaped functions (those
	    compile to ``_name:kw:`` only; the fast path would otherwise
	    emit a unary send that lands on the BoundMethod-wrap DNU
	    fallback and break ``self.derive_key()`` in itsdangerous /
	    similar)."

	| attrName attrSym |

	self hasStarredArgument ifTrue: [^nil].
	(self class isInClassMethodContext) ifFalse: [^nil].
	(function isKindOf: AttributeAst) ifFalse: [^nil].
	(function value isKindOf: NameAst) ifFalse: [^nil].
	"The fast path sends to Smalltalk self, so the name has to BE the
	receiver, as the receiver read decides it (NameAst >>
	___irIsSelfReceiver___): not merely spelled like it.  A lambda or a nested
	def whose own first parameter is ``self'' (``f = lambda self: self.hi()''
	in a class body, ``def inner(self): return self.hi()'' in a method) has a
	local of that name, and a class-body read of it is no receiver at all --
	Smalltalk self is then the module instance, whose ``hi'' answered nil
	(#2366)."
	function value ___irIsSelfReceiver___ ifFalse: [^nil].
	attrName := function ___mangledAttr___.
	attrSym := attrName asSymbol.
	(self class classFunctionNames includes: attrSym) ifFalse: [^nil].
	((self class classVarargsFunctionNames notNil
		and: [self class classVarargsFunctionNames includes: attrSym])) ifTrue: [^nil].
	"A decorated def's compiled selector is the RAW function; the wrapper
	lives in the class dict, so this call must take the attribute path."
	((self class classDecoratedFunctionNames notNil
		and: [self class classDecoratedFunctionNames includes: attrSym])) ifTrue: [^nil].
	"A @property's getter compiles to a plain unary method, so fusing a CALL
	through self emits ``self kind: n'' -- the property's SETTER -- which a
	read-only property answers by raising ``property 'kind' of 'C' object has
	no setter''.  CPython loads the property's value and calls THAT, so this
	call takes the attribute path.  Only calls are affected: a plain read
	``self.kind'' is AttributeAst's, and still resolves to the getter."
	((self class classPropertyNames notNil
		and: [self class classPropertyNames includes: attrSym])) ifTrue: [^nil].
	keywords isEmpty ifFalse: [^nil].
	^ self class fastPathSelectorForAttr: attrName arity: arguments size

]

{ #category : 'Grail-Class Self-Send' }
CallAst >> classSelfSendVarargsSelector [
	"Return the varargs selector for a self.method(args, kw=val) call, or nil."

	| attrName candidate |

	self hasStarredArgument ifTrue: [^nil].
	(self class isInClassMethodContext) ifFalse: [^nil].
	(function isKindOf: AttributeAst) ifFalse: [^nil].
	(function value isKindOf: NameAst) ifFalse: [^nil].
	"Only for the receiver itself -- see classSelfSendSelector (#2366)."
	function value ___irIsSelfReceiver___ ifFalse: [^nil].
	attrName := function ___mangledAttr___.
	(self class classFunctionNames includes: attrName asSymbol) ifFalse: [^nil].
	"See classSelfSendSelector: a wrapped def must not be self-sent at all."
	((self class classDecoratedFunctionNames notNil
		and: [self class classDecoratedFunctionNames includes: attrName asSymbol]))
			ifTrue: [^nil].
	"Nor a @property, for the reason classSelfSendSelector gives: the varargs
	twin of that fusion sends ``_kind: { n } kw: nil'', the getter's own
	wrapper, which then refuses the argument its signature never had."
	((self class classPropertyNames notNil
		and: [self class classPropertyNames includes: attrName asSymbol]))
			ifTrue: [^nil].
	candidate := self class varargsSelectorForName: attrName.
	^ candidate

]

{ #category : 'Grail-Accessing' }
CallAst >> function [

	^function

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> function: newValue [
	function := newValue

]

{ #category : 'Grail-other' }
CallAst >> hasStarredArgument [
	"True when any positional argument is a ``*x`` splat.  Every
	fixed-arity fast path must decline such calls -- they print
	arguments individually, and StarredAst's stub raises at runtime.
	The legacy ``(load) value: {args} value: kw`` form handles splats
	via printArgumentsArrayOn:'s concatenation."

	^ arguments anySatisfy: [:each | each isKindOf: StarredAst]

]

{ #category : 'Grail-Class Self-Send' }
CallAst >> isSelfOrClsAttributeCallOutsideClassFunctions [
	"Return true for `self.X(args)` / `cls.X(args)` where, inside a
	class-method codegen context, X is NOT one of the class's own
	instance method names.  Such calls must NOT take the direct unary
	send fastpath (`((self) X args)`) because X is most likely a
	class-side attribute (e.g. ``set_class: type = list``) — the load
	has to flow through AttributeAst's ___pyAttrLoad___: dispatch so
	the metaclass class-side accessor is consulted."

	| attrName |
	(self class isInClassMethodContext) ifFalse: [^false].
	(function isKindOf: AttributeAst) ifFalse: [^false].
	(function value isKindOf: NameAst) ifFalse: [^false].
	(self class isSelfReference: function value id) ifFalse: [^false].
	attrName := function ___mangledAttr___.
	^ (self class classFunctionNames includes: attrName asSymbol) not

]

{ #category : 'Grail-Accessing' }
CallAst >> keywords [

	^keywords

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> keywords: newValue [
	keywords := newValue

]

{ #category : 'Grail-other' }
CallAst >> knownBuiltinName [
	"Return this call's function name as a Symbol if it is a NameAst whose
	name resolves to a known builtin (some env-1 method on the `builtins`
	class matches the base name) and is not shadowed by an enclosing-scope
	local. Returns nil otherwise.

	Used by codegen to decide whether a fast-path miss is an arity error
	on a known builtin (clean TypeError) or a genuinely unknown name
	(fall through to the legacy form, which today produces a GemStone
	`undefined symbol` compile error). See `knownBuiltinName`'s
	caller in `printSmalltalkOn:`."

	| funcName |
	(function isKindOf: NameAst) ifFalse: [^nil].
	funcName := function id.
	"Precise LEGB shadow check (see NameAst>>___pythonBindingShadows___:)
	 rather than the over-approximating isVariableIsDeclared: variables
	 walk -- a mere comprehension target elsewhere in the function must
	 not suppress this dispatch (the fallback emits a bare temp that is
	 nil outside the comprehension)."
	(function ___pythonBindingShadows___: funcName) ifTrue: [^nil].
	(NameAst isFastPathBuiltinName: funcName) ifFalse: [^nil].
	^ funcName

]

{ #category : 'Grail-Class-Call Fast Path' }
CallAst >> knownClassName [
	"Return the function name as a Symbol if it resolves to an eligible
	class with at least one env-1 `__new__` selector (any arity), or nil.

	Used for the class-call arity mismatch error: a call with the wrong
	number of arguments (or kwargs) to a known class generates a clean
	Python TypeError instead of falling through to the broken legacy
	`cls value: { args } value: kw` path.

	When kwargs are present at the call site AND the class implements
	a varargs ``_new:kw:`` (or ``___new__:kw:``) entry point, return
	nil so the legacy ``value:value:`` form fires — Object class's
	``value:value:`` routes kwargs-bearing class calls through
	``_new:kw:``.  Without this, ``dict(*args, **kwargs)`` would
	trip the arity-mismatch error even though dict.class has
	``_new:kw:``."

	| funcName cls metacls |
	(function isKindOf: NameAst) ifFalse: [^nil].
	funcName := function id.
	"Precise LEGB shadow check (see NameAst>>___pythonBindingShadows___:)
	 rather than the over-approximating isVariableIsDeclared: variables
	 walk -- a mere comprehension target elsewhere in the function must
	 not suppress this dispatch (the fallback emits a bare temp that is
	 nil outside the comprehension)."
	(function ___pythonBindingShadows___: funcName) ifTrue: [^nil].
	cls := self class resolveClassForName: funcName.
	cls ifNil: [^nil].
	"A class that takes no arguments has no arity to mismatch: the generic
	form says so in CPython's words (Object class >> ___grailTakesNoArguments___)."
	cls ___grailTakesNoArguments___ ifTrue: [^nil].
	metacls := cls class.
	keywords isEmpty ifFalse: [
		((metacls whichClassIncludesSelector: #'_new:kw:' environmentId: 1) notNil
			or: [(metacls whichClassIncludesSelector: #'___new__:kw:' environmentId: 1) notNil])
				ifTrue: [^nil].
	].
	"A VARARGS ``_new:kw:'' takes every positional arity too, so there is no
	mismatch to report: Object class >> value:value: hands it any arity its
	fixed ``__new__:'' forms lack.  BaseException is the case that needs it --
	``OSError(2, 's', 'f', None, 'g', 'h')'' was refused at compile time
	though CPython's BaseException keeps any number of arguments."
	(metacls whichClassIncludesSelector: #'_new:kw:' environmentId: 1) notNil
		ifTrue: [^nil].
	"Walk the metaclass chain (inherited __new__ counts)."
	(metacls whichClassIncludesSelector: #__new__ environmentId: 1)
		ifNotNil: [^funcName].
	(metacls whichClassIncludesSelector: #'__new__:' environmentId: 1)
		ifNotNil: [^funcName].
	(metacls whichClassIncludesSelector: #'__new__:_:' environmentId: 1)
		ifNotNil: [^funcName].
	(metacls whichClassIncludesSelector: #'__new__:_:_:' environmentId: 1)
		ifNotNil: [^funcName].
	^ nil

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> moduleSelfSendSelector [
	"Return the Smalltalk selector for a module self-send fast path, or nil.

	Eligibility:
	  * `moduleClassBeingCompiled` is non-nil (we are compiling a user module).
	  * `function` is a `NameAst` (bare name).
	  * The name is in `moduleFunctionNames` (it is a top-level def).
	  * No keyword arguments at the call site (kwargs use varargs).
	  * The call-site arity matches the function's fixed-arity selector,
	    OR the function has a varargs selector.

	We check `moduleFunctionNames` (an IdentitySet pre-computed before codegen)
	rather than the class method dict, because methods may not all be compiled
	yet when we generate source for inter-function calls."

	| funcName candidate |

	self hasStarredArgument ifTrue: [^nil].
	self class moduleClassBeingCompiled ifNil: [^nil].
	self ___classContextRefusesModuleSend___ ifTrue: [^nil].
	(function isKindOf: NameAst) ifFalse: [^nil].
	funcName := function id.
	(self class moduleFunctionNames includes: funcName) ifFalse: [^nil].
	"LEGB: a true local (or enclosing comprehension target) of the same
	 name shadows the top-level def -- the call must dispatch the local's
	 value, not self-send to the module method."
	(function ___localBindingShadows___: funcName) ifTrue: [^nil].
	keywords isEmpty ifFalse: [^nil].
	"Build the fixed-arity selector and verify it exists in the class's
	env-1 method dict. Functions defined with *args / **kwargs / defaults
	only have the `_name:kw:` varargs form, so a fixed-arity call to them
	must fall through to moduleSelfSendVarargsSelector below."
	candidate := self class fastPathSelectorForAttr: funcName arity: arguments size.
	((self class moduleClassBeingCompiled methodDictForEnv: 1) includesKey: candidate)
		ifFalse: [^nil].
	^ candidate

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> moduleSelfSendVarargsSelector [
	"Return the varargs selector `_name:kw:` for a module self-send, or nil.

	Same eligibility as `moduleSelfSendSelector` except keywords
	ARE allowed and we check for the varargs form."

	| funcName candidate |

	self hasStarredArgument ifTrue: [^nil].
	self class moduleClassBeingCompiled ifNil: [^nil].
	self ___classContextRefusesModuleSend___ ifTrue: [^nil].
	(function isKindOf: NameAst) ifFalse: [^nil].
	funcName := function id.
	(self class moduleFunctionNames includes: funcName) ifFalse: [^nil].
	"LEGB: a true local (or enclosing comprehension target) of the same
	 name shadows the top-level def (see moduleSelfSendSelector)."
	(function ___localBindingShadows___: funcName) ifTrue: [^nil].
	candidate := self class varargsSelectorForName: funcName.
	((self class moduleClassBeingCompiled methodDictForEnv: 1) includesKey: candidate)
		ifFalse: [^nil].
	^ candidate

]

{ #category : 'Grail-other' }
CallAst >> printArgumentsArrayOn: aStream [
	"Emit the positional arguments as a Smalltalk Array expression
	suitable for ``@env1:value:value:``.  In the common case (no
	``*x`` splat among the args) this is a brace literal
	``{a. b. c.}``.  When any argument is a StarredAst, splice its
	value's ``asArray`` into the list via ``,`` concatenation
	(grouping consecutive non-starred args into sub-array literals
	to keep the output compact).  Without this the StarredAst stub
	emitted a runtime TypeError that fired the moment Python source
	used ``f(*args)`` — pervasive in the jinja2 visitor pattern.

	Both go through ___printElementsArrayOf___:on:, which chunks a brace
	past the compiler's limits as a list display's does: a call of 2,500
	arguments was ``CompileError 1001, expression nesting too deep'' (#1540).
	For the same reason a RUN of plain arguments between splats is one array,
	not one ``,'' link per argument."

	| hasStar run |
	hasStar := arguments anySatisfy: [:each | each isKindOf: StarredAst].
	hasStar ifFalse: [^ self ___printElementsArrayOf___: arguments on: aStream].
	"Splat path: emit ``({} @env0:, {a. b.} @env0:, (splat @env0:___pyStarToArray___) ...)``.
	A LONE splat is checked as a call's instead, ``(splat
	@env0:___pyStarArgumentsFor___: f)'', the callee handed over for the
	refusal of a non-iterable to name -- see ___passesItsSplatWhole___.  Inject
	an empty seed so the result is always parenthesized.  ``@env0:,``
	dispatches the env-0 Array concatenation; bare ``,`` would resolve to env-1
	where Array has no comma method."
	aStream nextPutAll: '({} '.
	run := OrderedCollection new.
	arguments do: [:each |
		(each isKindOf: StarredAst)
			ifTrue: [
				run isEmpty ifFalse: [
					aStream nextPutAll: '@env0:, '.
					self ___printElementsArrayOf___: run asArray on: aStream.
					aStream space.
					run := OrderedCollection new].
				aStream nextPutAll: '@env0:, ('.
				each value printSmalltalkWithParenthesisOn: aStream.
				self ___passesItsSplatWhole___
					ifTrue: [
						aStream nextPutAll: ' @env0:___pyStarArgumentsFor___: '.
						self printCalleeOrNilOn: aStream.
						aStream nextPutAll: ') ']
					ifFalse: [aStream nextPutAll: ' @env0:___pyStarToArray___) ']]
			ifFalse: [run add: each]].
	run isEmpty ifFalse: [
		aStream nextPutAll: '@env0:, '.
		self ___printElementsArrayOf___: run asArray on: aStream.
		aStream space].
	aStream nextPut: $).

]

{ #category : 'Grail-other' }
CallAst >> printArityMismatchErrorOn: aStream forName: aSymbol [
	"Emit a TypeError raise expression for a call to a known builtin
	whose arity or kwarg shape does not match any installed selector.
	The compiled code, when executed, raises a Python TypeError that
	identifies the call site cleanly.

	See docs/Rewrite_Dispatch_Model.md. Without this branch, calls like
	`abs(1, 2)` would fall through to the legacy bare-name form and
	(with `builtins` no longer in the symbol list) produce a confusing
	GemStone `undefined symbol abs` compile error. Instead they produce
	a Python TypeError describing the mismatch.

	The message includes the function name, the positional arg count,
	and the keyword arg count, but not the expected arity (computing
	that would require enumerating all selectors on builtins matching
	the base name).

	A global that hides the builtin at run time is called instead (#3794)."

	self ___doitShadowProbeName___ ifNotNil: [:shadow |
		^ self printGlobalShadowProbeOn: aStream name: shadow then: [
			self ___printArityMismatchErrorOn___: aStream forName: aSymbol]].
	self ___printArityMismatchErrorOn___: aStream forName: aSymbol

]

{ #category : 'Grail-other' }
CallAst >> printAttributeCallFastPathOn: aStream selector: aSelector [
	"Emit a direct keyword send for an attribute call:
		((receiver) attr: arg1 _: arg2 _: arg3 ...)
	or, for 0-arg methods:
		((receiver) attr)
	The receiver expression is `function value` (the AttributeAst's
	value, which `attributeCallFastPathSelector` has already verified
	is a static NameAst resolving to a module class)."

	| attrName nargs |
	attrName := function ___mangledAttr___ asString.
	nargs := arguments size.
	aStream nextPut: $(.
	function value printSmalltalkWithParenthesisOn: aStream.
	aStream space; nextPutAll: attrName.
	nargs = 0 ifTrue: [
		aStream nextPut: $).
		^ self
	].
	aStream nextPut: $:; space.
	(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
	2 to: nargs do: [:i |
		aStream nextPutAll: ' _: '.
		(arguments at: i) printSmalltalkWithParenthesisOn: aStream.
	].
	aStream nextPut: $)

]

{ #category : 'Grail-other' }
CallAst >> printAttributeCallVarargsOn: aStream selector: aSelector [
	"Emit a varargs send for an attribute call:
		((receiver) _name: { arg1. arg2. } kw: kwargDict)"

	| attrName |
	attrName := function ___mangledAttr___ asString.
	aStream nextPut: $(.
	function value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: ' _'; nextPutAll: attrName; nextPutAll: ': '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: '.
	self printKeywordsDictOn: aStream.
	aStream nextPut: $)

]

{ #category : 'Grail-other' }
CallAst >> printBareCallClassNewDirectOn: aStream selector: aSelector [
	"The unconditional class-call fast path -- the then-branch of the probe:
	  0-arg: `(cls @env1:__new__)`
	  1-arg: `(cls @env1:__new__: arg)`
	  N-arg: `(cls @env1:__new__: arg1 _: arg2 _: ...)`

	Receiver is the bare class name (`function id`); the symbol-list lookup
	at compile time resolves it to the appropriate GemStone class."

	| funcName nargs base colonIdx |
	funcName := function id asString.
	nargs := arguments size.
	"Emit the selector bareCallClassNewSelector actually chose instead of
	hard-coding ``__new__''.  It is ``__new__'' for every class but bool,
	which is routed to ``___truthOf___:'' so that a one-argument call site
	cannot be mistaken for CPython's ``bool.__new__(bool)'' allocation
	form (see bareCallClassNewSelector).  Only the base name is taken
	here; the ``: arg _: arg'' tail below already encodes the arity."
	base := aSelector asString.
	colonIdx := base indexOf: $:.
	colonIdx > 0 ifTrue: [base := base copyFrom: 1 to: colonIdx - 1].
	aStream nextPut: $(.
	self ___printBuiltinReceiver___: funcName on: aStream.
	aStream nextPutAll: ' @env1:'; nextPutAll: base.
	nargs = 0 ifTrue: [
		aStream nextPut: $).
		^ self
	].
	aStream nextPut: $:; space.
	(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
	2 to: nargs do: [:i |
		aStream nextPutAll: ' _: '.
		(arguments at: i) printSmalltalkWithParenthesisOn: aStream.
	].
	aStream nextPut: $)

]

{ #category : 'Grail-Class-Call Fast Path' }
CallAst >> printBareCallClassNewOn: aStream selector: aSelector [
	"A class call takes the SAME runtime-globals probe its function siblings
	take.  CPython's LOAD_GLOBAL reads the module's own globals before
	builtins, so ``tuple = lambda x: 'tuple''' at module level shadows the type
	for every call in that module -- and the fixed-arity and varargs builtin
	paths already probe for exactly that (___moduleGlobalShadowName___).  This
	one did not, so of ``all(...)'', ``any(...)'' and ``tuple(...)'' the first
	two honoured the shadow and the third quietly built a real tuple.
	test_builtin's test_all_any_tuple_optimization overrides all three together
	and compares the three answers, which is how the odd one out shows."

	| shadow |
	shadow := self ___moduleGlobalShadowName___.
	shadow isNil ifTrue: [
		^ self printBareCallClassNewDirectOn: aStream selector: aSelector].
	^ self printGlobalShadowProbeOn: aStream name: shadow then: [
		self printBareCallClassNewDirectOn: aStream selector: aSelector]

]

{ #category : 'Grail-other' }
CallAst >> printBareCallDirectOn: aStream selector: aSelector [
	"The unconditional builtins send -- the then-branch of the probe above, and
	the whole emit where no probe applies."

	| funcName |
	funcName := function id asString.
	aStream nextPut: $(.
	self ___printBuiltinReceiver___: '((Python @env0:at: #builtins) @env0:___instance___)' on: aStream.
	aStream space; nextPutAll: funcName; nextPut: $:; space.
	(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
	2 to: arguments size do: [:i |
		aStream nextPutAll: ' _: '.
		(arguments at: i) printSmalltalkWithParenthesisOn: aStream.
	].
	aStream nextPut: $)

]

{ #category : 'Grail-other' }
CallAst >> printBareCallFastPathOn: aStream selector: aSelector [
	"Emit a fixed-arity keyword send to the builtins instance:
		((builtins instance) funcName: arg1 _: arg2 _: arg3 ...)
	`builtins` resolves to the class via the symbol list (Python dict);
	`instance` is the env-1 class method that returns the singleton.

	Inside a user module the send is wrapped in the runtime-globals probe --
	see ___moduleGlobalShadowName___ for why CPython requires it."

	| shadow |
	shadow := self ___moduleGlobalShadowName___.
	shadow isNil ifTrue: [
		^ self printBareCallDirectOn: aStream selector: aSelector].
	^ self printGlobalShadowProbeOn: aStream name: shadow then: [
		self printBareCallDirectOn: aStream selector: aSelector]

]

{ #category : 'Grail-other' }
CallAst >> printBareCallVarargsDirectOn: aStream selector: aSelector [
	"The unconditional varargs builtins send -- the then-branch of the probe."

	| funcName |
	funcName := function id asString.
	aStream nextPut: $(.
	self ___printBuiltinReceiver___: '((Python @env0:at: #builtins) @env0:___instance___)' on: aStream.
	aStream nextPutAll: ' _'; nextPutAll: funcName; nextPutAll: ': '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: '.
	self printKeywordsDictOn: aStream.
	aStream nextPut: $)

]

{ #category : 'Grail-other' }
CallAst >> printBareCallVarargsOn: aStream selector: aSelector [
	"Emit a varargs send to the builtins instance:
		((builtins instance) _funcName: { arg1. arg2. } kw: kwargDict)
	The receiver method takes (positionalArray, keywordsDict) — same
	calling convention as the legacy block form, but as a real method
	with a fixed selector instead of a SymbolDictionary lookup.

	Wrapped in the runtime-globals probe inside a user module, exactly as the
	fixed-arity twin is -- ``print'' is varargs, and shadowing it from globals()
	is as legal as shadowing ``len''."

	| shadow |
	shadow := self ___moduleGlobalShadowName___.
	shadow isNil ifTrue: [
		^ self printBareCallVarargsDirectOn: aStream selector: aSelector].
	^ self printGlobalShadowProbeOn: aStream name: shadow then: [
		self printBareCallVarargsDirectOn: aStream selector: aSelector]

]

{ #category : 'Grail-other' }
CallAst >> printBareEvalExecOn: aStream [
	"Emit the compile-time rewrite of a bare single-argument ``eval(expr)'' /
	``exec(src)'' in a FUNCTION body (no explicit globals/locals) as
	``eval(expr, globals(), locals())'', which is what CPython's bare call
	means: the source reads the function's locals, then the module's globals.

	The two go in SEPARATELY (#3584).  They used to be one merged copy, so
	locals(), vars() and dir() in the source listed every module global,
	globals() listed the function's locals, and a def in exec'd source found
	the function's locals as globals, which CPython's does not.

	The locals are the snapshot the locals() rewrite builds (___buildLocals___),
	so what the source binds is never seen by the function.  The globals are
	the module's live view, through builtins ___evalGlobalsFor___:, which
	tolerates a receiver that is no module.

	The caller (printSmalltalkOn: section 0c) guarantees a NameAst eval/exec, a
	single positional, no keywords, and function scope, a comprehension, or a
	doit's top level."

	| fn scope |
	fn := CallAst functionBeingCompiled.
	aStream nextPutAll: '(((Python @env0:at: #builtins) @env0:___instance___) _'.
	aStream nextPutAll: function id asString.
	aStream nextPutAll: ': { '.
	(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: '. '.
	"The receiver globals() uses, not ___moduleStoreReceiverExpr___, so a DOIT
	names its symbol-list scope.  The module-store receiver inside a CLASS
	METHOD is ``<ModuleClass> @env0:___instance___'' -- and an exec'd source has
	no module class, so compiling a method that called eval() or exec() died
	with an uncatchable ``UndefinedObject does not understand #name'': pytest's
	and pyparsing's own test suites stopped there, mid-collection.  In a plain
	function of exec'd code it was a nil ``self'', and the evaluated source
	could not see the exec's globals."
	aStream
		nextPutAll: '(((Python @env0:at: #builtins) @env0:___instance___) ___evalGlobalsFor___: ';
		nextPutAll: self ___globalsOnlyViewReceiverExpr___;
		nextPutAll: '). '.
	"A LAMBDA's own frame, not the def it is written in (#2326's eval
	sibling); a comprehension in a CLASS body is a scope of its own, whose
	locals are its targets, not the enclosing def's names (#2341).  MODULE
	SCOPE reaches here from inside a comprehension, whose locals() is the
	module's names with the targets over them, or at the top level of a DOIT,
	whose locals() is the mapping exec() or eval() was handed: what an inner
	exec() binds there the doit's source reads (#3616)."
	scope := self ___frameScope___.
	(scope isKindOf: LambdaAst)
		ifTrue: [self printLambdaLocalsSnapshotOn: aStream lambda: scope]
		ifFalse: [
			(scope isKindOf: ClassDefAst)
				ifTrue: [
					self ___printCompTargetLocalsOn___: aStream
						names: self ___enclosingComprehensionTargetNames___]
				ifFalse: [
					(fn isNil and: [self ___enclosingComprehensionTargetNames___ isEmpty]) ifTrue: [
						aStream
							nextPutAll: self ___localsOnlyViewExpr___;
							nextPutAll: '. } kw: nil)'.
						^ self].
					fn isNil
						ifTrue: [
							aStream
								nextPutAll: '(((Python @env0:at: #builtins) @env0:___instance___) ___evalScopeFor___: ';
								nextPutAll: self ___localsViewReceiverExpr___;
								nextPutAll: ' locals: '.
							self ___printCompTargetLocalsOn___: aStream
								names: self ___enclosingComprehensionTargetNames___.
							aStream nextPutAll: ')']
						ifFalse: [self printFunctionLocalsSnapshotOn: aStream]]].
	aStream nextPutAll: '. } kw: nil)'

]

{ #category : 'Grail-other' }
CallAst >> printCalleeOrNilOn: aStream [
	"The callee a call's argument errors name -- a keyword given twice, a
	``*'' operand that is not iterable -- when it is a plain NAME, one that can
	be read a second time for free and without effect, as
	printKwargsSplatCheckOn: hands it over; else nil, and the message starts
	without it."

	(function isKindOf: NameAst) ifFalse: [^ aStream nextPutAll: 'nil'].
	function printSmalltalkWithParenthesisOn: aStream

]

{ #category : 'Grail-super' }
CallAst >> printClassBodyLambdaSuperOn: aStream lambda: aLambda [
	"A zero-argument ``super()'' in a lambda written in a class body
	(___classBodyLambdaOfSuper___), inside the run-time shadow probe every
	zero-argument super() gets (___printShadowableSuperOn___:arm:).  The arm is
	___emitClassBodyLambdaSuperProxyWith___:lambda:, which the IR-built
	method-local class helper writes too."

	self ___printShadowableSuperOn___: aStream arm: [
		self ___emitClassBodyLambdaSuperProxyWith___: (ClassBuildTextEmitter on: aStream)
			lambda: aLambda]

]

{ #category : 'Grail-other' }
CallAst >> printClassBodyLocalsOn: aStream [
	"Emit the 0-arg ``locals()'' rewrite for a call INSIDE A CLASS BODY: a
	mapping of the names the class body has bound so far, in source order,
	CONNECTED to the class so that a write through it binds a class attribute.

	That is what CPython reports there.  A class body executes as a namespace
	rather than a function, so its locals() is the mapping being built into the
	class -- NOT the enclosing function's locals, which is what Grail answered
	before (a class body cannot even see those: Python skips class scope when
	resolving a free variable, so ``x'' from an enclosing def is precisely the
	name that must NOT appear).  test_scope's testLocalsClass asserts exactly
	that absence:

	    def f(x):
	        class C:
	            y = x
	            def m(self): return x
	            z = list(locals())      # ['y', 'm'] -- 'x' must not be here

	``bound so far'' is a RUNTIME fact: the class keeps the order its body
	binds names in as the body runs (object >> ___classBodyBindingOrder___), so
	a name bound in a ``try'', ``for'' or ``except'', or through an earlier
	locals() write, is listed, a deleted one is not, and a name bound LATER in
	the body is correctly absent.  The values of the names a statement before
	the call binds (CallAst classBodyBoundNames) are read by letting a NameAst
	compile itself under the live class-body context, which routes a sibling
	def to a BoundMethod and a plain attribute to the class store -- the same
	expressions any other class-body reference emits.

	Grail's class bodies compile to static attribute stores rather than
	executing into a real mapping, so the entries are a SNAPSHOT -- an instance
	held across statements does not grow as the body binds more names.  The
	WRITES are connected even so: the answer is a ClassBodyLocals bound to the
	class under construction, whose __setitem__/__delitem__ bind and unbind the
	class attribute (test_scope's testClassAndGlobal and
	testClassNamespaceOverridesClosure).  See ClassBodyLocals' class comment for
	what stays snapshot-shaped and docs/Class_Body_Namespace.md for what closing
	that would take.

	Two SHAPE differences from CPython, both deliberate.  The implicit
	``__module__'' / ``__qualname__'' / ``__firstlineno__'' entries CPython
	seeds a class namespace with are absent -- they are not names the body
	binds, and emitting two of the three would be no closer to CPython than
	emitting none (#2346).  The order is otherwise a dict's: the order the body
	first bound each name in, a name bound again after a ``del'' at the end."

	"Written through a ClassBuildEmitter, which the IR-built method-local class
	helper shares (___emitClassBodyLocalsWith___:, plan P3.6)."
	^ self ___emitClassBodyLocalsWith___: (ClassBuildTextEmitter on: aStream)

]

{ #category : 'Grail-Class Self-Send' }
CallAst >> printClassSelfSendOn: aStream selector: aSelector [
	"Emit a self-send: (self method: arg1 _: arg2 ...)

	With no argument the send is also what a subclass's @property of the name
	answers to, its getter, and that ran it: ``self.k()'' in A's method answered
	the value of B's property k instead of calling it.  So it asks first, as a
	direct call of an inherited name does (___directCallMayReadProperty___):
	    ((self ___respondsTo___: #'method:')
	        ifTrue: [self ___directCallPaired___: #'method'] ifFalse: [self method])
	The question costs about 12 ns, and only a class with ``method:'' as well
	-- every property has it -- goes on to ask who wrote ``method''.  The other
	spellings need no question: ``method:'' tells a call from a store itself,
	and the property's class forwards the rest (Object class >>
	___grailInstallPropertyCallForwarders___)."

	| attrName nargs |
	attrName := function ___mangledAttr___ asString.
	nargs := arguments size.
	self ___directCallMayReadProperty___ ifTrue: [
		aStream
			nextPutAll: '((self @env1:___respondsTo___: #'''; nextPutAll: attrName;
			nextPutAll: ':'') ifTrue: [self @env1:___directCallPaired___: #'''; nextPutAll: attrName;
			nextPutAll: '''] ifFalse: [self '; nextPutAll: attrName; nextPutAll: '])'.
		^ self].
	aStream nextPutAll: '(self '.
	aStream nextPutAll: attrName.
	nargs = 0 ifTrue: [
		aStream nextPut: $).
		^ self
	].
	aStream nextPut: $:; space.
	(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
	2 to: nargs do: [:i |
		aStream nextPutAll: ' _: '.
		(arguments at: i) printSmalltalkWithParenthesisOn: aStream.
	].
	aStream nextPut: $)

]

{ #category : 'Grail-Class Self-Send' }
CallAst >> printClassSelfSendVarargsOn: aStream selector: aSelector [
	"Emit a varargs self-send: (self _method: { args } kw: kwargs)"

	| attrName |
	attrName := function ___mangledAttr___ asString.
	aStream nextPutAll: '(self _'.
	aStream nextPutAll: attrName; nextPutAll: ': '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: '.
	self printKeywordsDictOn: aStream.
	aStream nextPut: $)

]

{ #category : 'Grail-Direct Calls' }
CallAst >> printDirectAttributeCallOn: aStream selector: aSelector [
	"Emit the direct keyword send for an attribute call:
	    ((receiver) attr: arg1 _: arg2 ...)     or     ((receiver) attr)
	Same shape as printAttributeCallFastPathOn:selector:, for a receiver that
	could NOT be resolved at compile time.  A zero-argument call on ``self''
	looks for a property first (___directCallMayReadProperty___):
	    ((self ___respondsTo___: #'attr:')
	        ifTrue: [self ___directCallPaired___: #'attr'] ifFalse: [self attr])"

	| attrName nargs |
	attrName := function ___mangledAttr___ asString.
	nargs := arguments size.
	self ___directCallMayReadProperty___ ifTrue: [
		| recv |
		recv := PrettyWriteStream on: Unicode7 new.
		function value printSmalltalkWithParenthesisOn: recv.
		recv := recv contents.
		aStream
			nextPutAll: '(('; nextPutAll: recv;
			nextPutAll: ' @env1:___respondsTo___: #'''; nextPutAll: attrName;
			nextPutAll: ':'') ifTrue: ['; nextPutAll: recv;
			nextPutAll: ' @env1:___directCallPaired___: #'''; nextPutAll: attrName;
			nextPutAll: '''] ifFalse: ['; nextPutAll: recv;
			space; nextPutAll: attrName; nextPutAll: '])'.
		^ self].
	aStream nextPut: $(.
	function value printSmalltalkWithParenthesisOn: aStream.
	aStream space; nextPutAll: attrName.
	nargs = 0 ifTrue: [
		aStream nextPut: $).
		^ self].
	aStream nextPut: $:; space.
	(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
	2 to: nargs do: [:i |
		aStream nextPutAll: ' _: '.
		(arguments at: i) printSmalltalkWithParenthesisOn: aStream].
	aStream nextPut: $)

]

{ #category : 'Grail-other' }
CallAst >> printFunctionLocalsSnapshotOn: aStream [
	"Emit ``((builtins instance) ___buildLocals___: { {name. value}. ... })'' --
	a pair-array snapshot of every name in the enclosing FUNCTION scope, which
	builtins ___buildLocals___: turns into a dict (dropping still-unbound names,
	whose Smalltalk value is nil).  Shared body of the locals()/vars() rewrite
	(printLocalsCallOn:) and the bare eval()/exec() caller-locals injection
	(printBareEvalExecOn:).  MUST be called only in function scope
	(CallAst functionBeingCompiled not nil -- both callers guard this;
	printBareEvalExecOn: takes its module-scope-inside-a-comprehension case
	through ___printCompTargetLocalsOn___:names: instead).

	EVERY KEY IS THE NAME THE PROGRAM WRITES (NameAst class >>
	___writtenSpellingOf___:), not the scope's spelling of it: a ``_'' is
	``___unused___'' to the scope and was keyed so (#3087).  A bare eval() or
	exec() seeded from this dict still finds it, because the seeding puts each
	key under its doit-scope spelling (builtins >> ___seedDoitScope___:from:,
	NameAst class >> doitScopeNameFor:), which for ``_'' is ``___unused___''
	again -- the spelling the doit's own parse reads."

	| fn names |
	fn := CallAst functionBeingCompiled.
	names := CallAst ___snapshotOrderOf___: fn body variables.
	aStream nextPutAll: '(((Python @env0:at: #builtins) @env0:___instance___) ___buildLocals___: { '.
	"FREE VARIABLES first -- CPython's locals() reports a function's free
	variables alongside its own locals, and Grail listed only the locals, so
	``locals()'' in a closure dropped every name inherited from an enclosing
	def (test_scope testLocalsFunction) and a bare ``eval'' built on this same
	snapshot could not see one either (testEvalFreeVars).  Emitted as the bare
	Smalltalk temp name, which is exactly how NameAst compiles a free-variable
	READ in this block -- the nested def is a Smalltalk block closed over the
	enclosing block's temps, so the name is already in lexical scope."
	(CallAst ___freeVariableNamesFor___: fn) do: [:each |
		aStream
			nextPutAll: '{ ''';
			nextPutAll: (NameAst ___writtenSpellingOf___: each);
			nextPutAll: '''. '.
		"Resolved AS AT THE CALL SITE (inside the function body), not as the
		bare identifier: a free variable that is the self/cls parameter of an
		enclosing class-body def compiles to Smalltalk ``self'', a reserved
		name to its transport temp, and so on -- see
		___emitFreeVariableRead___:parent:on:."
		CallAst ___emitFreeVariableRead___: each asSymbol parent: fn body on: aStream.
		aStream nextPutAll: ' }. '].
	names do: [:each |
		(CallAst isSelfReference: each)
			ifTrue: [
				"Real-method compile: the self/cls parameter IS Smalltalk self."
				aStream nextPutAll: '{ '''; nextPutAll: each asString; nextPutAll: '''. self }. ']
			ifFalse: [
				"A reserved name -- ``self'' in a module function, ``super'' as
				a local -- lives in its transport temp, a parameter and a body
				local alike (FunctionDefAst >> transportParamName:, NameAst's
				reserved-name rename); any other name is its own temp.  A
				reserved body local used to be left out (#3143)."
				aStream
					nextPutAll: '{ ''';
					nextPutAll: (NameAst ___writtenSpellingOf___: each);
					nextPutAll: '''. ';
					nextPutAll: (NameAst ___transportIdentifierFor___: each);
					nextPutAll: ' }. ']].
	"COMPREHENSION TARGETS LAST, so they shadow a same-named function local --
	they are the innermost scope.  Only the comprehensions this call sits
	INSIDE contribute (see ___enclosingComprehensionTargetNames___); a comp
	target is not a local of the enclosing function, so a locals() elsewhere in
	the body must not see it.  Each is a block temp of the comprehension's own
	emitted block, so the bare identifier reaches it, and ___buildLocals___:
	drops any that is still nil."
	self ___enclosingComprehensionTargetNames___ do: [:each |
		aStream
			nextPutAll: '{ ''';
			nextPutAll: (NameAst ___writtenSpellingOf___: each);
			nextPutAll: '''. ';
			nextPutAll: each asString;
			nextPutAll: ' }. '].
	aStream nextPutAll: '})'

]

{ #category : 'Grail-Global Shadow Probe' }
CallAst >> printGlobalShadowProbeOn: aStream name: aName then: aBlock [
	"Wrap a builtin-call emit in the runtime-globals probe:

		((self @env0:dynamicInstVarAt: #'len') isNil
			ifTrue: [ <the direct builtins send> ]
			ifFalse: [(self @env0:dynamicInstVarAt: #'len')
				@env1:___pyCallValue___: { args } kw: kw])

	NO BLOCK ACTIVATION AND NO ALLOCATION ON THE COMMON PATH.  ``ifTrue:ifFalse:''
	on literal blocks is inlined by GemStone's source compiler, so an unshadowed
	call costs one dynamicInstVarAt: probe and an isNil test on top of the send it
	already made -- this sits at the hottest emit in the language, so a shape that
	added a frame would trade recursion depth for the fix.  The module self-send
	twin (printModuleSelfSendOn:) passes its probe as a BLOCK PARAMETER; that is
	sound there and would be here too, but only because GemStone inlines a
	literal-block ``value:'' -- writing the test as a plain conditional needs no
	such guarantee.

	THE SLOT IS READ TWICE ON THE SHADOWED BRANCH, deliberately: it keeps the
	probe out of a temp (which would widen every compiled method's frame) and the
	second read only happens on the rare path that a shadow actually exists.

	The ARGUMENTS ARE PRINTED ONCE PER BRANCH, as the module self-send twin does
	and for the same reason -- only one branch runs, so each is still evaluated at
	most once.  The cost is generated SOURCE, which doubles per nested probed
	call; measured over the stdlib corpus that is a few per cent, because real
	nesting is shallow and the duplicated text is usually a bare name."

	| recv |
	self ___doitShadowProbeName___ ifNotNil: [
		aStream nextPutAll: '((___pyShadows___ @env0:== nil or: [(___pyShadows___ @env0:___globalNamed___: #'''.
		aStream nextPutAll: aName; nextPutAll: ''') @env0:== nil]) ifTrue: ['.
		aBlock value.
		aStream nextPutAll: '] ifFalse: [(___pyShadows___ @env0:___globalNamed___: #'''.
		aStream nextPutAll: aName; nextPutAll: ''') @env1:___pyCallValue___: '.
		self printArgumentsArrayOn: aStream.
		aStream nextPutAll: ' kw: '.
		self printKeywordsDictOn: aStream.
		aStream nextPutAll: '])'.
		^ self].
	"``self'' inside the module body and its top-level defs, the module singleton
	spelled out inside a user class METHOD -- where self is the Python instance.
	The same helper the ``global x'' store uses, and getting this wrong is not a
	compile error: ``self dynamicInstVarAt:'' on a Python instance simply answers
	nil, so the probe would silently never fire."
	recv := self ___moduleStoreReceiverExpr___.
	aStream nextPutAll: '(('; nextPutAll: recv.
	aStream nextPutAll: ' @env0:dynamicInstVarAt: #'''.
	aStream nextPutAll: (NameAst ___bindingKeyFor___: aName).
	aStream nextPutAll: ''') isNil ifTrue: ['.
	aBlock value.
	aStream nextPutAll: '] ifFalse: [('; nextPutAll: recv.
	aStream nextPutAll: ' @env0:dynamicInstVarAt: #'''.
	aStream nextPutAll: (NameAst ___bindingKeyFor___: aName).
	aStream nextPutAll: ''') @env1:___pyCallValue___: '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: '.
	self printKeywordsDictOn: aStream.
	aStream nextPutAll: '])'

]

{ #category : 'Grail-other' }
CallAst >> printKeywordsDictOn: aStream [
	"Emit the kwargs expression for a varargs ``_name: ... kw: <expr>``
	call.  Three cases:

	- Empty keywords list → ``nil`` (no kwargs).
	- Exactly one **splat (KeywordAst with arg=nil) and nothing else →
	  the splatted expression directly (no wrapping dict).  This is
	  the common case ``f(*args, **kwargs)`` from forwarder patterns
	  like jinja2's NodeVisitor.visit; without this the splat would
	  be wrapped as ``{nil → kwargs}`` and the receiver would see a
	  single bogus #nil-keyed entry instead of the actual kwargs.
	- Otherwise → a fresh PyDict built in source order, each **splat
	  merged into it refusing a keyword given twice, as CPython does.

	Either way a dict that holds a **splat's keys is handed over through
	___asCallKeywords___ (AbstractDictionary), which refuses a key that is no
	str, as CPython does once the merge is done, and copies one whose keys can
	run code as binding compares them.  Named keywords alone need neither."

	| afterSplat hasSplat |

	keywords isEmpty ifTrue: [
		aStream nextPutAll: 'nil'.
		^ self
	].
	(keywords size = 1 and: [keywords first name isNil]) ifTrue: [
		"Checked to be a mapping -- see object >> ___pyKwargsSplatFor___:."
		aStream nextPutAll: '(('.
		keywords first value printSmalltalkWithParenthesisOn: aStream.
		self printKwargsSplatCheckOn: aStream.
		aStream nextPutAll: ') @env1:___asCallKeywords___)'.
		^ self
	].
	"Build with Python ``str'' (Smalltalk String) keys to match
	CPython's kwargs semantics — internal Grail extraction in
	FunctionDefAst's printPositionalUnpackingOn: and the kwonly
	dispatch path likewise use String lookups, and user code that
	does ``kwargs['name']'' / ``kwargs.get('name')'' sees the
	expected string keys.

	Use **KeyValueDictionary**, not IdentityKeyValueDictionary —
	identity-keyed dicts compare with ``=='', which only works for
	interned Symbol literals.  String literals are NOT interned
	(``'foo' == 'foo''' is false even though ``'foo' = 'foo''' is
	true), so a call-site ``at: 'name''' and a callee
	``includesKey: 'name''' would miss in an Identity dict.  Use
	``=''-keyed KeyValueDictionary instead.  PyDict (an ordered
	KeyValueDictionary subclass) so **kwargs / dict(**kw) preserve
	keyword order (docs/Ordered_Dict.md)."
	"A keyword given twice -- named and in a ``**m'', or in two of them -- is
	CPython's TypeError, as DICT_MERGE raises it: a ``**m'' is merged checking
	each of its keys (___pyMergeKeywords___:for:), and a named keyword after
	one is put checking that it is not there yet.  A named keyword before any
	``**'' cannot meet another: the parser refuses a name given twice."
	afterSplat := false.
	hasSplat := keywords anySatisfy: [:kwAst | kwAst name isNil].
	hasSplat ifTrue: [aStream nextPut: $(].
	aStream nextPutAll: '((PyDict @env0:new)'.
	keywords do: [:kwAst |
		kwAst name
			ifNotNil: [
				afterSplat
					ifTrue: [
						aStream nextPutAll: ' @env1:___pyKeyword___: '''; nextPutAll: kwAst name asString; nextPutAll: ''' put: '.
						kwAst value printSmalltalkWithParenthesisOn: aStream.
						aStream nextPutAll: ' for: '.
						self printCalleeOrNilOn: aStream]
					ifFalse: [
						aStream nextPutAll: ' @env0:at: '''; nextPutAll: kwAst name asString; nextPutAll: ''' put: '.
						kwAst value printSmalltalkWithParenthesisOn: aStream].
				aStream nextPut: $;.
			]
			ifNil: [
				"``**splat'' mixed with named kwargs -- merge the mapping's items in
				source order.  flask's ``Rule(rule, methods=methods, **options)''
				dropped the ``**options'' here, so the rule endpoint came back nil."
				aStream nextPutAll: ' @env1:___pyMergeKeywords___: ('.
				kwAst value printSmalltalkWithParenthesisOn: aStream.
				self printKwargsSplatCheckOn: aStream.
				aStream nextPutAll: ') for: '.
				self printCalleeOrNilOn: aStream.
				aStream nextPut: $;.
				afterSplat := true.
			].
	].
	aStream nextPutAll: ' yourself)'.
	hasSplat ifTrue: [aStream nextPutAll: ' @env1:___asCallKeywords___)'].

]

{ #category : 'Grail-other' }
CallAst >> printKwargsSplatCheckOn: aStream [
	"The mapping check a ``**'' operand gets (object >> ___pyKwargsSplatFor___:),
	handed the callee when it is a plain NAME so the TypeError can start with
	its name as CPython's does -- ``functools.partial() argument after ** must
	be a mapping''.  A name is the one callee that can be evaluated a second
	time for free and without effect; anything else keeps the unprefixed
	message rather than re-running an attribute load or a call."

	(function isKindOf: NameAst) ifFalse: [
		^ aStream nextPutAll: ' @env1:___pyKwargsSplat___'].
	aStream nextPutAll: ' @env1:___pyKwargsSplatFor___: '.
	function printSmalltalkWithParenthesisOn: aStream

]

{ #category : 'Grail-other' }
CallAst >> printLambdaLocalsSnapshotOn: aStream lambda: aLambda [
	"``((builtins instance) ___buildLocals___: { {'q'. q}. ... })'' -- the
	locals of the LAMBDA this call sits in: what locals(), vars(), dir() and a
	bare eval() or exec() see there (#2326).

	A lambda is a function scope of its own, and CPython's locals() in one is
	its parameters, any walrus target in its body, the free variables it
	reads, and the targets of a comprehension between it and the call -- never
	the names of the scope around it.  Grail used the enclosing FUNCTION's
	snapshot (printFunctionLocalsSnapshotOn:, which asks
	``CallAst functionBeingCompiled'' and so names the def the lambda is
	written in), and at module level and in a class body the module's or the
	class body's names, where a lambda's names stand down to the module and
	raised NameError.

	Each value is a name read at this call (CallAst class >>
	___emitFreeVariableRead___:parent:on:), so a parameter is the block's
	temp, a reserved name its transport temp, and a free variable whatever an
	ordinary read of it in the lambda compiles to -- except a walrus target,
	which is the block's bare temp: a read of one not yet bound raises
	UnboundLocalError, and CPython's locals() leaves it out instead.
	___buildLocals___: drops the names still unbound (nil)."

	aStream nextPutAll: '(((Python @env0:at: #builtins) @env0:___instance___) ___buildLocals___: { '.
	(aLambda ___snapshotLocalNamesAt___: self) do: [:each |
		"Keyed by the name the program writes: ``_'', not ``___unused___''
		(#3087)."
		aStream
			nextPutAll: '{ ''';
			nextPutAll: (NameAst ___writtenSpellingOf___: each);
			nextPutAll: '''. '.
		(aLambda ___bindsByWalrusOnly___: each)
			ifTrue: [aStream nextPutAll: (NameAst ___transportIdentifierFor___: each)]
			ifFalse: [CallAst ___emitFreeVariableRead___: each parent: self on: aStream].
		aStream nextPutAll: ' }. '].
	aStream nextPutAll: '})'

]

{ #category : 'Grail-other' }
CallAst >> printLocalsCallOn: aStream [
	"Emit the compile-time rewrite of a bare 0-arg ``locals()`` call.

	Function scope: emit a pair-array of every name the parser recorded
	for the enclosing function (parameters land in body.variables via
	declareVariable:, assignments via declareWrite: — both sets feed
	BlockAst variables), and let builtins ___buildLocals___: drop the
	entries whose value is still Smalltalk nil (unbound so far).  The
	`self`/`cls` parameter of a class method emits as Smalltalk `self`
	(mirroring NameAst).  Other Smalltalk pseudo-variable names can't
	be read back by their Python name (codegen renames those temps),
	so they are omitted.

	Module scope (functionBeingCompiled is nil): locals() IS globals()
	— emit `self`, exactly like the globals() rewrite.

	Class-body scope: the names the class body has bound SO FAR, which is
	what CPython's class-body locals() reports -- see
	printClassBodyLocalsOn:."

	| fn scope |
	"A LAMBDA before anything else: it is a function scope of its own wherever
	it is written -- in a def, in a class body, at module level -- and none of
	the cases below describes it (printLambdaLocalsSnapshotOn:lambda:, #2326)."
	scope := self ___frameScope___.
	(scope isKindOf: LambdaAst) ifTrue: [
		^ self printLambdaLocalsSnapshotOn: aStream lambda: scope].
	"Class body FIRST: inside one, functionBeingCompiled is still the
	ENCLOSING function (the classdef is emitted in its scope), so without
	this test a class-body locals() answered that function's locals -- names
	from a different scope entirely, and CPython's rule is that a class body
	does not even see them.  A def under a class-body ``if'', ``try'' or loop is
	emitted in the class body's window too, and is a function (#3576)."
	(CallAst inClassBodyValueEmit and: [(scope isKindOf: FunctionDefAst) not]) ifTrue: [
		| compNames |
		compNames := self ___enclosingComprehensionTargetNames___.
		"A comprehension in a CLASS BODY is a scope of its own, and PEP 709 does
		NOT inline it -- that is restricted to function and module scope -- so
		its locals() is the comprehension's OWN bindings alone.  The class
		namespace is not among them: Python skips class scope when resolving a
		free name from inside a nested scope, so those names are invisible there.

		Emitting them also RAISED.  Each class-body value is compiled as a
		class-body read, and from inside a comprehension that read stands down
		to the module -- so ``[locals()['x'] for x in l]'' in a class body died
		with ``NameError: name 'l' is not defined'' on the SIBLING rather than
		answering x (test_listcomps test_iter_var_available_in_locals, class
		scope).  A plain ___buildLocals___: rather than the class-connected
		___buildClassBodyLocals___:forClass:, because a write through the
		comprehension's locals binds nothing on the class."
		compNames isEmpty ifFalse: [
			^ self ___printCompTargetLocalsOn___: aStream names: compNames].
		^ self printClassBodyLocalsOn: aStream].
	fn := CallAst functionBeingCompiled.
	"Module scope: locals() IS globals() — emit the same live view as the
	globals() rewrite (docs/LEGB.md)."
	fn isNil ifTrue: [
		| compNames |
		compNames := self ___enclosingComprehensionTargetNames___.
		"Module scope INSIDE a comprehension is not plain globals: the
		comprehension's own target is in scope too, and CPython reports it
		(``items = [locals()['x'] for x in l]'' at module level).  Merge rather
		than replace, and as a COPY -- the live view must not gain a key that
		is really a block temp, and ``locals() is globals()'' still holds
		everywhere outside a comprehension, which is the contract
		GlobalsTestCase pins."
		compNames isEmpty ifFalse: [
			aStream
				nextPutAll: '(((Python @env0:at: #builtins) @env0:___instance___) ___evalScopeFor___: ';
				nextPutAll: self ___localsViewReceiverExpr___;
				nextPutAll: ' locals: '.
			self ___printCompTargetLocalsOn___: aStream names: compNames.
			aStream nextPutAll: ')'.
			^ self].
		"A DOIT handed a live locals mapping answers THAT OBJECT from locals(),
		not a view of it -- see AbstractNode >> ___localsOnlyViewExpr___."
		self ___localsOnlyViewExpr___ ifNotNil: [:expr |
			aStream nextPutAll: expr.
			^ self].
		aStream
			nextPutAll: '(PyModuleDict @env0:on: ';
			nextPutAll: self ___globalsViewReceiverExpr___;
			nextPutAll: ')'.
		^self].
	self printFunctionLocalsSnapshotOn: aStream

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> printModuleSelfSendOn: aStream selector: aSelector [
	"Emit a probe-then-branch self-send for a module-level function
	call.  Probes the module's dynamic-instVar storage at the call
	site: absent, or the def's own handle (Object >>
	___isHandleOf___:in:) → fast self-send to the def's compiled method;
	else → call whatever value the name was rebound to.  Pre-fix,
	this emitted an unconditional ``(self name: args)'' which bypassed
	any later ``name = <other>'' rebinding and called the original
	def.

	Shape (1 arg shown — generalises to N args / 0 args):
		([:___f___ | (___f___ == nil
				or: [___f___ @env0:___isHandleOf___: #name in: self])
			ifTrue: [self name: arg]
			ifFalse: [___f___ @env1:___pyCallValue___: { arg } kw: nil]]
			value: (self @env0:dynamicInstVarAt: #name))

	``___pyCallValue___:kw:'' is defined on Object to raise TypeError
	(``'<typename>' object is not callable'') and overridden on
	BoundMethod to dispatch via the standard ``value:value:'' protocol —
	so a rebound int handle TypeErrors instead of MNU."

	| funcName nargs |
	funcName := function id asString.
	nargs := arguments size.
	self ___printModuleSendProbeOn___: aStream.
	aStream nextPutAll: ' '; nextPutAll: funcName.
	nargs = 0 ifFalse: [
		aStream nextPut: $:; space.
		(arguments at: 1) printSmalltalkWithParenthesisOn: aStream.
		2 to: nargs do: [:i |
			aStream nextPutAll: ' _: '.
			(arguments at: i) printSmalltalkWithParenthesisOn: aStream.
		].
	].
	aStream nextPutAll: '] ifFalse: [___f___ @env1:___pyCallValue___: '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: nil'.
	self ___printModuleSendProbeEndOn___: aStream

]

{ #category : 'Grail-Module Self-Send' }
CallAst >> printModuleSelfSendVarargsOn: aStream selector: aSelector [
	"Probe-then-branch varargs self-send.  Same rationale as the
	fixed-arity case: probe dynamic instVar, fast path on absent,
	call the rebound value on present."

	| funcName |
	funcName := function id asString.
	self ___printModuleSendProbeOn___: aStream.
	aStream nextPutAll: ' _'; nextPutAll: funcName; nextPutAll: ': '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: '.
	self printKeywordsDictOn: aStream.
	aStream nextPutAll: '] ifFalse: [___f___ @env1:___pyCallValue___: '.
	self printArgumentsArrayOn: aStream.
	aStream nextPutAll: ' kw: '.
	self printKeywordsDictOn: aStream.
	self ___printModuleSendProbeEndOn___: aStream

]

{ #category : 'Grail-traceback' }
CallAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]
