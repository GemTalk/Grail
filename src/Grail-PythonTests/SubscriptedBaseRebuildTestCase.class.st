"A class whose base is no class, such as ``class Stack(Generic[T])'' or ``class
Table(dict[int, U])'', keeps its class when its module is rebuilt (#3858).

A module-level class statement keeps its class through importlib class >>
___canonicalSubclassOf:..., which reuses the registered class when it still
descends from the parent the statement names.  A subscripted base is an alias,
whose __mro_entries__ says what to subclass.  The reuse test compared the
superclass with the alias itself, so it never matched: each rebuild, and so each
install, made a new class and left the stored instances on the old one.

Each test loads tests/python/subscripted_base_rebuild/v1.py, makes an instance
of each class, rewrites the module's file to v2.py and loads it again under the
same name: a rebuild, as an edit or an install makes one.  v2.py changes what
the subscripts say, and holds CPython's description of its own classes."
Class {
	#name : 'SubscriptedBaseRebuildTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'path',
		'snapshot',
		'before',
		'after',
		'stored',
		'classes'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Helpers' }
SubscriptedBaseRebuildTestCase >> load: aSource [
	"Write aSource to the module's file and load it."

	| f |
	f := GsFile openWriteOnServer: path.
	f nextPutAll: aSource.
	f close.
	(importlib @env1:modules) removeKey: #'grail_subscripted_base_rebuild' ifAbsent: [].
	^ importlib loadModuleFromPath: path name: 'grail_subscripted_base_rebuild'

]

{ #category : 'Grail-Helpers' }
SubscriptedBaseRebuildTestCase >> names [
	"The classes a rebuild keeps.  Not Named and Typed, whose metaclass builds a
	class of its own.  New and those after it are PEP 695 classes, which the
	parser puts inside a generated function (GenericClassAst, #2509), or derive
	from one.  Nor Twice, which v1.py and v2.py define twice: the first of two
	statements takes the class the second one registered (#3895)."

	^ #(#Stack #Table #Below #Row #View #Keys #Pair #One #Two #Nothing #Second #First #Gains #Loses #Speaks #Fewer #Plainer #Untupled #Err #More #Made #New #Data #Tagged #Metaed #Child #Leaf #Inner)

]

{ #category : 'Grail-Setup' }
SubscriptedBaseRebuildTestCase >> setUp [
	"Per-user path: several worktrees share one stone and /tmp."

	path := '/tmp/grail_subscripted_base_rebuild_' , System myUserProfile userId asString , '.py'.
	snapshot := importlib ___canonicalRegistrySnapshot___.
	self ___forgetCanonicalModule___: 'grail_subscripted_base_rebuild'.
	before := self load: (self sourceOf: 'v1').
	"What an application would have stored before the rebuild."
	classes := Dictionary new.
	stored := Dictionary new.
	self names do: [:n | | cls |
		cls := before @env1:___pyAttrLoad___: n.
		classes at: n put: cls.
		stored at: n put: (cls @env1:___pyCallValue___: #() kw: nil)]

]

{ #category : 'Grail-Helpers' }
SubscriptedBaseRebuildTestCase >> sourceOf: aRevision [

	^ (GsFile openReadOnServer:
		importlib grailDir , '/tests/python/subscripted_base_rebuild/' , aRevision , '.py') contents

]

{ #category : 'Grail-Setup' }
SubscriptedBaseRebuildTestCase >> tearDown [

	[GsFile removeServerFile: path] on: Error do: [:e | ].
	(importlib @env1:modules) removeKey: #'grail_subscripted_base_rebuild' ifAbsent: [].
	self ___forgetCanonicalModule___: 'grail_subscripted_base_rebuild'.
	snapshot ifNotNil: [:snap |
		importlib ___canonicalRegistryRestore___: snap.
		snapshot := nil].
	before := after := stored := classes := nil

]

{ #category : 'Grail-Tests' }
SubscriptedBaseRebuildTestCase >> testABaseChangedBehindASubscriptIsRefused [
	"``class Row(list[int])'' edited to ``class Row(Stack[int])'', which derives
	from another class of the module: the same refusal as ``class Row(Stack)''
	gets, since a new class would strand what is stored on the old one."

	| source message |
	source := self sourceOf: 'v1'.
	source := source copyReplaceAll: 'class Row(list[int])' with: 'class Row(Stack[int])'.
	message := nil.
	[self load: source] on: ImportError do: [:ex |
		message := ex messageText asString.
		ex return: nil].
	self assert: (message notNil
		and: [(message includesString: 'changed its bases')
		and: [message includesString: '-> Stack']])

]

{ #category : 'Grail-Tests' }
SubscriptedBaseRebuildTestCase >> testEachClassIsKeptAndDescribedAnew [
	"The class is the one it was.  Its bases, __orig_bases__, __parameters__,
	__type_params__ and methods are the new source's, as CPython describes them,
	and each __mro_entries__ ran once."

	| replaced |
	after := self load: (self sourceOf: 'v2').
	replaced := self names reject: [:n | (after @env1:___pyAttrLoad___: n) == (classes at: n)].
	self assert: replaced asArray equals: #().
	self
		assert: ((after @env1:___pyAttrLoad___: #mismatches) @env1:___pyCallValue___: #() kw: nil) @env1:__repr__ asString
		equals: '[]'

]

{ #category : 'Grail-Tests' }
SubscriptedBaseRebuildTestCase >> testStoredInstancesRunTheNewSource [
	"Keeping the class is what lets an instance made before the rebuild run the
	methods compiled by it."

	| old |
	after := self load: (self sourceOf: 'v2').
	old := self names reject: [:n |
		(((stored at: n) @env1:___pyAttrLoad___: #answer) @env1:___pyCallValue___: #() kw: nil) asString = 'new'].
	self assert: old asArray equals: #()

]
