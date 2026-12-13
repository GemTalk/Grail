Class {
	#name : 'FStringPartPositionsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
FStringPartPositionsTestCase >> testAstParsePlacesEachPartOfAnFString [
	"tests/python/fstring_part_positions.py: ast.parse gives each Constant and
	FormattedValue of an f-string CPython's span -- a field at its braces,
	literal text between its neighbours, the debug text over the field's
	source, a format spec from its colon -- where every part had the first
	token's; an error inside an f-string nested in a field comes before a
	bracket mismatch after it; and the 150th nested f-string is refused.
	Each check agrees with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'fstring_part_positions' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/fstring_part_positions.py')
		name: 'fstring_part_positions'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '4 checks, 0 disagreeing [], keys match: True'

]
