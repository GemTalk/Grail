"https://docs.python.org/3/library/ast.html#ast.Lambda

lambda is a minimal function definition that can be used inside an expression.

args is an arguments node.
body holds a single node (unlike FunctionDef which has a list of statements).

Example:
>>> print(ast.dump(ast.parse('lambda x,y: ...'), indent=4))
Module(
    body=[
        Expr(
            value=Lambda(
                args=arguments(args=[arg(arg='x'), arg(arg='y')]),
                body=Constant(value=Ellipsis)))])

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        LambdaAst(args body)

"
Class {
	#name : 'LambdaAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'args',
		'body',
		'writes',
		'cellNames'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-validation' }
LambdaAst >> ___annotationScopeOffender___ [
	"A lambda's BODY is a function scope of its own, where all three are
	allowed.  Its DEFAULTS are not: they are evaluated where the lambda is
	written, so a yield, an await or a named expression there is the
	enclosing scope's (``class C[T: lambda v=(w := 1): v]'', #2403)."

	^ args isNil ifTrue: [nil] ifFalse: [args ___annotationScopeOffender___]

]

{ #category : 'Grail-other' }
LambdaAst >> ___argCountCheckDef___ [
	"A FunctionDefAst carrying this lambda's arguments, whose arity-guard
	emitters (printArgCountChecksOn:... and ___emitIRArgCountChecksOn___:...)
	then write the lambda's guards -- the def's own code, so the two cannot
	drift, the way the ___pySig___: stamp is already built (#1493).

	Its messages come out as CPython's for a lambda.  The qualified name is the
	lambda's, because neither node is on CallAst's scope stack, so both prefixes
	consume every enclosing scope.  The receiver offset is 0, because the guards
	are asked about every declared positional parameter and a lambda strips
	none."

	^ FunctionDefAst new args: args; name: '<lambda>'; yourself

]

{ #category : 'Grail-scoping' }
LambdaAst >> ___bindsByWalrusOnly___: aSymbol [
	"Is aSymbol a walrus target of this lambda's body and not a parameter?
	Its temp is declared bare in the lambda's block (printSmalltalkOn:'s
	``bodyLocals''), and it may still be unbound when a locals() snapshot is
	taken, so the snapshot reads the temp itself rather than a guarded load."

	(self ___coParameterNames___ anySatisfy: [:n | n asSymbol == aSymbol asSymbol]) ifTrue: [^ false].
	^ (writes ifNil: [#()]) anySatisfy: [:n | n asSymbol == aSymbol asSymbol]

]

{ #category : 'Grail-other' }
LambdaAst >> ___bodyHasAFullSpan___ [
	"Does the body carry all four position numbers?

	Not every expression node does: a bare constant answers a nil ``endLine''
	(``lambda: 1'' emits ``#(5 25 nil 25 ...)''), and the scan that reads a
	position literal back wants four INTEGERS -- it answers nil for anything else,
	so such a store records nothing and merely displaces the enclosing one.  An
	all-or-nothing test rather than a repair, because the same node also reports
	column = endColumn there: the information is absent, not malformed, and a
	zero-width span would be a confidently wrong underline where falling back to
	the enclosing store is merely a coarse one."

	^ body notNil
		and: [body beginLine notNil
		and: [body column notNil
		and: [body endLine notNil
		and: [body endColumn notNil]]]]

]

{ #category : 'Grail-super' }
LambdaAst >> ___closesOverOwnClassCell___ [
	"Is the ``__class__'' this lambda closes over the one of the class whose
	body is being compiled around it?  Asked as a read of the name in the body
	is (NameAst >> ___readsAsClassBodyOwnCell___), so the cell and the lambda's
	own reads name one class."

	^ (CallAst ___freeVariableReadNode___: #'__class__' parent: self)
		___readsAsClassBodyOwnCell___

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___coCellvars___ [
	"``co_cellvars'' for this lambda, in the order a def's are reported
	(CompileOrderLocals >> cellsAmong:in:)."

	^ self ___coVarnamesAndCells___ last

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___coFlags___ [
	"``co_flags'' for this lambda: OPTIMIZED | NEWLOCALS (3), VARARGS (4),
	VARKEYWORDS (8), and NESTED (16) in a function-like scope
	(___scopeIsNested___): a def, a lambda or a comprehension around it, an
	annotation scope, or a class defined in one of those.  A ``<locals>'' step
	in its qualname missed a comprehension, an annotation and a generic
	class's body (#2909).
	The kind bits do not arise: a lambda cannot be ``async'', and a generator
	lambda (``lambda: (yield)'') is not distinguished here.  CO_METHOD
	(16r8000000) marks a lambda whose scope is a class body
	(___scopeIsAClassBody___, #2876)."

	| flags |
	flags := 3.
	args notNil ifTrue: [
		args vararg notNil ifTrue: [flags := flags + 4].
		args kwarg notNil ifTrue: [flags := flags + 8]].
	self ___scopeIsNested___ ifTrue: [flags := flags + 16].
	self ___scopeIsAClassBody___ ifTrue: [flags := flags + 16r8000000].
	^ flags

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___coFreevars___ [
	"``co_freevars'' for this lambda: ___snapshotFreeVariableNames___, the
	names its closure cells are built from (emitClosureCellsOn: and its IR
	twin), so co_freevars and __closure__ cannot disagree on how many there
	are (#2822)."

	^ (self ___snapshotFreeVariableNames___ collect: [:n | n asString]) asArray

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___coParameterNames___ [
	"This lambda's parameters, as Strings, in the order co_varnames starts
	with them (FunctionDefAst >> ___coParameterNames___, which this delegates
	to so the two cannot drift).  The scoping below asks about these, not
	about co_varnames, which goes on to the names the body binds."

	^ (FunctionDefAst new args: args; yourself) ___coParameterNames___

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___coVarnames___ [
	"``co_varnames'' for this lambda: its parameters (___coParameterNames___),
	then the names its body binds -- a walrus's targets and those of a
	comprehension it inlines, the only binding forms an expression has -- in
	compile order (CompileOrderLocals, #1698)."

	^ self ___coVarnamesAndCells___ first

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___coVarnamesAndCells___ [
	"co_varnames and co_cellvars, from one walk of the body."

	| walk names |
	walk := CompileOrderLocals new.
	names := self ___coParameterNames___ , (walk localsOfLambda: self).
	^ { names. walk cellsAmong: cellNames in: names }

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRClosureCellsOn___: aBuilder names: freeNames [
	"emitClosureCellsOn:'s ``{ (PyCell reader: [x]) ... }'', built as
	FunctionDefAst >> ___emitIRClosureCellsOn___:names: builds a def's: a
	reader block per free variable, and a writer exactly when the text emits
	one -- both predicates are the text's own, so the paths agree."

	| cells |
	cells := freeNames collect: [:each |
		| readSrc reader |
		(each asSymbol == #'__class__' and: [self ___closesOverOwnClassCell___]) ifTrue: [
			aBuilder classBuildEmitter valueOf: [
				self ___emitOwnClassCellWith___: aBuilder classBuildEmitter]] ifFalse: [
		readSrc := [CallAst ___freeVariableReadSource___: each asSymbol parent: parent]
			on: Error do: [:ex | nil].
		reader := aBuilder inBlockDo: [
			aBuilder add: (self ___emitIRFreeVariableRead___: each on: aBuilder)].
		((readSrc = each asString)
			and: [self ___freeVariableIsAssignable___: each asSymbol])
			ifTrue: [
				| setter |
				setter := aBuilder blockWithArg: #'___cv___' do: [:cv |
					aBuilder add: (aBuilder assign: (aBuilder leafFor: each asSymbol)
						from: (aBuilder var: cv))].
				aBuilder send: #reader:setter: to: (aBuilder globalNamed: #PyCell)
					with: { reader. setter } env: 0]
			ifFalse: [
				aBuilder send: #reader: to: (aBuilder globalNamed: #PyCell)
					with: { reader } env: 0]]].
	^ aBuilder arrayOf: cells asArray

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRFreeVariableRead___: aName on: aBuilder [
	"A free variable read at the LAMBDA SITE, as FunctionDefAst >>
	___emitIRFreeVariableRead___:on: reads one at a def site, and in the same
	order: the enclosing local's leaf (through a carried capture's reader when
	it is one), the method's receiver for a captured ``self'', else the
	NameAst read the text emits."

	(aBuilder leafFor: aName asSymbol) ifNotNil: [:l |
		aBuilder classBuildEmitter ifNotNil: [:cbe |
			(cbe readOfCarriedLeaf: l) ifNotNil: [:read | ^ read]].
		^ aBuilder var: l].
	(CallAst classBeingCompiled notNil and: [CallAst isSelfReference: aName asSymbol])
		ifTrue: [^ aBuilder selfNode].
	^ self ___emitIRFreeVariableRead___: aName asSymbol parent: parent on: aBuilder

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRGeneratorBodyOn___: aBuilder qualname: aQualname [
	"A generator lambda's body, the text's wrap send for send:
	``PythonGenerator @env1:withBlock: [:___gen___ | <body>] name: '<lambda>'
	qualname: '...' nestedCode: [<code>]'' -- the block's value (the body
	expression's) is what the generator returns, and every ``yield'' in the
	body sends to the ``___gen___'' leaf the builder exposes
	(PyMethodIRBuilder>>genLeaf), exactly as in a generator def's wrapper.

	The nestedCode: form, as a nested def sends it
	(FunctionDefAst >> ___emitIRNestedBodyOn___:): the send is made in the
	lambda's own block, so the generator records the lambda as its function,
	and its gi_code is the lambda's __code__, its unstarted frame lists the
	parameters, and its running frame is named from that code.  The bare
	___withBlock___: it used to send gave it no code at all (#3154)."

	| genBlk codeThunk |
	genBlk := aBuilder blockWithArg: #'___gen___' do: [:gLeaf |
		aBuilder genLeaf: gLeaf.
		[aBuilder add: (body ___emitIRValueOn___: aBuilder)]
			ensure: [aBuilder genLeaf: nil]].
	codeThunk := aBuilder inBlockDo: [
		aBuilder add: (self ___emitIRPyCodeExprOn___: aBuilder qualname: aQualname)].
	aBuilder atNode: self.
	^ aBuilder
		send: #withBlock:name:qualname:nestedCode:
		to: (aBuilder globalNamed: #PythonGenerator)
		with: { genBlk. aBuilder obj: '<lambda>'. aBuilder obj: aQualname asString. codeThunk }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRLambdaBlockOn___: aBuilder [
	"The ``[:___positional___ :___kwargs___ | | params | prologue. body]''
	block with its stamps cascaded on.  Parameters are block temps bound into
	the local table for the block's duration; inNestedFunction is set for
	symmetry with a def's closure (a lambda body has no statements)."

	| tempNames tempLeafNames blk qual code specs freeNames |
	tempNames := (self ___irOwnNames___ collect: [:n | n asSymbol]) asArray.
	"Declared under the transport spelling, registered under the Python one
	(cut 75) -- the two lists are equal but for a pseudo-variable parameter."
	tempLeafNames := (self ___irOwnLeafNames___ collect: [:n | n asSymbol]) asArray.
	"The arity guard's temp, which a nested def's block declares the same way
	(FunctionDefAst>>___emitIRNestedBlockOn___:) -- the keyword-only counter
	of the too-many-positional guard (#1493)."
	(args vararg isNil and: [(args kwonlyargs ifNil: [#()]) notEmpty]) ifTrue: [
		tempNames := tempNames copyWith: #'___kg___'.
		tempLeafNames := tempLeafNames copyWith: #'___kg___'].
	"The frame marker, for the reason a nested def's block carries one
	(FunctionDefAst>>___emitIRNestedBlockOn___:): a walk looking for ``the
	innermost generated-Python frame'' stops at the first frame whose temps
	include a marker, and the text declares ``| ___curPos___ q |'' in this very
	block and stores into it.  Without one the walk runs PAST the lambda to the
	enclosing method, and ``lambda q: eval('q * 2', None)'' -- whose None means
	``use the caller's namespaces'' -- raised NameError for ``q'' where CPython
	and the text answer 42."
	tempNames := tempNames copyWith: #'___grailPython___'.
	tempLeafNames := tempLeafNames copyWith: #'___grailPython___'.
	"The qualname from the scopes AROUND this lambda, so before the body
	pushes its own; a generator lambda's body sends it as well."
	qual := CallAst ___qualnameFor___: self name: '<lambda>'.
	blk := aBuilder blockWithArgs: #(#'___positional___' #'___kwargs___') temps: tempLeafNames
		do: [:argLeaves :tempLeaves |
			aBuilder nestedFunctionDo: [
				aBuilder withLocals: ((1 to: tempNames size) collect: [:i | (tempNames at: i) -> (tempLeaves at: i)]) do: [
					| posLeaf kwLeaf savedGen savedDepth |
					posLeaf := argLeaves at: 1.
					kwLeaf := argLeaves at: 2.
					aBuilder atNode: self.
					"...stored, or the generator drops the declaration."
					aBuilder add: (aBuilder
						assign: (tempLeaves at: tempNames size)
						from: aBuilder trueLit).
					self ___emitIRLambdaPrologueOn___: aBuilder pos: posLeaf kw: kwLeaf.
					savedGen := aBuilder genLeaf.
					aBuilder genLeaf: nil.
					"Inside this lambda's scope frame, as the text path emits it."
					savedDepth := CallAst ___pushScope___: self kind: #function name: '<lambda>'.
					"A walrus target's read carries the text's unbound guard --
					``lambda: x + (x := 1)'' raises UnboundLocalError -- scoped to
					this block, as a nested def guards its own body locals."
					[aBuilder withGuardedLocals: (self ___irWalrusLocalNames___ collect: [:n | n asSymbol]) do: [
						(self ___irBodyHasYield___: body)
							ifTrue: [aBuilder add: (self ___emitIRGeneratorBodyOn___: aBuilder qualname: qual)]
							ifFalse: [aBuilder add: (body ___emitIRValueOn___: aBuilder)]]]
						ensure: [
							CallAst ___restoreScopeDepth___: savedDepth.
							aBuilder genLeaf: savedGen]]]].
	aBuilder atNode: self.
	specs := OrderedCollection new.
	specs add: { #'___pyNamed___:'. { aBuilder obj: '<lambda>' }. 0 }.
	self ___definingModuleStamp___ ifNotNil: [:modName |
		specs add: { #'___pyModuleNamed___:'. { aBuilder obj: (modName == None
			ifTrue: [None] ifFalse: [modName asString]) }. 0 }].
	self ___emitIRDoitGlobalsStampOn___: aBuilder into: specs.
	qual = '<lambda>' ifFalse: [
		specs add: { #'___pyQualname___:'. { aBuilder obj: qual asString }. 0 }].
	freeNames := self ___snapshotFreeVariableNames___.
	code := self ___emitIRPyCodeExprOn___: aBuilder qualname: qual.
	specs add: { #'___pyCode___:'. { code }. 0 }.
	"The parameter spec, as the text path stamps it (printSmalltalkOn:)."
	[ | specDef |
	specDef := FunctionDefAst new args: args; yourself.
	specDef hasSignatureSpec ifTrue: [
		specs add: { #'___pySig___:'. { specDef ___emitIRSignatureSpecOn___: aBuilder }. 0 }]] value.
	"And the closure cells, as the text path stamps them (emitClosureCellsOn:)."
	freeNames isEmpty ifFalse: [
		specs add: { #'___pyClosure___:'.
			{ self ___emitIRClosureCellsOn___: aBuilder names: freeNames }. 0 }].
	"A distinct function per evaluation, copied before the stamps -- see
	printSmalltalkOn:, and FunctionDefAst's IR path, which does the same."
	^ aBuilder cascade: (aBuilder send: #shallowCopy to: blk with: { } env: 0) specs: specs

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRLambdaPrologueOn___: aBuilder pos: posLeaf kw: kwLeaf [
	"printSmalltalkOn:'s parameter binding, statement for statement:

	    ((positional size) < nRequired) ifTrue: [TypeError ___checkMissingPositional___:
	        positional kwargs: kwargs names: #(...) posonly: N qualifiedName: '<lambda>'].
	    a := (positional size >= i) ifTrue: [positional at: i]
	        ifFalse: [(kwargs isNil not and: [kwargs includesKey: 'a'])
	            ifTrue: [kwargs at: 'a'] ifFalse: [<default temp> | <raise>]].
	    rest := tuple withAll: (positional copyFrom: n + 1 to: positional size).
	    TypeError ___checkMissingKeywordOnly___: kwargs
	        defaults: (___kwdefaults___ at: 1) names: #(...) qualifiedName: '<lambda>'.
	    k := kwargs ifNil: [<cell lookup>]
	        ifNotNil: [kwargs at: 'k' ifAbsent: [<cell lookup>]].     (every kwonly)
	    kw := kwargs isNil ifTrue: [PyDict new] ifFalse: [kwargs copy].
	    kw removeKey: 'a' ifAbsent: [].  ...                         (args + kwonly)

	preceded by the def's two arity guards (___argCountCheckDef___, #1493), and
	with every message naming the lambda's qualified name.  A positional-only
	parameter takes no kwargs gate: a keyword spelled like one is refused by the
	guard, or belongs to **kwargs when there is one."

	| posArgs posNames defaults firstWithDefault suffix posSize kwGate raise qual nPosonly |
	posArgs := (args posonlyargs ifNil: [#()]) , (args args ifNil: [#()]).
	posNames := posArgs collect: [:a | a name asString].
	defaults := args defaults ifNil: [#()].
	firstWithDefault := posNames size - defaults size + 1.
	suffix := self defaultTempSuffix.
	qual := CallAst ___qualnameFor___: self name: '<lambda>'.
	nPosonly := (args posonlyargs ifNil: [#()]) size.
	self ___argCountCheckDef___ ___emitIRArgCountChecksOn___: aBuilder
		pos: posLeaf kw: kwLeaf nPositional: posNames size.
	aBuilder atNode: self.
	posSize := [aBuilder send: #size to: (aBuilder var: posLeaf) with: { } env: 0].
	kwGate := [:pname |
		aBuilder
			andValue: (aBuilder send: #not
				to: (aBuilder send: #isNil to: (aBuilder var: kwLeaf) with: { } env: 0)
				with: { } env: 0)
			then: [aBuilder add: (aBuilder send: #includesKey: to: (aBuilder var: kwLeaf)
				with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname) } env: 0)]].
	raise := [:pname :kind |
		aBuilder send: #'___signalMissingArguments___:kind:qualifiedName:'
			to: (aBuilder globalNamed: #TypeError)
			with: { aBuilder obj: (Array with: (NameAst ___writtenSpellingOf___: pname)). aBuilder obj: kind. aBuilder obj: qual }].
	firstWithDefault > 1 ifTrue: [
		aBuilder if: (aBuilder send: #< to: posSize value with: { aBuilder obj: firstWithDefault - 1 } env: 0)
			then: [
				aBuilder add: (aBuilder
					send: #'___checkMissingPositional___:kwargs:names:posonly:qualifiedName:'
					to: (aBuilder globalNamed: #TypeError)
					with: {
						aBuilder var: posLeaf.
						aBuilder var: kwLeaf.
						aBuilder obj: ((posNames copyFrom: 1 to: firstWithDefault - 1) collect: [:n | NameAst ___writtenSpellingOf___: n]) asArray.
						aBuilder obj: (nPosonly min: firstWithDefault - 1).
						aBuilder obj: qual })]].
	posNames doWithIndex: [:pname :i |
		| fallback gate |
		fallback := [i >= firstWithDefault
			ifTrue: [aBuilder localVar: ('___lamdef_' , pname , suffix) asSymbol]
			ifFalse: [raise value: pname value: 'positional']].
		gate := aBuilder
			ifValue: (aBuilder send: #>= to: posSize value with: { aBuilder obj: i } env: 0)
			then: [aBuilder add: (aBuilder send: #at: to: (aBuilder var: posLeaf)
				with: { aBuilder obj: i } env: 0)]
			else: [aBuilder add: (i > nPosonly
				ifTrue: [aBuilder
					ifValue: (kwGate value: pname)
					then: [aBuilder add: (aBuilder send: #at: to: (aBuilder var: kwLeaf)
						with: { aBuilder obj: (NameAst ___writtenSpellingOf___: pname) } env: 0)]
					else: [aBuilder add: fallback value]]
				ifFalse: [fallback value])].
		aBuilder add: (aBuilder assign: (aBuilder leafFor: pname asSymbol) from: gate)].
	args vararg ifNotNil: [:v |
		| tail |
		tail := aBuilder send: #copyFrom:to: to: (aBuilder var: posLeaf)
			with: { aBuilder obj: posNames size + 1. posSize value } env: 0.
		aBuilder add: (aBuilder
			assign: (aBuilder leafFor: v name asString asSymbol)
			from: (aBuilder send: #withAll: to: (aBuilder globalNamed: #tuple)
				with: { tail } env: 0))].
	"Keyword-only parameters bind from the wrapper's LIVE cell by the nested
	def's own emitter, as printSmalltalkOn: does -- gated on THIS lambda
	declaring some, since an enclosing def's or lambda's ``___kwdefaults___''
	is visible here too (PyMethodIRBuilder >> nestedFunctionDo:)."
	(args kwonlyargs ifNil: [#()]) isEmpty ifFalse: [
		self ___argCountCheckDef___ ___emitIRNestedKeywordOnlyBindingOn___: aBuilder
			kw: kwLeaf cell: (aBuilder leafFor: #'___kwdefaults___').
		aBuilder atNode: self].
	args kwarg ifNotNil: [:k |
		| leaf |
		leaf := aBuilder leafFor: k name asString asSymbol.
		aBuilder add: (aBuilder assign: leaf from: (aBuilder
			ifValue: (aBuilder send: #isNil to: (aBuilder var: kwLeaf) with: { } env: 0)
			then: [aBuilder add: (aBuilder send: #new to: (aBuilder globalNamed: #PyDict) with: { } env: 0)]
			else: [aBuilder add: (aBuilder send: #copy to: (aBuilder var: kwLeaf) with: { } env: 0)])).
		((args args ifNil: [#()]) , (args kwonlyargs ifNil: [#()])) do: [:each |
			aBuilder add: (aBuilder send: #removeKey:ifAbsent: to: (aBuilder var: leaf)
				with: { aBuilder obj: each pythonName. aBuilder inBlockDo: [] } env: 0)]]

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRPyCodeExprOn___: aBuilder qualname: aQualname [
	"An un-added VALUE node building this lambda's code object, field for
	field the text's (___emitPyCodeExprOn___:qualname:).  Two places emit it:
	the ``___pyCode___:'' stamp that is the lambda's __code__, and a
	GENERATOR lambda's code thunk (___emitIRGeneratorBodyOn___:qualname:)."

	| code |
	code := aBuilder
		send: #'name:qualname:filename:firstlineno:argcount:posonlyargcount:kwonlyargcount:'
		to: (aBuilder globalNamed: #PyCode)
		with: {
			aBuilder obj: '<lambda>'.
			aBuilder obj: aQualname asString.
			aBuilder obj: self ___irFileName___ asString.
			aBuilder obj: (self beginLine ifNil: [0]).
			aBuilder obj: (args posonlyargs ifNil: [#()]) size + (args args ifNil: [#()]) size.
			aBuilder obj: (args posonlyargs ifNil: [#()]) size.
			aBuilder obj: (args kwonlyargs ifNil: [#()]) size }
		env: 0.
	"co_flags and co_varnames, as the text path stamps them."
	code := aBuilder send: #'___setFlags___:' to: code
		with: { aBuilder obj: self ___coFlags___ } env: 0.
	code := aBuilder send: #'___setVarnames___:' to: code
		with: { aBuilder obj: (self ___coVarnames___ collect: [:each | NameAst ___writtenSpellingOf___: each]) } env: 0.
	self ___coCellvars___ isEmpty ifFalse: [
		code := aBuilder send: #'___setCellvars___:' to: code
			with: { aBuilder obj: (self ___coCellvars___ collect: [:each | NameAst ___writtenSpellingOf___: each]) } env: 0].
	self ___snapshotFreeVariableNames___ isEmpty ifFalse: [
		code := aBuilder send: #'___setFreevars___:' to: code
			with: { aBuilder obj: (self ___coFreevars___ collect: [:each | NameAst ___writtenSpellingOf___: each]) } env: 0].
	(CompileOrderNames stampFor: self) ifNotNil: [:pair |
		code := aBuilder send: #'___setNames___:' to: code
			with: { aBuilder obj: pair } env: 0].
	^ code

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___emitIRValueOn___: aBuilder [
	"The lambda's function object, printSmalltalkOn:'s shape send for send
	(see ___irLambdaReasonUnguarded___:).  Positional defaults are evaluated
	once into the ``___lamdef_<p><suffix>___'' temps of an immediately-evaluated
	wrapper block, which the parameter bindings read; keyword-only parameters
	get a def's ``___kwdefaults___'' cell in the same wrapper, built by the
	def's own emitter, so ``__kwdefaults__'' has a mapping to report and to
	replace (see printSmalltalkOn:).  The stamps are cascaded onto the inner
	block (inside the wrapper), whose value the cascade answers."

	| defaults hasKwonly hasOuter posNames firstWithDefault suffix inner |
	defaults := args defaults ifNil: [#()].
	hasKwonly := (args kwonlyargs ifNil: [#()]) notEmpty.
	hasOuter := defaults notEmpty or: [hasKwonly].
	posNames := ((args posonlyargs ifNil: [#()]) , (args args ifNil: [#()])) collect: [:a | a name asString].
	firstWithDefault := posNames size - defaults size + 1.
	suffix := self defaultTempSuffix.
	aBuilder atNode: self.
	hasOuter ifFalse: [^ self ___emitIRLambdaBlockOn___: aBuilder].
	[
		| names values outer |
		names := OrderedCollection new.
		1 to: defaults size do: [:i |
			names add: ('___lamdef_' , (posNames at: firstWithDefault + i - 1) , suffix) asSymbol].
		hasKwonly ifTrue: [names add: #'___kwdefaults___'].
		values := self ___argCountCheckDef___ ___emitIRDefaultValuesOn___: aBuilder.
		aBuilder atNode: self.
		outer := aBuilder blockWithArgs: #( #'___defs___' ) temps: names asArray do: [:argLeaves :leaves |
			aBuilder withLocals: ((1 to: names size) collect: [:i | (names at: i) -> (leaves at: i)]) do: [
				self ___argCountCheckDef___
					___emitIRDefaultTemps___: leaves from: (argLeaves at: 1) on: aBuilder.
				aBuilder atNode: self.
				aBuilder add: (self ___emitIRLambdaBlockOn___: aBuilder)]].
		aBuilder atNode: self.
		^ aBuilder send: #value: to: outer with: { values } env: 0
	] value

]

{ #category : 'Grail-super' }
LambdaAst >> ___emitOwnClassCellWith___: e [
	"The ``__class__'' cell of a lambda written in a class body (#3682), through
	a ClassBuildEmitter so that the text and the IR share it:

	    (PyCell @env0:___ownClassCellWhere___: [<cls>])

	The class is the variable the body builds it in, as
	CallAst >> ___emitClassBodyLambdaSuperProxyWith___:lambda: reads it."

	CallAst classNeedsClassCell: true.
	^ e paren: [
		e send: #'___ownClassCellWhere___:' env: 0 to: [e var: 'PyCell']
			with: {[e block: [e var: CallAst ___classBeingCompiledVar___]]}]

]

{ #category : 'Grail-code generation' }
LambdaAst >> ___emitPyCodeExprOn___: aStream qualname: qualified [
	"The text path's expression for this lambda's code object: the PyCode
	with the qualname, co_flags and co_varnames a def's code object carries
	(FunctionDefAst >> emitCodeExtrasOn:), and its co_cellvars, co_freevars
	and co_names when it has them.  Without them a lambda's co_varnames was an
	AttributeError, its co_flags 0 and a nested lambda's co_qualname the bare
	'<lambda>' (#1228).

	Two places print it: the ``___pyCode___:'' stamp that is the lambda's
	__code__, and a GENERATOR lambda's code thunk (withBlock:name:qualname:
	nestedCode:), which answers the same fields if the function's own code
	cannot be had.  Every element is a literal."

	aStream nextPut: $(.
	"One more parenthesis for the co_cellvars setter, and one for the
	co_freevars setter, when there is one."
	self ___coCellvars___ isEmpty ifFalse: [aStream nextPut: $(].
	self ___coFreevars___ isEmpty ifFalse: [aStream nextPut: $(].
	(CompileOrderNames stampFor: self) ifNotNil: [:pair | aStream nextPut: $(].
	aStream
		nextPutAll: '((PyCode @env0:name: ''<lambda>'' qualname: ''';
		nextPutAll: qualified asString;
		nextPutAll: ''' filename: '.
	self emitSourceFilenameLiteralOn: aStream.
	aStream
		nextPutAll: ' firstlineno: '; nextPutAll: (self beginLine ifNil: [0]) printString;
		nextPutAll: ' argcount: '; nextPutAll: ((args posonlyargs ifNil: [#()]) size + (args args ifNil: [#()]) size) printString;
		nextPutAll: ' posonlyargcount: '; nextPutAll: (args posonlyargs ifNil: [#()]) size printString;
		nextPutAll: ' kwonlyargcount: '; nextPutAll: (args kwonlyargs ifNil: [#()]) size printString;
		nextPutAll: ') @env0:___setFlags___: ';
		nextPutAll: self ___coFlags___ printString;
		nextPutAll: ') @env0:___setVarnames___: #('.
	self ___coVarnames___ do: [:each |
		aStream nextPutAll: ' '''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''''].
	aStream nextPutAll: ' ))'.
	self ___coCellvars___ isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setCellvars___: #('.
		self ___coCellvars___ do: [:each |
			aStream nextPutAll: ' '''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''''].
		aStream nextPutAll: ' ))'].
	self ___coFreevars___ isEmpty ifFalse: [
		aStream nextPutAll: ' @env0:___setFreevars___: #('.
		self ___coFreevars___ do: [:each |
			aStream nextPutAll: ' '''; nextPutAll: (NameAst ___writtenSpellingOf___: each); nextPutAll: ''''].
		aStream nextPutAll: ' ))'].
	"co_names, as a def's code object carries them (CompileOrderNames)."
	(CompileOrderNames stampFor: self) ifNotNil: [:pair |
		aStream
			nextPutAll: ' @env0:___setNames___: ';
			nextPutAll: (CompileOrderNames literalFor: pair);
			nextPutAll: ')'].

]

{ #category : 'Grail-scoping' }
LambdaAst >> ___freeVariableIsAssignable___: aSymbol [
	"True when the scope that binds free variable aSymbol holds it in an
	assignable Smalltalk temp, so its closure cell can have a writer block.
	The lambda's twin of CallAst class >> ___freeVariableIsAssignable___:for:,
	with the same rule when a def binds the name: the def must assign it.

	The walk stops at the NEAREST scope that binds the name, which the def's
	walk does not have to: it looks only at defs, while a lambda's free
	variable is as often bound by an enclosing lambda's parameter or a
	comprehension's target.  Both are block arguments, which ``x := v'' cannot
	assign -- CompileError 1001, which takes the module load down -- so their
	cells are read-only.  A class body ends the walk too: past it, the
	enclosing def's temps are not in lexical scope."

	| child node |
	child := self.
	node := parent.
	[node notNil] whileTrue: [
		(node isKindOf: ClassDefAst) ifTrue: [^ false].
		((self ___namesDeclaredGlobalBy___: node holding: child) includes: aSymbol)
			ifTrue: [^ false].
		((self ___namesBoundBy___: node holding: child) includes: aSymbol) ifTrue: [
			(node isKindOf: FunctionDefAst) ifFalse: [^ false].
			^ (node body writes ifNil: [#()]) includes: aSymbol].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'Grail-scoping' }
LambdaAst >> ___functionBodyHolds___: aNode [
	"See AbstractNode >> ___functionBodyHolds___:.  A lambda's scope is its
	body; its defaults, in the arguments node, are the enclosing scope's."

	^ body == aNode

]

{ #category : 'Grail-compile warnings' }
LambdaAst >> ___inferredTypeName___ [
	^ 'function'

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irBodyHasYield___: node [
	"Does this lambda's own body hold a ``yield'' / ``yield from'' -- the
	generator-lambda shape -- nested lambdas excluded?"

	node isNil ifTrue: [^ false].
	node isString ifTrue: [^ false].
	(node isKindOf: SequenceableCollection) ifTrue: [
		^ node anySatisfy: [:each | self ___irBodyHasYield___: each]].
	(node isKindOf: AbstractNode) ifFalse: [^ false].
	((node isKindOf: YieldAst) or: [node isKindOf: YieldFromAst]) ifTrue: [^ true].
	((node isKindOf: LambdaAst) and: [node ~~ self]) ifTrue: [^ false].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irBodyHasYield___: (node instVarAt: i)) ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irBodyHasYieldOrAwait___: node [
	node isNil ifTrue: [^ false].
	node isString ifTrue: [^ false].
	(node isKindOf: SequenceableCollection) ifTrue: [
		^ node anySatisfy: [:each | self ___irBodyHasYieldOrAwait___: each]].
	(node isKindOf: AbstractNode) ifFalse: [^ false].
	((node isKindOf: YieldAst) or: [(node isKindOf: YieldFromAst) or: [node isKindOf: AwaitAst]])
		ifTrue: [^ true].
	((node isKindOf: LambdaAst) and: [node ~~ self]) ifTrue: [^ false].
	node class allInstVarNames doWithIndex: [:nameSym :i |
		nameSym == #parent ifFalse: [
			(self ___irBodyHasYieldOrAwait___: (node instVarAt: i)) ifTrue: [^ true]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irChildLocals___: localSet [
	"For the census walk: the body is judged against the lambda's own scope."

	^ self ___irNestedLocals___: localSet

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irEligibleValueLocals___: localNames [
	"A lambda as a VALUE inside an IR-built def or method (cut 65): emittable
	as the text's closure block when ___irLambdaReason___: finds nothing to
	refuse."

	^ (self ___irLambdaReason___: localNames) isNil

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irFileName___ [
	"The module's real path, as emitSourceFilenameLiteralOn: spells it -- the
	same answer FunctionDefAst>>___irFileName___ gives."

	^ CallAst sourcePath ifNil: ['<grail>']

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irLambdaReason___: localNames [
	"Why this lambda cannot be emitted as a closure block, as a census Symbol
	(``LambdaAst:...''), or nil when it can.  Guarded: eligibility never raises."

	^ [self ___irLambdaReasonUnguarded___: localNames]
		on: Error do: [:ex | #'invariant:LambdaAst-probeRaised']

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irLambdaReasonUnguarded___: localNames [
	"printSmalltalkOn:'s shape is a def's closure block with an EXPRESSION body
	and a lighter prologue -- no arg-count guards, no shallowCopy, no
	signature spec or closure cells, and the stamps ``___pyNamed___:
	'<lambda>'; ___pyModuleNamed___:; ___pyQualname___:; ___pyCode___:''
	cascaded onto the block inside the defaults wrapper when there is one:

	    ([| ___lamdef_b_L_C___ ___kwdefaults___ | ___lamdef_b_L_C___ := <expr>.
	      ___kwdefaults___ := { <dict of keyword-only defaults, or nil> }.
	      [:___positional___ :___kwargs___ | | a b rest kw |
	        <missing-positional check>  a := positional[1] / kwargs['a'] / default / raise.
	        rest := <positional tail as tuple>.  <keyword-only bindings, from the cell>.
	        kw := <a copy of kwargs minus the bound names>.
	        <body expression>
	      ] ___pyNamed___: '<lambda>'; ...; ___pyCode___: (PyCode ...)] value)

	Admitted: positional / positional-only / keyword-only parameters, defaults
	(evaluated at the lambda's position, in the enclosing scope), *args and
	**kwargs, a body that is an emittable value against the enclosing locals
	plus the parameters, and (cut 75) a parameter spelled like a Smalltalk
	pseudo-variable, declared under the text's transport identifier; and (P1.2)
	a walrus in the body, whose target is a block temp as the text declares
	it, and a generator lambda, wrapped as the text wraps it.  Refused: an
	async generator expression in the body (an ``await'' in a genexp), and two parameters whose transport identifiers
	collide (``self'' and ``___self___'' -- the text fails to compile that
	shape too, so there is no oracle to agree with)."

	| own nestedLocals seed |
	"No ``args isNil'' row (`LambdaAst:noArgs', P1.3): the parser builds an
	empty ArgumentsAst for ``lambda:'', and a nil would raise on the next line
	inside ___irLambdaReason___:'s guard, which names it as the invariant."
	"A WALRUS no longer refuses: its target is one of ___irOwnNames___, a block
	temp of the lambda as in the text (LambdaAst:walrus is retired)."
	own := self ___irOwnNames___.
	"A parameter spelled like a Smalltalk pseudo-variable no longer refuses
	(cut 75): the block temp is DECLARED under the text's transport identifier
	(``self'' -> ``_self'', ___irOwnLeafNames___) while the builder's local
	table stays keyed by the Python name -- cut 74's rule for a nested def,
	which is the same block one node class over.  Still refused: two bindings
	whose transport identifiers collide (``self'' and ``_self'' in one
	lambda)."
	(self ___irLeafNamesCollide___: own) ifTrue: [^ #'LambdaAst:leafNameCollision'].
	"A GENERATOR lambda -- ``lambda: (yield 1)'', test_generators'
	test_lambda_generator -- no longer refuses: the body is wrapped as the
	text wraps it, ``PythonGenerator ___withBlock___: [:___gen___ | body]''
	(___emitIRLambdaBlockOn___:).

	What still refuses is an ``await'' with no ``yield'', and it is NOT the
	SyntaxError this used to assume.  A bare await in a lambda, one in a
	list / set / dict comprehension there, and one in a generator
	expression's FIRST iterable are all ``'await' outside async function''
	(or the async-comprehension error) in the parser.  What reaches here is
	``lambda y: (await x for x in y)'' -- an ASYNC GENERATOR EXPRESSION in the
	body, valid Python, which ___irBodyHasYieldOrAwait___: finds because it
	descends into the genexp.  So the row is named for that
	(`LambdaAst:awaitInGenexp'; it used to say `LambdaAst:yield', P1.3).  It
	stays refused because IR has no async generator expression yet
	(GeneratorExpAst >> ___irEligibleValueLocals___:), so the text builds it
	-- now correctly, as an async_generator (#2231)."
	((self ___irBodyHasYieldOrAwait___: body)
		and: [(self ___irBodyHasYield___: body) not]) ifTrue: [^ #'LambdaAst:awaitInGenexp'].
	(args defaults ifNil: [#()]) do: [:d |
		(d ___irEligibleValueLocals___: localNames) ifFalse: [^ #'LambdaAst:defaultExpr']].
	(args kw_defaults ifNil: [#()]) do: [:d |
		(d notNil and: [(d ___irEligibleValueLocals___: localNames) not])
			ifTrue: [^ #'LambdaAst:defaultExpr']].
	nestedLocals := self ___irNestedLocals___: localNames.
	(body ___irEligibleValueLocals___: nestedLocals) ifFalse: [^ #'LambdaAst:body'].
	"Every enclosing local read by the body must be bound at the lambda's
	position -- the enclosing statement's flow rule collects those reads
	through ___irReadLocalNamesInto___:locals: -- and the parameters are bound
	on entry, so no unbound read is possible inside; nothing else to prove."
	^ nil

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irLeafNamesCollide___: aCollectionOfNames [
	"True when two distinct Python names would want the SAME Smalltalk temp --
	a lambda binding both ``self'' and ``_self''.  FunctionDefAst's twin."

	| seen |
	seen := Set new.
	aCollectionOfNames do: [:n |
		| leaf |
		leaf := (NameAst ___transportIdentifierFor___: n asSymbol) asString.
		(seen includes: leaf) ifTrue: [^ true].
		seen add: leaf].
	^ false

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irNestedLocals___: localNames [
	| set |
	set := localNames copy.
	self ___irOwnNames___ do: [:n | set add: n].
	^ set

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irOwnLeafNames___ [
	"The SMALLTALK names the lambda's block declares its temps under, one per
	___irOwnNames___ entry and in the same order: the text's transport
	identifier (transportNamesFor:, NameAst class>>___transportIdentifierFor___:),
	so a parameter spelled like a Smalltalk pseudo-variable travels as
	``_self''.  The local table stays keyed by the PYTHON name -- cut 75, the
	lambda twin of cut 74."

	^ self ___irOwnNames___ collect: [:n | NameAst ___transportIdentifierFor___: n asSymbol]

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irOwnNames___ [
	"Every parameter name, as Strings, in the text's declaration order:
	positional (positional-only first), keyword-only, *vararg, **kwarg."

	| out |
	out := OrderedCollection new.
	(args posonlyargs ifNil: [#()]) do: [:a | out add: a name asString].
	(args args ifNil: [#()]) do: [:a | out add: a name asString].
	(args kwonlyargs ifNil: [#()]) do: [:a | out add: a name asString].
	args vararg ifNotNil: [:v | out add: v name asString].
	args kwarg ifNotNil: [:k | out add: k name asString].
	"...then every WALRUS target that is not already a parameter, the text's
	``bodyLocals'' (printSmalltalkOn:): PEP 572 binds ``lambda: (x := 1)'' in
	the lambda's own scope, so it is a block temp beside the parameters,
	declared under its transport identifier and registered in the local table
	for the body's duration -- which is all NamedExprAst's #local store needs."
	self ___irWalrusLocalNames___ do: [:n | (out includes: n) ifFalse: [out add: n]].
	^ out

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	"The enclosing locals a lambda READS: its defaults (evaluated where the
	lambda is) and, through the closure, the free variables of its body --
	enclosing locals it does not bind as parameters."

	| own outer |
	(args defaults ifNil: [#()]) do: [:d | d ___irReadLocalNamesInto___: aSet locals: localSet].
	(args kw_defaults ifNil: [#()]) do: [:d |
		d ifNotNil: [d ___irReadLocalNamesInto___: aSet locals: localSet]].
	own := self ___irOwnNames___.
	outer := localSet reject: [:n | own includes: n].
	body ___irReadLocalNamesInto___: aSet locals: outer.
	^ self

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irRefusalDetail___: localSet [
	"The predicate is this reason's isNil, so a nil here means the two drifted:
	an INVARIANT (P1.3)."

	^ (self ___irLambdaReason___: localSet) ifNil: [#'invariant:LambdaAst-noReason']

]

{ #category : 'Grail-IR Codegen' }
LambdaAst >> ___irWalrusLocalNames___ [
	"The names a walrus in the body binds in this lambda's scope (``writes''),
	as Strings, parameters excluded -- a walrus that rebinds a parameter writes
	the parameter's own temp, as the text's declaration skips it."

	| params |
	params := OrderedCollection new.
	((args posonlyargs ifNil: [#()]) , (args args ifNil: [#()])
		, (args kwonlyargs ifNil: [#()])) do: [:a | params add: a name asString].
	args vararg ifNotNil: [:v | params add: v name asString].
	args kwarg ifNotNil: [:k | params add: k name asString].
	^ ((writes ifNil: [#()]) collect: [:w | w asString])
		reject: [:w | params includes: w]

]

{ #category : 'Grail-scoping' }
LambdaAst >> ___nameIsBoundBetween___: aNameAst [
	"Does a scope nested in this lambda, between it and aNameAst, bind the
	name aNameAst reads -- a nested lambda's parameter or walrus target, or a
	comprehension's target?  Then the read is that scope's, not a free
	variable of this lambda."

	| child node sym t |
	sym := aNameAst id asSymbol.
	child := aNameAst.
	node := aNameAst parent.
	[node notNil and: [node ~~ self]] whileTrue: [
		((node isKindOf: LambdaAst) and: [node body == child]) ifTrue: [
			((node ___coParameterNames___ anySatisfy: [:n | n asSymbol == sym])
				or: [(node writes ifNil: [#()]) anySatisfy: [:n | n asSymbol == sym]])
					ifTrue: [^ true]].
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]]) ifTrue: [
				t := IdentitySet new.
				self ___compTargetNamesOf___: node into: t.
				(t anySatisfy: [:n | n asSymbol == sym]) ifTrue: [^ true]].
		child := node.
		node := node parent].
	^ false

]

{ #category : 'Grail-declaration checks' }
LambdaAst >> ___noteNamesIn___: aScope [
	"Its defaults.  The body is a scope that can declare nothing."

	aScope visit: args

]

{ #category : 'Grail-scoping' }
LambdaAst >> ___snapshotFreeVariableNames___ [
	"The FREE VARIABLES of this lambda, sorted by code point as CPython sorts
	co_freevars: names its body reads -- at any depth, so a name only a nested
	lambda reads is carried through here, as CPython carries it -- that
	neither it nor a scope nested in it binds, and that an enclosing function
	scope does bind.  See ___snapshotLocalNamesAt___: and ___coFreevars___.

	Each name is decided by the NEAREST enclosing scope that binds or declares
	it, as CPython decides it: a def that declares the name ``global'' makes it
	a global for this lambda too, even when a def further out binds it.  A
	class body binds nothing for it (class scope is skipped when a free
	variable is resolved), so the walk goes on past one.

	Sorted with GemStone's String compare, which is a collation, this answered
	('_c', 'a', 'B') where CPython has ('B', '_c', 'a'), as a def's free
	variables once did (#2821)."

	| own mentioned free child node |
	own := IdentitySet new.
	self ___coParameterNames___ do: [:n | own add: n asSymbol].
	(writes ifNil: [#()]) do: [:n | own add: n asSymbol].
	mentioned := IdentitySet new.
	body ___descendantsDo___: [:n |
		((n isKindOf: NameAst)
			and: [(own includes: n id asSymbol) not
			and: [(self ___nameIsBoundBetween___: n) not]])
				ifTrue: [mentioned add: n id asSymbol]].
	free := IdentitySet new.
	child := self.
	node := parent.
	[node notNil and: [mentioned notEmpty]] whileTrue: [
		| binds globals |
		binds := self ___namesBoundBy___: node holding: child.
		globals := self ___namesDeclaredGlobalBy___: node holding: child.
		mentioned copy do: [:n |
			(globals includes: n)
				ifTrue: [mentioned remove: n]
				ifFalse: [
					(binds includes: n) ifTrue: [
						free add: n.
						mentioned remove: n]]].
		child := node.
		node := node parent].
	"And ``__class__'' when the body calls ``super()'' or reads ``__class__''
	inside a class: the class body's cell, which the walk skips (#3151)."
	((free includes: #'__class__') not
		and: [CallAst ___closesOverClassCell___: self])
			ifTrue: [free add: #'__class__'].
	^ free asSortedCollection: [:a :b |
		(a asString @env1:___codePointCompare___: b asString) <= 0]

]

{ #category : 'Grail-scoping' }
LambdaAst >> ___snapshotLocalNamesAt___: aNode [
	"The names a locals() snapshot taken at aNode, inside this lambda's body,
	reports, as Symbols in CPython's order: the parameters, the
	walrus targets the body binds, the free variables the body reads, and last
	the targets of every comprehension between aNode and this lambda, which
	CPython inlines into the lambda's frame (PEP 709).

	A free variable is a name the body mentions and does not bind that an
	enclosing FUNCTION scope binds -- a def's body, an enclosing lambda, an
	enclosing comprehension.  A class body is skipped, as CPython skips it
	resolving a free name, and a module-level name is a global, not a local."

	| names own comps child node |
	names := OrderedCollection new.
	self ___coParameterNames___ do: [:n | names add: n asSymbol].
	(writes ifNil: [#()]) do: [:n | (names includes: n asSymbol) ifFalse: [names add: n asSymbol]].
	own := names copy.
	(self ___snapshotFreeVariableNames___ reject: [:n | own includes: n])
		do: [:n | names add: n].
	comps := OrderedCollection new.
	child := aNode.
	node := aNode parent.
	[node notNil and: [node ~~ self]] whileTrue: [
		((node isKindOf: ListCompAst)
			or: [(node isKindOf: DictCompAst)
			or: [(node isKindOf: SetCompAst)
			or: [node isKindOf: GeneratorExpAst]]]) ifTrue: [
				| t |
				t := OrderedCollection new.
				self ___compTargetNamesOf___: node into: t.
				comps addAllFirst: t].
		child := node.
		node := node parent].
	comps do: [:n | (names includes: n asSymbol) ifFalse: [names add: n asSymbol]].
	^ names

]

{ #category : 'Grail-super' }
LambdaAst >> ___superArgumentName___ [
	"The parameter a zero-argument ``super()'' in this lambda binds as its
	object -- the first POSITIONAL one, as CPython takes localsplus[0] of a
	frame whose co_argcount is not zero -- or nil when there is none, which
	is CPython's ``super(): no arguments''.  ``lambda *a: super()'' has none."

	args isNil ifTrue: [^ nil].
	(args posonlyargs ifNil: [#()]) notEmpty ifTrue: [^ args posonlyargs first name asSymbol].
	(args args ifNil: [#()]) notEmpty ifTrue: [^ args args first name asSymbol].
	^ nil

]

{ #category : 'Grail-other' }
LambdaAst >> args [
	^args

]

{ #category : 'Grail-other' }
LambdaAst >> args: newValue [
	args := newValue

]

{ #category : 'Grail-other' }
LambdaAst >> body [
	^body

]

{ #category : 'Grail-other' }
LambdaAst >> body: newValue [
	body := newValue

]

{ #category : 'Grail-other' }
LambdaAst >> cellNames [
	"The parameters of this lambda that a scope nested in its body reads as
	free -- its cell variables, as a set of Symbols (PythonParser >> popScope)."

	^ cellNames

]

{ #category : 'Grail-other' }
LambdaAst >> cellNames: aSetOrNil [
	cellNames := aSetOrNil

]

{ #category : 'Grail-other' }
LambdaAst >> defaultTempSuffix [
	"Suffix that makes this lambda's def-time default temps unique: its
	SOURCE POSITION.  Without it, ``def f(a=1): return lambda a=2: a'' would
	have the lambda's outer block redeclare the enclosing method's
	``___lamdef_a...'' temp, which is a Smalltalk compile error rather than
	shadowing.  Two lambdas cannot share a begin position, so the suffix is
	unique and stable across recompiles.  ``line''/``column'' (the
	AbstractLocationNode accessors for beginLine/beginColumn -- note there is
	no ``beginColumn'' reader) are nil for synthesised nodes, hence the
	guards."

	^ '_' , (self line ifNil: [0]) printString , '_'
		, (self column ifNil: [0]) printString , '___'

]

{ #category : 'Grail-other' }
LambdaAst >> deletedNamesInSubtree [
	"Always empty: a lambda's body is a single EXPRESSION, and ``del''
	is a statement, so no lambda can unbind one of its own parameters.
	Answered so NameAst's parameter-guard analysis can treat lambdas
	and defs uniformly (see FunctionDefAst >> deletedNamesInSubtree).

	A ``del'' in a def NESTED inside a lambda is impossible for the same
	reason -- a lambda body cannot contain a def."

	^ IdentitySet new

]

{ #category : 'Grail-code generation' }
LambdaAst >> emitClosureCellsOn: aStream [
	"The ``; @env0:___pyClosure___: { <cell>. ... }'' cascade that gives this
	lambda its ``__closure__'', or nothing when it closes over nothing, which
	leaves __closure__ None as in CPython.  A lambda had no cells at all
	(#2822).

	The twin of FunctionDefAst >> emitClosureCellsOn:, which says why each
	cell is a reader block over the name as it resolves AT THE LAMBDA SITE, and
	when it gets a writer.  The stamp only records the site: __closure__ is
	rebuilt per function object from its own context (ExecBlockAttrs class >>
	___closureFor___:), so each evaluation reports its own bindings."

	| freeNames |
	freeNames := self ___snapshotFreeVariableNames___.
	freeNames isEmpty ifTrue: [^ self].
	aStream nextPutAll: '; @env0:___pyClosure___: { '.
	freeNames do: [:each |
		| readSrc |
		(each asSymbol == #'__class__' and: [self ___closesOverOwnClassCell___]) ifTrue: [
			self ___emitOwnClassCellWith___: (ClassBuildTextEmitter on: aStream).
			aStream nextPutAll: '. '] ifFalse: [
		readSrc := CallAst ___freeVariableReadSource___: each parent: parent.
		aStream nextPutAll: '(PyCell @env0:reader: ['; nextPutAll: readSrc.
		((readSrc = each asString) and: [self ___freeVariableIsAssignable___: each])
			ifTrue: [
				aStream
					nextPutAll: '] setter: [:___cv___ | ';
					nextPutAll: each asString;
					nextPutAll: ' := ___cv___]). ']
			ifFalse: [aStream nextPutAll: ']). ']]].
	aStream nextPutAll: '}'

]

{ #category : 'Grail-other' }
LambdaAst >> isVariableIsDeclared: aSymbol [
	"A lambda's parameter list IS its scope.  NameAst's load-context
	walk asks every ancestor whether the name is declared so it can
	choose between a local read and the module-symbol fallback.
	Without this override the lambda body falls through to the
	enclosing function's scope; ``lambda p: p[0]`` would treat ``p``
	as a free name, emit ``(self at: #'p' ifAbsent: [NameError ...])``,
	and raise NameError at call time.

	The parameter list is not ALL of its scope, though: a walrus binds
	here too (see writes).  Reading params only, a class-body
	``computed = (lambda: (c := 5) + c)()`` declared the temp and then
	emitted a MODULE lookup for the read -- NameError at class-build
	time -- because this walk is what the class-body value-emit branch
	consults before falling back to the module."

	(writes notNil and: [writes includes: aSymbol asSymbol]) ifTrue: [^ true].
	((args posonlyargs , args args)
		anySatisfy: [:a | a name asSymbol == aSymbol asSymbol])
		ifTrue: [^ true].
	args vararg ifNotNil: [
		args vararg name asSymbol == aSymbol asSymbol ifTrue: [^ true]].
	(args kwonlyargs anySatisfy: [:a | a name asSymbol == aSymbol asSymbol])
		ifTrue: [^ true].
	args kwarg ifNotNil: [
		args kwarg name asSymbol == aSymbol asSymbol ifTrue: [^ true]].
	^ super isVariableIsDeclared: aSymbol

]

{ #category : 'Grail-other' }
LambdaAst >> isVariableIsDeclaredFromMethod: aSymbol [
	"Same scope test as ``isVariableIsDeclared:`` — a lambda hides
	its params from the enclosing-method walk too."

	^ self isVariableIsDeclared: aSymbol

]

{ #category : 'Grail-other' }
LambdaAst >> name [

	^'<lambda>'

]

{ #category : 'Grail-other' }
LambdaAst >> printSmalltalkOn: aStream [
	"Generate Smalltalk for a lambda expression.

	`lambda x, y: x + y` compiles to:
	  [:___positional___ :___kwargs___ |
	    | x y |
	    x := (___positional___ @env0:size @env0:>= 1)
	      ifTrue: [___positional___ @env0:at: 1]
	      ifFalse: [(___kwargs___ @env0:isNil @env0:not
	          and: [___kwargs___ @env0:includesKey: 'x'])
	        ifTrue: [___kwargs___ @env0:at: 'x']
	        ifFalse: [TypeError ___signal___: '... missing required argument: x']].
	    ...
	    x __add__: y]

	`lambda self, *args, **kwargs: self(*args, **kwargs)` compiles to the same
	shape plus the *args tail and the **kwargs dict.

	A lambda WITH DEFAULTS wraps all of that in an immediately-invoked OUTER
	block that evaluates each default expression exactly ONCE:
	  ([ | ___lamdef_x_3_11___ |
	     ___lamdef_x_3_11___ := <expr>.
	     [:___positional___ :___kwargs___ | ... ] ] value)

	HISTORY.  Defaults and keyword matching were previously UNSUPPORTED, and
	the failure mode was not a diagnostic: every named parameter was bound
	with a bare ``___positional___ at: i'', so an argument the caller did not
	pass POSITIONALLY indexed past the end of the Array and raised an
	OffsetError (error 2003).  That is a Smalltalk error — uncatchable from
	Python and fatal to the whole module load.  Both ``(lambda x=1: x)()'' and
	``(lambda x: x)(x=5)'' hit it, and ``lambda m=make: ...'' is THE idiom for
	capturing a loop variable by value, so it was reachable from ordinary
	Python code (it took a bisect to find while writing an unrelated fixture).

	WHY THE OUTER BLOCK.  Python evaluates a default ONCE, in the enclosing
	scope, when the lambda is created — that is the whole point of
	``lambda m=make:'' (capture the binding as it is NOW, not at call time),
	and it is what makes a mutable default shared across calls.  Evaluating
	the expression inside the inner block would re-run it per call and read
	the wrong binding.  See defaultTempSuffix for why the temps carry a
	source position.

	The POSITIONAL unpacking mirrors FunctionDefAst's
	printPositionalUnpackingOn:..., deliberately duplicated rather than
	shared: that also carries the module-level-def and class-body cases
	(caching a default on the module instance, ``self isModuleLevelDef''),
	none of which a lambda has.  The two must stay in step.  The KEYWORD-ONLY
	binding is the closure form's own (emitKeywordOnlyBindingOn:, with its
	cell), which has no such cases to carry, so it is shared.

	ARITY GUARDS (#1493).  The too-many-positional and unexpected-keyword
	checks are FunctionDefAst's own, emitted by a stand-in def carrying this
	lambda's arguments (see ___argCountCheckDef___), ahead of the binding as in
	a def.  Without them a lambda silently dropped extra positional arguments
	and unknown keywords: ``(lambda a: a)(1, 2)'' answered 1.  Every message
	names the lambda by its QUALIFIED name, as CPython's do --
	``f.<locals>.<lambda>() takes 1 positional argument but 2 were given''."

	| posArgs transport kwonlyNames varargName kwargName
	  defaults firstWithDefault suffix hasOuter hasKwonly
	  qualified bodyLocals bodyLit outerLit savedScopeDepth |
	"The lambda's BODY is its frame's ``current statement'': CPython underlines
	``foo(*args)'' in ``(lambda *args: foo(*args))(1,2,3,4)'' for the <lambda>
	frame and the whole call for the frame that made it.  Grail emitted no store
	inside the block at all, so the walk scanned back past the ``['' and gave the
	lambda its CALLER's span -- both frames underlined the outer call.

	Emitted only where a store is meaningful: inside a function or a module body
	(the same test ___emitCurPosBefore:on: uses) and only when the enclosing
	store is known, since the block's store has to be undone afterwards -- see
	the restore after the closing bracket."

	bodyLit := nil.
	outerLit := CallAst curPosLiteralInEffect.
	((CallAst functionBeingCompiled notNil or: [CallAst moduleBodyBeingCompiled])
		and: [outerLit notNil and: [self ___bodyHasAFullSpan___]])
		ifTrue: [
			bodyLit := [body ___pyPositionLiteralArray]
				on: Error do: [:ex | ex return: nil]].
	posArgs := args posonlyargs , args args.
	qualified := CallAst ___qualnameFor___: self name: '<lambda>'.
	transport := self transportNamesFor: posArgs.
	kwonlyNames := self transportNamesFor: args kwonlyargs.
	varargName := args vararg ifNotNil: [:v | v name asString].
	kwargName := args kwarg ifNotNil: [:k | k name asString].
	"``defaults'' is right-aligned across the combined posonly + regular
	positional sequence (CPython semantics): the LAST n parameters have
	defaults, the earlier ones are required."
	defaults := args defaults ifNil: [#()].
	firstWithDefault := transport size - defaults size + 1.
	suffix := self defaultTempSuffix.
	hasKwonly := kwonlyNames notEmpty.
	hasOuter := defaults notEmpty or: [hasKwonly].

	"Def-time default capture: an outer block that evaluates every default
	once and answers the inner block.  Parenthesised so the trailing
	``value'' send can't be captured by a surrounding binary/keyword message.

	THE DEFAULTS ARE EVALUATED OUTSIDE that block and handed to it in an
	array, so that it, and the function in it, do not hold the enclosing
	method's variables (FunctionDefAst >> ___emitDefaultValuesOn___:).

	KEYWORD-ONLY PARAMETERS GET A DEF'S CELL, ``{ <dict or nil> }'', built by
	the def's own emitter (emitKwDefaultsCellOn:)
	and read by the binding below, so they need the wrapper even with no
	default at all.  Each keyword-only default used to be a ``___lamdef_''
	temp of its own, which the binding read directly: there was no mapping
	for ``__kwdefaults__'' to report, so it was None for every lambda, and
	assigning or deleting it changed nothing a call did.  The cell is the
	wrapper's temp, so each evaluation of the lambda has its own, and
	ExecBlockAttrs class >> ___kwDefaultsCellFor___: finds it through the
	block's method as it does a def's.  No ``___pyKwDefaults___:'' stamp:
	that def-site record is only the def's fallback, and it would cost a
	table write per evaluation.  The plain name can shadow an enclosing
	def's or lambda's cell, because each lives in its own wrapper block."
	hasOuter ifTrue: [
		aStream nextPutAll: '([:___defs___ |'; lf; nextPutAll: '| '.
		1 to: defaults size do: [:i |
			aStream nextPutAll: '___lamdef_';
				nextPutAll: (transport at: firstWithDefault + i - 1);
				nextPutAll: suffix; space].
		hasKwonly ifTrue: [aStream nextPutAll: '___kwdefaults___ '].
		aStream nextPut: $|; lf.
		1 to: defaults size do: [:i |
			aStream nextPutAll: '___lamdef_';
				nextPutAll: (transport at: firstWithDefault + i - 1);
				nextPutAll: suffix; nextPutAll: ' := ___defs___ @env0:at: ';
				nextPutAll: i printString; nextPut: $.; lf].
		hasKwonly ifTrue: [
			aStream nextPutAll: '___kwdefaults___ := ___defs___ @env0:at: ';
				nextPutAll: (defaults size + 1) printString; nextPut: $.; lf]].

	"Underscored sentinels, not bare ``positional''/``keywords'': a lambda
	parameter spelled like the dispatch temp would otherwise collide with it."
	"Open a paren when there is no defaults wrapper to supply one: unlike a
	def -- which is a STATEMENT -- a lambda is an expression in arbitrary
	positions, and the trailing ``___pyCode___:'' keyword send below would
	otherwise be absorbed by a surrounding keyword message."
	hasOuter ifFalse: [aStream nextPut: $(].
	aStream nextPutAll: '[:___positional___ :___kwargs___ |'.

	"Declare locals for every parameter name (positional + kwonly + *args +
	**kwargs) -- for every name the BODY binds, which for a lambda means its
	walrus targets -- and for this lambda's OWN ___curPos___ when one is being
	emitted.

	The body half was missing entirely.  ``lambda: (n := 1) + n'' emitted
	``(n := 1) ___binOpAdd___: (self ___moduleAttrLoad___: #n)'' in a
	block with no ``| n |'' -- a Smalltalk CompileError, uncatchable, and
	fatal to the whole enclosing method.  Where an enclosing function
	happened to have a same-named local the code compiled and was WORSE:
	the lambda wrote the outer temp, so ``n = 99'' before the lambda came
	back 1 instead of 99.  PEP 572 binds in the scope containing the
	walrus, and that scope is the lambda.

	A name that is already a parameter is skipped -- ``lambda n:
	(n := 1)'' rebinds the parameter, and declaring it twice does not
	compile.

	The ___curPos___ declaration SHADOWS the enclosing scope's temp of that name
	rather than assigning through to it, which is what keeps the store below
	from corrupting the enclosing frame's position at run time: the enclosing
	function reads ___curPos___ when it catches (TryAst's ___pushCatchingFrame___),
	and a lambda called from inside its try body would otherwise leave the
	lambda's own span standing there.  GemStone allows a block temp to shadow an
	enclosing block's or method's temp -- verified, both one and two levels
	deep -- so this costs a slot and nothing else."
	bodyLocals := (writes ifNil: [#()]) reject: [:each |
		| name |
		name := NameAst ___transportIdentifierFor___: each.
		(transport includes: name)
			or: [(kwonlyNames includes: name)
			or: [varargName = name or: [kwargName = name]]]].
	bodyLocals := bodyLocals asSortedCollection: [:a :b | a asString <= b asString].
	(transport isEmpty and: [kwonlyNames isEmpty
		and: [varargName isNil and: [kwargName isNil
		and: [bodyLocals isEmpty and: [bodyLit isNil]]]]])
		ifFalse: [
			aStream nextPutAll: ' | '.
			bodyLit ifNotNil: [aStream nextPutAll: '___curPos___'; space].
			transport do: [:n | aStream nextPutAll: n; space].
			kwonlyNames do: [:n | aStream nextPutAll: n; space].
			varargName ifNotNil: [aStream nextPutAll: varargName; space].
			kwargName ifNotNil: [aStream nextPutAll: kwargName; space].
			bodyLocals do: [:n |
				aStream nextPutAll: (NameAst ___transportIdentifierFor___: n); space].
			aStream nextPut: $|.
		].
	aStream lf.

	"The call is validated before anything is bound, as a def's is: CPython
	reports an unknown keyword ahead of a missing parameter."
	self ___argCountCheckDef___
		printArgCountChecksOn: aStream
		positionalName: '___positional___'
		kwargsName: '___kwargs___'
		nPositional: posArgs size.

	"Bind each named positional: the positional slot, else the same-named
	keyword, else the def-time default, else a catchable TypeError.  The
	keyword LOOKUP uses the Python name while the temp uses the transport
	name, so a reserved-name param (``lambda self=x: ...'') is still passable
	as ``self=''.  Keys are Python str (Smalltalk String) to match the dict
	CallAst>>printKeywordsDictOn: builds."
	"All-at-once missing-parameter report, before the binding loop, which sees
	one parameter at a time -- as in FunctionDefAst.  A lambda's __qualname__ is
	``<lambda>'', which is what CPython names in the message.  Guarded on the
	positional count so an ordinary call pays a compare and no send."
	firstWithDefault > 1 ifTrue: [
		aStream
			nextPutAll: '((___positional___ @env0:size) @env0:< ';
			nextPutAll: (firstWithDefault - 1) printString;
			nextPutAll: ') ifTrue: [TypeError ___checkMissingPositional___: ___positional___ kwargs: ___kwargs___ names: #( '.
		1 to: firstWithDefault - 1 do: [:i |
			aStream nextPut: $'; nextPutAll: (posArgs at: i) pythonName;
				nextPutAll: ''' '].
		aStream
			nextPutAll: ') posonly: ';
			nextPutAll: ((args posonlyargs size) min: firstWithDefault - 1) printString;
			nextPutAll: ' qualifiedName: '''; nextPutAll: qualified; nextPutAll: '''].'; lf].
	"A POSITIONAL-ONLY parameter is never filled by keyword.  Without **kwargs
	the guard above has already refused such a call; with it, the keyword
	belongs to **kwargs and the parameter keeps its default --
	``(lambda a=1, /, **kw: (a, kw))(a=2)'' is (1, {'a': 2}) -- so its binding
	has no keyword lookup."
	transport doWithIndex: [:n :i |
		| pyName byKeyword |
		pyName := (posArgs at: i) pythonName.
		byKeyword := i > args posonlyargs size.
		aStream
			nextPutAll: n;
			nextPutAll: ' := (___positional___ @env0:size @env0:>= ';
			nextPutAll: i printString;
			nextPutAll: ') ifTrue: [___positional___ @env0:at: ';
			nextPutAll: i printString;
			nextPutAll: '] ifFalse: ['.
		byKeyword ifTrue: [
			aStream
				nextPutAll: '(___kwargs___ @env0:isNil @env0:not and: [';
				nextPutAll: '___kwargs___ @env0:includesKey: ''';
				nextPutAll: pyName;
				nextPutAll: ''']) ifTrue: [___kwargs___ @env0:at: ''';
				nextPutAll: pyName;
				nextPutAll: '''] ifFalse: ['].
		i >= firstWithDefault
			ifTrue: [
				aStream nextPutAll: '___lamdef_'; nextPutAll: n;
					nextPutAll: suffix]
			ifFalse: [
				"Unreachable once the pre-pass above has run; kept as the
				binding's own last word, in the same wording."
				aStream
					nextPutAll: 'TypeError ___signalMissingArguments___: #( ''';
					nextPutAll: pyName;
					nextPutAll: ''' ) kind: ''positional'' qualifiedName: ''';
					nextPutAll: qualified; nextPut: $'].
		aStream nextPutAll: (byKeyword ifTrue: [']].'] ifFalse: ['].']); lf.
	].

	"Bind *args to the remaining positional tail, wrapped as a TUPLE — the
	same expression FunctionDefAst uses.  It used to be a bare Array copy, so
	``(lambda *a: a)(1, 2)'' answered [1, 2] and isinstance(a, tuple) was
	False; splatting it back out worked, which is why the werkzeug proxy
	lambdas never noticed.  Empty tuple when the call passed exactly the fixed
	args."
	varargName ifNotNil: [
		aStream
			nextPutAll: varargName;
			nextPutAll: ' := ___tuple___ perform: #withAll: env: 0 withArguments: { ___positional___ @env0:copyFrom: ';
			nextPutAll: (transport size + 1) printString;
			nextPutAll: ' to: ___positional___ @env0:size }.';
			lf.
	].

	"Bind keyword-only parameters as a nested def's are, by the def's own
	emitter: the passed keyword, else the LIVE cell's entry, else a catchable
	TypeError -- and the all-at-once missing check, after the positional one
	(CPython's order), names EVERY keyword-only parameter, because which of
	them have a default is decided by the cell at call time, not here.  So
	``del f.__kwdefaults__['k']'' makes k required, as in CPython."
	hasKwonly ifTrue: [self ___argCountCheckDef___ emitKeywordOnlyBindingOn: aStream].

	"Bind **kwargs.  Python's ``**kwargs'' collects only the keywords that did
	NOT match a named parameter, and the incoming dict belongs to the caller
	— so COPY, then drop every name bound above.  Without the drop,
	``(lambda x, **kw: kw)(x=1)'' would report {'x': 1}.  posonlyargs are
	deliberately NOT dropped: a keyword spelled like a positional-only
	parameter legitimately lands in **kwargs (same rule as FunctionDefAst)."
	kwargName ifNotNil: [
		aStream
			nextPutAll: kwargName;
			nextPutAll: ' := ___kwargs___ @env0:isNil ifTrue: [PyDict @env0:new] ifFalse: [___kwargs___ @env0:copy].';
			lf.
		(args args , args kwonlyargs) do: [:each |
			aStream
				nextPutAll: kwargName;
				nextPutAll: ' @env0:removeKey: ''';
				nextPutAll: each pythonName;
				nextPutAll: ''' ifAbsent: [].';
				lf].
	].

	"This lambda's own position, so the <lambda> frame blames the body rather
	than the caller's call site.  Stores into the SHADOWED block temp declared
	above, so it is invisible to the enclosing frame at run time; what the
	traceback walk actually reads is this TEXT, scanned back from the ip."
	bodyLit ifNotNil: [
		CallAst curPosLiteralInEffect: bodyLit.
		aStream nextPutAll: '___curPos___ := '; nextPutAll: bodyLit;
			nextPutAll: '.'; lf].

	"Emit the body expression (single expression, not a statement list).

	A GENERATOR LAMBDA -- ``lambda: (yield)'', which is how _collections_abc
	names the generator type -- has its body wrapped as a generator def's is,
	so the call answers a PythonGenerator and the ___gen___ its yield reads is
	declared.  It used to be emitted bare, and the module failed to compile
	with ``undefined symbol ___gen___''.  It is the nestedCode: form a nested
	def's wrapper sends, sent in this block, so the generator takes the
	lambda as its function and its code as gi_code (#3154); the IR path
	emits the same (___emitIRGeneratorBodyOn___:qualname:).

	A YIELD makes it one, not an await.  An await reaches a lambda only inside
	a generator expression in its body -- anywhere else in a lambda it is a
	SyntaxError -- and there it makes the GENERATOR EXPRESSION asynchronous
	(PEP 530), not the lambda.  The test used to be
	___irBodyHasYieldOrAwait___:, which descends into the genexp, so
	``lambda y: (await x for x in y)'' answered a plain generator wrapping
	the body instead of the async generator the body builds (#2231)."
	"The body is emitted INSIDE this lambda's scope frame, so a lambda or genexpr
	nested in it is named through it -- ``<lambda>.<locals>.<lambda>'' (#1522).
	The defaults above are not: CPython evaluates them in the enclosing scope."
	savedScopeDepth := CallAst ___pushScope___: self kind: #function name: '<lambda>'.
	[(self ___irBodyHasYield___: body)
		ifTrue: [
			aStream nextPutAll: 'PythonGenerator @env1:withBlock: [:___gen___ |'; lf.
			body printSmalltalkOn: aStream.
			aStream
				nextPutAll: '] name: ''<lambda>'' qualname: ''';
				nextPutAll: qualified asString;
				nextPutAll: ''' nestedCode: ['.
			self ___emitPyCodeExprOn___: aStream qualname: qualified.
			aStream nextPutAll: ']']
		ifFalse: [body printSmalltalkOn: aStream]]
		ensure: [CallAst ___restoreScopeDepth___: savedScopeDepth].

	"A LINE BREAK before the closing bracket, so the restore below cannot share a
	line with the body.  The scan that recovers a position works at LINE
	granularity -- last store at or above the ip's caret line, and the last one on
	that line -- so a restore sitting after the body on one line is found by the
	body's own ip and undoes the store for the frame it was written for.  Measured
	exactly that way: the emitted text was right and the <lambda> frame still
	showed its caller's span."
	bodyLit ifNotNil: [aStream lf].
	aStream nextPut: $].
	bodyLit ifNotNil: [
		self ___emitCurPosRestoreCommentFor___: outerLit on: aStream.
		CallAst curPosLiteralInEffect: outerLit].
	"Stamp lambda.__code__, the same def-time PyCode cascade FunctionDefAst
	emits -- a lambda IS a function in Python and ``f.__code__'' is how
	introspection reaches its name, file and line.  Without it every lambda
	raised AttributeError there (test_scope testEvalExecFreeVars).  co_name is
	``<lambda>'', as in CPython.  ___pyCode___: answers the receiver, so the
	block stays the value of the expression.
	Emitted INSIDE the defaults wrapper when there is one, so the stamp lands
	on the inner callable block rather than on the outer setup block."
	"__name__, __module__ and __qualname__, none of which a lambda ever got.
	Without the ___pyNamed___ stamp all three answered the ``<closure>''
	placeholder, so ``(lambda: 1).__name__'' was '<closure>' where CPython says
	'<lambda>', and test_funcattrs' test___qualname__ compared '<closure>'
	against 'global_function.<locals>.<lambda>'.  co_name was ALREADY right (the
	PyCode below stamps it), which is why this read as a rendering problem rather
	than as a missing stamp -- the code object knew the name and the function
	object did not.

	A KEYWORD SEND for ___pyNamed___: and CASCADES for the rest, which is the
	rule FunctionDefAst records beside its own copy of this: two chained keyword
	sends parse as one combined selector that does not exist.  All three stamps
	answer self, so the cascade's value stays the block.

	___pyModuleNamed___: unconditionally, for the reason the def path gives: a
	module-level def forwards __module__ to its receiving module, and a block has
	no receiver to forward to, so without this a lambda's __module__ is the
	placeholder too.

	The qualname is SKIPPED when it equals the bare name.  A module-level lambda
	is simply ``<lambda>'' in CPython, and ExecBlock >> __qualname__ already falls
	back to __name__, so emitting it would only restate what the name says.

	THE PREFIX COMES FROM THE SCOPE STACK.  ``qualified'' is computed before this
	lambda pushes its own frame (around the body, above), and the walk would stop
	at that frame anyway, so it consumes exactly the enclosing scopes -- which IS
	a lambda's prefix.  Verified against CPython 3.14 for: '<lambda>' at module
	level, 'f.<locals>.<lambda>' inside a function, 'K.<lambda>' in a class body
	(no ``<locals>'' -- a class body is not a function scope), two lambdas in one
	scope sharing one qualname, and '<lambda>.<locals>.<lambda>' for one lambda
	inside another (#1522), which needs the push."
	"A DISTINCT function per evaluation, as for a def (see FunctionDefAst's
	shallowCopy, and why it is taken before the stamps): a lambda that
	captures nothing is a CLEAN block, which GemStone reuses as a literal, so
	``[lambda: None for _ in range(3000)]'' was one object three thousand times
	-- one entry in FastAPI's lru_cache of callables
	(test_callable_classification_cache_supports_large_apps), and an attribute
	set on one lambda was set on all of them."
	aStream nextPutAll: ' @env0:shallowCopy @env0:___pyNamed___: ''<lambda>'''.
	self ___emitModuleStampOn___: aStream.
	qualified = '<lambda>' ifFalse: [
		aStream
			nextPutAll: '; @env0:___pyQualname___: ''';
			nextPutAll: qualified;
			nextPutAll: ''''].
	"Its code object (___emitPyCodeExprOn___:qualname:)."
	aStream nextPutAll: '; @env0:___pyCode___: '.
	self ___emitPyCodeExprOn___: aStream qualname: qualified.
	"And the PARAMETER SPEC inspect.signature builds from, the def's own
	``___pySig___:'' stamp.  A lambda had none, so every lambda's signature was
	``()'' whatever it declared -- and pydantic, which decides from it whether
	``Field(default_factory=lambda data: ...)'' wants the validated data,
	called the factory with no argument.  Emitted by a FunctionDefAst carrying
	this lambda's arguments, so the two cannot drift."
	[ | specDef |
	specDef := FunctionDefAst new args: args; yourself.
	specDef hasSignatureSpec ifTrue: [
		aStream nextPutAll: '; @env0:___pySig___: '.
		specDef emitSignatureSpecOn: aStream]] value.
	"And its closure cells, as a def gets them (#2822)."
	self emitClosureCellsOn: aStream.
	hasOuter
		ifTrue: [
			aStream nextPutAll: '] @env0:value: '.
			self ___argCountCheckDef___ ___emitDefaultValuesOn___: aStream.
			aStream nextPut: $)]
		ifFalse: [aStream nextPut: $)].

]

{ #category : 'Grail-other' }
LambdaAst >> transportNamesFor: argNodes [
	"Reserved-name params (``self'', ``super'', ...) are transported as
	``_<name>'' — Smalltalk pseudo-variables can't be temps or assignment
	targets.  NameAst's reserved-param rename makes body references read the
	transport identifier."

	^ argNodes collect: [:each |
		(NameAst isReservedSmalltalkIdentifier: each name)
			ifTrue: [NameAst ___transportIdentifierFor___: each name]
			ifFalse: [each name asString]]

]

{ #category : 'Grail-other' }
LambdaAst >> writes [
	"The names this lambda BINDS in its own scope -- the parser's write
	set for the scope it pushes around the body, which for a lambda can
	only hold walrus targets: a lambda body is one expression, and ``:=''
	is the only binding form an expression has.

	PEP 572 puts that binding in the scope CONTAINING the walrus, and for
	``lambda: (n := 1) + n'' that scope is the lambda.  The set was
	collected all along and then dropped on the floor at popScope, which
	cost both halves of the name: printSmalltalkOn: declared temps for
	PARAMETERS only, so the store had nothing to write to, and
	___functionBindsPythonLocal___: looks for a BlockAst body -- which a
	lambda has not got -- so the load did not see a local either.

	Nil for hand-built nodes that never went through the parser; callers
	treat nil as empty."

	^ writes

]

{ #category : 'Grail-other' }
LambdaAst >> writes: aCollectionOrNil [
	writes := aCollectionOrNil

]
