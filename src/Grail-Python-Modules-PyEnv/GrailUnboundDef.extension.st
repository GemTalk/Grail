Extension { #name : 'GrailUnboundDef' }

{ #category : 'Grail-Operators' }
GrailUnboundDef >> ___augmentedOp___: other inplace: iSel binary: bSel [
	"``f += x'' at module scope above ``def f'' (AugAssignAst reads the slot
	raw): the name is unbound, so its value is the builtin of that name or a
	NameError -- see ___pyCallValue___:kw:."

	^ self @env0:___resolvedGlobal___ ___augmentedOp___: other inplace: iSel binary: bSel

]

{ #category : 'Grail-Callable' }
GrailUnboundDef >> ___pyCallValue___: positional kw: kwargs [
	"A bare call of a top-level def's name above its def statement
	(CallAst >> printModuleSelfSendOn:, whose probe finds this in the slot):
	call the builtin of that name, or raise NameError -- see the class
	comment."

	^ self @env0:___resolvedGlobal___ ___pyCallValue___: positional kw: kwargs

]
