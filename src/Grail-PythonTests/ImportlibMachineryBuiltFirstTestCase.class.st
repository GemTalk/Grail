"importlib.machinery and importlib.util build in either order in a session
that has neither, as a fresh database's first import of them does.

machinery imports importlib._bootstrap and _imp near its top, and util
imports machinery.  So a _bootstrap or an _imp that imported util with itself
handed util a machinery stopped at that line -- ``cannot import name
'SOURCE_SUFFIXES' from 'importlib.machinery''' -- or, built from util's end,
handed _imp a util stopped at its machinery import -- ``cannot import name
'MAGIC_NUMBER' from 'importlib.util'''.  A warm database never shows either,
because these modules are deployed and bound rather than built, which is why
both were first seen in CI.  So each test un-deploys them in this session,
and the class runs in a session of its own, where nothing else sees the
rebuilt modules.

util binds machinery's loader table as _LOADER_DETAILS, which machinery
defines near its end: CPython's util has no such public name, and
test_importlib counts util's public names against its __all__."
Class {
	#name : 'ImportlibMachineryBuiltFirstTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Testing' }
ImportlibMachineryBuiltFirstTestCase class >> runsInAFreshSession [
	"The tests rebuild importlib.machinery, importlib.util,
	importlib._bootstrap and _imp in their session."

	^ true

]

{ #category : 'Grail-Helpers' }
ImportlibMachineryBuiltFirstTestCase >> ___undeployImportMachinery___ [

	#('importlib.util' 'importlib._bootstrap' 'importlib.machinery' '_imp')
		do: [:each | self ___unregisterDeployedModule___: each]

]

{ #category : 'Grail-Tests' }
ImportlibMachineryBuiltFirstTestCase >> testMachineryBuildsBeforeUtil [

	self ___undeployImportMachinery___.
	self assert: (self eval: 'import importlib.machinery
import importlib.util
(importlib.util._LOADER_DETAILS is importlib.machinery._LOADER_DETAILS
 and importlib.util.SourceFileLoader is importlib.machinery.SourceFileLoader)')
		equals: true

]

{ #category : 'Grail-Tests' }
ImportlibMachineryBuiltFirstTestCase >> testUtilBuildsBeforeMachinery [

	self ___undeployImportMachinery___.
	self assert: (self eval: 'import importlib.util
import importlib.machinery
import _imp
(importlib.util._LOADER_DETAILS is importlib.machinery._LOADER_DETAILS
 and importlib.util.MAGIC_NUMBER == _imp.pyc_magic_number_token.to_bytes(4, ''little''))')
		equals: true

]
