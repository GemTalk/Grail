Extension { #name : 'itertools_repeat' }

{ #category : 'Grail-Iterator Protocol' }
itertools_repeat >> __length_hint__ [
	self @env0:___countOrNil___ == nil ifTrue: [
		^ TypeError ___signal___: 'len() of unsized object'].
	^ self @env0:___countOrNil___

]

{ #category : 'Grail-String Representation' }
itertools_repeat >> __repr__ [
	| text |
	text := (self @env0:class __name__ @env0:, '(')
		@env0:, (builtins @env0:___instance___ repr: self @env0:___element___).
	self @env0:___countOrNil___ == nil ifFalse: [
		text := (text @env0:, ', ') @env0:, self @env0:___countOrNil___ @env0:printString].
	^ text @env0:, ')'

]
