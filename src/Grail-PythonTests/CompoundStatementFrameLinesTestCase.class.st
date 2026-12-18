"
The line a frame reports while it runs code nested in a compound statement:
tests/python/compound_statement_frame_lines.py, every check CPython 3.14's.

#2420: a class statement in an if, for, while, try, except, with or match
case of a function is called from the function at the ``class'' line (IR
arm; the text arm keeps a method-local class body in the function's frame,
decision D3 of the P4.4 design).  #2419: a frame calling out of an
``except*'' handler reports the handler's line, not the ``raise'' in its
``try'' (both arms).
"
Class {
	#name : 'CompoundStatementFrameLinesTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
CompoundStatementFrameLinesTestCase >> ___disagreementsIn___: aModule [
	^ ((aModule @env1:___pyAttrLoad___: #'DISAGREEMENTS') @env1:__repr__) asString

]

{ #category : 'Grail-Private' }
CompoundStatementFrameLinesTestCase >> ___loadIR: irBoolean [
	"The fixture, fresh, with the IR arm forced on or off."

	self ___reset___.
	importlib ___irCodegenForce___: irBoolean.
	importlib ___irStatsReset___.
	^ importlib
		loadModuleFromPath: importlib grailDir , '/tests/python/compound_statement_frame_lines.py'
		name: 'compound_statement_frame_lines'

]

{ #category : 'Grail-Private' }
CompoundStatementFrameLinesTestCase >> ___reset___ [
	(importlib @env1:modules) removeKey: #'compound_statement_frame_lines' ifAbsent: []

]

{ #category : 'Grail-Setup' }
CompoundStatementFrameLinesTestCase >> tearDown [
	importlib ___irStrictForce___: nil.
	importlib ___irCodegenEnabledInvalidate___.
	importlib ___irStatsReset___.
	self ___reset___.
	super tearDown

]

{ #category : 'Grail-Tests' }
CompoundStatementFrameLinesTestCase >> testAgreesWithCPythonThroughIR [
	"Every check, #2420's and #2419's.  Strict, so an IR build that fails
	raises rather than falling back."

	| mod |
	importlib ___irCodegenSupported___ ifFalse: [^ self assert: true].
	importlib ___irStrictForce___: true.
	mod := self ___loadIR: true.
	self assert: (self ___disagreementsIn___: mod) equals: '[]'.
	self assert: (importlib ___irStats___ at: #fallbacks) equals: 0

]

{ #category : 'Grail-Tests' }
CompoundStatementFrameLinesTestCase >> testExceptStarAgreesOnTheTextArm [
	"#2419 is fixed on the text arm too.  What disagrees there is only what
	reads a method-local class body's own frame, which the text arm does not
	have (decision D3)."

	| mod |
	mod := self ___loadIR: false.
	self assert: (self ___disagreementsIn___: mod)
		equals: '[''class_at_top'', ''class_in_except'', ''class_in_for'', ''class_in_if'', ''class_in_match'', ''class_in_try'', ''class_in_while'', ''class_in_with'', ''class_traceback'']'

]
