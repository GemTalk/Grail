"
A class statement in exec'd code builds through IR (plan P5.4): its body in a
helper the doit performs, its methods built while the doit is, with the doit's
names as their literals, and installed once the class exists -- not compiled
from Smalltalk text at run time against the doit's scope.

The test loads tests/python/exec_class_ir.py and compares every check with
CPython's answer; on the IR arm it also checks, from importlib ___irStats___,
that no doit of the fixture went to the text for its class statement, and
that its classes' methods were installed through IR.
"
Class {
	#name : 'ExecClassIRTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
ExecClassIRTestCase >> fixtureCheckCount [

	^ 32

]

{ #category : 'Grail-Fixture' }
ExecClassIRTestCase >> fixtureModuleName [

	^ 'exec_class_ir'

]

{ #category : 'Grail-Fixture' }
ExecClassIRTestCase >> fixturePath [

	^ 'tests/python/exec_class_ir.py'

]

{ #category : 'Grail-Tests' }
ExecClassIRTestCase >> testTheClassDoitsRunThroughIR [
	"On the IR arm no doit of the fixture runs through the text for a class
	statement (``text:class:...'' or ``text:classDef:...'' in ___irStats___'s
	#doit), and the methods of the classes they define are installed through
	IR (``memo'' in #installs)."

	| doits installs |
	importlib ___irCodegenEnabled___ ifFalse: [^ self].
	self ___forget___.
	importlib ___irStatsReset___.
	importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	doits := importlib ___irStats___ at: #doit.
	installs := importlib ___irStats___ at: #installs.
	self assert: (doits at: 'built' otherwise: 0) >= 30 description: doits printString.
	self
		assert: (doits keys select: [:k | (k asString indexOfSubCollection: 'class') > 0]) isEmpty
		description: doits printString.
	self assert: (installs at: 'memo' otherwise: 0) >= 30 description: installs printString

]
