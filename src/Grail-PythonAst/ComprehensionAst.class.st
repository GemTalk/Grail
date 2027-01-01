"https://docs.python.org/3/library/ast.html#ast.comprehension

A single for clause in a comprehension.

target is the variable(s) the comprehension iterates over.
iter is the iterable.
ifs is a list of test expressions.
is_async is 1 if it is an async comprehension, 0 otherwise.

Example:
>>> print(ast.dump(ast.parse('[x for x in numbers if x > 0]', mode='eval'), indent=4))
Expression(
    body=ListComp(
        elt=Name(id='x', ctx=Load()),
        generators=[
            comprehension(
                target=Name(id='x', ctx=Store()),
                iter=Name(id='numbers', ctx=Load()),
                ifs=[Compare(...)])]))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode
      ComprehensionAst(target iter ifs is_async)

"
Class {
	#name : 'ComprehensionAst',
	#superclass : 'AbstractNode',
	#instVars : [
		'target',
		'iter',
		'ifs',
		'is_async'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-code generation' }
ComprehensionAst class >> ___collectTargetNames___: aTarget into: seenSet on: aStream [
	"Emit each leaf NameAst id of a (possibly nested) tuple target as
	a block temp, once."

	(aTarget isKindOf: NameAst) ifTrue: [
		(seenSet includes: aTarget id asSymbol) ifFalse: [
			seenSet add: aTarget id asSymbol.
			aStream nextPutAll: ' '; nextPutAll: aTarget id].
		^ self].
	(aTarget isKindOf: StarredAst) ifTrue: [
		^ self ___collectTargetNames___: aTarget value into: seenSet on: aStream].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts do: [:e |
			self ___collectTargetNames___: e into: seenSet on: aStream]].

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRClause___: generators at: anIndex source: srcBlockOrNil alreadyAcquired: alreadyAcquired on: aBuilder innerBody: aBlock [
	"One for-clause, the text's target block:

	    [| ___iterN___ [___itemN___] <target names> |
	      ___iterN___ := (src) __iter__.
	      [true] whileTrue: [
	        x := ___iterN___ @env0:___nextOrDrained___.
	        (cond) ___isTruthy___ ifTrue: [ <next clause | inner body> ]].
	    ] @env0:on: PythonLoopDrained do: [:___ex___ | nil].

	A tuple target lands in ``___itemN___'', is checked for its value count
	(___emitIRUnpackCheckOf___:item:on:) and stored leaf by leaf off
	re-evaluated ``__getitem__:'' subscripts (___emitIRUnpack___:source:on:).
	srcBlockOrNil answers the hoisted-source node for the first clause; a
	later clause evaluates its iterable here, inside the enclosing targets'
	scope and (as the text's block does) its own."

	| gen isName names temps clauseBlk itemName holders |
	gen := generators at: anIndex.
	isName := gen target isKindOf: NameAst.
	names := OrderedCollection new.
	self ___irAddTargetNames___: gen target into: names.
	itemName := '___item' , anIndex printString , '___'.
	temps := OrderedCollection with: ('___iter' , anIndex printString , '___') asSymbol.
	isName ifFalse: [temps add: itemName asSymbol].
	names do: [:n | temps add: n asSymbol].
	"A nested tuple's holders (___emitIRNestedUnpack___:source:holder:on:)
	are the clause's block temps too, as the item is."
	holders := self ___irNestedHoldersOf___: gen target named: itemName.
	temps addAll: holders.
	clauseBlk := aBuilder blockWithTemps: temps asArray do: [:leaves |
		| iterLeaf itemLeaf bindings |
		iterLeaf := leaves first.
		itemLeaf := isName ifTrue: [nil] ifFalse: [leaves at: 2].
		bindings := (names collect: [:n | n asSymbol]) , holders collect: [:n |
			n -> (leaves at: (temps indexOf: n))].
		aBuilder withLocals: bindings do: [
			| condBlk bodyBlk src |
			aBuilder atNode: gen iter.
			src := srcBlockOrNil isNil
				ifTrue: [gen iter ___emitIRValueOn___: aBuilder]
				ifFalse: [srcBlockOrNil value].
			"Stamped again AFTER a later clause's iterable is built, which
			stamps its own nodes: acquiring the iterator is blamed on the
			iterable as a whole, as each step below is (#3161)."
			aBuilder atNode: gen iter.
			aBuilder add: (aBuilder assign: iterLeaf
				from: (self ___emitIRClauseIterator___: gen
					source: src
					alreadyAcquired: alreadyAcquired
					on: aBuilder)).
			condBlk := aBuilder inBlockDo: [aBuilder add: aBuilder trueLit].
			bodyBlk := aBuilder inBlockDo: [
				| stepBlk drain guarded |
				gen is_async = 1
					ifFalse: [
						aBuilder atNode: gen iter.
						guarded := self ___emitIRClauseNext___: gen from: iterLeaf on: aBuilder]
					ifTrue: [
						stepBlk := aBuilder inBlockDo: [
							aBuilder atNode: gen iter.
							aBuilder add: (self ___emitIRClauseNext___: gen from: iterLeaf on: aBuilder)].
						drain := aBuilder blockWithArg: #'___dx___' do: [:dx |
							aBuilder add: (aBuilder
								send: #'___signal___'
								to: (aBuilder globalNamed: #PythonLoopDrained)
								with: { } env: 0)].
						guarded := aBuilder
							send: #on:do: to: stepBlk
							with: { aBuilder globalNamed: (self ___irClauseExhausted___: gen). drain } env: 0].
				aBuilder atNode: gen target.
				isName
					ifTrue: [aBuilder add: (aBuilder
						assign: (aBuilder leafFor: gen target id asSymbol) from: guarded)]
					ifFalse: [
						| isTuple |
						"THREE CASES, as printSmalltalkOn: has: a plain name assigns
						straight from __next__; a TUPLE / LIST target lands in the item
						temp, is CHECKED for its value count (which also unpacks an item
						that is not a sequence through its iterator, so its errors come
						from its own iterator protocol) and then unpacked; anything else
						-- a subscript or attribute target -- is STORED from the item
						temp with NO check, because nothing is being unpacked.
						Checking it anyway turned ``[d for d['k'] in [7]]'' into an
						unpack of 7."
						isTuple := (gen target isKindOf: TupleAst)
							or: [gen target isKindOf: ListAst].
						aBuilder add: (aBuilder assign: itemLeaf from: guarded).
						isTuple ifTrue: [
							self ___emitIRUnpackCheckOf___: gen target
								item: itemLeaf on: aBuilder].
						self ___emitIRUnpack___: gen target
							source: [aBuilder var: itemLeaf] holder: itemName on: aBuilder].
				self ___emitIRFilters___: (gen ifs ifNil: [#()]) from: 1 on: aBuilder then: [
					self ___emitIRGenerators___: generators from: anIndex + 1
						on: aBuilder innerBody: aBlock outerSource: nil]].
			aBuilder atNode: gen iter.
			aBuilder add: (aBuilder whileTrue: condBlk do: bodyBlk)]].
	aBuilder atNode: gen iter.
	aBuilder add: (aBuilder
		send: #on:do: to: clauseBlk
		with: { aBuilder globalNamed: #PythonLoopDrained.
			aBuilder handlerBlockNamed: #'___ex___' }
		env: 0).
	^ self

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRClauseIterator___: gen source: srcNode alreadyAcquired: alreadyAcquired on: aBuilder [
	"How a for-clause acquires its iterator -- the two spellings ForAst and
	AsyncForAst already carry for the STATEMENT form
	(___emitIRIteratorFrom___:on:), keyed here off the CLAUSE's own
	``is_async'' because one comprehension may mix ``for'' and ``async for''.

	Sync is the plain ``(src) __iter__''.  Async routes through
	``PythonCoroutine ___grailAiter___: (src)'' rather than sending __aiter__
	inline, so a missing __aiter__ is a catchable Python TypeError instead of
	an uncatchable MessageNotUnderstood -- ``[x async for x in [1, 2]]'' is an
	ordinary mistake."

	"ALREADY ACQUIRED: a generator expression acquired its outermost iterator
	at CONSTRUCTION (GeneratorExpAst explains why), so srcNode already holds
	it.  Neither form may acquire it again: a second __aiter__ is a protocol
	violation for a one-shot async iterable, and a second __iter__ fails on an
	iterator that has only __next__, where CPython calls __iter__ once
	(test_genexpr_only_calls_dunder_iter_once)."
	alreadyAcquired ifTrue: [^ srcNode].
	gen is_async = 1 ifFalse: [
		^ aBuilder send: #'__iter__' to: srcNode with: { } env: 1].
	^ aBuilder
		send: #'___grailAiter___:' to: (aBuilder globalNamed: #PythonCoroutine)
		with: { srcNode } env: 1

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRClauseNext___: gen from: iterLeaf on: aBuilder [
	"One step of a for-clause.  Sync is ``___iterN___ @env0:___nextOrDrained___''.

	Async AWAITS it -- ``___gen___ ___grailAwaitAnext___: (___iterN___
	__anext__)'' -- through the enclosing coroutine, so a suspension inside
	__anext__ suspends the whole comprehension and reaches the driver, which is
	the point of async iteration.  An ``async for'' clause is only legal inside
	an async def, whose body is wrapped, so the ___gen___ leaf is bound; without
	one the emit raises and the seam falls back to text, exactly as the text's
	own unbound ___gen___ would fail to compile."

	| genLeaf |
	gen is_async = 1 ifFalse: [
		^ aBuilder send: #'___nextOrDrained___' to: (aBuilder var: iterLeaf) with: { } env: 0].
	genLeaf := aBuilder genLeaf.
	genLeaf isNil ifTrue: [
		^ Error signal: 'IR codegen: async comprehension outside a coroutine body'].
	^ aBuilder
		send: #'___grailAwaitAnext___:' to: (aBuilder var: genLeaf)
		with: { aBuilder
			send: #'___grailAnext___:' to: (aBuilder globalNamed: #PythonCoroutine)
			with: { aBuilder var: iterLeaf } env: 1 }
		env: 1

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRFilters___: conds from: anIndex on: aBuilder then: aBlock [
	"The chained ``(cond) ___isTruthy___ ifTrue: [ ... ]'' of the if-clauses,
	innermost holding aBlock's statements."

	| condV |
	anIndex > conds size ifTrue: [aBlock value. ^ self].
	condV := aBuilder
		send: #'___isTruthy___'
		to: ((conds at: anIndex) ___emitIRValueOn___: aBuilder)
		with: { }.
	aBuilder atNode: (conds at: anIndex).
	aBuilder if: condV then: [
		self ___emitIRFilters___: conds from: anIndex + 1 on: aBuilder then: aBlock].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRGenerators___: generators from: anIndex on: aBuilder innerBody: aBlock outerSource: outerSourceBlockOrNil [
	"emitGenerators:from:on:innerBody:outerSource: as IR, node for node.  The
	outermost clause (anIndex = 1) opens the source block that hoists its
	iterable into ``___src1___'' in the ENCLOSING scope (before any target temp
	exists), then the clause block;
	a later clause is just its clause block, a statement of the enclosing
	clause's loop body.  outerSourceBlockOrNil, when given, answers the node
	for a value already holding the outermost iterable (a generator
	expression binds it at construction, cut 59) in place of the iterable
	expression itself.

	    [| ___src1___ |
	      ___src1___ := (iter).
	      [| ___iter1___ x | ... ] @env0:on: PythonLoopDrained do: [:___ex___ | nil].
	    ] value.

	Every temp is a BLOCK temp, as in the text, so nested comprehensions
	shadow rather than collide (each has its own ___r___ / ___src1___ /
	___iter1___), and a target named like a method temp or parameter shadows
	it for the comprehension's extent only (PyMethodIRBuilder>>withLocals:do:)."

	| gen srcSym srcBlk |
	anIndex > generators size ifTrue: [aBlock value. ^ self].
	gen := generators at: anIndex.
	anIndex = 1 ifFalse: [
		^ self ___emitIRClause___: generators at: anIndex source: nil
			alreadyAcquired: false on: aBuilder innerBody: aBlock].
	srcSym := ('___src' , anIndex printString , '___') asSymbol.
	"No handler around it: the text's account of the frame-pushing one it
	used to have is in emitGenerators:from:on:innerBody:outerSource: (#3161)."
	aBuilder atNode: gen iter.
	srcBlk := aBuilder blockWithTemps: { srcSym } do: [:leaves |
		| srcLeaf |
		srcLeaf := leaves first.
		aBuilder atNode: gen iter.
		aBuilder add: (aBuilder assign: srcLeaf from: (outerSourceBlockOrNil isNil
			ifTrue: [gen iter ___emitIRValueOn___: aBuilder]
			ifFalse: [outerSourceBlockOrNil value])).
		self ___emitIRClause___: generators at: anIndex
			source: [aBuilder var: srcLeaf]
			alreadyAcquired: outerSourceBlockOrNil notNil
			on: aBuilder innerBody: aBlock].
	aBuilder atNode: gen iter.
	aBuilder add: (aBuilder send: #value to: srcBlk with: { } env: 0).
	^ self

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRNestedUnpack___: aTarget source: aSourceBlock holder: holderName on: aBuilder [
	"The IR twin of ___emitNestedUnpack___:from:holder:on:: a tuple or list
	nested in a clause's target is read into a holder of its own, checked as
	the item is, and unpacked from there (#3277).  The holder is one of the
	clause's block temps (___irNestedHoldersOf___:named:).  It is released
	after the leaves are stored, as the text's block temp is when its block
	returns, so it does not keep the value reachable for the rest of the
	clause."

	| holderSym holderLeaf |
	holderSym := holderName asSymbol.
	holderLeaf := (aBuilder leafFor: holderSym) ifNil: [aBuilder tempNamed: holderSym].
	aBuilder add: (aBuilder assign: holderLeaf from: aSourceBlock value).
	self ___emitIRUnpackCheckOf___: aTarget item: holderLeaf on: aBuilder.
	self ___emitIRUnpack___: aTarget source: [aBuilder var: holderLeaf]
		holder: holderName on: aBuilder.
	aBuilder add: (aBuilder assign: holderLeaf from: aBuilder nilLit).
	^ self

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRUnpack___: aTarget source: aSourceBlock holder: holderName on: aBuilder [
	"___emitUnpack___:from:on:'s shapes: a Name leaf stores the source
	(its leaf is the clause's block temp, bound by withLocals:do:); a tuple /
	list reads its elements off ``((src) __getitem__: i)'', where src is the
	holder named holderName: the clause's item temp, or a nested level's own
	(___emitIRNestedUnpack___:source:holder:on:).  aSourceBlock answers a
	FRESH node each time (IR nodes cannot be shared between sends)."

	(aTarget isKindOf: NameAst) ifTrue: [
		^ aBuilder add: (aBuilder
			assign: (aBuilder leafFor: aTarget id asSymbol) from: aSourceBlock value)].
	"___emitTargetStore___:'s other two arms, character for character:
	``(value) __setitem__: (slice) _: src'' and ``(value) @env1:__setattr__:
	'attr' _: src''.  The attribute name is a STRING, not a Symbol, for the
	reason AssignAst records: a user __setattr__ compares it str-vs-str."
	(aTarget isKindOf: SubscriptAst) ifTrue: [
		| obj idx |
		obj := aTarget value ___emitIRValueOn___: aBuilder.
		idx := aTarget slice ___emitIRValueOn___: aBuilder.
		aBuilder atNode: aTarget.
		^ aBuilder add: (aBuilder
			send: #'__setitem__:_:' to: obj with: { idx. aSourceBlock value })].
	(aTarget isKindOf: AttributeAst) ifTrue: [
		| recv |
		recv := aTarget value ___emitIRValueOn___: aBuilder.
		aBuilder atNode: aTarget.
		^ aBuilder add: (aBuilder
			send: #'__setattr__:_:' to: recv
			with: { aBuilder obj: aTarget ___mangledAttr___ asString.
				aSourceBlock value })].
	"A tuple / list: one read per element, the star arm included, shared with
	the for-loop (AbstractNode >> ___emitIRSequenceElementsOf___:source:on:do:)
	because ___emitUnpack___:from:on: and ForAst's text spell the same sends.
	Each leaf -- the starred element's value for the star -- recurses here,
	and a nested tuple or list gets a holder of its own, named after this one."
	aTarget ___emitIRSequenceElementsOf___: aTarget source: aSourceBlock on: aBuilder
		do: [:leaf :src |
			((leaf isKindOf: TupleAst) or: [leaf isKindOf: ListAst])
				ifTrue: [self ___emitIRNestedUnpack___: leaf source: src
					holder: holderName , '_n' on: aBuilder]
				ifFalse: [self ___emitIRUnpack___: leaf source: src
					holder: holderName on: aBuilder]]

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___emitIRUnpackCheckOf___: aTarget item: itemLeaf on: aBuilder [
	"The IR twin of ___emitUnpackCheckOf___:item:on:, send for send, as
	ForAst >> ___emitIRUnpackCheck___:on: is its loop's."

	| args |
	args := aTarget ___unpackCheckArgsAsTarget___.
	aBuilder atNode: aTarget.
	aBuilder add: (aBuilder assign: itemLeaf from: (aBuilder
		send: #'___unpackCheck___:star:after:'
		to: (aBuilder var: itemLeaf)
		with: { aBuilder obj: (args at: 1).
			(args at: 2) ifTrue: [aBuilder trueLit] ifFalse: [aBuilder falseLit].
			aBuilder obj: (args at: 3) }))

]

{ #category : 'Grail-code generation' }
ComprehensionAst class >> ___emitNestedUnpack___: aTarget from: childExpr holder: holderName on: aStream [
	"A tuple or list nested in a clause's target, ``for (a, b), c in ...'',
	read from childExpr into a holder of its own, checked as the item is,
	then unpacked from the holder, as a for statement's nested target is
	(ForAst >> ___emitNestedUnpackOn:target:source:holder:depth:, which shows
	the shape).  Its elements used to be read off the outer subscript with
	no check, so ``[a for (a, b), c in [((1, 2, 3), 4)]]'' gave [1] where
	CPython raises ValueError (#3277).  The holder is a block temp, so the
	clause block declares nothing more."

	aStream nextPutAll: '[| '; nextPutAll: holderName; nextPutAll: ' | ';
		nextPutAll: holderName; nextPutAll: ' := '; nextPutAll: childExpr;
		nextPutAll: '.'; lf.
	self ___emitUnpackCheckOf___: aTarget item: holderName on: aStream.
	self ___emitUnpack___: aTarget from: holderName on: aStream.
	aStream nextPutAll: '] @env0:value.'; lf

]

{ #category : 'Grail-code generation' }
ComprehensionAst class >> ___emitTargetStore___: aTarget from: sourceExpr on: aStream [
	"Bind ONE non-tuple target from the Smalltalk expression sourceExpr.

	A comprehension's for-target is a full ASSIGNMENT target, not just a name.
	``for [0, 1][k] in ...'' stores through __setitem__ and ``for obj.a in ...''
	through __setattr__ -- the same shapes AssignAst emits for a statement
	assignment, and legal in exactly the same places.  Grail read ``target id''
	unconditionally, so a subscript target died with an uncatchable
	``SubscriptAst does not understand #id'' (test_listcomps test_nested_2 and
	test_nested_free_var_in_iter), and inside a TUPLE target it was quietly
	dropped instead -- the store simply never happened."

	(aTarget isKindOf: NameAst) ifTrue: [
		aStream nextPutAll: aTarget id; nextPutAll: ' := '; nextPutAll: sourceExpr; nextPut: $.; lf.
		^ self].
	"Recorded against the target, up to the source (AbstractNode >>
	___mapOperationOn___:during:, #3086)."
	(aTarget isKindOf: SubscriptAst) ifTrue: [
		aTarget ___mapOperationOn___: aStream during: [
			aTarget value printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ' __setitem__: '.
			aTarget slice printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ' _: '].
		aStream nextPutAll: sourceExpr; nextPut: $.; lf.
		^ self].
	(aTarget isKindOf: AttributeAst) ifTrue: [
		aTarget ___mapOperationOn___: aStream during: [
			aTarget value printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ' @env1:__setattr__: ''';
				nextPutAll: aTarget ___mangledAttr___;
				nextPutAll: ''' _: '].
		aStream nextPutAll: sourceExpr; nextPut: $.; lf.
		^ self].
	^ self

]

{ #category : 'Grail-code generation' }
ComprehensionAst class >> ___emitUnpack___: aTarget from: sourceExpr on: aStream [
	"Bind aTarget from the Smalltalk expression sourceExpr — plain
	name, nested tuple, or PEP 3132 star slice.  A tuple's sourceExpr is
	always a holder temp: the clause's item temp, or a nested level's own
	(___emitNestedUnpack___:from:holder:on:).

	A leaf that is not a tuple goes to ___emitTargetStore___:, so a subscript
	or attribute leaf inside a tuple target (``for (l[0], l) in ...'') stores
	rather than being skipped."

	| n |
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifFalse: [
		^ self ___emitTargetStore___: aTarget from: sourceExpr on: aStream].
	n := aTarget elts size.
	aTarget elts doWithIndex: [:elt :i |
		| childExpr starIdx after |
		(elt isKindOf: StarredAst) ifTrue: [
			starIdx := i - 1.
			childExpr := '(___list___ @env1:__new__: ((' , sourceExpr ,
				') __getitem__: (___slice___ @env1:__new__: ' , starIdx printString ,
				' _: (((' , sourceExpr , ') __len__) @env0:- ' ,
				(n - i) printString , '))))'.
			self ___emitUnpackElement___: elt value from: childExpr holder: sourceExpr on: aStream
		] ifFalse: [
			after := (aTarget elts copyFrom: 1 to: i - 1)
				anySatisfy: [:e | e isKindOf: StarredAst].
			childExpr := after
				ifTrue: ['((' , sourceExpr , ') __getitem__: (((' ,
					sourceExpr , ') __len__) @env0:- ' ,
					(n - i + 1) printString , '))']
				ifFalse: ['((' , sourceExpr , ') __getitem__: ' ,
					(i - 1) printString , ')'].
			self ___emitUnpackElement___: elt from: childExpr holder: sourceExpr on: aStream
		]
	].

]

{ #category : 'Grail-code generation' }
ComprehensionAst class >> ___emitUnpackCheckOf___: aTarget item: itemTemp on: aStream [
	"``item := item ___unpackCheck___: n star: b after: m.'' for a tuple or
	list target, as a for statement checks its own (ForAst >>
	___emitUnpackCheckOn:item:).  CPython's comprehension runs the same
	UNPACK_SEQUENCE as the statement, so too many values or too few are a
	ValueError.  The item used to be materialised by PythonCoroutine
	___unpackNormalize___: and read with no count check: ``[a for a, b in
	[(1, 2, 3)]]'' gave [1], and ``[(a, b) for a, b in [(1,)]]'' an
	IndexError (#3170).  Assigned back, because the check answers what the
	elements are read from: the item when it is a sequence, otherwise a list
	of the values its iterator gave."

	| args |
	args := aTarget ___unpackCheckArgsAsTarget___.
	aTarget ___mapOperationOn___: aStream during: [
		aStream nextPutAll: itemTemp; nextPutAll: ' := '; nextPutAll: itemTemp;
			nextPutAll: ' ___unpackCheck___: '; nextPutAll: (args at: 1) printString;
			nextPutAll: ' star: '; nextPutAll: ((args at: 2) ifTrue: ['true'] ifFalse: ['false']);
			nextPutAll: ' after: '; nextPutAll: (args at: 3) printString].
	aStream nextPutAll: '.'; lf

]

{ #category : 'Grail-code generation' }
ComprehensionAst class >> ___emitUnpackElement___: anElement from: childExpr holder: holderName on: aStream [
	"One element of a tuple target, read by childExpr from the holder named
	holderName: a nested tuple or list gets a holder of its own, named after
	this one (___emitNestedUnpack___:from:holder:on:); any other element is
	stored straight from childExpr."

	((anElement isKindOf: TupleAst) or: [anElement isKindOf: ListAst]) ifTrue: [
		^ self ___emitNestedUnpack___: anElement from: childExpr
			holder: holderName , '_n' on: aStream].
	self ___emitUnpack___: anElement from: childExpr on: aStream

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irAddTargetNames___: aTarget into: names [
	(aTarget isKindOf: NameAst) ifTrue: [
		(names includes: aTarget id asString) ifFalse: [names add: aTarget id asString].
		^ self].
	(aTarget isKindOf: StarredAst) ifTrue: [
		^ self ___irAddTargetNames___: aTarget value into: names].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		(aTarget elts ifNil: [#()]) do: [:e | self ___irAddTargetNames___: e into: names]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irClauseExhausted___: gen [
	"Which exhaustion exception ends this clause's loop.

	StopAsyncIteration is NOT a StopIteration subclass -- it descends from
	Exception -- so the sync handler would never catch it, and it passes
	cleanly through the await delegation on its way here (___yieldFrom___:
	watches for StopIteration to spot a finished sub-iterator, and
	StopAsyncIteration is deliberately outside that hierarchy)."

	^ gen is_async = 1 ifTrue: [#StopAsyncIteration] ifFalse: [#StopIteration]

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irClausesEligible___: generators locals: localNames [
	"The first clause's iterable is judged in the ENCLOSING scope (CPython
	evaluates it there, and the text hoists it into ___src1___ before the
	target block opens); every later iterable and every filter in the
	comprehension's own scope."

	| inner |
	inner := self ___irScopeLocals___: localNames generators: generators.
	generators doWithIndex: [:g :i |
		(g iter ___irEligibleValueLocals___: (i = 1 ifTrue: [localNames] ifFalse: [inner]))
			ifFalse: [^ false].
		"A subscript or attribute TARGET reads its receiver (and index) to
		store through it, and reads them in the comprehension's OWN scope --
		which is the whole point of test_listcomps'
		test_unbound_local_inside_comprehension: ``[1 for (l[0], l) in ...]''
		reads the clause-local ``l'', not the enclosing one, and raises
		UnboundLocalError because the clause has not bound it yet.  Judged
		against ``inner'' for that reason."
		(self ___irTargetStoreReadsEligible___: g target locals: inner)
			ifFalse: [^ false].
		(g ifs ifNil: [#()]) do: [:c |
			(c ___irEligibleValueLocals___: inner) ifFalse: [^ false]]].
	^ true

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irNestedHoldersOf___: aTarget named: itemName [
	"The holder temps a clause's tuple target nests, as Symbols: itemName_n
	for each tuple nested one level in, itemName_n_n two levels in, and so
	on (___emitIRNestedUnpack___:source:holder:on:).  None for a target that
	nests no tuple."

	| holders h |
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifFalse: [^ #()].
	holders := OrderedCollection new.
	h := itemName.
	2 to: (aTarget ___irUnpackDepth___: aTarget) do: [:i |
		h := h , '_n'.
		holders add: h asSymbol].
	^ holders asArray

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irReadsOf___: generators parts: partNodes into: aSet locals: localSet [
	"The flow analysis's read collector shared by the four comprehension kinds.
	The first iterable's reads are the enclosing scope's; everything else --
	the later iterables, the filters, the element parts -- reads inside the
	comprehension, where a clause target shadows an enclosing local of its
	name, so those names are dropped: ForAst's rule for its loop target."

	| sub names |
	generators first iter ___irReadLocalNamesInto___: aSet locals: localSet.
	sub := Set new.
	generators doWithIndex: [:g :i |
		i > 1 ifTrue: [g iter ___irReadLocalNamesInto___: sub locals: localSet].
		(g ifs ifNil: [#()]) do: [:c | c ___irReadLocalNamesInto___: sub locals: localSet]].
	partNodes do: [:p | p ___irReadLocalNamesInto___: sub locals: localSet].
	names := self ___irTargetNames___: generators.
	sub do: [:r | (names includes: r) ifFalse: [aSet add: r]].
	^ self

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irRefusal___: generators [
	"Why the IR path cannot emit these for-clauses (a census Symbol), or nil
	when it can: every target one ___irTargetShapeOk___: admits -- the
	shapes ___emitIRGenerators___:... binds, which since the star cut are
	every target the text's ___emitTargetStore___: / ___emitUnpack___: emit.
	The iterables and filters are
	judged by the caller with the right scope set; this is only about the
	clause structure.  Guarded: eligibility never raises."

	^ [(generators isNil or: [generators isEmpty])
		ifTrue: [#'invariant:Comprehension-noGenerators']
		ifFalse: [
			(generators detect: [:g | (self ___irTargetShapeOk___: g target) not] ifNone: [nil])
				ifNil: [nil]
				ifNotNil: [:g | self ___irTargetRefusal___: g target]]]
		on: Error do: [:ex | #'invariant:Comprehension-probeRaised']

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irScopeLocals___: localNames generators: generators [
	"localNames plus every clause target: the set a read INSIDE the
	comprehension (element, filters, the later iterables) is judged against.
	The targets are not locals of the def -- the parser keeps them out of the
	body's variables and writes (declareWrite:) -- so without this the
	NameAst predicate would send every target read down the module-load
	branch."

	| set |
	set := localNames copy.
	(self ___irTargetNames___: generators) do: [:n | set add: n].
	^ set

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irTargetNames___: generators [
	"Every leaf Name the clause targets bind, as Strings, deduplicated in
	first-occurrence order (``_'' wildcards all parse to ___unused___ --
	___collectTargetNames___:'s dedupe, for the same reason: one block temp
	per name)."

	| names |
	names := OrderedCollection new.
	generators do: [:g | self ___irAddTargetNames___: g target into: names].
	^ names

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irTargetRefusal___: aTarget [
	"The census label for a target shape ___irTargetShapeOk___: declined.

	`Comprehension:starTarget' is retired with the refusal it named: a starred
	ELEMENT is admitted.  What remains are the two star shapes the parser
	already rejects as SyntaxErrors -- a bare ``for *a in x'' and two stars in
	one tuple -- labelled for what they are rather than for the old cut.

	EVERY row here is a PARSER INVARIANT (P1.3), so every one carries the
	``invariant:'' prefix: parseComprehensions gives each clause target Store
	context through setStoreCtx:, whose ___invalidTarget___:kind: rejects any
	target that is not a name, attribute, subscript or a tuple / list nest of
	them, and the star rules are SyntaxErrors.  A tuple target with no
	elements list (``-targetNoElts'') is not something the parser builds."

	(aTarget isKindOf: StarredAst) ifTrue: [^ #'invariant:Comprehension-bareStarTarget'].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		((aTarget elts ifNil: [#()]) select: [:e | e isKindOf: StarredAst]) size > 1
			ifTrue: [^ #'invariant:Comprehension-starCount'].
		(aTarget elts ifNil: [#()]) do: [:e |
			| leaf |
			leaf := (e isKindOf: StarredAst) ifTrue: [e value] ifFalse: [e].
			(self ___irTargetShapeOk___: leaf) ifFalse: [^ self ___irTargetRefusal___: leaf]].
		^ #'invariant:Comprehension-targetNoElts'].
	^ ('invariant:Comprehension-target-' , aTarget class name asString) asSymbol

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irTargetShapeOk___: aTarget [
	"A Store-context Name, a SUBSCRIPT or ATTRIBUTE store, or a tuple / list
	nest of those with AT MOST ONE starred element per level.

	A comprehension's for-target is a full ASSIGNMENT target, not just a
	name -- ___emitTargetStore___: says so and has emitted all three shapes
	since ``for [0, 1][k] in ...'' was fixed.  This test admitted only the
	name, so a subscript or attribute leaf refused the whole comprehension
	(cm:Comprehension:target-SubscriptAst, test_listcomps'
	test_unbound_local_inside_comprehension).  The sub-expressions are
	judged separately, by ___irClausesEligible___:locals:, because only
	there is a locals set in hand."

	(aTarget isKindOf: NameAst) ifTrue: [^ aTarget ctx isKindOf: StoreAst].
	((aTarget isKindOf: SubscriptAst) or: [aTarget isKindOf: AttributeAst])
		ifTrue: [^ aTarget ctx isKindOf: StoreAst].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		aTarget elts isNil ifTrue: [^ false].
		"THE STAR IS ADMITTED (`Comprehension:starTarget' is gone).
		``[b for a, *b in pairs]'' is CPython-legal and the text has always
		emitted it -- ___emitUnpack___:from:on:'s star slice -- while this
		test refused it as a send the IR did not make.  It is the for-loop's
		slice shape, so the clause now emits it with the loop's own code
		(AbstractNode >> ___emitIRSequenceElementsOf___:source:on:do:).

		One star per level is Python's rule; the parser raises the SyntaxError
		for two, so the count here is a guard, not a refusal anyone meets.  A
		bare ``for *a in x'' is a SyntaxError too and never reaches this: the
		star is only ever an ELEMENT.  What it wraps is any target this test
		admits -- a name, a store, or a nested tuple (``*(b, c)'')."
		(aTarget elts select: [:e | e isKindOf: StarredAst]) size > 1 ifTrue: [^ false].
		^ aTarget elts allSatisfy: [:e |
			(e isKindOf: StarredAst)
				ifTrue: [self ___irTargetShapeOk___: e value]
				ifFalse: [self ___irTargetShapeOk___: e]]].
	^ false

]

{ #category : 'Grail-IR Codegen' }
ComprehensionAst class >> ___irTargetStoreReadsEligible___: aTarget locals: aLocals [
	"Can the sub-expressions a non-name target STORES THROUGH be emitted?
	A Name binds a leaf and reads nothing; a subscript reads its receiver
	and its index; an attribute reads its receiver; a tuple / list asks the
	same of every element."

	(aTarget isKindOf: SubscriptAst) ifTrue: [
		^ (aTarget value ___irEligibleValueLocals___: aLocals)
			and: [aTarget slice ___irEligibleValueLocals___: aLocals]].
	(aTarget isKindOf: AttributeAst) ifTrue: [
		^ aTarget value ___irEligibleValueLocals___: aLocals].
	"A starred element stores through whatever it wraps: ``*d[k]''."
	(aTarget isKindOf: StarredAst) ifTrue: [
		^ self ___irTargetStoreReadsEligible___: aTarget value locals: aLocals].
	((aTarget isKindOf: TupleAst) or: [aTarget isKindOf: ListAst]) ifTrue: [
		^ (aTarget elts ifNil: [#()]) allSatisfy: [:e |
			self ___irTargetStoreReadsEligible___: e locals: aLocals]].
	^ true

]

{ #category : 'code generation' }
ComprehensionAst class >> ___stLiteral: aString [
	"A Smalltalk single-quoted string literal for aString, doubling embedded
	single quotes.  Emits the comprehension's source line + enclosing function
	name into the traceback-frame handler."

	| ws |
	ws := AppendStream on: Unicode7 new.
	ws nextPut: $'.
	aString do: [:c | c == $' ifTrue: [ws nextPut: $']. ws nextPut: c].
	ws nextPut: $'.
	^ ws contents

]

{ #category : 'code generation' }
ComprehensionAst class >> emitGenerators: aCollection from: anIndex on: aStream innerBody: aBlock [
	"The ordinary form: the outermost iterable is evaluated in place (into
	___src1___, still in the ENCLOSING scope -- see the hoist comment
	below)."

	^ self emitGenerators: aCollection from: anIndex on: aStream
		innerBody: aBlock outerSource: nil

]

{ #category : 'code generation' }
ComprehensionAst class >> emitGenerators: aCollection from: anIndex on: aStream innerBody: aBlock outerSource: outerSourceOrNil [
	"Recursively emit each generator clause from aCollection starting at
	anIndex; aBlock prints the deepest body once all generators are
	consumed.  Each generator emits a fresh `___iterN___` temp, a
	[true] whileTrue: loop, target binding (with tuple unpacking when
	needed), and chained `ifTrue:` blocks for the if-clauses.

	outerSourceOrNil, when given, is the NAME of a temp already holding the
	outermost iterable's VALUE -- the async-genexp emission evaluates it at
	construction time and passes it in, because a lazy generator that
	evaluated it at first drive would read its free variables too late
	(GeneratorExpAst >> printSmalltalkOn: has the measured case)."

	| gen iterTemp itemTemp isTupleTarget hasIfs srcTemp isNameTarget
	  isAsyncClause nextExpr |
	anIndex > aCollection size ifTrue: [
		aBlock value.
		^self
	].
	gen := aCollection at: anIndex.
	iterTemp := '___iter' , anIndex printString , '___'.
	itemTemp := '___item' , anIndex printString , '___'.
	srcTemp := '___src' , anIndex printString , '___'.
	"A LIST target (``for [a, b] in ...'') unpacks exactly as a tuple does; it
	used to fall into the plain-name branch and die on ``target id''."
	isTupleTarget := (gen target isKindOf: TupleAst)
		or: [gen target isKindOf: ListAst].
	isNameTarget := gen target isKindOf: NameAst.
	hasIfs := gen ifs notNil and: [gen ifs size > 0].
	"``[x async for x in ait]'' -- PER CLAUSE, because one comprehension may mix
	them: ``[y async for x in ait for y in x]'' is legal and only the first
	clause is async.  The parser has always recorded this (is_async, 0 or 1) and
	codegen has always ignored it, so an async comprehension iterated its
	operand SYNCHRONOUSLY -- __aiter__/__anext__ never consulted.

	That went unnoticed while an ``async def'' containing ``yield'' answered a
	plain coroutine: PythonCoroutine was then a PythonGenerator subclass, so
	sync iteration over one produced the right items by accident.  Real async generators end
	the accident -- their yields are TAGGED (PyAsyncYield) so a yield can be
	told from an await -- and sync iteration then hands the tag to user code:
	``TypeError: unsupported operand type(s) for +: 'PyAsyncYield' and
	'SmallInteger''' from test_coroutines' test_comp_3.

	The three protocol points are the same three AsyncForAst overrides, for the
	same reasons; see AsyncForAst and PyGeneratorBase >> ___grailAwaitAnext___:."
	isAsyncClause := gen is_async = 1.
	nextExpr := isAsyncClause
		ifTrue: ['(___gen___ @env1:___grailAwaitAnext___: (PythonCoroutine @env1:___grailAnext___: '
			, iterTemp , '))']
		ifFalse: [iterTemp , ' @env0:___nextOrDrained___'].
	"Drain-guard the STEP, and only the step -- ForAst >>
	___drainGuardedStepFor___: explains the placement rule.  The clause-level
	handler below catches the re-signalled PythonLoopDrained, so an exhaustion
	exception raised by the target store or the comprehension body propagates
	instead of quietly ending the clause.  A synchronous step guards itself
	(Object >> ___nextOrDrained___)."
	nextExpr := isAsyncClause
		ifTrue: ['([' , nextExpr , '] @env0:on: StopAsyncIteration'
			, ' do: [:___dx___ | PythonLoopDrained @env0:___signal___])']
		ifFalse: ['(' , nextExpr , ')'].

	"Outermost generator: evaluate its iterable in the ENCLOSING scope, hoisted
	into a source block declared BEFORE the target temp: CPython evaluates a comprehension's
	OUTERMOST iterable in the surrounding scope, and only the target temps live
	in the comprehension's own scope.  Without the hoist, a nested comprehension's
	outer iterable (``range(x)'' in ``[[.. for x in range(x)] for x in l]'') would
	bind against the not-yet-assigned inner target temp that shadows it, instead
	of the enclosing x (test_listcomps test_nested).  Subsequent generators
	(anIndex > 1) are evaluated INSIDE the comprehension scope, as CPython does."
	anIndex = 1 ifTrue: [
		aStream nextPutAll: '[| ', srcTemp, ' |'; lf; increaseIndent.
		aStream nextPutAll: srcTemp, ' := '.
		outerSourceOrNil
			ifNil: [gen iter printSmalltalkWithParenthesisOn: aStream]
			ifNotNil: [aStream nextPutAll: outerSourceOrNil].
		aStream nextPutAll: '.'; lf].

	"Open block + StopIteration handler"
	aStream nextPutAll: '[| ', iterTemp.
	"Every target except a plain name needs the item temp: the value has to be
	held before it can be stored THROUGH the target."
	isNameTarget ifFalse: [aStream nextPutAll: ' ', itemTemp].
	isTupleTarget ifTrue: [
		| seen |
		"Recursive name collection: nested tuple targets (``for (a, b),
		c in ...'') and star targets contribute their leaf names.
		Dedupe: multiple ``_'' wildcards all parse to ___unused___;
		declaring the temp twice is a CompileError (assigning twice is
		fine)."
		seen := IdentitySet new.
		self ___collectTargetNames___: gen target into: seen on: aStream
	] ifFalse: [
		"Only a NAME target declares a temp.  A subscript/attribute target binds
		nothing new -- it writes into an object that already exists -- and the
		names inside it are READS, resolved in the enclosing scope."
		isNameTarget ifTrue: [aStream nextPutAll: ' '; nextPutAll: gen target id]
	].
	aStream nextPutAll: ' |'; lf; increaseIndent.

	"___iterN___ := iter __iter__.  The outermost iterable was already evaluated
	into srcTemp in the enclosing scope above; inner generators evaluate here.

	The ITERATOR PROTOCOL -- acquiring the iterator here, and each step below --
	is recorded against the clause's iterable, which is where CPython blames
	it: ``[x for x in 5]'' underlines ``5''.  Everything else keeps its own
	position, since CPython runs a comprehension inline (PEP 709): ``[1 / x
	for x in xs]'' underlines ``1 / x'' (#3161)."
	aStream nextPutAll: iterTemp; nextPutAll: ' := '.
	(anIndex = 1 and: [outerSourceOrNil notNil])
		ifTrue: [
			"A generator expression acquired its outermost iterator at
			CREATION (GeneratorExpAst explains why), so srcTemp already holds
			it.  Acquiring it again is not free even for the synchronous form:
			an iterator need not have __iter__ at all, only __next__, and
			CPython calls __iter__ on the iterable once
			(test_genexpr_only_calls_dunder_iter_once).  For the async form a
			second __aiter__ would be a protocol violation outright."
			aStream nextPutAll: srcTemp; nextPutAll: '.'; lf]
		ifFalse: [
			gen iter ___mapOperationOn___: aStream during: [
				isAsyncClause ifTrue: [
					aStream nextPutAll: 'PythonCoroutine @env1:___grailAiter___: ('].
				anIndex = 1
					ifTrue: [aStream nextPutAll: srcTemp]
					ifFalse: [gen iter printSmalltalkWithParenthesisOn: aStream].
				isAsyncClause
					ifTrue: [aStream nextPutAll: ')']
					ifFalse: [aStream nextPutAll: ' __iter__']].
			aStream nextPut: $.; lf].

	"[true] whileTrue: ["
	aStream nextPutAll: '[true] whileTrue: ['; lf; increaseIndent.

	"Bind target: a plain name assigns straight from __next__; everything else
	lands in the item temp first and is then STORED through the target."
	isNameTarget ifTrue: [
		gen target printSmalltalkOn: aStream.
		aStream nextPutAll: ' := '.
		gen iter ___mapOperationOn___: aStream during: [aStream nextPutAll: nextExpr].
		aStream nextPutAll: '.'; lf
	] ifFalse: [
		aStream nextPutAll: itemTemp; nextPutAll: ' := '.
		gen iter ___mapOperationOn___: aStream during: [aStream nextPutAll: nextExpr].
		aStream nextPutAll: '.'; lf.
		"The value-count check of ForAst's tuple branch (___emitUnpackCheckOf___:
		item:on:), which also unpacks an item that is not a sequence through
		its iterator, so its errors come from ITS iterator protocol.  The unpack
		is recorded against the target, where CPython blames it (#3161)."
		isTupleTarget
			ifTrue: [
				gen target ___mapOperationOn___: aStream during: [
					self ___emitUnpackCheckOf___: gen target item: itemTemp on: aStream.
					self ___emitUnpack___: gen target from: itemTemp on: aStream]]
			ifFalse: [self ___emitTargetStore___: gen target from: itemTemp on: aStream]
	].

	"Chain the if-clauses around the inner body"
	hasIfs ifTrue: [
		gen ifs do: [:cond |
			cond printSmalltalkWithParenthesisOn: aStream.
			aStream nextPutAll: ' ___isTruthy___ ifTrue: ['; lf; increaseIndent
		].
		self emitGenerators: aCollection from: anIndex + 1 on: aStream innerBody: aBlock.
		gen ifs do: [:_unused |
			aStream decreaseIndent; nextPutAll: '].'; lf
		]
	] ifFalse: [
		self emitGenerators: aCollection from: anIndex + 1 on: aStream innerBody: aBlock
	].

	"Close whileTrue:, handler."
	aStream decreaseIndent; nextPutAll: '].'; lf.
	anIndex = 1
		ifTrue: [
			"Close the target-temp block + StopIteration handler (a statement inside
			the source block), then close the source block.

			There used to be one more block around it, whose handler pushed a
			frame at the first iterable for ANY exception leaving the
			comprehension: it blamed the body, a condition and every inner
			iterable on that iterable, dropped the frames of functions the body
			called, and gave a nested comprehension's function a second frame
			(#3161).  It predates the position map, which now places an
			iterator-protocol error on its iterable from the frame itself."
			aStream decreaseIndent;
				nextPutAll: '] @env0:on: PythonLoopDrained do: [:___ex___ | nil].'; lf.
			aStream decreaseIndent; nextPutAll: '] @env0:value.'; lf]
		ifFalse: [
			aStream decreaseIndent;
				nextPutAll: '] @env0:on: PythonLoopDrained do: [:___ex___ | nil].'; lf]

]

{ #category : 'Grail-code generation' }
ComprehensionAst >> ___isFirstGenerator___ [
	"Whether this is the first ``for'' clause of its comprehension or generator
	expression -- the one whose iterable CPython evaluates OUTSIDE the
	comprehension's scope (AbstractNode >> ___scopeIsAClassBody___)."

	| gens |
	parent isNil ifTrue: [^ false].
	((parent isKindOf: ListCompAst) or: [(parent isKindOf: SetCompAst)
		or: [(parent isKindOf: DictCompAst) or: [parent isKindOf: GeneratorExpAst]]])
			ifFalse: [^ false].
	gens := parent generators ifNil: [#()].
	^ gens notEmpty and: [gens first == self]

]

{ #category : 'accessing' }
ComprehensionAst >> ifs [
	^ifs

]

{ #category : 'code generation' }
ComprehensionAst >> ifs: newValue [
	ifs := newValue

]

{ #category : 'code generation' }
ComprehensionAst >> is_async [
	^is_async

]

{ #category : 'code generation' }
ComprehensionAst >> is_async: newValue [
	is_async := newValue

]

{ #category : 'accessing' }
ComprehensionAst >> iter [
	^iter

]

{ #category : 'code generation' }
ComprehensionAst >> iter: newValue [
	iter := newValue

]

{ #category : 'accessing' }
ComprehensionAst >> target [
	^target

]

{ #category : 'code generation' }
ComprehensionAst >> target: newValue [
	target := newValue

]
