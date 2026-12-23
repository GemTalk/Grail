"A submodule is looked for in its parent package's __path__ only.

CPython finds pk.mod by asking each entry of pk.__path__.  Grail also joined
the dotted name onto every directory on its search path, so a pk/mod.py in a
later sys.path entry's copy of pk was imported as a submodule of the first
one's pk, and importlib.util.find_spec answered a spec for it (#1433).
importlib.reload of a module whose file has gone finds it again, as CPython's
does, rather than raising a Smalltalk error no Python handler sees.

The test loads tests/python/submodule_search_parent_path.py and compares
every check with CPython's answer."
Class {
	#name : 'SubmoduleSearchParentPathTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
SubmoduleSearchParentPathTestCase >> fixtureCheckCount [

	^ 10

]

{ #category : 'Grail-Fixture' }
SubmoduleSearchParentPathTestCase >> fixtureModuleName [

	^ 'submodule_search_parent_path'

]

{ #category : 'Grail-Fixture' }
SubmoduleSearchParentPathTestCase >> fixturePath [

	^ 'tests/python/submodule_search_parent_path.py'

]
