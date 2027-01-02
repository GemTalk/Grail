"
sys.float_info: the parameters of the float type, a struct sequence (Objects/floatobject.c).
It replaces the native module sys_float_info, which stays in place unused for PySysFlags' reason.
"
Class {
	#name : 'PySysFloatInfo',
	#superclass : 'PyStructSequence',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Fields' }
PySysFloatInfo class >> ___fieldDocs___ [
	"CPython's docstring of each named field."

	^ #(
		#(#'max' 'DBL_MAX -- maximum representable finite float')
		#(#'max_exp' 'DBL_MAX_EXP -- maximum int e such that radix**(e-1) is representable')
		#(#'max_10_exp' 'DBL_MAX_10_EXP -- maximum int e such that 10**e is representable')
		#(#'min' 'DBL_MIN -- Minimum positive normalized float')
		#(#'min_exp' 'DBL_MIN_EXP -- minimum int e such that radix**(e-1) is a normalized float')
		#(#'min_10_exp' 'DBL_MIN_10_EXP -- minimum int e such that 10**e is a normalized float')
		#(#'dig' 'DBL_DIG -- maximum number of decimal digits that can be faithfully represented in a float')
		#(#'mant_dig' 'DBL_MANT_DIG -- mantissa digits')
		#(#'epsilon' 'DBL_EPSILON -- Difference between 1 and the next representable float')
		#(#'radix' 'FLT_RADIX -- radix of exponent')
		#(#'rounds' 'FLT_ROUNDS -- rounding mode used for arithmetic operations'))

]

{ #category : 'Grail-Fields' }
PySysFloatInfo class >> ___sequenceNames___ [
	^ #(#'max' #'max_exp' #'max_10_exp' #'min' #'min_exp' #'min_10_exp' #'dig' #'mant_dig' #'epsilon' #'radix' #'rounds')

]

{ #category : 'Grail-Fields' }
PySysFloatInfo class >> ___sysInstance___ [
	"IEEE 754 double precision, as CPython's on every platform Grail targets."

	^ self
		___sequence___: { 1.7976931348623157e308. 1024. 308. 2.2250738585072014e-308. -1021. -307. 15. 53. 2.220446049250313e-16. 2. 1 }
		named: nil

]

{ #category : 'Grail-Fields' }
PySysFloatInfo class >> ___typeName___ [
	^ 'sys.float_info'

]
