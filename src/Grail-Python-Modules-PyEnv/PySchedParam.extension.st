Extension { #name : 'PySchedParam' }

{ #category : 'Instance Creation' }
PySchedParam class >> __new__: priority [
	"``sched_param(sched_priority)'', of any object: the functions that use one
	check it."

	^ self @env0:___sequence___: { priority } named: nil

]

{ #category : 'Instance Creation' }
PySchedParam class >> __new__: priority _: another [
	"Two arguments are one too many.  PyStructSequence's takes a dict second."

	^ self _new: { priority. another } kw: nil

]

{ #category : 'Instance Creation' }
PySchedParam class >> _new: positional kw: keywords [
	| values |
	values := TypeError @env0:___argumentsOf___: positional keywords: keywords
		named: #('sched_priority') positionalOnly: 0 required: 1 for: 'sched_param'.
	^ self __new__: (values @env0:at: 1)

]

{ #category : 'Grail-Pickling' }
PySchedParam >> __reduce__ [
	"``(type, (sched_priority,))'', since the constructor takes the field."

	^ tuple @env0:with: self @env0:class with: (tuple @env0:with: (self @env0:at: 1))

]
