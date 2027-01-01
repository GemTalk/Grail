"
A tests/python fixture whose every check is compared with CPython's answer.

The fixture is a Python file that records, for each check, whether Grail's
answer equals the one CPython gives (in RESULTS, or the dict fixtureResultsName
names), and answers the checks that do not from mismatches().
scripts/check_python_fixtures.sh runs the same file under CPython, so a
fixture cannot quietly encode Grail's answer instead.  A subclass names the
file (fixturePath), the module name it is loaded under (fixtureModuleName) and
how many checks it holds (fixtureCheckCount).

ONE ARM: THE SESSION'S.  The test loads the fixture with the codegen arm the
session runs -- IR unless GRAIL_IR_CODEGEN turns it off -- as every other test
does, so CI's ir job checks the IR arm and its text job the text arm.  These
classes used to force both arms in every job, which ran each fixture four
times in the merge queue.

A SESSION OF ITS OWN (class >> runsInAFreshSession).  These fixtures build
classes by the thousand, and the VM does not reclaim a class whose methods
have run until a mark sweep that compacts the permanent and code generations
together, which a test session hardly ever gets.  Every later compile walks
the dead classes' methods, so such a fixture is slowed by whatever ran before
it in its session, and slows whatever runs after.  Measured on 2026-12-18:
ValueOrDefByMroTestCase took 20s in a session of its own, 270s in a local
shard and 714s in CI's, and five loads of one fixture in one session took
8.8s, then 9.9, 12.6, 15.1 and 18.0.  So the gate's shards leave these
classes out, and scripts/run_tests.sh runs each one in a new session beside
them (GrailShardPlan, scripts/run_isolated_classes.sh).
"
Class {
	#name : 'CPythonFixtureTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Testing' }
CPythonFixtureTestCase class >> isAbstract [

	^ self sunitName == #CPythonFixtureTestCase

]

{ #category : 'Grail-Testing' }
CPythonFixtureTestCase class >> runsInAFreshSession [
	"See the class comment: a fixture that builds classes by the thousand runs
	in a session of its own."

	^ true

]

{ #category : 'Grail-Helpers' }
CPythonFixtureTestCase >> ___forget___ [

	(importlib @env1:modules) removeKey: self fixtureModuleName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self fixtureModuleName

]

{ #category : 'Grail-Fixture' }
CPythonFixtureTestCase >> fixtureCheckCount [
	"How many checks the fixture's RESULTS holds."

	^ self subclassResponsibility

]

{ #category : 'Grail-Fixture' }
CPythonFixtureTestCase >> fixtureModuleName [
	"The module name the fixture is loaded under."

	^ self subclassResponsibility

]

{ #category : 'Grail-Fixture' }
CPythonFixtureTestCase >> fixturePath [
	"The fixture's path, relative to the checkout."

	^ self subclassResponsibility

]

{ #category : 'Grail-Fixture' }
CPythonFixtureTestCase >> fixtureResultsName [
	"The fixture's dict of check name -> true, or what Grail answered instead."

	^ #'RESULTS'

]

{ #category : 'Grail-Setup' }
CPythonFixtureTestCase >> tearDown [

	self ___forget___.
	super tearDown

]

{ #category : 'Grail-Tests' }
CPythonFixtureTestCase >> testTheFixtureAgreesWithCPython [
	"Load the fixture on the session's arm and assert that every check agrees
	with CPython."

	| mod bad |
	self ___forget___.
	mod := importlib
		loadModuleFromPath: importlib grailDir , '/' , self fixturePath
		name: self fixtureModuleName.
	self assert: ((mod @env1:___pyAttrLoad___: self fixtureResultsName) @env1:__len__) equals: self fixtureCheckCount.
	bad := (mod @env1:___pyAttrLoad___: #'mismatches') @env1:___pyCallValue___: #() kw: nil.
	self
		assert: bad size = 0
		description: ((1 to: (bad size min: 20)) collect: [:i |
			(builtins @env1:instance @env1:repr: (bad at: i)) asString]) printString

]
