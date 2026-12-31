"The value a PEP 695 class statement binds: ``deco(___generic_parameters_of_C___())''
in the ``C = ...'' that PythonParser >> ___rewriteTypeParamStatement___ writes for
``class C[T]''.  The parser wraps the assignment's value in this node.

At MODULE scope the class is a canonical one, as ``class C'' is: its module's
rebuild keeps it, with the instances stored of it, and a later run of unchanged
source binds it without building it (docs/Persistent_Modules_and_Classes.md).
The class statement itself is inside the generated function, so what an ordinary
module-level statement does around the build is done here, after the decorators:
the probe, the end-of-build mark, the registration and the overlay reset (#2509).
Registering any earlier would make @dataclass's stores session-local, and lose
them.

In exec'd source it is its value and nothing more, and in a def or a class the
parser makes no such node: those classes are new at each execution, as in
CPython.

"
Class {
	#name : 'GenericClassAst',
	#superclass : 'ExpressionAst',
	#instVars : [
		'className',
		'value'
	],
	#category : 'Grail-Parser'
}

{ #category : 'Grail-other' }
GenericClassAst class >> valueOf: aValue for: targets scope: aFunctionDef [
	"aValue, the value of an assignment to targets, wrapped when the assignment
	is the one the parser wrote for the generic class aFunctionDef builds;
	otherwise aValue.  aFunctionDef is the last type-parameter scope function
	parsed, or nil.  A generic def and a type alias have such a function too, and
	it holds no class of its name."

	| call cls |
	aFunctionDef isNil ifTrue: [^ aValue].
	(targets size = 1 and: [(targets at: 1) isKindOf: NameAst]) ifFalse: [^ aValue].
	call := aValue.
	[(call isKindOf: CallAst) and: [call arguments size = 1]] whileTrue: [call := call arguments at: 1].
	((call isKindOf: CallAst)
		and: [(call function isKindOf: NameAst)
		and: [call function id asString = aFunctionDef name asString]]) ifFalse: [^ aValue].
	cls := aFunctionDef body body detect: [:each | each isKindOf: ClassDefAst] ifNone: [^ aValue].
	^ self new ___setValue___: aValue className: cls name asString

]

{ #category : 'Grail-IR Codegen' }
GenericClassAst >> ___emitIRValueOn___: aBuilder [
	"printSmalltalkOn:'s conditional, as an inlined value."

	| module key importlibNode |
	self ___isModuleScopeStatement___ ifFalse: [^ value ___emitIRValueOn___: aBuilder].
	module := self ___enclosingModuleName___.
	importlibNode := [aBuilder globalNamed: #'___importlib___'].
	key := [{ aBuilder obj: module. aBuilder obj: className }].
	aBuilder atNode: self.
	^ aBuilder
		ifValue: (aBuilder send: #'___genericClassIsCurrent___:name:'
			to: importlibNode value with: key value env: 0)
		then: [aBuilder add: (aBuilder send: #'___genericClassCurrent___:name:'
			to: importlibNode value with: key value env: 0)]
		else: [ | built |
			built := value ___emitIRValueOn___: aBuilder.
			aBuilder atNode: self.
			aBuilder add: (aBuilder send: #'___genericClassBuilt___:name:value:'
				to: importlibNode value with: key value , { built } env: 0)]

]

{ #category : 'Grail-IR Codegen' }
GenericClassAst >> ___irEligibleValueLocals___: localNames [

	^ value ___irEligibleValueLocals___: localNames

]

{ #category : 'Grail-IR Codegen' }
GenericClassAst >> ___irReadLocalNamesInto___: aSet locals: localSet [

	^ value ___irReadLocalNamesInto___: aSet locals: localSet

]

{ #category : 'Grail-code generation' }
GenericClassAst >> ___isModuleScopeStatement___ [
	"Is the class a module's own?  ClassDefAst >> isModuleScopeClassDef asks the
	same of ``class C''.  In the body of a def or a class it is not, nor in
	source compiled by exec, which has no module class."

	^ self ___isInModuleScope___

]

{ #category : 'Grail-other' }
GenericClassAst >> ___setValue___: aNode className: aString [
	"The value, whose extent is mine, and the name of the class it builds."

	value := aNode.
	className := aString.
	beginLine := aNode beginLine.
	beginPosition := aNode beginPosition.
	endLine := aNode endLine.
	endPosition := aNode endPosition

]

{ #category : 'Grail-other' }
GenericClassAst >> className [
	^className

]

{ #category : 'Grail-other' }
GenericClassAst >> printSmalltalkOn: aStream [
	"``(importlib ___genericClassIsCurrent___: 'm' name: 'C') ifTrue: [the class
	registered] ifFalse: [importlib ___genericClassBuilt___: 'm' name: 'C' value:
	deco(scope())]''.  On a hit nothing of the statement is evaluated, as an
	ordinary class statement's guard has it: a decorator that ran again on the
	finished class would run on its own output."

	| key |
	self ___isModuleScopeStatement___ ifFalse: [^ value printSmalltalkOn: aStream].
	key := [
		aStream nextPutAll: self ___enclosingModuleName___ printString;
			nextPutAll: ' name: '; nextPutAll: className printString].
	aStream nextPutAll: '((___importlib___ @env0:___genericClassIsCurrent___: '.
	key value.
	aStream nextPutAll: ') ifTrue: [___importlib___ @env0:___genericClassCurrent___: '.
	key value.
	aStream nextPutAll: '] ifFalse: [___importlib___ @env0:___genericClassBuilt___: '.
	key value.
	aStream nextPutAll: ' value: '.
	value printSmalltalkWithParenthesisOn: aStream.
	aStream nextPutAll: '])'

]

{ #category : 'Grail-other' }
GenericClassAst >> value [
	^value

]
