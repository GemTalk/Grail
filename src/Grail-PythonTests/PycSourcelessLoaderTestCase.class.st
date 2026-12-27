"A .pyc file loads, as CPython's do: marshal stores a code object, and
importlib.machinery's SourcelessFileLoader imports a module from the file.
A Grail .pyc is CPython's 16-byte header followed by marshal.dumps(code),
which for Grail is the source and arguments compile() needs to make the code
object again (PyCode >> ___grailMarshalState___).

The test loads tests/python/pyc_sourceless_loader.py and compares every check
with CPython's answer."
Class {
	#name : 'PycSourcelessLoaderTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
PycSourcelessLoaderTestCase >> fixtureCheckCount [

	^ 11

]

{ #category : 'Grail-Fixture' }
PycSourcelessLoaderTestCase >> fixtureModuleName [

	^ 'pyc_sourceless_loader'

]

{ #category : 'Grail-Fixture' }
PycSourcelessLoaderTestCase >> fixturePath [

	^ 'tests/python/pyc_sourceless_loader.py'

]
