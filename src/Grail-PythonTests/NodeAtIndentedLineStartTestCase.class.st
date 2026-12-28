"A target or expression that begins an indented line gets the error the
same statement gets at the top level (#3431).  PythonParser >>
___tokenIndexAt___: looks up a node's first token by its source position,
and answered the INDENT or DEDENT marker before it, which the tokenizer
gives the same position.  So ``def f():\n (): int'' failed with an internal
error, 2019, that no except catches, and an indented f-string target was
named a function call.

The test loads tests/python/node_at_indented_line_start.py and compares
every check with CPython's answer."
Class {
	#name : 'NodeAtIndentedLineStartTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
NodeAtIndentedLineStartTestCase >> fixtureCheckCount [

	^ 80

]

{ #category : 'Grail-Fixture' }
NodeAtIndentedLineStartTestCase >> fixtureModuleName [

	^ 'node_at_indented_line_start'

]

{ #category : 'Grail-Fixture' }
NodeAtIndentedLineStartTestCase >> fixturePath [

	^ 'tests/python/node_at_indented_line_start.py'

]
