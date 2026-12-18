"
#2374, #2408: a binding named ``globals'', ``locals'', ``vars'', ``dir'',
``eval'' or ``exec'' shadows the builtin, and a bare call of it calls the
binding; a class body's def, @staticmethod, alias, nested class or
conditional binding named like a builtin shadows it too (#2409, #2505).

tests/python/scope_call_shadowing.py (with scope_call_shadowing_body.py and
scope_call_shadowing_moddef.py) agrees with CPython 3.14: a def or lambda
local, a parameter, an import, a def or class, a closure, a nonlocal, a
comprehension target, a class-body binding once it is made, a module global
before it is bound, after it is deleted, bound by a def's ``global''
declaration and through the module's namespace by no statement at all; and
the builtins where nothing binds the names, ``builtins.locals()'' and
``builtins.dir()'' included.

Through IR in strict mode, so a build that fails raises rather than falling
back, and on the text arm: both paths ask one predicate,
CallAst >> ___scopeCallNameIsBound___.
"
Class {
	#name : 'ScopeCallShadowingTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'registrySnapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
ScopeCallShadowingTestCase >> ___fixtureNames___ [
	^ #('scope_call_shadowing' 'scope_call_shadowing_body' 'scope_call_shadowing_moddef')

]

{ #category : 'Grail-Private' }
ScopeCallShadowingTestCase >> ___load: irBoolean [
	"The fixture, fresh -- its modules out of sys.modules and the canonical
	registry, so each compiles -- with IR forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/scope_call_shadowing.py'
		name: 'scope_call_shadowing'

]

{ #category : 'Grail-Private' }
ScopeCallShadowingTestCase >> ___repr: aSymbol in: aModule [
	^ ((aModule @env1:___pyAttrLoad___: aSymbol) @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
ScopeCallShadowingTestCase >> ___reset___ [
	registrySnapshot ifNil: [registrySnapshot := importlib ___canonicalRegistrySnapshot___].
	self ___fixtureNames___ do: [:n |
		(importlib @env1:modules) removeKey: n asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: n]

]

{ #category : 'Grail-Setup' }
ScopeCallShadowingTestCase >> tearDown [
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___reset___.
	registrySnapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		registrySnapshot := nil].
	super tearDown

]

{ #category : 'Grail-Tests' }
ScopeCallShadowingTestCase >> testAgreesWithCPythonOnTheTextArm [
	"The text arm's steps 0 / 0b / 0b' and 0c ask the same predicate: the same
	answers, and the same two gaps, neither of them #2374's."

	| mod |
	mod := self ___load: false.
	self assert: (self ___repr: #'DISAGREEMENTS' in: mod) equals: '[]'.
	self assert: (self ___repr: #'KNOWN_DISAGREEING' in: mod)
		equals: '[''moddef.class_module_def_before'', ''module.module_comprehension_unbound'']'.
	self assert: ((mod @env1:___pyAttrLoad___: #'EXPECTED') @env1:__len__) >= 73

]

{ #category : 'Grail-Tests' }
ScopeCallShadowingTestCase >> testAgreesWithCPythonThroughIR [
	"Every check reads CPython's answer through IR, in strict mode, with no
	fallback: a bound name is an ordinary call on both paths, and a module
	global's probe is built as the text writes it.  The KNOWN gaps are
	CPython's answers Grail does not give for other reasons (#2396).  The
	builtin's frame walk in a class body reads the class namespace here
	(#2410), so the module's dir() handed to it agrees."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___load: true.
	self assert: (self ___repr: #'DISAGREEMENTS' in: mod) equals: '[]'.
	self assert: (self ___repr: #'KNOWN_DISAGREEING' in: mod)
		equals: '[''module.module_comprehension_unbound'']'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
ScopeCallShadowingTestCase >> testSyntheticFrameCallsAreNeverBound [
	"The globals() and locals() a class-body ``eval(src)'' is given
	(___classBodyEvalExecCall___) are the frame's, whatever the class or the
	module binds to those names: never an ordinary call, never probed.  The
	fixture's class_eval_with_shadows checks what that means at run time."

	| call |
	call := BuiltinScopeCallAst new
		function: (NameAst new id: #'globals'; yourself);
		arguments: #();
		keywords: #();
		yourself.
	self assert: call ___isScopeReadingCall___.
	self deny: call ___scopeCallNameIsBound___.
	self assert: call ___scopeCallProbeName___ isNil

]
