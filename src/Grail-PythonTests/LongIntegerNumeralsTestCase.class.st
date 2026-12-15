"tests/python/long_integer_numerals.py: an integer written with too many digits
is refused with an error a program can catch, in source, json, int(), a %
width or precision and a struct count.  Each check agrees with CPython 3.14;
past_the_ceiling covers integers GemStone cannot hold, where Grail's answer is
its own."
Class {
	#name : 'LongIntegerNumeralsTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'module'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
LongIntegerNumeralsTestCase >> ___call___: aSelector [
	^ (module @env1:___pyAttrLoad___: aSelector) @env1:value: #() value: nil

]

{ #category : 'Grail-Setup' }
LongIntegerNumeralsTestCase >> setUp [
	importlib @env1:modules removeKey: #'long_integer_numerals' ifAbsent: [].
	module := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/long_integer_numerals.py')
		name: 'long_integer_numerals'

]

{ #category : 'Grail-Setup' }
LongIntegerNumeralsTestCase >> tearDown [
	importlib @env1:modules removeKey: #'long_integer_numerals' ifAbsent: [].
	module := nil

]

{ #category : 'Grail-Tests' }
LongIntegerNumeralsTestCase >> testEveryCheckAgreesWithCPython [
	"The parser refuses a literal past sys.set_int_max_str_digits on its line
	(PythonParser >> ___numberOf___:), and no reader of digits runs on into the
	kernel's NumericError, which no ``except'' catches."

	| results names |
	results := self ___call___: #results.
	names := #('a_literal_over_the_limit_is_a_syntaxerror'
		'a_literal_at_the_limit_is_a_number'
		'the_error_names_the_line'
		'a_replacement_field_names_its_own_line'
		'it_comes_before_the_statements_own_error'
		'an_error_on_an_earlier_line_comes_first'
		'a_literal_of_zeros_has_no_limit'
		'nor_has_one_in_a_power_of_two_base'
		'a_float_or_imaginary_literal_is_not_an_integer'
		'the_limit_is_the_one_set'
		'json_has_the_limit_too'
		'a_percent_width_is_bounded'
		'a_percent_precision_is_bounded'
		'a_struct_count_is_bounded'
		'leading_zeros_do_not_count_as_size'
		'a_bad_digit_far_out_is_an_invalid_literal').
	self assert: (results @env1:__len__) equals: names size.
	names do: [:name | | result |
		result := results @env1:__getitem__: name.
		self assert: result == true description: name , ' -> ' , result printString]

]

{ #category : 'Grail-Tests' }
LongIntegerNumeralsTestCase >> testPastTheLargestIntegerGemStoneHolds [
	"2**130144 - 1 reads in every spelling, and one more is a SyntaxError in
	source and an OverflowError anywhere else."

	| wrong |
	wrong := self ___call___: #'past_the_ceiling'.
	self assert: (wrong @env1:__len__) = 0
		description: (wrong @env1:__repr__) asString

]
