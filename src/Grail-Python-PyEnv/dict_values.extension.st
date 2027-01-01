Extension { #name : 'dict_values' }

{ #category : 'Grail-Iterator Protocol' }
dict_values >> ___reverseIteratorClass___ [
	^ dict_reversevalueiterator

]

{ #category : 'Grail-Collection Protocol' }
dict_values >> __contains__: v [
	"___pyRichEqBool___, not the raw dunder: __eq__ may answer NotImplemented
	for a foreign operand, which is not a Boolean.

	The comparison can run Python that changes the dict.  CPython asks its
	values iterator for each value, which raises once the size is another; the
	walk over the live dict saw nothing wrong, and an __eq__ that added a key
	each time kept it going until the gem was out of memory."

	| values size |
	values := OrderedCollection @env0:new.
	mapping @env0:valuesDo: [:each | values @env0:add: each].
	size := mapping @env0:size.
	1 @env0:to: values @env0:size do: [:i |
		((values @env0:at: i) ___pyRichEqBool___: v) ifTrue: [^ true].
		mapping @env0:size @env0:= size ifFalse: [
			RuntimeError ___signal___: 'dictionary changed size during iteration']].
	^ false

]

{ #category : 'Grail-Iterator Protocol' }
dict_values >> __iter__ [
	"Live value iterator (see dict_keys>>__iter__)."
	^ dict_valueiterator ___on: mapping

]

{ #category : 'Grail-String Representation' }
dict_values >> __repr__ [
	^ self ___reprElementsPrefixed: 'dict_values('

]
