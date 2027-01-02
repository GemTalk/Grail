Class {
	#name : 'IndexedSlotRebuildTestCase',
	#superclass : 'PythonTestCase',
	#instVars : [
		'path'
	],
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Private' }
IndexedSlotRebuildTestCase >> layoutOf: aClass [
	^ (aClass perform: #'___pySlotLayout___' env: 1) asArray

]

{ #category : 'Grail-Private' }
IndexedSlotRebuildTestCase >> loadRevision: aSource [
	| f |
	f := GsFile openWriteOnServer: path.
	f nextPutAll: aSource.
	f close.
	(importlib @env1:modules) removeKey: #'grail_indexed_slot_rebuild' ifAbsent: [].
	^ importlib loadModuleFromPath: path name: 'grail_indexed_slot_rebuild'

]

{ #category : 'Grail-Setup' }
IndexedSlotRebuildTestCase >> setUp [
	"Per-user path: several worktrees share /tmp on one machine."
	path := '/tmp/grail_indexed_slot_rebuild_' , System myUserProfile userId asString , '.py'.
	self ___forgetCanonicalModule___: 'grail_indexed_slot_rebuild'.
	importlib ___inferredSlotsForce___: true

]

{ #category : 'Grail-Setup' }
IndexedSlotRebuildTestCase >> tearDown [
	"Forget the module's canonical-class entries too: identity reuse would
	otherwise carry one test's class -- and its LAYOUT, which no rebuild reset
	clears -- into the next test that spells a class the same way."
	importlib ___inferredSlotsForce___: false.
	importlib ___inferredSlotsInvalidate___.
	[GsFile removeServerFile: path] on: Error do: [:e | ].
	(importlib @env1:modules) removeKey: #'grail_indexed_slot_rebuild' ifAbsent: [].
	self ___forgetCanonicalModule___: 'grail_indexed_slot_rebuild'

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testCompactionFreesHolesAndMovesInstances [
	"The explicit maintenance operation.  A(x y z) with B(A) adding b1; a
	revision stops assigning x and an explicit drop turns it into the hole
	``~x'' at position 1 in both layouts.  Compacting
	A rewrites A to (y z) and B to (y z b1), moves every existing instance's
	values down one position and shrinks it, recompiles the index tables and
	the pairs -- B's own b1 pair now reads 3 -- and a fresh instance is built
	to the compact layout.  Nothing here is committed, and a repository scan
	refuses in a dirty transaction, so this is the SESSION-ONLY entry point over
	the same compaction; tests/scripts/runSlotCompactionTest.gs drives the
	committing one."
	| mod a b aInst bInst mod2 a2 b2 report |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = 1
        self.y = 2
        self.z = 3

class B(A):
    def __init__(self):
        super().__init__()
        self.b1 = 7

    def set_b1(self, v):
        self.b1 = v
'.
	a := mod @env1:A. b := mod @env1:B.
	aInst := a @env1:___pyCallValue___: { } kw: nil.
	bInst := b @env1:___pyCallValue___: { } kw: nil.
	self assert: bInst _basicSize equals: 4.
	mod2 := self loadRevision: 'class A:
    def __init__(self):
        self.y = 2
        self.z = 3

class B(A):
    def __init__(self):
        super().__init__()
        self.b1 = 7

    def set_b1(self, v):
        self.b1 = v
'.
	a2 := mod2 @env1:A. b2 := mod2 @env1:B.
	self assert: (a2 == a and: [b2 == b]).
	"The edit retires nothing: x survives in both layouts and the instances
	still hold it.  The explicit DROP makes the hole, nilling both."
	self assert: (self layoutOf: a2) equals: #(#x #y #z).
	self assert: (self layoutOf: b2) equals: #(#x #y #z #b1).
	self assert: (aInst @env1:___pyAttrLoad___: #x) equals: 1.
	report := a2 @env1:___grailDropSlotSessionOnly___: #x.
	self assert: (report at: 1) equals: 2 description: 'both layouts hold the hole'.
	self assert: (report at: 2) equals: 2 description: 'both instances cleared'.
	self assert: (self layoutOf: a2) equals: #(#'~x' #y #z).
	self assert: (self layoutOf: b2) equals: #(#'~x' #y #z #b1).
	self assert: (aInst at: 1) isNil.
	self should: [aInst @env1:___pyAttrLoad___: #x] raise: AttributeError.
	report := a2 @env1:___grailCompactSlotsSessionOnly___.
	self assert: (report at: 1) equals: 2 description: 'both layouts rewritten'.
	self assert: (report at: 2) >= 2 description: 'both instances moved'.
	self assert: (self layoutOf: a2) equals: #(#y #z).
	self assert: (self layoutOf: b2) equals: #(#y #z #b1).
	self assert: aInst _basicSize equals: 2.
	self assert: (aInst at: 1) equals: 2.
	self assert: (aInst at: 2) equals: 3.
	self assert: bInst _basicSize equals: 3.
	self assert: (bInst at: 3) equals: 7.
	self assert: (aInst @env1:___pySlotIndexFor___: #y) equals: -1.
	self assert: (bInst @env1:___pySlotIndexFor___: #b1) equals: -3.
	self assert: (aInst @env1:___pyAttrLoad___: #y) equals: 2.
	self assert: (aInst @env1:___pyAttrLoad___: #z) equals: 3.
	self assert: (bInst @env1:___pyAttrLoad___: #y) equals: 2.
	self assert: (bInst @env1:___pyAttrLoad___: #b1) equals: 7.
	self should: [aInst @env1:___pyAttrLoad___: #x] raise: AttributeError.
	"The pairs read the new positions: B's own b1 pair, and B's own y pair
	(A's indexed pair answers only for A's own instances -- the owner guard)."
	bInst @env1:set_b1: 8.
	self assert: (bInst @env1:___pyAttrLoad___: #b1) equals: 8.
	self assert: (bInst at: 3) equals: 8.
	self assert: (b2 whichClassIncludesSelector: #'___pyattr_b1___' environmentId: 1) == b2.
	self assert: (b2 whichClassIncludesSelector: #'___pyattr_y___' environmentId: 1) == b2.
	self assert: (bInst @env1:___pyattr_y___) equals: 2 description: 'B''s own y pair reads the compacted position'.
	"A fresh instance is built to the compact layout."
	bInst := b2 @env1:___pyCallValue___: { } kw: nil.
	self assert: bInst _basicSize equals: 3.
	self assert: (bInst at: 1) equals: 2.
	self assert: (bInst at: 3) equals: 7

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameIsANoOpWithoutTheOldName [
	"The declaration is idempotent, which is what lets one source file deploy
	to a repository that has already been migrated and to a brand-new one: a
	FIRST build has no layout to relabel, and a re-import finds no x."
	| mod c mod2 |
	mod := self loadRevision: 'class C:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 10
'.
	c := mod @env1:C.
	self assert: (self layoutOf: c) equals: #(#a) description: 'a first build'.
	mod2 := self loadRevision: 'class C:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 10
'.
	self assert: (self layoutOf: mod2 @env1:C) equals: #(#a)
		description: 'and re-importing the same file changes nothing'

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameLeavesAHoleAlone [
	"A hole is a position an explicit drop already emptied.  Relabelling it
	would carry a dead name forward for no one; compaction is what frees it."
	| mod c mod2 mod3 |
	mod := self loadRevision: 'class C:
    def __init__(self):
        self.x = 10
        self.y = 20
'.
	c := mod @env1:C.
	c @env1:___pyCallValue___: { } kw: nil.
	"A drop needs the body to have stopped assigning the name first."
	mod2 := self loadRevision: 'class C:
    def __init__(self):
        self.y = 20
'.
	c := mod2 @env1:C.
	c @env1:___grailDropSlotSessionOnly___: #x.
	self assert: (self layoutOf: c) equals: #(#'~x' #y).
	mod3 := self loadRevision: 'class C:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 10
        self.y = 20
'.
	self assert: (self layoutOf: mod3 @env1:C) equals: #(#'~x' #y #a)
		description: 'the hole is untouched and a takes a position of its own'

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameReachesASubclass [
	"A subclass continues its parent's numbering, so the relabel has to reach
	its layout too or position 1 would be called x in B and a in A.  Only A
	declares the rename: B is found through the persistent canonical class
	registry, which the module re-run does NOT purge (it drops the session's
	__subclasses__ registrations), so the parent's declaration is enough."
	| mod b inst mod2 b2 |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = 10

class B(A):
    def __init__(self):
        self.x = 10
        self.b = 2
'.
	b := mod @env1:B.
	inst := b @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: b) equals: #(#x #b).
	mod2 := self loadRevision: 'class A:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 10

class B(A):
    def __init__(self):
        self.a = 10
        self.b = 2
'.
	b2 := mod2 @env1:B.
	self assert: (self layoutOf: mod2 @env1:A) equals: #(#a).
	self assert: (self layoutOf: b2) equals: #(#a #b)
		description: 'the subclass keeps its own numbering under the new name'.
	self assert: (b2 whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) isNil.
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 10.
	self assert: (inst @env1:___pyAttrLoad___: #b) equals: 2

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameRefusesAnInheritedName [
	"B inherits x's position from A.  Relabelling it on B alone would leave one
	position with two names -- x through A's own pair, a through B's -- so the
	declaration has to go on the class that handed the position out."
	| mod |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = 10

class B(A):
    def __init__(self):
        self.x = 10
        self.b = 2
'.
	mod @env1:B.
	self should: [self loadRevision: 'class A:
    def __init__(self):
        self.x = 10

class B(A):
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 10
        self.b = 2
']
		raise: ImportError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameRefusesWhenBothNamesHaveAPosition [
	"The MOVE case: the code that assigns a shipped first, so both names hold
	positions and both may hold values.  That migration reads every instance
	in the repository and must own its transaction, so it is
	gemdb.schema.rename and never an import side effect."
	| mod |
	mod := self loadRevision: 'class C:
    def __init__(self):
        self.x = 10
        self.a = 11
'.
	mod @env1:C.
	self should: [self loadRevision: 'class C:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 11
']
		raise: ImportError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameRefusesWhenTheBodyStillAssignsTheOldName [
	"Declaring the rename while still assigning x contradicts itself: the
	import would relabel the position and the very next __init__ would create
	x again beside it.  Only the author can say which was meant."
	| mod |
	mod := self loadRevision: 'class C:
    def __init__(self):
        self.x = 10
'.
	mod @env1:C.
	self should: [self loadRevision: 'class C:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.x = 10
        self.a = 11
']
		raise: ImportError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredRenameRelabelsInPlace [
	"``__renamed__ = {'x': 'a'}'' next to the edit that starts assigning a: the
	position keeps its value and changes its name, so the instance built under
	the old body answers the new name the moment the import returns.  No
	instance is written and nothing is appended -- the layout has the same
	size it had (docs/Schema_Evolution.md)."
	| mod c inst mod2 c2 vars |
	mod := self loadRevision: 'class C:
    def __init__(self):
        self.x = 10
        self.y = 20
'.
	c := mod @env1:C.
	inst := c @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: c) equals: #(#x #y).
	mod2 := self loadRevision: 'class C:
    __renamed__ = {"x": "a"}

    def __init__(self):
        self.a = 10
        self.y = 20
'.
	c2 := mod2 @env1:C.
	self assert: c2 == c.
	self assert: (self layoutOf: c2) equals: #(#a #y)
		description: 'relabelled in place, not appended'.
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 10
		description: 'the old value, under the new name, unmoved'.
	self should: [inst @env1:___pyAttrLoad___: #x] raise: AttributeError.
	self assert: (inst @env1:___pySlotIndexFor___: #a) equals: -1.
	self assert: (inst @env1:___pySlotIndexFor___: #x) equals: 0.
	self assert: (c2 whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) isNil
		description: 'the old pair is gone, so nothing answers the freed name'.
	vars := inst @env1:___pyAttrLoad___: #'__dict__'.
	self assert: (vars @env1:__contains__: 'a').
	self deny: (vars @env1:__contains__: 'x')

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDeclaredSlotAddedOnRebuildKeepsIdentityAndInstances [
	"The declared-__slots__ half, with the inferred-slot flag OFF so nothing
	here depends on it.  Revision 2 adds b to __slots__: the class keeps its
	identity (no named instVar to outgrow), b is appended to the layout, the
	pre-edit instance reads b as unbound, stores it at the new position on the
	first write, and stays strict throughout."
	| mod s inst mod2 s2 |
	importlib ___inferredSlotsForce___: false.
	mod := self loadRevision: 'class S:
    __slots__ = (''a'',)
    def __init__(self):
        self.a = 1
'.
	s := mod @env1:S.
	inst := s @env1:___pyCallValue___: { } kw: nil.
	self assert: s instVarNames isEmpty.
	self assert: (self layoutOf: s) equals: #(#a).
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 1.
	self assert: inst _basicSize equals: 1.
	mod2 := self loadRevision: 'class S:
    __slots__ = (''a'', ''b'')
    def __init__(self):
        self.a = 1
        self.b = 2

    def set_b(self, v):
        self.b = v
'.
	s2 := mod2 @env1:S.
	self assert: s2 == s description: 'S keeps its identity when a declared slot is added'.
	self assert: s2 instVarNames isEmpty.
	self assert: (self layoutOf: s2) equals: #(#a #b).
	self assert: (inst @env1:___pySlotIndexFor___: #b) equals: -2.
	self should: [inst @env1:___pyAttrLoad___: #b] raise: AttributeError.
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 1.
	inst @env1:set_b: 5.
	self assert: (inst @env1:___pyAttrLoad___: #b) equals: 5.
	self assert: (inst at: 2) equals: 5.
	self assert: inst _basicSize equals: 2.
	"Still strict: a name outside __slots__ is refused on the old instance and
	on a new one."
	self should: [inst @env1:___pyAttrStore___: #c put: 1] raise: AttributeError.
	inst := s2 @env1:___pyCallValue___: { } kw: nil.
	self assert: (inst at: 2) equals: 2.
	self should: [inst @env1:___pyAttrStore___: #c put: 1] raise: AttributeError.
	self should: [inst @env1:___pyAttrLoad___: #'__dict__'] raise: AttributeError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDropAndRenameRefuseAnInheritedName [
	"The same rule for the two programmatic commands, as a ValueError."
	| mod a b |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = 10

class B(A):
    def __init__(self):
        self.x = 10
        self.b = 2
'.
	a := mod @env1:A.
	b := mod @env1:B.
	b @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: b) equals: #(#x #b).
	self should: [b @env1:___grailDropSlotSessionOnly___: #x] raise: ValueError.
	self should: [b @env1:___grailRenameSlotSessionOnly___: #x _: #a] raise: ValueError.
	self assert: (self layoutOf: b) equals: #(#x #b) description: 'nothing changed'.
	self assert: (self layoutOf: a) equals: #(#x)

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testDropRefusesAnAssignedNameAndClearsAnUnassignedOne [
	"The explicit drop (docs/Schema_Evolution_Design.md): refused while the
	body still assigns the name, and for a name the layout lacks; once the
	assignment is gone it nils every instance's value, turns the position
	into the hole ``~x'', removes the index entry and the pair, and the name
	is unknown to the class -- a foreign store is per object.  A later
	assignment of the SAME name revives the hole, and the per-object value
	reads until a store moves it.  Session-only entry point, as for
	compaction."
	| mod c inst mod2 c2 mod3 c3 report vars |
	mod := self loadRevision: 'class C:
    def __init__(self):
        self.x = 10
        self.y = 20
'.
	c := mod @env1:C.
	inst := c @env1:___pyCallValue___: { } kw: nil.
	"An ARGUMENT refusal is a Python ValueError, not a Smalltalk
	ImproperOperation: these run inside Python code, where a Smalltalk error
	cannot be caught (object class >> ___grailSchemaRefuse___)."
	self should: [c @env1:___grailDropSlotSessionOnly___: #x] raise: ValueError.
	self should: [c @env1:___grailDropSlotSessionOnly___: #nope] raise: ValueError.
	self assert: (self layoutOf: c) equals: #(#x #y).
	self assert: (inst at: 1) equals: 10.
	mod2 := self loadRevision: 'class C:
    def __init__(self):
        self.y = 20
'.
	c2 := mod2 @env1:C.
	report := c2 @env1:___grailDropSlotSessionOnly___: #x.
	self assert: report asArray equals: #(1 1).
	self assert: (self layoutOf: c2) equals: #(#'~x' #y).
	self assert: (inst at: 1) isNil.
	self should: [inst @env1:___pyAttrLoad___: #x] raise: AttributeError.
	self assert: (inst @env1:___pySlotIndexFor___: #x) equals: 0.
	self assert: (c2 whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) isNil.
	vars := inst @env1:___pyAttrLoad___: #'__dict__'.
	self deny: (vars @env1:__contains__: 'x').
	inst @env1:___pyAttrStore___: #x put: 99.
	self assert: (inst dynamicInstVarAt: #x) equals: 99.
	self assert: (inst at: 1) isNil.
	mod3 := self loadRevision: 'class C:
    def __init__(self):
        self.x = 11
        self.y = 20
'.
	c3 := mod3 @env1:C.
	self assert: (self layoutOf: c3) equals: #(#x #y) description: 'the same name revives its hole'.
	self assert: (inst @env1:___pyAttrLoad___: #x) equals: 99.
	inst := c3 @env1:___pyCallValue___: { } kw: nil.
	self assert: (inst at: 1) equals: 11

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testParentGainsASlotUnderASubclassWithInstances [
	| mod a1 b1 aInst bInst mod2 a2 b2 |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.a1 = 1

class B(A):
    def __init__(self):
        super().__init__()
        self.b1 = 7
'.
	a1 := mod @env1:A.
	b1 := mod @env1:B.
	aInst := a1 @env1:___pyCallValue___: { } kw: nil.
	bInst := b1 @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: a1) equals: #(#a1).
	self assert: (self layoutOf: b1) equals: #(#a1 #b1).
	self assert: (bInst @env1:___pyAttrLoad___: #b1) equals: 7.
	self assert: bInst _basicSize equals: 2.

	mod2 := self loadRevision: 'class A:
    def __init__(self):
        self.a1 = 1
        self.a2 = 2

    def set_a2(self, v):
        self.a2 = v

class B(A):
    def __init__(self):
        super().__init__()
        self.b1 = 7
'.
	a2 := mod2 @env1:A.
	b2 := mod2 @env1:B.
	self assert: a2 == a1 description: 'A keeps its identity when an inferred slot is added'.
	self assert: b2 == b1 description: 'B keeps its identity too'.
	self assert: (self layoutOf: a2) equals: #(#a1 #a2).
	self assert: (self layoutOf: b2) equals: #(#a1 #b1 #a2)
		description: 'B appends a2 after its own b1; nothing moves'.
	"B compiled its OWN pair for a2, at B's position; A's is at A's."
	self assert: (b2 whichClassIncludesSelector: #'___pyattr_a2___' environmentId: 1) == b2.
	self assert: (a2 whichClassIncludesSelector: #'___pyattr_a2___' environmentId: 1) == a2.
	self assert: (bInst @env1:___pySlotIndexFor___: #a2) equals: -3.
	self assert: (aInst @env1:___pySlotIndexFor___: #a2) equals: -2.
	"The pre-edit instances: the new name is unbound (AttributeError), the old
	ones read back, and a store through the NEW method lands at the right
	position without disturbing b1."
	self should: [bInst @env1:___pyAttrLoad___: #a2] raise: AttributeError.
	self assert: (bInst @env1:___pyAttrLoad___: #b1) equals: 7.
	bInst @env1:set_a2: 5.
	self assert: (bInst @env1:___pyAttrLoad___: #a2) equals: 5.
	self assert: (bInst @env1:___pyAttrLoad___: #b1) equals: 7.
	self assert: bInst _basicSize equals: 3.
	aInst @env1:set_a2: 9.
	self assert: (aInst @env1:___pyAttrLoad___: #a2) equals: 9.
	self assert: (aInst @env1:___pyAttrLoad___: #a1) equals: 1.
	"A fresh B under revision 2 assigns all three through __init__."
	bInst := b2 @env1:___pyCallValue___: { } kw: nil.
	self assert: ((bInst @env1:___pyAttrLoad___: #a2) = 2 and: [(bInst @env1:___pyAttrLoad___: #b1) = 7]).
	self assert: (bInst at: 3) equals: 2.
	self assert: (bInst at: 2) equals: 7

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testParentGrowthReachesASubclassInAnotherModule [
	"A subclass defined in ANOTHER module, which this session has not imported
	-- simulated by dropping that module's session subclass registrations --
	still takes the parent's new name when the parent is rebuilt: propagation
	walks the persistent canonical class registry (___grailSlotSubtree___), not
	only __subclasses__, which is per session.  B (x y) under A rebuilt as
	(x z) becomes (x y z) with its own z pair at 3, so A's methods store z
	into the B instance's position, not per object, and y is untouched."
	| subPath subName mod bInst bClass mod2 |
	subName := 'grail_indexed_slot_rebuild_sub'.
	subPath := '/tmp/' , subName , '_' , System myUserProfile userId asString , '.py'.
	self ___forgetCanonicalModule___: subName.
	[mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = ''X''
'.
	(GsFile openWriteOnServer: subPath)
		nextPutAll: 'from grail_indexed_slot_rebuild import A

class B(A):
    def __init__(self):
        super().__init__()
        self.y = ''Y''

b = B()
';
		close.
	bInst := (importlib loadModuleFromPath: subPath name: subName) @env1:b.
	bClass := bInst class.
	self assert: (self layoutOf: bClass) equals: #(#x #y).
	"A session that never imported the subclass's module has no registration
	for B under A."
	importlib ___forgetSubclassesFromModule___: subName.
	(importlib @env1:modules) removeKey: subName asSymbol ifAbsent: [].
	mod2 := self loadRevision: 'class A:
    def __init__(self):
        self.x = ''X''
        self.z = ''Z''

    def getz(self):
        return self.z

    def setz(self, v):
        self.z = v
'.
	self assert: (self layoutOf: (mod2 @env1:A)) equals: #(#x #z).
	self assert: (self layoutOf: bClass) equals: #(#x #y #z)
		description: 'the unimported subclass appended z'.
	self assert: (bClass whichClassIncludesSelector: #'___pyattr_z___' environmentId: 1) == bClass.
	self should: [bInst @env1:getz] raise: AttributeError.
	bInst @env1:setz: 'ZZ'.
	self assert: (bInst at: 3) equals: 'ZZ' description: 'stored at B''s own position'.
	self assert: (bInst dynamicInstVarAt: #z) isNil.
	self assert: (bInst @env1:___pyAttrLoad___: #y) equals: 'Y'
	] ensure: [
		[GsFile removeServerFile: subPath] on: Error do: [:e | ].
		(importlib @env1:modules) removeKey: subName asSymbol ifAbsent: [].
		self ___forgetCanonicalModule___: subName]

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testParentStopsAssigningUnderSubclasses [
	"A stops assigning a1 while B(A) merely inherited it and D(A) assigns it
	itself.  Nothing changes in any layout: a1 survives everywhere, each class's
	own pair keeps serving it, and every instance reads what it held.  Both subclasses
	are rebuilt in the same module load, so this is the merge path
	(___grailMergedSlotLayout___:), not the registry walk."
	| mod a b d bInst dInst mod2 a2 b2 d2 |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.a1 = 1
        self.a2 = 2

class B(A):
    def __init__(self):
        super().__init__()
        self.b1 = 7

class D(A):
    def __init__(self):
        super().__init__()
        self.a1 = 5
'.
	a := mod @env1:A. b := mod @env1:B. d := mod @env1:D.
	bInst := b @env1:___pyCallValue___: { } kw: nil.
	dInst := d @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: b) equals: #(#a1 #a2 #b1).
	self assert: (self layoutOf: d) equals: #(#a1 #a2).
	self assert: (d whichClassIncludesSelector: #'___pyattr_a1___' environmentId: 1) == d.
	mod2 := self loadRevision: 'class A:
    def __init__(self):
        self.a2 = 2

class B(A):
    def __init__(self):
        super().__init__()
        self.b1 = 7

class D(A):
    def __init__(self):
        super().__init__()
        self.a1 = 5
'.
	a2 := mod2 @env1:A. b2 := mod2 @env1:B. d2 := mod2 @env1:D.
	self assert: (a2 == a and: [b2 == b and: [d2 == d]]).
	self assert: (self layoutOf: a2) equals: #(#a1 #a2).
	self assert: (self layoutOf: b2) equals: #(#a1 #a2 #b1).
	self assert: (self layoutOf: d2) equals: #(#a1 #a2).
	self assert: (a2 whichClassIncludesSelector: #'___pyattr_a1___' environmentId: 1) == a2.
	self assert: (d2 whichClassIncludesSelector: #'___pyattr_a1___' environmentId: 1) == d2.
	self assert: (bInst @env1:___pyAttrLoad___: #a1) equals: 1.
	self assert: (bInst @env1:___pyAttrLoad___: #b1) equals: 7.
	self assert: (dInst @env1:___pyAttrLoad___: #a1) equals: 5.
	bInst := b2 @env1:___pyCallValue___: { } kw: nil.
	self should: [bInst @env1:___pyAttrLoad___: #a1] raise: AttributeError.
	dInst := d2 @env1:___pyCallValue___: { } kw: nil.
	self assert: (dInst @env1:___pyAttrLoad___: #a1) equals: 5.
	self assert: (dInst at: 1) equals: 5

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testPromotedNameHasOneHome [
	"A value stored per object BEFORE the class gave the name a position (a
	promotion) has one home afterwards.  Until the first store it still reads;
	a store through the generic path moves it into the position and removes
	the per-object copy; a leftover under a store made through the class's own
	pair is invisible (the dict lists the name once, with the position's
	value); and del removes both, so nothing resurfaces
	(docs/Schema_Evolution_Design.md, cut 1; the dual_home scenario)."
	| mod c inst mod2 c2 vars |
	mod := self loadRevision: 'class C:
    def __init__(self):
        pass
'.
	c := mod @env1:C.
	inst := c @env1:___pyCallValue___: { } kw: nil.
	inst @env1:___pyAttrStore___: #x put: 1.
	self assert: (inst dynamicInstVarAt: #x) equals: 1 description: 'per object: the class has no position for x'.
	mod2 := self loadRevision: 'class C:
    def __init__(self):
        self.x = 0

    def set_x(self, v):
        self.x = v
'.
	c2 := mod2 @env1:C.
	self assert: c2 == c.
	self assert: (self layoutOf: c2) equals: #(#x).
	self assert: (inst @env1:___pyAttrLoad___: #x) equals: 1 description: 'the old per-object value still reads'.
	inst @env1:___pyAttrStore___: #x put: 2.
	self assert: (inst at: 1) equals: 2.
	self assert: (inst dynamicInstVarAt: #x) isNil description: 'the store moved the name into its position'.
	self assert: (inst @env1:___pyAttrLoad___: #x) equals: 2.
	vars := inst @env1:___pyAttrLoad___: #'__dict__'.
	self assert: (vars @env1:__getitem__: 'x') equals: 2.
	inst dynamicInstVarAt: #x put: 7.
	inst @env1:set_x: 3.
	vars := inst @env1:___pyAttrLoad___: #'__dict__'.
	self assert: (vars @env1:__getitem__: 'x') equals: 3.
	self assert: (vars @env1:__len__) equals: 1 description: 'the leftover is not a second entry'.
	self assert: (inst @env1:___pyAttrLoad___: #x) equals: 3.
	inst @env1:___pyAttrDelete___: #x.
	self assert: (inst dynamicInstVarAt: #x) isNil description: 'del removed both homes'.
	self should: [inst @env1:___pyAttrLoad___: #x] raise: AttributeError.
	self should: [inst @env1:___pyAttrDelete___: #x] raise: AttributeError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testRemovedDeclaredSlotSurvivesButRefusesNewStore [
	"__slots__ is a contract, not storage (docs/Schema_Evolution_Design.md
	par.2).  Revision 2 removes a from the declaration: a survives in the
	layout, the old instance still reads and can delete it, but a NEW store of
	a is refused like any undeclared name, on the old instance and on a new one."
	| mod s inst mod2 s2 |
	importlib ___inferredSlotsForce___: false.
	mod := self loadRevision: 'class S:
    __slots__ = (''a'', ''b'')
    def __init__(self):
        self.a = 1
        self.b = 2
'.
	s := mod @env1:S.
	inst := s @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: s) equals: #(#a #b).
	mod2 := self loadRevision: 'class S:
    __slots__ = (''b'',)
    def __init__(self):
        self.b = 2
'.
	s2 := mod2 @env1:S.
	self assert: s2 == s.
	self assert: (self layoutOf: s2) equals: #(#a #b) description: 'the removed slot survives'.
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 1.
	self should: [inst @env1:___pyAttrStore___: #a put: 5] raise: AttributeError.
	self assert: (inst @env1:___pyAttrLoad___: #a) equals: 1.
	inst @env1:___pyAttrStore___: #b put: 6.
	self assert: (inst @env1:___pyAttrLoad___: #b) equals: 6.
	inst @env1:___pyAttrDelete___: #a.
	self should: [inst @env1:___pyAttrLoad___: #a] raise: AttributeError.
	inst := s2 @env1:___pyCallValue___: { } kw: nil.
	self should: [inst @env1:___pyAttrStore___: #a put: 5] raise: AttributeError.
	self should: [inst @env1:___pyAttrStore___: #c put: 1] raise: AttributeError.
	self assert: (inst @env1:___pyAttrLoad___: #b) equals: 2

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testRenamedDeclarationMustBeStringLiterals [
	"The declaration's whole job is to keep stored data reachable, so a shape
	Grail cannot read is a SyntaxError rather than a silent skip -- unlike
	__slots__, where an unreadable value costs an optimisation, not data."
	self should: [self loadRevision: 'class C:
    __renamed__ = ("x", "a")

    def __init__(self):
        self.a = 10
']
		raise: SyntaxError.
	self should: [self loadRevision: 'class C:
    __renamed__ = {"x": 3}

    def __init__(self):
        self.a = 10
']
		raise: SyntaxError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testRenameSeesAValueAssignedBeforeTheNameHadAPosition [
	"A name assigned while the class has no position for it is an attribute of
	that one object.  The next revision gives the class the position and the
	value stays where it was, so a rename onto the name must count it: it moved
	the old name's value over it and reported success, and the newer value
	could no longer be read (#1878).  A value of the OLD name kept that way
	moves with the rest."

	| mod c ann bo cy report |
	mod := self loadRevision: 'class C:
    def __init__(self, phone):
        self.phone = phone
'.
	c := mod @env1:C.
	ann := c @env1:___pyCallValue___: { 'a' } kw: nil.
	bo := c @env1:___pyCallValue___: { 'b' } kw: nil.
	ann @env1:___pyAttrStore___: #mobile put: 'newer'.
	self assert: (ann dynamicInstVarAt: #mobile) equals: 'newer'.
	mod := self loadRevision: 'class C:
    def __init__(self, mobile):
        self.mobile = mobile
'.
	self assert: (self layoutOf: c) equals: #(#phone #mobile).
	self should: [c @env1:___grailRenameSlotSessionOnly___: #phone _: #mobile] raise: ValueError.
	self assert: (ann @env1:___pyAttrLoad___: #mobile) equals: 'newer'.
	self assert: (ann @env1:___pyAttrLoad___: #phone) equals: 'a'.
	self assert: (bo @env1:___pyAttrLoad___: #phone) equals: 'b' description: 'nothing changed'.
	ann @env1:___pyAttrDelete___: #mobile.
	"One whose old name has no position of its own to hold it."
	cy := c @env1:___pyCallValue___: { 'x' } kw: nil.
	cy @env1:___pyAttrDelete___: #mobile.
	cy dynamicInstVarAt: #phone put: 'c'.
	report := c @env1:___grailRenameSlotSessionOnly___: #phone _: #mobile.
	self assert: (report at: 2) equals: 3.
	{ ann -> 'a'. bo -> 'b'. cy -> 'c' } do: [:each |
		self assert: (each key @env1:___pyAttrLoad___: #mobile) equals: each value.
		self should: [each key @env1:___pyAttrLoad___: #phone] raise: AttributeError]

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testSubclassAssigningNothingOwnsItsPairs [
	"A subclass whose body assigns nothing of its own still takes a copy of the
	parent's layout and compiles its own pair for every name in it, so its
	instances stay on the fast path past the parent pair's owner guard."
	| mod a b inst |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = 1

    def bump(self):
        self.x += 1
        return self.x

class B(A):
    def hello(self):
        return self.x
'.
	a := mod @env1:A.
	b := mod @env1:B.
	self assert: (self layoutOf: b) equals: #(#x).
	self assert: (b whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) == b.
	self assert: (b whichClassIncludesSelector: #'___pyattr_x___:' environmentId: 1) == b.
	self assert: (a whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) == a.
	inst := b @env1:___pyCallValue___: { } kw: nil.
	self assert: (inst @env1:hello) equals: 1.
	self assert: (inst @env1:bump) equals: 2.
	self assert: (inst at: 1) equals: 2 description: 'stored at the position, not per object'.
	self assert: (inst dynamicInstVarAt: #x) isNil

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testUnassignedSlotSurvives [
	"Revision 2 no longer assigns x.  Nothing is retired: x keeps its position,
	its pair and its index entry, the old instance still reads 10, vars() still
	lists it, and a foreign store writes the position -- the class merely
	stopped assigning it (docs/Schema_Evolution_Design.md).  A revision-2
	instance never has x set; revision 3 assigns it again and the layout is
	simply unchanged."
	| mod c inst mod2 c2 mod3 c3 vars |
	mod := self loadRevision: 'class C:
    def __init__(self):
        self.x = 10
        self.y = 20
'.
	c := mod @env1:C.
	inst := c @env1:___pyCallValue___: { } kw: nil.
	self assert: (self layoutOf: c) equals: #(#x #y).
	self assert: (c whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) == c.
	mod2 := self loadRevision: 'class C:
    def __init__(self):
        self.y = 20
        self.z = 30
'.
	c2 := mod2 @env1:C.
	self assert: c2 == c.
	self assert: (self layoutOf: c2) equals: #(#x #y #z).
	self assert: (inst @env1:___pySlotIndexFor___: #x) equals: -1.
	self assert: (inst @env1:___pySlotIndexFor___: #y) equals: -2.
	self assert: (inst @env1:___pyAttrLoad___: #x) equals: 10
		description: 'the value the body stopped assigning is still there'.
	self assert: (inst @env1:___pyAttrLoad___: #y) equals: 20.
	self should: [inst @env1:___pyAttrLoad___: #z] raise: AttributeError.
	self assert: (c2 whichClassIncludesSelector: #'___pyattr_x___' environmentId: 1) == c2
		description: 'the pair survives with the name'.
	vars := inst @env1:___pyAttrLoad___: #'__dict__'.
	self assert: (vars @env1:__contains__: 'x').
	self assert: (vars @env1:__contains__: 'y').
	"A foreign store writes the position; nothing goes per object."
	inst @env1:___pyAttrStore___: #x put: 99.
	self assert: (inst at: 1) equals: 99.
	self assert: (inst dynamicInstVarAt: #x) isNil.
	"A revision-2 instance never assigns x: unbound, at its position."
	inst := c2 @env1:___pyCallValue___: { } kw: nil.
	self assert: inst _basicSize equals: 3.
	self assert: (inst at: 1) isNil.
	self should: [inst @env1:___pyAttrLoad___: #x] raise: AttributeError.
	mod3 := self loadRevision: 'class C:
    def __init__(self):
        self.x = 11
        self.y = 20
'.
	c3 := mod3 @env1:C.
	self assert: c3 == c.
	self assert: (self layoutOf: c3) equals: #(#x #y #z).
	inst := c3 @env1:___pyCallValue___: { } kw: nil.
	self assert: (inst at: 1) equals: 11.
	self should: [inst @env1:___pyAttrLoad___: #z] raise: AttributeError

]

{ #category : 'Grail-Tests' }
IndexedSlotRebuildTestCase >> testUnseenSubclassDoesNotInheritTheParentsPosition [
	"A subclass the parent's rebuild cannot reach keeps its old layout, so the
	parent's NEW name may sit, in the parent, at a position the subclass gave
	to one of its own.  A (x) and B(A) (x y); A rebuilt as (x z): z is A's
	position 2 and B's y.  B here is defined in a FUNCTION BODY, so the module
	re-run drops its subclass registration and nothing rebuilds the instance's
	class -- the same position a __main__ class from an earlier session is in.
	A's methods run on the old B instance must not read or overwrite y: before
	the owner guard, ``getz()'' answered 'Y' and ``setz()'' replaced it."
	| mod bInst bClass mod2 |
	mod := self loadRevision: 'class A:
    def __init__(self):
        self.x = ''X''

def make():
    class B(A):
        def __init__(self):
            super().__init__()
            self.y = ''Y''
    return B

b = make()()
'.
	bInst := mod @env1:b.
	bClass := bInst class.
	self assert: (self layoutOf: bClass) equals: #(#x #y).
	mod2 := self loadRevision: 'class A:
    def __init__(self):
        self.x = ''X''
        self.z = ''Z''

    def getz(self):
        return self.z

    def setz(self, v):
        self.z = v

def make():
    class B(A):
        def __init__(self):
            super().__init__()
            self.y = ''Y''
    return B
'.
	self assert: (self layoutOf: (mod2 @env1:A)) equals: #(#x #z).
	self assert: (self layoutOf: bClass) equals: #(#x #y)
		description: 'the unseen subclass was not rebuilt -- the case under test'.
	self should: [bInst @env1:getz] raise: AttributeError.
	bInst @env1:setz: 'ZZ'.
	self assert: (bInst @env1:___pyAttrLoad___: #y) equals: 'Y' description: 'y was not overwritten'.
	self assert: (bInst @env1:getz) equals: 'ZZ'.
	self assert: (bInst @env1:___pyAttrLoad___: #x) equals: 'X'

]
