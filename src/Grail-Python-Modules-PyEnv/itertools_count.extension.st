Extension { #name : 'itertools_count' }

{ #category : 'Grail-String Representation' }
itertools_count >> __repr__ [
	| text |
	text := (self @env0:class __name__ @env0:, '(')
		@env0:, (builtins @env0:___instance___ repr: self @env0:___currentValue___).
	self @env0:___stepOrNil___ == nil ifFalse: [
		text := (text @env0:, ', ')
			@env0:, (builtins @env0:___instance___ repr: self @env0:___stepOrNil___)].
	^ text @env0:, ')'

]
