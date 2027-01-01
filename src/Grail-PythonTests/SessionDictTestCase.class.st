"_grail_session.SessionDict, the native class PySessionDict."
Class {
	#name : 'SessionDictTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - SessionDict' }
SessionDictTestCase >> testAnswersWhatThePythonClassAnswered [

	| mod |
	mod := self views.
	self assert: mod @env1:is_native.
	self assert: mod @env1:differences @env1:__str__ equals: '[]'.
	self assert: mod @env1:count equals: 34

]

{ #category : 'Grail-Tests - SessionDict' }
SessionDictTestCase >> testIsNamedAsThePythonClassWas [

	self
		assert: self views @env1:names @env1:__str__
		equals: '[''_grail_session'', ''SessionDict'', ''SessionDict'', "<class ''_grail_session.SessionDict''>", True, True]'

]

{ #category : 'Grail-Tests - SessionDict' }
SessionDictTestCase >> testSharesItsStoreWithAViewOfThePythonClass [
	"A module deployed by an earlier version holds a view of the Python class,
	and both must reach the one dict of their name."

	self
		assert: self views @env1:shares_the_store @env1:__str__
		equals: '[''from Python'', ''from native'']'

]

{ #category : 'Grail-Tests - SessionDict' }
SessionDictTestCase >> testTakesNoKeywordArguments [
	"What a dict does.  The Python class took ``default'' by keyword."

	self
		assert: self views @env1:keywords @env1:__str__
		equals: '[''TypeError: SessionDict.get() takes no keyword arguments'', ''TypeError: SessionDict.pop() takes no keyword arguments'', ''TypeError: SessionDict.setdefault() takes no keyword arguments'']'

]

{ #category : 'Grail-Tests - SessionDict' }
SessionDictTestCase >> testTheStoreIsNotInTheView [
	"Only the key is in the view, which a module commits."

	| view |
	view := PySessionDict named: 'test.not_in_the_view'.
	view @env1:__setitem__: 'k' _: 'v'.
	self assert: PySessionDict allInstVarNames equals: #(#name).
	self
		assert: ((SessionTemps current at: #'___GrailSessionDict___test.not_in_the_view') @env1:__getitem__: 'k')
		equals: 'v'.
	SessionTemps current removeKey: #'___GrailSessionDict___test.not_in_the_view'.
	self assert: view @env1:__len__ equals: 0

]

{ #category : 'Grail-Private' }
SessionDictTestCase >> views [

	^ importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/session_dict_views.py')
		name: 'session_dict_views'

]
