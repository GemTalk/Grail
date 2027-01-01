"
A class whose statement raised while its module was rebuilt keeps its identity
in the next build of the module.

A rebuild marks the class a statement reuses until the statement ends (importlib
class >> ___canonicalSubclassOf:...), and a class still marked is not reused: it
is taken for one that something else is building.  A statement that raised left
its class marked for the rest of the session, so the next build made a new class
and the stored instances stayed on the old one.  An install's redeploy does
exactly that: a module that fails on one pass is rebuilt on the next
(asyncio.locks, upgrading from c8cbc92).
"
Class {
	#name : 'FailedClassRebuildTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'path',
		'snapshot'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
FailedClassRebuildTestCase >> assertKept: aFailingSource [
	"Load the module, rebuild it from aFailingSource, whose class statement
	raises, and then from a source that works: Kept is the class it was."

	| lf before after raised |
	lf := String with: Character lf.
	before := self load: 'class Kept:' , lf , '    version = 1' , lf.
	before := before @env1:___pyAttrLoad___: #Kept.
	raised := false.
	[self load: aFailingSource]
		on: Error , BaseException
		do: [:e | raised := true. e return: nil].
	self assert: raised description: 'the class statement did not fail'.
	after := self load: 'class Kept:' , lf , '    version = 3' , lf.
	after := after @env1:___pyAttrLoad___: #Kept.
	self assert: (after @env1:___pyAttrLoad___: #version) equals: 3.
	self assert: after == before description: 'the next build made a new class'

]

{ #category : 'Grail-Helpers' }
FailedClassRebuildTestCase >> load: aSource [
	"Write aSource to the module's file and load it."

	| f |
	f := GsFile openWriteOnServer: path.
	f nextPutAll: aSource.
	f close.
	(importlib @env1:modules) removeKey: self moduleName asSymbol ifAbsent: [].
	^ importlib loadModuleFromPath: path name: self moduleName

]

{ #category : 'Grail-Helpers' }
FailedClassRebuildTestCase >> moduleName [
	^ 'grail_failed_class_rebuild'

]

{ #category : 'Grail-Setup' }
FailedClassRebuildTestCase >> setUp [
	"Per-user path: several worktrees share one stone and /tmp."
	path := '/tmp/grail_failed_class_rebuild_' , System myUserProfile userId asString , '.py'.
	snapshot := importlib ___canonicalRegistrySnapshot___.
	self ___forgetCanonicalModule___: self moduleName

]

{ #category : 'Grail-Setup' }
FailedClassRebuildTestCase >> tearDown [
	[GsFile removeServerFile: path] on: Error do: [:e | ].
	(importlib @env1:modules) removeKey: self moduleName asSymbol ifAbsent: [].
	self ___forgetCanonicalModule___: self moduleName.
	snapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		snapshot := nil]

]

{ #category : 'Grail-Tests' }
FailedClassRebuildTestCase >> testAClassWhoseBodyRaisedIsKept [

	| lf |
	lf := String with: Character lf.
	self assertKept: 'class Kept:' , lf , '    version = 1 // 0' , lf

]

{ #category : 'Grail-Tests' }
FailedClassRebuildTestCase >> testAClassWhoseDecoratorRaisedIsKept [

	| lf |
	lf := String with: Character lf.
	self assertKept: 'def refuse(cls):' , lf , '    raise ValueError(cls)' , lf
		, '@refuse' , lf , 'class Kept:' , lf , '    version = 2' , lf

]
