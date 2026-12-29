"A submodule becomes an attribute of its package only after its body has run,
as CPython's _find_and_load_unlocked does it (#3507).  Grail bound it when it
registered the module, before the body, so a cycle CPython refuses with
AttributeError (cannot access submodule) went through.

The test loads tests/python/submodule_binds_after_its_body.py and compares
every check with CPython's answer: a child reading its package off the
grandparent, the attribute during and after the body, two cycles through
import-as and from, a failed body, a function named as its module, a name the package
already bound, a package object's setattr count, and a custom loader that reads
the attribute or fails."
Class {
	#name : 'SubmoduleBindsAfterItsBodyTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SubmoduleBindsAfterItsBodyTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
SubmoduleBindsAfterItsBodyTestCase >> fixtureModuleName [

	^ 'submodule_binds_after_its_body'

]

{ #category : 'Grail-Fixture' }
SubmoduleBindsAfterItsBodyTestCase >> fixturePath [

	^ 'tests/python/submodule_binds_after_its_body.py'

]
