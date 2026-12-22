"Every session has a __main__ module from its start, as CPython's
interpreter does (#2958).

sys class >> modules registers one when it makes the session's registry:
an empty module (importlib class >> ___loadEmptyMainModule___) until a
script replaces it.  Before, only a script made one, so a session not
started from a script had none, and runpy.run_path on a directory or a zip,
which reads sys.modules['__main__'], raised KeyError.

The fixture test loads tests/python/main_module_in_every_session.py and
compares every check with CPython's answer; it runs in a session of its
own, which runs no script.  The other test pins the empty module's shape
against CPython's startup __main__."
Class {
	#name : 'MainModuleInEverySessionTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MainModuleInEverySessionTestCase >> fixtureCheckCount [

	^ 6

]

{ #category : 'Grail-Fixture' }
MainModuleInEverySessionTestCase >> fixtureModuleName [

	^ 'main_module_in_every_session'

]

{ #category : 'Grail-Fixture' }
MainModuleInEverySessionTestCase >> fixturePath [

	^ 'tests/python/main_module_in_every_session.py'

]

{ #category : 'Grail-Tests' }
MainModuleInEverySessionTestCase >> testTheEmptyMainIsCPythonsStartupModule [
	"In a session that runs no script, __main__ is the module CPython's
	interpreter starts with: a plain module with __name__, __doc__,
	__package__, __loader__, __spec__ and __builtins__, and None for the
	doc, package and spec.  CPython's __loader__ is BuiltinImporter, which
	Grail does not have; it is None here.  __spec__ has to be None:
	argparse names the program from sys.argv[0] only when it is."

	self
		assert: (self eval: 'import sys
m = sys.modules["__main__"]
repr((sorted(vars(m)), type(m).__name__, m.__name__, m.__doc__, m.__package__, m.__spec__, m.__loader__))')
		equals: '([''__builtins__'', ''__doc__'', ''__loader__'', ''__name__'', ''__package__'', ''__spec__''], ''module'', ''__main__'', None, None, None, None)'

]
