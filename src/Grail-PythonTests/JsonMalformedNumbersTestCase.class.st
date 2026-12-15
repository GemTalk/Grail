"tests/python/json_malformed_numbers.py: json.loads() refuses '1.', '1e' and
'01', with CPython's message and position.  Each check agrees with CPython
3.14."
Class {
	#name : 'JsonMalformedNumbersTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
JsonMalformedNumbersTestCase >> testEveryCheckAgreesWithCPython [
	"json >> _parseNumber: takes the longest match of JSON's number grammar and
	leaves the rest for its caller to refuse."

	| module results names |
	importlib @env1:modules removeKey: #'json_malformed_numbers' ifAbsent: [].
	[module := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/json_malformed_numbers.py')
		name: 'json_malformed_numbers'.
	results := (module @env1:___pyAttrLoad___: #results) @env1:value: #() value: nil]
		ensure: [importlib @env1:modules removeKey: #'json_malformed_numbers' ifAbsent: []].
	names := #('a_point_needs_a_digit_after_it'
		'an_exponent_needs_a_digit_after_it'
		'a_zero_takes_no_more_digits'
		'a_number_needs_a_digit_first'
		'only_ascii_digits_count'
		'a_container_wants_its_comma_there'
		'raw_decode_stops_where_the_number_does'
		'the_hooks_get_the_text_of_the_match'
		'good_numbers_still_read').
	self assert: (results @env1:__len__) equals: names size.
	names do: [:name | | result |
		result := results @env1:__getitem__: name.
		self assert: result == true description: name , ' -> ' , result printString]

]
