"tests/python/float_long_numerals.py: numerals of thousands of characters,
through every reader that takes one, and float.hex() of zero.  Each check
agrees with CPython 3.14."
Class {
	#name : 'FloatLongNumeralsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
FloatLongNumeralsTestCase >> testEveryCheckAgreesWithCPython [
	"The kernel's reader clips a decimal exponent without counting the digits
	that offset it, so float('1' + '0'*20000 + 'e-20000') was inf; see
	Float class >> ___floatFromLongNumeral___:."

	| module results names |
	importlib @env1:modules removeKey: #'float_long_numerals' ifAbsent: [].
	[module := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/float_long_numerals.py')
		name: 'float_long_numerals'.
	results := (module @env1:___pyAttrLoad___: #results) @env1:value: #() value: nil]
		ensure: [importlib @env1:modules removeKey: #'float_long_numerals' ifAbsent: []].
	names := #('float_counts_the_digits_an_exponent_offsets'
		'so_do_bytes_signs_and_underscores'
		'complex_json_and_literals_agree_with_float'
		'an_integer_part_longer_than_a_largeinteger_reads'
		'an_exponent_may_have_any_number_of_digits'
		'a_long_zero_keeps_its_sign'
		'a_digit_far_out_still_breaks_a_tie'
		'the_ends_of_the_range_hold'
		'a_bad_long_numeral_is_still_a_valueerror'
		'fromhex_counts_its_digits_too'
		'fromhex_breaks_a_tie_on_a_digit_far_out'
		'fromhex_takes_an_exponent_of_any_length'
		'hex_spells_zero_with_one_digit').
	self assert: (results @env1:__len__) equals: names size.
	names do: [:name | | result |
		result := results @env1:__getitem__: name.
		self assert: result == true description: name , ' -> ' , result printString]

]
