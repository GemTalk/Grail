"A method with a private name keeps its decorator.

A class body knew a def by two names: the one it binds (``_C__m'') and the one
it was written with (``__m'').  The decorators' result was stored under the
second, where nothing looks, so self.__m() ran without them; the property
table, the metaclass namespace, the abstract names, and every question that
compares a def with a name read elsewhere in the body mixed the two the same
way.  They ask for the bound name now (FunctionDefAst and ClassDefAst >>
___mangledName___).

The test loads tests/python/private_name_decorators.py and compares every check
with CPython's answer."
Class {
	#name : 'PrivateNameDecoratorsTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PrivateNameDecoratorsTestCase >> fixtureCheckCount [

	^ 270

]

{ #category : 'Grail-Fixture' }
PrivateNameDecoratorsTestCase >> fixtureModuleName [

	^ 'privatenamedecorators'

]

{ #category : 'Grail-Fixture' }
PrivateNameDecoratorsTestCase >> fixturePath [

	^ 'tests/python/private_name_decorators.py'

]
