"A ``*'' whose operand stops partway is ``Invalid star expression'' only where no
prefix of the operand parses, as CPython's starred_expression has it: ``'*'
expression'' takes the longest prefix that parses, so ``f(*b +)'' has matched
``*b'' and is plain invalid syntax at the ``)'', and after a ``**'' it is
``iterable argument unpacking follows keyword argument unpacking'', from the
comma to the token that stopped the operand.  Grail said ``Invalid star
expression'' whenever the operand failed as a whole (#3511).

The test loads tests/python/star_operand_prefix.py and compares every check
with CPython's answer."
Class {
	#name : 'StarOperandPrefixTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
StarOperandPrefixTestCase >> fixtureCheckCount [

	^ 69

]

{ #category : 'Grail-Fixture' }
StarOperandPrefixTestCase >> fixtureModuleName [

	^ 'star_operand_prefix'

]

{ #category : 'Grail-Fixture' }
StarOperandPrefixTestCase >> fixturePath [

	^ 'tests/python/star_operand_prefix.py'

]
