"https://docs.python.org/3/library/ast.html#ast.Import

An import statement.

names is a list of alias nodes.

Example:
>>> print(ast.dump(ast.parse('import x'), indent=4))
Module(
    body=[
        Import(
            names=[alias(name='x')])])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      StatementAst
        ImportAst(names)

"
Class {
	#name : 'ImportAst',
	#superclass : 'StatementAst',
	#instVars : [
		'names'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-Class Body' }
ImportAst >> ___boundTargetNames___ [
	"Every name this import binds -- the same shape AssignAst answers, so
	ClassDefAst can record binding positions for imports too.  Without it
	a later class-body statement does not see the imported name as bound
	and falls back to module scope."

	^ names collect: [:each | self boundNameFor: each]

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___emitIRImportValueFor___: alias on: aBuilder [
	"The value ONE alias binds, valueSourceFor:'s shape:
	  ((Python @env0:at: #builtins) @env0:___instance___) ___import__: { 'a.b.c' } kw: nil
	and, for ``import a.b.c as x'', the leaf reached by ___importFrom___: of
	each further segment (valueSourceFor: says why).  Shared by the statement
	emit and a class-body import's attribute value (RawSmalltalkAst >>
	___emitIRValueOn___:, plan P3.7), as valueSourceFor: is shared by the
	text's two."

	| v parts |
	aBuilder atNode: self.
	v := aBuilder
		send: (self ___importSelectorPrefix___ , ':kw:') asSymbol to: (self ___emitIRBuiltinsInstanceOn___: aBuilder)
		with: { aBuilder arrayOf: { aBuilder obj: alias name asString }. aBuilder nilLit }
		env: 1.
	parts := $. split: alias name asString.
	(alias asName notNil and: [parts size > 1]) ifTrue: [
		2 to: parts size do: [:i |
			v := aBuilder send: #'___importFrom___:' to: v
				with: { aBuilder obj: (parts at: i) asSymbol } env: 1]].
	^ v

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___emitIRStatementOn___: aBuilder [
	"printSmalltalkOn: + valueSourceFor:'s shape, one statement per alias:
	  name := (((Python @env0:at: #builtins) @env0:___instance___) ___import__: { 'a.b.c' } kw: nil)
	and, for ``import a.b.c as x'', the leaf reached by walking the dotted
	segments after the import (___emitIRImportValueFor___:on:).  The varargs fast
	path is used directly so the import does not depend on ``__import__''
	being resolvable through the symbol list."

	names do: [:alias |
		| v |
		v := self ___emitIRImportValueFor___: alias on: aBuilder.
		aBuilder atNode: self.
		"The binding target, by the same rule the assignment, the augmented
		assignment and the unpack all use -- one copy of a four-way scope
		question, never a second spelling of it."
		aBuilder add: (self
			___emitIRImportStoreOf___: (self ___irBoundNameFor___: alias)
			from: v on: aBuilder)].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irBoundName___ [
	"The local ONE alias binds, as a String -- see ___irBoundNameFor___:.  nil
	for a multi-alias statement; ___irBoundNames___ is the general form."

	names size == 1 ifFalse: [^ nil].
	^ self ___irBoundNameFor___: names first

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irBoundNameFor___: anAlias [
	"The local anAlias binds, as a String: ``import a.b.c'' binds the TOP name
	``a''; ``import a.b.c as x'' binds ``x'' -- the parser's declareWrite: rule."

	anAlias asName ifNotNil: [:n | ^ n asString].
	^ (($. split: anAlias name asString) first) asString

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irBoundNames___ [
	"The locals this statement binds, one per alias, as Strings."

	^ names collect: [:a | self ___irBoundNameFor___: a]

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irEligibleStatementLocals___: localNames [
	"An import inside a def whose every bound name is a body local (the parser
	declares each as a write, so it is): printImportBindingOpenOn:name:'s plain
	``name := ...'' branch, once per alias.

	A bound name need not be a LOCAL: ``global n; import x as n'' binds the
	MODULE, and the store is the same dynamicInstVarAt:put: every other
	module-bound binding form routes through.  The comment here used to say a
	module-scope binding never occurs in an IR-eligible def -- test_global's
	test_import_result is the counter-example, and it was this row."

	names isEmpty ifTrue: [^ false].
	"Nor need it be THIS def's: ``nonlocal x; import os as x'' in a method of a
	method-local class writes the enclosing function's x through the class's
	setter cell (#2233)."
	"...nor a local at all in a class-body ``if'' or ``try'' (plan P3.7): the
	name is stored on the class (___emitIRImportStoreOf___:from:on:)."
	^ self ___irBoundNames___ allSatisfy: [:n |
		(localNames includes: n)
			or: [(self ___nameStoreRoutesToModule___: n asSymbol)
			or: [(self ___nameStoreRoutesToClassCell___: n asSymbol)
			or: [self ___isClassBodyRuntimeStoreOf___: n]]]]

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irImportValueEligibleFor___: anAlias [
	"Can ___emitIRImportValueFor___:on: build anAlias's value?  Always: the
	importer call names nothing of the enclosing scope."

	^ true

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irTopLevelWriteNames___: localSet [
	"Every alias binds its name when the statement completes."

	^ self ___irBoundNames___ select: [:n | localSet includes: n]

]

{ #category : 'Grail-IR Codegen' }
ImportAst >> ___irWriteLocalNamesInto___: aSet locals: localSet [
	self ___irBoundNames___ do: [:n |
		(localSet includes: n) ifTrue: [aSet add: n]].
	^ self

]

{ #category : 'Grail-declaration checks' }
ImportAst >> ___noteNamesIn___: aScope [
	"Nothing.  CPython records an import apart from the other bindings, and a
	later ``global x'' does not ask about it: ``import x; global x'' is legal."

]

{ #category : 'Grail-Class Body' }
ImportAst >> boundNameFor: anAlias [
	"The single name ``import <anAlias>'' binds: the alias if given,
	otherwise the TOP-level package of a dotted path."

	anAlias asName ifNotNil: [:a | ^ a asSymbol].
	^ ($. split: anAlias name asString) first asSymbol

]

{ #category : 'Grail-Class Body' }
ImportAst >> classBodyAttributePairs [
	"``name -> value'' pairs for an import written in a CLASS BODY.

	CPython executes a class body as a namespace: ``import json'' there
	binds ``json'' in the class namespace, so it becomes a class attribute
	(werkzeug's EnvironBuilder relies on exactly this, then ``del json''
	once it has taken json.dumps).  Grail's class-attribute pipeline is
	driven by name -> value-AST pairs, so wrap the importer call."

	^ names collect: [:each |
		(self boundNameFor: each)
			-> (RawSmalltalkAst source: (self valueSourceFor: each) importer: self alias: each)]

]

{ #category : 'Grail-other' }
ImportAst >> names [
	^names

]

{ #category : 'Grail-other' }
ImportAst >> names: newValue [
	names := newValue

]

{ #category : 'Grail-other' }
ImportAst >> printSmalltalkOn: aStream [
	"Emit Smalltalk for `import a, b.c, d as alias`. Each clause becomes
	an assignment from a `___import__:kw:` call on the builtins singleton.
	The varargs fast path is used directly here so that ImportAst does
	not depend on `__import__` being resolvable through the symbol list."

	names doWithIndex: [:each :index |
		| importName targetName nameParts asName needsClose |
		importName := each name.
		asName := each asName.
		nameParts := $. split: importName asString.
		targetName := asName ifNil: [nameParts first asSymbol].
		"Where the binding LANDS -- module dynamic-instVar storage, a
		class-body definitional store, or a plain temp -- is
		printImportBindingOpenOn:name:'s decision; see there for why a
		class body has to be one of the three."
		"`__import__('a.b.c')` returns the TOP-level package (`a`).
		Python's `import a.b.c` statement binds the top-level name
		unaliased (so `a` is bound to the top), while
		`import a.b.c as x` binds the LEAF to the alias.  Mirror
		that here: for the aliased form, follow the dotted path
		after the import to reach the leaf."
		needsClose := self printImportBindingOpenOn: aStream name: targetName.
		aStream nextPutAll: (self valueSourceFor: each).
		needsClose ifTrue: [aStream nextPut: $)].
		aStream nextPut: $..
		index < names size ifTrue: [aStream lf].
	].

]

{ #category : 'Grail-code generation' }
ImportAst >> valueSourceFor: anAlias [
	"Smalltalk source for the VALUE ``import <anAlias>'' binds.

	``import a.b.c`` returns and binds the TOP-level package; only
	``import a.b.c as x`` binds the leaf, reached by walking the dotted
	segments after the import.  Each step is ___importFrom___:, as CPython
	compiles it (one IMPORT_FROM a segment): in a cycle ``a.b'' may still be
	running its body and so not be on ``a'' yet, and IMPORT_FROM then finds it
	in sys.modules, where a plain attribute read fails (#3507).  Shared by
	printSmalltalkOn: and by the class-body attribute path so the two cannot
	drift."

	| importName nameParts stream walks |
	importName := anAlias name asString.
	nameParts := $. split: importName.
	walks := anAlias asName notNil and: [nameParts size > 1].
	stream := WriteStream on: String new.
	walks ifTrue: [nameParts size timesRepeat: [stream nextPut: $(]].
	stream
		nextPutAll: '((Python @env0:at: #builtins) @env0:___instance___) ';
		nextPutAll: self ___importSelectorPrefix___;
		nextPutAll: ': { ''';
		nextPutAll: importName;
		nextPutAll: ''' } kw: nil'.
	walks ifTrue: [
		stream nextPut: $).
		2 to: nameParts size do: [:i |
			stream
				nextPutAll: ' @env1:___importFrom___: #'''; nextPutAll: (nameParts at: i);
				nextPutAll: ''')']].
	^ stream contents

]
