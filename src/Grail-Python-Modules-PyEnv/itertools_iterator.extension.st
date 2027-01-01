Extension { #name : 'itertools_iterator' }

{ #category : 'Grail-Instance Creation' }
itertools_iterator class >> ___clsFirstTypeFor___: cls [
	"See Object class >> ___clsFirstTypeFor___:.  The type is the class right
	below this one, itself or an ancestor."

	| type |
	type := self.
	[type == nil or: [type @env0:superclass == itertools_iterator]]
		@env0:whileFalse: [type := type @env0:superclass].
	^ type

]

{ #category : 'Grail-Instance Creation' }
itertools_iterator class >> ___newOf___: cls args: args kw: kwargs [
	"CPython's types here have no __init__: __new__ reads the arguments."

	^ cls @env0:___construct___: args kw: kwargs

]

{ #category : 'Grail-Introspection' }
itertools_iterator class >> __doc__ [
	^ self @env0:___docText___

]

{ #category : 'Grail-Instance Creation' }
itertools_iterator class >> __new__ [
	"The arities a class call dispatches by count (Object class >>
	value:value:), which would otherwise reach object's __new__:; more
	arguments go to _new:kw:."

	^ self @env0:___construct___: #() kw: nil

]

{ #category : 'Grail-Instance Creation' }
itertools_iterator class >> __new__: anObject [
	^ self @env0:___construct___: { anObject } kw: nil

]

{ #category : 'Grail-Instance Creation' }
itertools_iterator class >> _new: positional kw: keywords [
	"A call with any other arity, or with keywords (Object class >>
	value:value:)."

	^ self @env0:___construct___: positional kw: keywords

]

{ #category : 'Grail-Instance Creation' }
itertools_iterator >> ___new__: positional kw: keywords [
	"A subclass's call: ___allocateInstance___:kw: finds this varargs __new__
	on the instance side and sends it to the CLASS, as a Python ``def
	__new__(cls, ...)'' compiles."

	^ self @env0:___construct___: positional kw: keywords

]

{ #category : 'Grail-Iterator Protocol' }
itertools_iterator >> __next__ [
	^ self @env0:___nextOrStop___

]

{ #category : 'Grail-Pickle Support' }
itertools_iterator >> __reduce__ [
	"An itertools iterator can be neither copied nor pickled since CPython 3.14.
	object.__reduce__ refuses with the type's bare name."

	^ TypeError ___signal___: ('cannot pickle ''' @env0:, self @env0:class __name__) @env0:, ''' object'

]

{ #category : 'Grail-Pickle Support' }
itertools_iterator >> __reduce_ex__: protocol [
	"object.__reduce_ex__ names a type of itertools in full.  A Python subclass
	may define __reduce__, which super sends."

	self @env0:class @env0:superClass @env0:== itertools_iterator ifFalse: [
		^ super __reduce_ex__: protocol].
	^ TypeError ___signal___: ('cannot pickle ''itertools.' @env0:, self @env0:class __name__)
		@env0:, ''' object'

]
