Class {
	#name : 'FirstBaseWinsValueOrMethodTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
FirstBaseWinsValueOrMethodTestCase >> fixtureSummary [
	"Load tests/python/first_base_wins_value_or_method.py and answer its summary."

	^ ((importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/first_base_wins_value_or_method.py')
		name: 'first_base_wins_value_or_method') @env1:___pyAttrLoad___: #SUMMARY) asString

]

{ #category : 'Grail-Tests' }
FirstBaseWinsValueOrMethodTestCase >> testTheFirstBaseWinsWhetherItHasAMethodOrAValue [
	"``class C(V, W)'' takes m from V, whether V's is a method and W's a value or
	the other way round, for a read, ``self.m()'' and ``super().m()'' alike; Grail
	often took W's.  Deleting or replacing one of the methods afterwards uncovers
	what Python's does.  Each check agrees with CPython 3.14.

	Twice: the second load builds each class over the one the first left
	behind."

	importlib @env1:modules removeKey: #'first_base_wins_value_or_method' ifAbsent: [].
	2 timesRepeat: [
		self assert: self fixtureSummary equals: '27 checks, 0 disagreeing []'.
		importlib @env1:modules removeKey: #'first_base_wins_value_or_method' ifAbsent: []]

]
