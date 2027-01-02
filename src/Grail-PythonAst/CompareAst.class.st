"https://docs.python.org/3/library/ast.html#ast.Compare

A comparison of two or more values.

left is the first value in the comparison.
ops is the list of operators.
comparators is the list of values after the first element in the comparison.

Example:
>>> print(ast.dump(ast.parse('1 <= a < 10', mode='eval'), indent=4))
Expression(
    body=Compare(
        left=Constant(value=1),
        ops=[LtE(), Lt()],
        comparators=[Name(id='a', ctx=Load()), Constant(value=10)]))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        CompareAst(left ops comparators)

"
Class {
	#name : 'CompareAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'left',
		'cmpopList',
		'comparatorList',
		'rhsTemp',
		'opTemps'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
CompareAst >> ___chainTempClearing___ [
	"``___1 := ___2 := nil'': an expression clearing every temp a chained
	comparison holds an operand in, answering nil; nil when unchained."

	| ws |
	cmpopList size > 1 ifFalse: [^ nil].
	ws := WriteStream on: String new.
	self ___chainTempNames___ do: [:t | ws nextPutAll: t; nextPutAll: ' := '].
	ws nextPutAll: 'nil'.
	^ ws contents

]

{ #category : 'Grail-other' }
CompareAst >> ___chainTempNames___ [
	"The temps a chained comparison keeps operands in: the shared one, then
	each non-final membership test's container temp and the value temp."

	| out |
	out := OrderedCollection new.
	rhsTemp ifNotNil: [out add: rhsTemp asString].
	opTemps ifNotNil: [opTemps do: [:t | t ifNotNil: [out add: t asString]]].
	^ out asArray

]

{ #category : 'Grail-other' }
CompareAst >> ___chainValueTemp___ [
	"The temp that holds what a non-final comparison answered while its truth
	value is asked, or nil when each of them answers a Boolean or there is
	no chain."

	opTemps ifNil: [^ nil].
	^ (opTemps at: cmpopList size) ifNotNil: [:t | t asString]

]

{ #category : 'Grail-compile warnings' }
CompareAst >> ___compileWarningsDo___: aBlock [
	"``is'' or ``is not'' with a literal on either side -- CPython's
	codegen_check_compare, which reports the first such pair only."

	| leftOperand |
	leftOperand := left.
	1 to: cmpopList size do: [:index |
		| operator rightOperand literal |
		operator := cmpopList at: index.
		rightOperand := comparatorList at: index.
		((operator isKindOf: IsAst) or: [operator isKindOf: IsNotAst]) ifTrue: [
			literal := leftOperand ___isIdentityLiteral___
				ifTrue: [leftOperand]
				ifFalse: [rightOperand ___isIdentityLiteral___ ifTrue: [rightOperand] ifFalse: [nil]].
			literal isNil ifFalse: [
				^ aBlock
					value: ((operator isKindOf: IsAst)
						ifTrue: ['"is" with ''' , literal ___inferredTypeName___ , ''' literal. Did you mean "=="?']
						ifFalse: ['"is not" with ''' , literal ___inferredTypeName___ , ''' literal. Did you mean "!="?'])
					value: self]].
		leftOperand := rightOperand]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___emitIRChainFrom___: i on: aBuilder [
	"The i-th comparison of the chain, folded with the rest as the text folds
	it (___emitSmalltalkOn___:): ``(v := cmp) ___isTruthy___ ifTrue: [<rest>]
	ifFalse: [v ___ignore___: (<clear>)]'', the inlined and: plus the clearing
	of the chain's temps on the way out.  The last comparison clears them as its left operand is read."

	| leaf leftV rightV carry isLast cmp |
	leaf := aBuilder leafFor: rhsTemp asSymbol.
	isLast := i = cmpopList size.
	leftV := i = 1
		ifTrue: [left ___emitIRValueOn___: aBuilder]
		ifFalse: [
			(isLast and: [self ___irOpIsMembershipAt___: i])
				ifTrue: [
					"The operand is the ARGUMENT here, read after the container:
					``(t ___ignore___: (t := nil))'' answers it and clears it."
					aBuilder send: #'___ignore___:' to: (aBuilder var: leaf)
						with: { self ___emitIRClearTempsOn___: aBuilder }]
				ifFalse: [aBuilder var: leaf]].
	carry := nil.
	(isLast not and: [self ___irOpIsMembershipAt___: i])
		ifTrue: [
			"The container is the receiver, so it is staged in its OWN temp and
			copied into the shared one afterwards -- see ___emitIROpAt___:'s
			carry argument."
			| own |
			own := aBuilder leafFor: (opTemps at: i) asSymbol.
			rightV := aBuilder assign: own
				from: ((comparatorList at: i) ___emitIRValueOn___: aBuilder).
			carry := aBuilder assign: leaf from: (aBuilder var: own)]
		ifFalse: [
			rightV := isLast
				ifTrue: [
					(i > 1 and: [(self ___irOpIsMembershipAt___: i) not])
						ifTrue: [
							"The operand is the RECEIVER, already read when the
							argument runs: ``((t := nil) ifNil: [<c>])'', inlined,
							clears it first."
							aBuilder
								ifNilValue: (self ___emitIRClearTempsOn___: aBuilder)
								then: [aBuilder add: ((comparatorList at: i) ___emitIRValueOn___: aBuilder)]]
						ifFalse: [(comparatorList at: i) ___emitIRValueOn___: aBuilder]]
				ifFalse: [aBuilder
					assign: leaf
					from: ((comparatorList at: i) ___emitIRValueOn___: aBuilder)]].
	cmp := self ___emitIROpAt___: i left: leftV right: rightV carry: carry on: aBuilder.
	isLast ifTrue: [^ cmp].
	aBuilder atNode: self.
	(self ___opAnswersBoolean___: i) ifFalse: [ | value |
		value := aBuilder leafFor: self ___chainValueTemp___ asSymbol.
		^ aBuilder
			ifValue: (aBuilder send: #'___isTruthy___'
				to: (aBuilder assign: value from: cmp) with: { })
			then: [aBuilder add: (self ___emitIRChainFrom___: i + 1 on: aBuilder)]
			else: [aBuilder add: (aBuilder send: #'___ignore___:' to: (aBuilder var: value)
				with: { self ___emitIRClearTempsOn___: aBuilder })]].
	^ aBuilder
		ifValue: cmp
		then: [aBuilder add: (self ___emitIRChainFrom___: i + 1 on: aBuilder)]
		else: [
			aBuilder add: (self ___emitIRClearTempsOn___: aBuilder).
			aBuilder add: aBuilder falseLit]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___emitIRClearTempsOn___: aBuilder [
	"``t := o := nil'' as an un-added VALUE node: the chain's temps cleared,
	answering nil -- the text's ___chainTempClearing___."

	| node |
	node := aBuilder nilLit.
	self ___chainTempNames___ reverseDo: [:t |
		node := aBuilder assign: (aBuilder leafFor: t asSymbol) from: node].
	^ node

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___emitIROpAt___: i left: leftV right: rightV carry: carryOrNil on: aBuilder [
	"ONE comparison of this node -- the whole node when unchained, one link
	when chained -- with leftV and rightV already emitted.

	carryOrNil is the assignment that threads a non-final MEMBERSHIP test's
	container into the shared chain temp: ``in'' reverses its operands, so the
	container is the receiver and cannot be captured by the caller's ordinary
	``rhs := <comparator>'' the way a rich comparison's right operand is.  The
	text answers that with ___ignore___:, which evaluates the copy and still yields
	the membership result, and so does this."

	| op helper |
	op := cmpopList at: i.
	helper := self ___irOpHelperAt___: i.
	aBuilder atNode: self.
	helper notNil ifTrue: [
		^ aBuilder send: helper to: leftV with: { rightV }].
	"``a is b'' -> ((a) == (b)); ``a is not b'' -> ((a) ~~ (b)) -- real
	env-0 sends to the kernel identity tests (see cut 15 on why not the
	special opcodes)."
	(op isMemberOf: IsAst) ifTrue: [
		^ aBuilder send: #== to: leftV with: { rightV } env: 0].
	(op isMemberOf: IsNotAst) ifTrue: [
		^ aBuilder send: #~~ to: leftV with: { rightV } env: 0].
	"``a in b'' -> ((b) ___pyContains___: (a)) -- the CONTAINER receives.
	``a not in b'' adds ___isTruthy___ then env-0 not, as NotInAst's
	printer does (___pyContains___: may answer a non-Boolean)."
	(self ___irOpIsMembershipAt___: i) ifTrue: [
		| contains truthy |
		contains := aBuilder send: #'___pyContains___:' to: rightV with: { leftV }.
		carryOrNil ifNotNil: [:carry |
			contains := aBuilder send: #'___ignore___:' to: contains with: { carry }].
		(op isMemberOf: InAst) ifTrue: [^ contains].
		truthy := aBuilder send: #'___isTruthy___' to: contains with: { }.
		^ aBuilder send: #not to: truthy with: { } env: 0].
	^ Error signal: 'IR codegen: unhandled comparison op ' , op class name asString

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___emitIRValueOn___: aBuilder [
	"``a <op> b'' (unchained) -> ``a ___cmpXx___: b'' (one keyword send).
	Chained -> printSmalltalkOn:'s temp + and:-block shape, e.g. a < b < c:

	  (((a) ___cmpLt___: (___1 := b)) and: [((___1) ___cmpLt___: (c))])

	Each middle comparator is captured into the parse-allocated rhsTemp as an
	assignment EXPRESSION and re-read as the next op's left operand, so every
	operand is evaluated at most once and only as far as the chain gets --
	Python's chain semantics.  The and: is a real env-0 send to the Boolean
	(kernel Boolean>>and:), semantically identical to text's inlined and:."

	cmpopList size == 1 ifTrue: [
		^ self ___emitIROpAt___: 1
			left: (left ___emitIRValueOn___: aBuilder)
			right: ((comparatorList at: 1) ___emitIRValueOn___: aBuilder)
			carry: nil
			on: aBuilder].
	(aBuilder leafFor: rhsTemp asSymbol)
		ifNil: [aBuilder tempNamed: rhsTemp asSymbol].
	"...and the per-op container temps the parse allocated for a non-final
	membership test.  Declared here, with the shared temp, rather than where
	they are first used: a method temp belongs to the frame, and the chain may
	be emitted from inside a block."
	opTemps ifNotNil: [
		opTemps do: [:t |
			t ifNotNil: [
				(aBuilder leafFor: t asSymbol) ifNil: [aBuilder tempNamed: t asSymbol]]]].
	^ self ___emitIRChainFrom___: 1 on: aBuilder

]

{ #category : 'Grail-other' }
CompareAst >> ___emitSmalltalkOn___: aStream [
	"Chained: a < b < c ->

	    (((___2 := ((a) ___cmpLt___: (___1 := b))) ___isTruthy___) ifTrue: [
	        ((___1) ___cmpLt___: ((___1 := ___2 := nil) ifNil: [(c)]))]
	            ifFalse: [___2 ___ignore___: (___1 := ___2 := nil)])

	A comparison may answer any object: its truth value decides, and when that
	is false the object itself is the chain's value, as in CPython -- ``1 < x <
	3'' of a numpy float, whose comparison is a numpy.bool.  Sent ifTrue:
	itself, it ended the program.  is, is not and not in answer a Boolean and
	need neither.

	The inlined ``and:'' it was, with the chain's temps cleared on every way
	out of it.  A middle operand lives in a method temp so that it is
	evaluated once, and a temp lives as long as its frame: kept there, it
	outlived every name bound to it until the function returned, where
	CPython holds it on the value stack only while the comparison runs
	(#3310).  So the last comparison clears it as its left operand is read --
	the receiver is on the stack by then, and a membership test reads it
	through ___ignore___: instead, being its argument -- and a chain cut
	short clears it before answering.  Inlined, it costs a store."

	| clear n value |
	n := cmpopList size.
	clear := self ___chainTempClearing___.
	value := self ___chainValueTemp___.
	1 to: n do: [:i |
		| thisLeft subRight |
		thisLeft := i == 1 ifTrue: [left] ifFalse: [nil].
		subRight := comparatorList copyFrom: i to: n.
		(i < n and: [(self ___opAnswersBoolean___: i) not])
			ifTrue: [aStream nextPutAll: '(('; nextPutAll: value; nextPutAll: ' := '].
		(cmpopList at: i) printSmalltalkOn: aStream left: thisLeft rightList: subRight
			rhsTemp: rhsTemp lhsTemp: (i < n ifTrue: [opTemps ifNotNil: [opTemps at: i]] ifFalse: [nil])
			clearing: ((i == n and: [i > 1]) ifTrue: [clear] ifFalse: [nil]).
		i < n ifTrue: [
			(self ___opAnswersBoolean___: i) ifFalse: [aStream nextPutAll: ') ___isTruthy___)'].
			aStream nextPutAll: ' ifTrue: ['].
	].
	n - 1 to: 1 by: -1 do: [:i |
		aStream nextPutAll: '] ifFalse: ['.
		(self ___opAnswersBoolean___: i)
			ifTrue: [aStream nextPutAll: clear; nextPutAll: '. false]']
			ifFalse: [aStream nextPutAll: value; nextPutAll: ' ___ignore___: (';
				nextPutAll: clear; nextPutAll: ')]']].

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irChainOpSpellableAt___: i [
	"Can the i-th op be emitted at all -- a rich comparison through its
	___cmpXx___: helper, or one of is / is not / in / not in?"

	| op |
	(self ___irOpHelperAt___: i) notNil ifTrue: [^ true].
	op := cmpopList at: i.
	^ (op isMemberOf: IsAst)
		or: [(op isMemberOf: IsNotAst)
		or: [self ___irOpIsMembershipAt___: i]]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irCmpHelperSelector___ [
	"For an UNCHAINED rich comparison (==, !=, <, <=, >, >=), the ___cmpXx___:
	helper selector object>>printSmalltalkOn: routes through; nil for a chained
	comparison (needs temps + and:-blocks) or is/is-not/in/not-in (bare send)."

	| opStream sel helper |
	cmpopList size == 1 ifFalse: [^ nil].
	"``is''/``in'' and friends override only printSmalltalkOn:left:rightList: and
	RAISE from the bare printSmalltalkOn: -- so guard it and treat any such op as
	ineligible (nil) rather than letting the probe raise."
	sel := [opStream := AppendStream on: Unicode7 new.
		(cmpopList at: 1) printSmalltalkOn: opStream.
		opStream _contents trimSeparators] on: Error do: [:ex | ^ nil].
	helper := (cmpopList at: 1) ___cmpHelperFor___: sel.
	^ helper ifNotNil: [:h | h asSymbol]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irEligibleValueLocals___: localNames [
	"Unchained: one rich-comparison helper send, or one of the four
	non-rich ops.  Chained (a < b < c): every op must be one the chain folder
	can spell, and the parse must have allocated the shared rhsTemp.

	``is'' and ``in'' USED TO REFUSE A CHAIN outright -- they are not rich
	comparisons, so ___irOpHelperAt___: answers nil for them, and the folder had
	only the helper-send shape.  The unchained arm has always emitted all four;
	what the chain adds is the SECOND temp a non-final ``in'' needs, and setParent:
	already allocates it (opTemps).  So the refusal was the folder's, not the
	shape's: ``type(n) is int is type(d)'' (fractions.Fraction.__new__) and
	``request[0] == request[-1] in (<two quote literals>)'' (pydoc.Helper.interact)
	are the two stdlib spellings it was keeping out."

	cmpopList size == 1 ifTrue: [
		^ (self ___irChainOpSpellableAt___: 1)
			and: [(left ___irEligibleValueLocals___: localNames)
			and: [(comparatorList at: 1) ___irEligibleValueLocals___: localNames]]].
	rhsTemp isNil ifTrue: [^ false].
	(1 to: cmpopList size) do: [:i |
		(self ___irChainOpSpellableAt___: i) ifFalse: [^ false].
		"A NON-FINAL membership test stages its container in a temp of its own,
		which setParent: allocates only for InAst / NotInAst.  A tree whose
		opTemps the parse never filled cannot be folded, so refuse rather than
		invent a name the text does not use."
		(i < cmpopList size and: [self ___irOpIsMembershipAt___: i])
			ifTrue: [(opTemps notNil and: [(opTemps at: i) notNil]) ifFalse: [^ false]]].
	(left ___irEligibleValueLocals___: localNames) ifFalse: [^ false].
	^ comparatorList allSatisfy: [:c | c ___irEligibleValueLocals___: localNames]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irOpHelperAt___: i [
	"The ___cmpXx___: helper selector for the i-th op of this comparison, or nil
	for is/is-not/in/not-in (whose bare printSmalltalkOn: raises -- guarded, as
	eligibility must never raise)."

	| opStream sel helper |
	sel := [opStream := AppendStream on: Unicode7 new.
		(cmpopList at: i) printSmalltalkOn: opStream.
		opStream _contents trimSeparators] on: Error do: [:ex | ^ nil].
	helper := (cmpopList at: i) ___cmpHelperFor___: sel.
	^ helper ifNotNil: [:h | h asSymbol]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irOpIsMembershipAt___: i [
	"Is the i-th op ``in'' or ``not in'' -- the two that reverse their operands,
	so the CONTAINER is the Smalltalk receiver?"

	| op |
	op := cmpopList at: i.
	^ (op isMemberOf: InAst) or: [op isMemberOf: NotInAst]

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	left ___irReadLocalNamesInto___: aSet locals: localSet.
	comparatorList do: [:c | c ___irReadLocalNamesInto___: aSet locals: localSet].
	^ self

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irStampChild___ [
	^ left

]

{ #category : 'Grail-IR Codegen' }
CompareAst >> ___irWalrusTargetNames___: localSet [
	| names |
	names := left ___irWalrusTargetNames___: localSet.
	comparatorList do: [:c | names := names , (c ___irWalrusTargetNames___: localSet)].
	^ names

]

{ #category : 'Grail-other' }
CompareAst >> ___opAnswersBoolean___: i [
	"Does the i-th operator answer a Boolean whatever its operands are?  A rich
	comparison and ``in'' answer what a method did."

	| op |
	op := cmpopList at: i.
	^ (op isMemberOf: IsAst) or: [(op isMemberOf: IsNotAst) or: [op isMemberOf: NotInAst]]

]

{ #category : 'Grail-initialization' }
CompareAst >> cmpopList [
	^cmpopList

]

{ #category : 'Grail-initialization' }
CompareAst >> cmpopList: newValue [
	cmpopList := newValue

]

{ #category : 'Grail-initialization' }
CompareAst >> comparatorList [
	^comparatorList

]

{ #category : 'Grail-initialization' }
CompareAst >> comparatorList: newValue [
	comparatorList := newValue

]

{ #category : 'Grail-initialization' }
CompareAst >> left [
	^left

]

{ #category : 'Grail-initialization' }
CompareAst >> left: newValue [
	left := newValue

]

{ #category : 'Grail-initialization' }
CompareAst >> opTemps [
	^opTemps

]

{ #category : 'Grail-initialization' }
CompareAst >> opTemps: newValue [
	opTemps := newValue

]

{ #category : 'Grail-traceback' }
CompareAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]

{ #category : 'Grail-initialization' }
CompareAst >> rhsTemp [
	^rhsTemp

]

{ #category : 'Grail-initialization' }
CompareAst >> rhsTemp: newValue [
	rhsTemp := newValue

]

{ #category : 'Grail-initialization' }
CompareAst >> setParent: aNode [

	super setParent: aNode.
	(rhsTemp isNil and: [cmpopList size > 1]) ifTrue: [
		rhsTemp := self allocateTemp.
		opTemps := Array new: cmpopList size.
		1 to: cmpopList size - 1 do: [:i |
			| op |
			op := cmpopList at: i.
			((op isKindOf: InAst) or: [op isKindOf: NotInAst]) ifTrue: [
				opTemps at: i put: self allocateTemp.
			].
		].
		"The last operator takes no container temp; its place holds the value
		temp (___chainValueTemp___)."
		((1 to: cmpopList size - 1) anySatisfy: [:i | (self ___opAnswersBoolean___: i) not])
			ifTrue: [opTemps at: cmpopList size put: self allocateTemp].
	].

]
