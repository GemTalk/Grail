"importlib.machinery builds before importlib.util in a session that has
neither, as a fresh database's first import of machinery does.

machinery imports importlib._bootstrap near its top, and util imports
machinery, so a _bootstrap that imported util with itself handed util a
machinery stopped at that line: ``cannot import name 'SOURCE_SUFFIXES' from
'importlib.machinery''.  A warm database never shows it, because both modules
are deployed and bound rather than built, which is why it was first seen in
CI's framework deploy.  So the three are un-deployed in this session, and the
class runs in a session of its own, where nothing else sees the rebuilt
modules."
Class {
	#name : 'ImportlibMachineryBuiltFirstTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Testing' }
ImportlibMachineryBuiltFirstTestCase class >> runsInAFreshSession [
	"The test rebuilds importlib.machinery, importlib.util and
	importlib._bootstrap in its session."

	^ true

]

{ #category : 'Grail-Tests' }
ImportlibMachineryBuiltFirstTestCase >> testMachineryBuildsBeforeUtil [

	#('importlib.util' 'importlib._bootstrap' 'importlib.machinery')
		do: [:each | self ___unregisterDeployedModule___: each].
	self assert: (self eval: 'import importlib.machinery
import importlib.util
(importlib.util.SOURCE_SUFFIXES is importlib.machinery.SOURCE_SUFFIXES
 and importlib.util.SourceFileLoader is importlib.machinery.SourceFileLoader)')
		equals: true

]
