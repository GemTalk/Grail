"Popen's stdin, stdout and stderr as streams over the child's pipes (#3648), the
order of stderr=STDOUT, and a list with shell=True (#3637).

The test loads tests/python/popen_pipes.py and compares every check with
CPython's answer."
Class {
	#name : 'PopenPipesTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PopenPipesTestCase >> fixtureCheckCount [

	^ 61

]

{ #category : 'Grail-Fixture' }
PopenPipesTestCase >> fixtureModuleName [

	^ 'popen_pipes'

]

{ #category : 'Grail-Fixture' }
PopenPipesTestCase >> fixturePath [

	^ 'tests/python/popen_pipes.py'

]

{ #category : 'Grail-Fixture' }
PopenPipesTestCase >> fixtureResultsName [

	^ #'r'

]
