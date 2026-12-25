Class {
	#name : 'NamedExprAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'target',
		'value'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-validation' }
NamedExprAst >> ___annotationScopeOffender___ [
	^ self

]

{ #category : 'Grail-validation' }
NamedExprAst >> ___annotationScopeRefusalName___ [
	^ 'named expression'

]

{ #category : 'Grail-other' }
NamedExprAst >> ___checkNotInClassBodyComprehension___ [
	"PEP 572 forbids a walrus inside a comprehension that sits in a CLASS body,
	and CPython rejects it at COMPILE time:

	    class Foo:
	        [(42, 1 + ((( j := i )))) for i in range(5)]

	    SyntaxError: assignment expression within a comprehension cannot be
	                 used in a class body

	The rule exists because the two scopes disagree about where ``j'' would go:
	a walrus binds in the scope ENCLOSING the comprehension, and that scope is
	a class namespace, which a comprehension cannot write to.  There is no
	answer, so the language refuses the program.

	Grail has no answer either, and used to have no complaint: a class body
	binds no name for a bare expression statement, so the statement was dropped
	whole and the walrus never compiled.  Now that such a statement is emitted,
	``j'' reaches codegen as a bare identifier bound nowhere -- a SMALLTALK
	CompileError (``undefined symbol j'') that kills the whole compile, and
	that Python code cannot catch.  Raise CPython's SyntaxError instead, which
	is both catchable and the right diagnosis (test_named_expressions
	test_named_expression_invalid_in_class_body).

	Walks OUT rather than scanning down, the idiom the rest of the AST uses: a
	def's or lambda's BODY between here and the class body ends the walk,
	because a walrus inside a comprehension inside a METHOD is ordinary and
	legal -- the enclosing scope is then the function, not the class.  Its
	defaults do not: the class body evaluates them, so
	``lambda v=[(w := x) for x in s]: v'' and ``[lambda v=(w := x): v for x in
	s]'' in a class body are this SyntaxError in CPython too (#2345).

	The parser now refuses every such program first
	(PythonParser >> ___checkClassBodyComprehension___:), so compile() raises
	it as well (#2356); this stays as the emitter's own guard for a tree that
	did not come through that pass."

	| node child inComp |
	inComp := false.
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [node isKindOf: GeneratorExpAst]]])
				ifTrue: [inComp := true].
		(node ___functionBodyHolds___: child) ifTrue: [^ self].
		((node isKindOf: ClassDefAst) and: [inComp]) ifTrue: [
			^ SyntaxError @env1:___signal___:
				'assignment expression within a comprehension cannot be used in a class body'].
		child := node.
		node := node parent].

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___emitIRClassBodyStoreOf___: aValueNode in: aClassDef on: aBuilder [
	"The store of a walrus whose scope is the body of aClassDef, as an
	EXPRESSION whose value is the value bound -- the IR twin of the class-body
	branches of AbstractNode >> emitNameStoreOn:target:rhs:, in its order
	(plan P4.4f).  PEP 572 binds the target in the scope containing the
	walrus, which here is the class namespace, so CPython leaves ``n'' beside
	``z'' in C.__dict__ for ``z = (n := 7) + n''.

	  * a name the body declared ``global'' (or any other module-routed
	    name): the module store, as for a walrus anywhere else;
	  * a name the body declared ``nonlocal'', while the class build is
	    emitted: the enclosing function's binding.  In an IR class helper that
	    is the helper's COPY of the carried capture, written and then pushed
	    out through the frame's setter block at once (``___irSetter_<i>___
	    value: (x := v)''), as AbstractNode >> ___emitIRLocalStoreOf___:from:
	    on: writes a declared name a runtime statement binds;
	  * in a class-body RUNTIME statement (a loop, ``try'', ``with'', ...):
	    ``<runtime cls> ___classBodyDefinitionalStore___: #n put: v'';
	  * in an attribute VALUE, a default, a decorator, a class-body ``if''
	    test: ``<cls> ___classBodyDefinitionalStore___: #n put: v'' on the
	    class the build is making, which answers the value;
	  * emitted OUTSIDE the class build -- a class-body method's default, which
	    the method carries again as the miss arm of its default table
	    (FunctionDefAst >> ___irDefTimeDefault___:node:on:): the class body
	    already bound the name when it evaluated the default, so the arm
	    answers the value and binds nothing."

	| id e leaf setter |
	id := target id asSymbol.
	(self isModuleScopeStoreTarget: target) ifTrue: [
		^ AssignAst new ___emitIRModuleStoreOf___: aValueNode to: target on: aBuilder].
	e := aBuilder classBuildEmitter.
	(e notNil and: [CallAst inClassBodyValueEmit == true
			or: [CallAst classBodyRuntimeClass notNil]]) ifTrue: [
		(aClassDef ___classBodyDeclaresNonlocal___: id) ifTrue: [
			leaf := aBuilder leafFor: id.
			leaf isNil ifTrue: [
				^ self error: 'IR codegen: no carried leaf for the class-body nonlocal walrus target '
					, id printString].
			setter := e setterForCarriedLeaf: leaf.
			setter isNil ifTrue: [^ aBuilder assign: leaf from: aValueNode].
			^ aBuilder
				send: #'value:' to: (aBuilder var: setter)
				with: { aBuilder assign: leaf from: aValueNode } env: 0].
		(self ___isClassBodyRuntimeStoreOf___: id) ifTrue: [
			^ self ___emitIRClassBodyRuntimeStoreOf___: id from: aValueNode on: aBuilder].
		(CallAst inClassBodyValueEmit == true
			and: [CallAst ___classBeingCompiledVar___ notNil
			and: [(self ___classBodyScopeDeclares___: id) not]]) ifTrue: [
				^ aBuilder
					send: #'___classBodyDefinitionalStore___:put:'
					to: (e valueOf: [e var: CallAst ___classBeingCompiledVar___])
					with: { aBuilder obj: id. aValueNode } env: 1]].
	^ aValueNode

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___emitIRValueOn___: aBuilder [
	"``(x := v)'' as a VALUE: the assignment node itself (an assignment is an
	expression in the IR as in Smalltalk source), or the module store send,
	whose answer is the value put -- exactly what the text parenthesises."

	| v |
	"``nonlocal x; (x := v)'' in a method of a METHOD-LOCAL class: the setter
	cell, as AssignAst >> ___emitIRClassCellStoreOn___:name: writes it -- and
	the setter block answers what it stored, so the send IS the walrus's value.
	Asked before the leaf, as the assignment asks it."
	self ___irClassCellTargetName___ ifNotNil: [:nm |
		| setter |
		CallAst addCapturedWriteName: nm.
		v := value ___emitIRValueOn___: aBuilder.
		aBuilder atNode: self.
		setter := aBuilder classCellSetter: nm.
		^ aBuilder send: #value: to: setter with: { v } env: 0].
	v := value ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	"A walrus whose scope is a CLASS BODY (plan P4.4f): the class-body
	branches of the text's store (AbstractNode >> emitNameStoreOn:target:
	rhs:), asked before the leaf because a carried capture of the same name is
	a leaf of the helper and is not where the walrus binds."
	self ___classBodyScope___ ifNotNil: [:cls |
		^ self ___emitIRClassBodyStoreOf___: v in: cls on: aBuilder].
	"``global x; (x := v)'' in a def a DOIT holds (plan P5.1): the exec's
	store, which answers the value.  Asked before the leaf, because the doit's
	scope slot for x is a leaf too, and writing only it would leave the exec's
	globals dict behind."
	(target ___nameStoreRoutesToDoitGlobals___: target id) ifTrue: [
		^ self ___emitIRDoitGlobalStoreOf___: target id from: v on: aBuilder].
	(aBuilder leafFor: target id asSymbol) ifNotNil: [:leaf |
		^ self ___emitIRLocalStoreOf___: target id from: v on: aBuilder].
	^ AssignAst new ___emitIRModuleStoreOf___: v to: target on: aBuilder

]

{ #category : 'Grail-other' }
NamedExprAst >> ___emitSmalltalkOn___: aStream [

	"``global x'' makes the walrus target a module binding, and such a
	name has no Smalltalk temp to assign to -- the bare ``x := v'' named
	an undefined symbol and failed the whole method's compile."

	| rhs |
	self ___checkNotInClassBodyComprehension___.
	"PrettyWriteStream, not a bare WriteStream: codegen sends indentation
	protocol (#increaseIndent, #lf) that a plain WriteStream does not
	understand, and the failure shows up as the whole module refusing to
	import rather than as a bad expression."
	rhs := PrettyWriteStream on: Unicode7 new.
	value printSmalltalkOn: rhs.
	"Parenthesised, because a walrus is an EXPRESSION and Smalltalk's
	assignment is not.  Unparenthesised, ``y := 5'' is a statement, and the
	one place a Python expression most often lands is a brace array -- the
	constructor Grail emits for every list, tuple and subscript display:

	    [y := spam(x), x/y]   ->   { y := spam(x). ... }

	which is not a parse error Python code can catch but a SMALLTALK
	CompileError (``unexpected token'') that takes the whole enclosing
	method down.  ``{(y := spam(x)). ...}'' is accepted, and parenthesising
	is harmless everywhere else: an assignment's value is what it assigned,
	so ``(y := 5)'' is the walrus's value in any surrounding expression.
	The module- and class-scope branches emit a keyword send rather than an
	assignment, and those needed the same wrapping for the same reason --
	unparenthesised, the send would swallow whatever followed it."
	aStream nextPut: $(.
	"``nonlocal x; (x := v)'' in a method of a METHOD-LOCAL class writes the
	enclosing function's local through the setter cell ClassDefAst emits --
	AssignAst's class-cell branch.  The bare ``x := v'' below named an
	undeclared temp, so the method failed to compile and every call raised
	``Grail could not compile this method''.  The setter block answers the
	value it stored, so the send is the walrus's value."
	self ___irClassCellTargetName___ ifNotNil: [:nm |
		CallAst addCapturedWriteName: nm.
		aStream
			nextPutAll: (CallAst ___classCellSetterOf___: nm);
			nextPutAll: ' value: (';
			nextPutAll: rhs contents;
			nextPutAll: '))'.
		^ self].
	(target isKindOf: NameAst)
		ifTrue: [self emitNameStoreOn: aStream target: target rhs: rhs contents]
		ifFalse: [
			target printSmalltalkOn: aStream.
			aStream nextPutAll: ' := '; nextPutAll: rhs contents].
	aStream nextPut: $).

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irClassCellTargetName___ [
	"The target's name when this walrus writes an enclosing function's local
	from inside a method-local class's method, else nil -- the guard of
	AssignAst's and AugAssignAst's class-cell branches.

	A walrus, unlike an assignment, can also sit in a class statement's
	decorators or keywords (``@d := deco'', ``class C(metaclass=(m := M))''),
	which evaluate in the scope ENCLOSING the class statement and are emitted
	under inDecoratorEmit: there ``d'' is the enclosing function's own local,
	not a cell, so the guard stands down as it does for inBasesEmit.

	A walrus in a CLASS BODY that declared the name ``nonlocal'', where the
	name is a local of a function beyond the class whose method holds the
	class statement, writes the cell too (#2434)."

	^ ((target isKindOf: NameAst)
		and: [(CallAst classBeingCompiled notNil
			and: [CallAst inClassBodyValueEmit ~~ true
			and: [CallAst inBasesEmit ~~ true
			and: [CallAst inDecoratorEmit ~~ true
			and: [target ___enclosingFunctionLocalBeyondClass___: target id]]]])
		or: [target ___classBodyNonlocalBeyondClass___: target id]])
			ifTrue: [target id]
			ifFalse: [nil]

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irEligibleValueLocals___: localNames [
	^ (self ___irWalrusStoreKind___: localNames) notNil
		and: [value ___irEligibleValueLocals___: localNames]

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	value ___irReadLocalNamesInto___: aSet locals: localSet.
	^ self

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irRefusalDetail___: localSet [
	"A non-Name target is the parser's ``cannot use assignment expressions
	with ...'': an INVARIANT (P1.3)."
	(target isKindOf: NameAst) ifFalse: [^ ('invariant:NamedExprAst-target-' , target class name asString) asSymbol].
	^ #'NamedExprAst:scope'

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irWalrusStoreKind___: localNames [
	"#local for a body-local / parameter target (the text's ``(x := v)''),
	#module for a module-scope store target (the text's dynamicInstVarAt:put:,
	which answers the value), #classCell for an enclosing function's local
	written from a method-local class's method (the setter cell), #classBody
	for a walrus whose scope is a class body (plan P4.4f,
	___emitIRClassBodyStoreOf___:in:on:), #doitGlobal for a ``global'' name in
	a def a doit holds (the exec's store, plan P5.1), nil otherwise."

	(target isKindOf: NameAst) ifFalse: [^ nil].
	self ___irClassCellTargetName___ notNil ifTrue: [^ #classCell].
	self ___classBodyScope___ notNil ifTrue: [^ #classBody].
	(target ___nameStoreRoutesToDoitGlobals___: target id) ifTrue: [^ #doitGlobal].
	(localNames includes: target id asString) ifTrue: [^ #local].
	(self isModuleScopeStoreTarget: target) ifTrue: [^ #module].
	^ nil

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irWalrusTargetNames___: localSet [
	"This walrus's own local target, plus any in its value (evaluated
	unconditionally before the binding)."

	| names |
	names := value ___irWalrusTargetNames___: localSet.
	((target isKindOf: NameAst) and: [localSet includes: target id asString])
		ifTrue: [names := names copyWith: target id asString].
	^ names

]

{ #category : 'Grail-IR Codegen' }
NamedExprAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	((target isKindOf: NameAst) and: [localSet includes: target id asString])
		ifTrue: [aSet add: target id asString].
	value ___irWriteLocalNamesInto___: aSet locals: localSet.
	^ self

]

{ #category : 'Grail-declaration checks' }
NamedExprAst >> ___noteNamesIn___: aScope [

	aScope visit: value.
	aScope bindByWalrus: target id

]

{ #category : 'Grail-traceback' }
NamedExprAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]

{ #category : 'Grail-other' }
NamedExprAst >> target [
	^target

]

{ #category : 'Grail-other' }
NamedExprAst >> target: newValue [
	target := newValue

]

{ #category : 'Grail-other' }
NamedExprAst >> value [
	^value

]

{ #category : 'Grail-other' }
NamedExprAst >> value: newValue [
	value := newValue

]
