"https://docs.python.org/3/library/ast.html#ast.NotIn

Comparison operator token for negative membership test (not in).

Used in the ops list of Compare nodes.

Hierarchy:
Object
  AbstractNode(parent)
    AbstractLocationNode(beginLine beginColumn endLine endColumn)
      CmpOpAst
        NotInAst

"
Class {
	#name : 'NotInAst',
	#superclass : 'CmpOpAst',
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
NotInAst >> printSmalltalkOn: aStream [

	self error: 'NotInAst should be printed via printSmalltalkOn:left:rightList:'.

]

{ #category : 'Grail-other' }
NotInAst >> printSmalltalkOn: aStream left: left rightList: right rhsTemp: rhsName lhsTemp: lhsName [
	"Emit Python ``X not in Y`` as `((Y ___pyContains___: X) ___isTruthy___)
	@env0:not`.  `___pyContains___:` (see Object) enforces the
	``__contains__ = None'' block and falls back to __contains__: / iteration;
	it may return a non-Boolean (e.g. integer from C extensions), so coerce
	through ___isTruthy___ before negating."

	aStream nextPutAll: '(('.

	right size == 1 ifTrue: [
		right first printSmalltalkWithParenthesisOn: aStream.
	] ifFalse: [
		aStream nextPutAll: '(((' , lhsName , ' := '.
		(right at: 1) printSmalltalkOn: aStream.
		aStream nextPutAll: ')'.
	].

	aStream nextPutAll: ' ___pyContains___: '.

	left ifNil: [
		aStream nextPutAll: rhsName.
	] ifNotNil: [
		left printSmalltalkWithParenthesisOn: aStream.
	].

	right size ~= 1 ifTrue: [
		"Non-final ``not in'' in a chain (`a not in B < c`): copy the
		staged container from lhsName into the shared chain temp rhsName
		for the next comparison, discarding that assignment's value via
		___ignore___:.  The trailing `)` closes the extra `(` opened by the
		`(((` container prefix above."
		aStream nextPutAll: ') ___ignore___: (' , rhsName , ' := ' , lhsName , '))'.
	].

	aStream nextPutAll: ') ___isTruthy___) @env0:not'.

]

{ #category : 'Grail-other' }
NotInAst >> printSmalltalkOn: aStream left: left rightList: right rhsTemp: rhsName lhsTemp: lhsName clearing: aClearingOrNil [
	"The LAST test of a chain clears the chain's temps (CompareAst >>
	___chainTempClearing___) as it reads its left operand.  That operand is
	the ARGUMENT, read after the container, so it is read through
	___ignore___:, which answers it while its argument clears the temps."

	^ self printSmalltalkOn: aStream left: left rightList: right
		rhsTemp: (aClearingOrNil
			ifNil: [rhsName]
			ifNotNil: [:clear | '(' , rhsName , ' ___ignore___: (' , clear , '))'])
		lhsTemp: lhsName

]
