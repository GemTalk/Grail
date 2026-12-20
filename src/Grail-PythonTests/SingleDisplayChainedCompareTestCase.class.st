"A chained comparison in an interactive statement (compile(src, f,
'single')) runs as in CPython.  The rewrite that echoes the statement's value
through sys.displayhook linked its new call before the tree had parents, so
the comparison asked nil for a temp and the program stopped with a
MessageNotUnderstood no except could catch (ModuleAst >> ___displayValueOf___:,
GemTalk/Grail#2754).

The test loads tests/python/single_display_chained_compare.py and compares
every check with CPython's answer."
Class {
	#name : 'SingleDisplayChainedCompareTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SingleDisplayChainedCompareTestCase >> fixtureCheckCount [

	^ 33

]

{ #category : 'Grail-Fixture' }
SingleDisplayChainedCompareTestCase >> fixtureModuleName [

	^ 'single_display_chained_compare'

]

{ #category : 'Grail-Fixture' }
SingleDisplayChainedCompareTestCase >> fixturePath [

	^ 'tests/python/single_display_chained_compare.py'

]
