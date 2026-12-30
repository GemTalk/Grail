"https://docs.python.org/3/library/ast.html#ast.BinOp

A binary operation (like addition or division).

op is the operator.
left and right are any expression nodes.

Example:
>>> print(ast.dump(ast.parse('x + y', mode='eval'), indent=4))
Expression(
    body=BinOp(
        left=Name(id='x', ctx=Load()),
        op=Add(),
        right=Name(id='y', ctx=Load())))

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      ExpressionAst
        BinOpAst(left op right)

"
Class {
	#name : 'BinOpAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'left',
		'op',
		'right',
		'joinsAnFString'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
BinOpAst class >> left: newLeft operand: operand right: newRight [

	^self basicNew 
		initializeLeft: newLeft
		operand: operand
		right: newRight.

]

{ #category : 'Grail-compile warnings' }
BinOpAst >> ___beAnFStringJoin___ [
	"Mark this ``+'' as one the parser folded an f-string's parts with
	(PythonParser >> parseFStringLiteral), so the expression is the f-string --
	a str to CPython -- rather than a ``+'' the source wrote."

	joinsAnFString := true

]

{ #category : 'Grail-annotations' }
BinOpAst >> ___defaultSourceString___ [
	"Recurse with the DEFAULT renderer, not the annotation one.

	Inheriting AbstractNode's delegation sent the whole subtree down the
	annotation path, so nested literals lost their repr: ``n='s'+'t''' rendered
	``n=s + t'' -- correct operator, but operands stripped of their quotes.  The
	operator glyph itself is shared with the annotation form, which needs it too
	(a PEP 604 union is a BinOp), so only the RECURSION differs."

	| opStream sel glyph |
	opStream := AppendStream on: String new.
	op printSmalltalkOn: opStream.
	sel := opStream _contents trimSeparators.
	glyph := self ___pythonOperatorFor___: sel.
	glyph isNil ifTrue: [glyph := '|'].
	^ (left ___defaultSourceString___) , ' ' , glyph , ' '
		, (right ___defaultSourceString___)

]

{ #category : 'Grail-IR Codegen' }
BinOpAst >> ___emitIRValueOn___: aBuilder [
	"``left <op> right'' -> ``left ___binOpXxx___: right'' (one keyword send)."

	| leftV rightV |
	leftV := left ___emitIRValueOn___: aBuilder.
	rightV := right ___emitIRValueOn___: aBuilder.
	aBuilder atNode: self.
	^ aBuilder send: self ___irBinHelperSelector___ to: leftV with: { rightV }

]

{ #category : 'Grail-other' }
BinOpAst >> ___emitSmalltalkOn___: aStream [
	"For the arithmetic operators, route through object>>___binOpXxx___: (a
	per-op helper doing a DIRECT dunder send + NotImplemented check) so an
	explicit ``return NotImplemented'' from a forward dunder (vendored Fraction,
	user classes) triggers the reflected op / catchable TypeError instead of
	leaking the NotImplemented singleton.  The direct send preserves normal
	dispatch, so built-ins (which never return the singleton) are unchanged.
	Non-arithmetic operators keep the bare dunder send."

	| opStream sel helper |
	opStream := AppendStream on: String new.
	op printSmalltalkOn: opStream.
	sel := opStream _contents trimSeparators.
	helper := self ___pyBinOpHelperFor___: sel.
	helper isNil ifTrue: [
		left printSmalltalkWithParenthesisOn: aStream.
		aStream nextPutAll: opStream contents.
		right printSmalltalkWithParenthesisOn: aStream.
		^ self].
	left printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: ' '; nextPutAll: helper; nextPutAll: ' '.
	right printSmalltalkWithParenthesisOn: aStream.

]

{ #category : 'Grail-validation' }
BinOpAst >> ___foldedLiteral___ [
	"A complex literal, ``1+2j'' or ``-1-2j'' -- the only sum a pattern
	admits, which PythonParser >> parseMatchLiteral has already required of
	a value pattern and a mapping key.  An f-string's join is not one,
	whatever its parts (___beAnFStringJoin___)."

	| real imaginary |
	self ___isAnFStringJoin___ ifTrue: [^ nil].
	real := left ___foldedLiteral___.
	imaginary := right ___foldedLiteral___.
	(real isNil or: [imaginary isNil]) ifTrue: [^ nil].
	(op isKindOf: AddAst) ifTrue: [^ ConstantAst new value: (real value @env1:__add__: imaginary value); yourself].
	(op isKindOf: SubAst) ifTrue: [^ ConstantAst new value: (real value @env1:__sub__: imaginary value); yourself].
	^ nil

]

{ #category : 'Grail-compile warnings' }
BinOpAst >> ___inferredTypeName___ [
	^ self ___isAnFStringJoin___
		ifTrue: ['str']
		ifFalse: [nil]

]

{ #category : 'Grail-IR Codegen' }
BinOpAst >> ___irBinHelperSelector___ [
	"The NotImplemented-aware helper selector this binary op lowers to, e.g.
	``a + b'' -> ``a ___binOpAdd___: b'' -- the same helper printSmalltalkOn:
	routes arithmetic/bitwise ops through.  nil for any op without a helper (none
	of the standard BinOp ops), which keeps such a node off the IR path."

	| opStream sel helper |
	opStream := AppendStream on: String new.
	op printSmalltalkOn: opStream.
	sel := opStream _contents trimSeparators.
	helper := self ___pyBinOpHelperFor___: sel.
	^ helper ifNotNil: [:h | h asSymbol]

]

{ #category : 'Grail-IR Codegen' }
BinOpAst >> ___irEligibleValueLocals___: localNames [
	^ (self ___irBinHelperSelector___ notNil)
		and: [(left ___irEligibleValueLocals___: localNames)
		and: [right ___irEligibleValueLocals___: localNames]]

]

{ #category : 'Grail-IR Codegen' }
BinOpAst >> ___irReadLocalNamesInto___: aSet locals: localSet [
	left ___irReadLocalNamesInto___: aSet locals: localSet.
	right ___irReadLocalNamesInto___: aSet locals: localSet.
	^ self

]

{ #category : 'Grail-IR Codegen' }
BinOpAst >> ___irStampChild___ [
	^ left

]

{ #category : 'Grail-compile warnings' }
BinOpAst >> ___isAnFStringJoin___ [
	"Whether the parser folded an f-string's parts with this ``+''
	(___beAnFStringJoin___)."

	^ joinsAnFString == true

]

{ #category : 'Grail-other' }
BinOpAst >> ___pyBinOpHelperFor___: sel [
	"Map an arithmetic dunder selector to its NotImplemented-aware helper on
	object; nil for non-arithmetic operators (which keep the bare send)."

	"A literal table, searched in place: this is asked for every operator the
	IR predicates judge, and a doit is judged each time it runs (plan P5.2)."
	| t |
	t := #('__add__:' '___binOpAdd___:' '__sub__:' '___binOpSub___:'
		'__mul__:' '___binOpMul___:' '__truediv__:' '___binOpTrueDiv___:'
		'__floordiv__:' '___binOpFloorDiv___:' '__mod__:' '___binOpMod___:'
		'__pow__:' '___binOpPow___:' '__lshift__:' '___binOpLShift___:'
		'__rshift__:' '___binOpRShift___:' '__and__:' '___binOpAnd___:'
		'__or__:' '___binOpOr___:' '__xor__:' '___binOpXor___:'
		'__matmul__:' '___binOpMatMul___:').
	1 to: t size by: 2 do: [:i | (t at: i) = sel ifTrue: [^ t at: i + 1]].
	^ nil

]

{ #category : 'Grail-other' }
BinOpAst >> ___pythonOperatorFor___: sel [
	"Map an arithmetic dunder selector back to its PYTHON glyph.

	Keyed on the same selector ___pyBinOpHelperFor___: uses, so the two tables
	cover the same operators and a new one is added in one place."

	| m |
	m := Dictionary new.
	m at: '__add__:' put: '+';
		at: '__sub__:' put: '-';
		at: '__mul__:' put: '*';
		at: '__truediv__:' put: '/';
		at: '__floordiv__:' put: '//';
		at: '__mod__:' put: '%';
		at: '__pow__:' put: '**';
		at: '__lshift__:' put: '<<';
		at: '__rshift__:' put: '>>';
		at: '__and__:' put: '&';
		at: '__or__:' put: '|';
		at: '__xor__:' put: '^';
		at: '__matmul__:' put: '@'.
	^ m at: sel otherwise: nil

]

{ #category : 'Grail-other' }
BinOpAst >> initializeLeft: newLeft operand: operand right: newRight [

	left := newLeft.
	op := operand.
	right := newRight.

]

{ #category : 'Grail-other' }
BinOpAst >> left [
	^left

]

{ #category : 'Grail-other' }
BinOpAst >> left: newValue [
	left := newValue

]

{ #category : 'Grail-other' }
BinOpAst >> op [
	^op

]

{ #category : 'Grail-other' }
BinOpAst >> op: newValue [
	op := newValue

]

{ #category : 'Grail-traceback' }
BinOpAst >> printSmalltalkOn: aStream [
	"Recorded, then emitted -- see AbstractNode >> ___recordingPrintSmalltalkOn___:."

	^ self ___recordingPrintSmalltalkOn___: aStream

]

{ #category : 'Grail-other' }
BinOpAst >> right [
	^right

]

{ #category : 'Grail-other' }
BinOpAst >> right: newValue [
	right := newValue

]
