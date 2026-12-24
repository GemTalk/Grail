Class {
	#name : 'BoundMethodNameTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests - BoundMethod Names' }
BoundMethodNameTestCase >> testModuleOfABoundBuiltinMethodIsNone [
	"``'hello'.lower.__module__'' is None, which is what CPython's
	builtin_function_or_method answers when it is bound to anything but a
	module.  This asserted the receiver's Smalltalk class name, 'Unicode7', as
	a best-effort identifier, and pydoc printed it.  The other kinds of
	method are checked against CPython by tests/python/builtin_method_module.py."

	| bm |
	bm := BoundMethod @env1:receiver: 'hello' selector: #'lower'.
	self assert: (bm @env1:__module__) == None

]

{ #category : 'Grail-Tests - BoundMethod Names' }
BoundMethodNameTestCase >> testNameReturnsSelectorString [
	"``bm.__name__'' returns the bound selector as a String."

	| bm |
	bm := BoundMethod @env1:receiver: 'hello' selector: #'upper'.
	self assert: bm @env1:__name__ equals: 'upper'

]

{ #category : 'Grail-Tests - BoundMethod Names' }
BoundMethodNameTestCase >> testQualnameQualifiesByReceiverType [
	"``bm.__qualname__'' qualifies a bound method with its receiver's PYTHON
	type, as CPython does: ``'hello'.lower.__qualname__'' is ``str.lower''.

	This asserted the BARE name -- ``the same identifier as __name__ until Grail
	tracks lexical nesting'' -- and that was the defect, not a rule: a bare
	``lower'' names nothing reachable from a module, which is exactly why the
	CLASS-receiver case was qualified earlier (pickle resolves a callable by
	walking its qualname).  test_funcattrs' test_builtin__qualname__ asserts
	``list.append'' and ``str.maketrans''.

	Qualifying by the receiver's type rather than by the method's DEFINING class
	is deliberate and imperfect; see BoundMethod >> __qualname__.  Asking the
	Smalltalk defining class leaked Grail internals (``CharacterCollection.lower'',
	``Unicode7.lower''), which is worse than the one case this gets wrong -- an
	inherited method reports the subclass."

	| bm |
	bm := BoundMethod @env1:receiver: 'hello' selector: #'lower'.
	self assert: bm @env1:__qualname__ equals: 'str.lower'.
	self assert: bm @env1:__name__ equals: 'lower'

]

{ #category : 'Grail-Tests - BoundMethod Names' }
BoundMethodNameTestCase >> testUnboundFormFallsBackToReceiverClassName [
	"An unbound class-method BoundMethod (receiver isNil) returns
	the placeholder receiver's class name for ``__name__''.  Matches
	the no-receiver path used by class-body forward refs."

	| bm |
	bm := BoundMethod @env1:receiver: nil selector: nil.
	self assert: bm @env1:__name__ equals: 'UndefinedObject'

]
