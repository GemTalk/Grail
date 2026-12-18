"
The PEP 695 annotation scope the parser writes (PythonParser >>
___rewriteTypeParamStatement___) as CPython builds it, on both arms:

  * #2441, tests/python/pep695_self_base.py: ``class C[T](C)'' reads the
    EARLIER C, since the scope does not bind the class's name;
  * #2442, tests/python/pep695_lazy_frames.py: a lazy bound, constraint,
    default or alias value raises from a frame named for it, with no frame of
    _typing's machinery;
  * #2440, tests/python/pep695_scope_frame_names.py: the scope's frame and
    code object are ``<generic parameters of C>'';
  * #2403, tests/python/type_param_walrus_lambda_defaults.py: a named
    expression in a lambda's DEFAULT is refused in a PEP 695 scope or an
    annotation, as one outside a lambda is.

Each fixture is self-running against CPython 3.14 and is loaded once on the
IR arm, strict, and once on the text arm.
"
Class {
	#name : 'TypeParamScopeFixesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
TypeParamScopeFixesTestCase >> ___assertFixture: aName checks: aCount [
	"aName's SUMMARY on the text arm and, where this server builds IR, on the
	IR arm, strict: every one of its aCount checks agrees with CPython."

	| expected |
	expected := aCount printString , ' checks, 0 disagreeing [], keys match: True'.
	self assert: (self ___summaryOf: aName ir: false) equals: expected.
	importlib ___irCodegenSupported___ ifTrue: [
		self assert: (self ___summaryOf: aName ir: true) equals: expected]

]

{ #category : 'Grail-Private' }
TypeParamScopeFixesTestCase >> ___summaryOf: aName ir: irBoolean [
	"Load tests/python/<aName>.py fresh, on the arm irBoolean names (strict when
	it is IR), and answer its SUMMARY."

	| modName mod |
	modName := aName , (irBoolean ifTrue: ['_ir'] ifFalse: ['_text']).
	(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: modName.
	^ [importlib ___irCodegenForce___: irBoolean.
	   irBoolean ifTrue: [importlib ___irStrictForce___: true].
	   mod := importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/' , aName , '.py'
		name: modName.
	   (mod @env1:___pyAttrLoad___: #SUMMARY) asString]
		ensure: [
			importlib ___irStrictForce___: nil.
			importlib ___irCodegenEnabledInvalidate___.
			(importlib @env1:modules) removeKey: modName asSymbol ifAbsent: [].
			self ___forgetCanonicalModule___: modName]

]

{ #category : 'Grail-Tests' }
TypeParamScopeFixesTestCase >> testAGenericClassHeaderReadsTheEarlierClass [
	"#2441: the scope function used to bind the class's own name, so a base
	naming it was an UnboundLocalError."

	self ___assertFixture: 'pep695_self_base' checks: 6

]

{ #category : 'Grail-Tests' }
TypeParamScopeFixesTestCase >> testALazyValueRaisesFromAFrameNamedForIt [
	"#2442: no ``__getattr__'', ``evaluate'' or ``<lambda>'' frame between the
	read and the value's own code."

	self ___assertFixture: 'pep695_lazy_frames' checks: 11

]

{ #category : 'Grail-Tests' }
TypeParamScopeFixesTestCase >> testAWalrusInALambdaDefaultIsRefused [
	"#2403: a lambda's defaults are searched; its body is not."

	self ___assertFixture: 'type_param_walrus_lambda_defaults' checks: 7

]

{ #category : 'Grail-Tests' }
TypeParamScopeFixesTestCase >> testTheScopeFrameIsNamedAsInCPython [
	"#2440: ``<generic parameters of C>'', not the scope function's own name."

	self ___assertFixture: 'pep695_scope_frame_names' checks: 9

]
