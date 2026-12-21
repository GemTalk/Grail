"itertools, built on its own, records no dependency on collections.

collections imports reprlib, and reprlib imports itertools.  Grail's
itertools imported collections at module level, which closed a cycle, and
a module built inside a cycle records only the dependencies that had
finished executing.  Built under collections, as the install builds it,
itertools recorded operator; built on its own, as ImportlibTestCase's
debug-files test builds it, collections as well.  A different record is a
new generation, so reprlib, collections, _collections_abc, typing, inspect
and dataclasses read as stale in every later session, and
runAppMainTest.gs's unchanged re-run rebuilt them.
"
Class {
	#name : 'ItertoolsRecordsNoCollectionsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
ItertoolsRecordsNoCollectionsTestCase >> testItertoolsBuiltAloneRecordsNoCollections [
	"Build itertools cold and on its own, then read the dependencies it
	recorded: operator, which it imports, and not collections, which it
	must import only when a tee runs.  The registries are restored after,
	and nothing is committed."

	| snap rec deps |
	snap := importlib ___canonicalRegistrySnapshot___.
	[self ___forgetCanonicalModule___: 'itertools'.
	importlib removeModule: 'itertools'.
	importlib @env1:instance @env1:import_module: 'itertools'.
	rec := importlib ___canonicalModuleDeps___
		ifNotNil: [:reg | reg at: 'itertools' otherwise: nil].
	self assert: rec notNil description: 'a cold build of itertools records its dependencies'.
	deps := (rec at: 2) collect: [:pair | (pair at: 1) asString].
	self assert: (deps includes: 'operator') description: 'itertools records operator'.
	self deny: (deps includes: 'collections') description: 'itertools records no collections']
		ensure: [importlib ___canonicalRegistryRestore___: snap]

]
