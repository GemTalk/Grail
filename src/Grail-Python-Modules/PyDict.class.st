"The Python ``dict' type: a KeyValueDictionary that preserves insertion
order (CPython 3.7+). ``order' is an OrderedCollection of keys in
insertion order, maintained by the mutator overrides and walked by the
iteration overrides. ``rehashing' guards the table-rebuild reentry. See
docs/Ordered_Dict.md.

``order' is CPython's entries array: a deleted key leaves a nil where it
was (no Python key is ever nil), every walker skips them, and an insert
compacts the list once they outnumber the live keys, as CPython's resize
does.  clear() empties it, as CPython starts a new keys table.  Both happen
in place: a walk in progress must never hold a list the dict has dropped.  The
positions are what reversed() iterates by (dict_reversekeyiterator), which
is how a mutation under a live reverse iterator has CPython's outcome."
Class {
	#name : 'PyDict',
	#superclass : 'KeyValueDictionary',
	#instVars : [
		'order',
		'rehashing',
		'version'
	],
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Attribute Access' }
PyDict class >> ___grailInstancesHaveNoDict___ [
	"See Object class >> ___grailInstancesHaveNoDict___."

	^ self == PyDict

]

{ #category : 'Grail-Private' }
PyDict class >> ___kwDefaultsCell___: names values: values [
	"The cell of a function's keyword-only defaults: a one-slot Array holding
	the dict __kwdefaults__ answers (FunctionDefAst >> emitKwDefaultsCellOn:)."

	| dict |
	dict := self new.
	1 to: names size do: [:i | dict at: (names at: i) put: (values at: i)].
	^ { dict }

]

{ #category : 'Grail-Private' }
PyDict class >> new [
	"An empty dict of the kernel's default size, which is 5.  The kernel searches
	its table of primes for the size each time, which was most of what ``{}'' and the
	keywords of a call cost.  A subclass goes the kernel's way, by its new:."

	^ self == PyDict
		ifTrue: [(self _basicNew: 10) _initializeWithoutClear: 5]
		ifFalse: [super new]

]

{ #category : 'Grail-Mutation' }
PyDict >> ___appendToOrder___: aKey [
	"Add a new key's entry.  First drop the deleted entries when they
	outnumber the live ones: CPython reclaims them when an insert finds its
	entries array full, which happens at about this ratio.  The positions a
	live reverse iterator holds then point into the new list, as they do into
	CPython's resized table."

	| o live |
	"Through ___order___, which a subclass may refresh first (PyFrameLocals),
	then stored: the first insert is what makes the list (see ___order___)."
	o := self ___order___.
	order == nil ifTrue: [order := o].
	(o size >= 16 and: [o size - self size > self size]) ifTrue: [
		"In place, never a new list: a walk in progress (keysDo: from a
		set operation whose key's __eq__ mutates this dict) holds the old
		one and would go on reading keys the dict no longer has."
		live := o reject: [:k | k == nil].
		[o isEmpty] whileFalse: [o removeLast].
		o addAll: live].
	o addLast: aKey

]

{ #category : 'Grail-Order' }
PyDict >> ___bumpVersion___ [
	version := self ___version___ + 1

]

{ #category : 'Grail-Mutation' }
PyDict >> ___clear___ [
	"Remove every key and empty the entry list, as CPython's clear() starts a
	new keys table: a reverse iterator made before it finds its position past
	the end and stops (test_reversed_dict_after_clear_and_restore)."

	| o |
	self keys do: [:k | super removeKey: k ifAbsent: []].
	"Emptied in place, for the reason ___appendToOrder___: gives: a walk in
	progress ends instead of reading keys that are gone.  test_set's
	TestMethodsMutating_Set_Dict clears a dict from inside a key's __eq__."
	o := self ___order___.
	[o isEmpty] whileFalse: [o removeLast].
	self ___bumpVersion___

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictAdopt___ [
	"Take over the order of an OrderedDict committed by a Grail whose class
	kept it beside the dict, and drop what it kept it in: a linked list whose
	root is __root, or before that a list of keys, ``_order''.  Only
	move_to_end made either differ from the dict's own order.  ``_order'' is
	read for an exact OrderedDict alone: a subclass may have an attribute of
	that name."

	| keys root link |
	root := self dynamicInstVarAt: #'_OrderedDict__root'.
	root == nil
		ifTrue: [
			keys := self dynamicInstVarAt: #'_order'.
			((keys isKindOf: OrderedCollection) and: [self class superclass == PyDict
				and: [self class name = #'OrderedDict']]) ifFalse: [^ self].
			keys := keys copy.
			self removeDynamicInstVar: #'_order']
		ifFalse: [
			keys := OrderedCollection new.
			link := root @env1:___pyAttrLoad___: #'next'.
			[link == root] whileFalse: [
				keys add: (link @env1:___pyAttrLoad___: #'key').
				link := link @env1:___pyAttrLoad___: #'next']].
	self ___odictOrderBy___: keys.
	#(#'_OrderedDict__root' #'_OrderedDict__hardroot' #'_OrderedDict__map') do: [:name |
		(self dynamicInstVarAt: name) == nil ifFalse: [self removeDynamicInstVar: name]]

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictFirstKey___ [
	"The oldest key, of an OrderedDict that is not empty.  A run of deleted
	entries before it is dropped once it is 32 long, or popping every key oldest
	first would walk all of the run each time."

	| o index |
	o := self ___order___.
	index := 1.
	[(o at: index) == nil] whileTrue: [index := index + 1].
	index > 32 ifTrue: [
		o removeFrom: 1 to: index - 1.
		index := 1].
	^ o at: index

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictMove___: aKey last: aBoolean [
	"Move aKey's entry to the end, or to the front; answer whether there is
	one.  An entry that is there already stays, and no iterator minds."

	| stored o index edge |
	self ___odictAdopt___.
	(stored := self ___storedKey___: aKey) == nil ifTrue: [^ false].
	o := self ___order___.
	index := o indexOfIdentical: stored.
	index = 0 ifTrue: [
		"The list holds an equal key: see ___removeStored___:."
		index := o findFirst: [:each | each ~~ nil and: [self compareKey: stored with: each]]].
	edge := aBoolean
		ifTrue: [o findLast: [:each | each ~~ nil]]
		ifFalse: [o findFirst: [:each | each ~~ nil]].
	index = edge ifTrue: [^ true].
	o at: index put: nil.
	aBoolean
		ifTrue: [self ___appendToOrder___: stored]
		ifFalse: [
			"The deleted entry next to the front one, if there is one."
			edge > 1 ifTrue: [o at: edge - 1 put: stored] ifFalse: [o addFirst: stored]].
	self ___bumpVersion___.
	^ true

]

{ #category : 'Grail-OrderedDict' }
PyDict >> ___odictOrderBy___: keys [
	"Put the entries in the order of keys, those it does not name after them."

	| wanted seen |
	wanted := OrderedCollection new.
	seen := IdentitySet new.
	(keys collect: [:each | self ___storedKey___: each]) , self ___order___ do: [:each |
		(each == nil or: [seen includes: each]) ifFalse: [
			seen add: each.
			wanted add: each]].
	self ___setOrder___: wanted

]

{ #category : 'Grail-Order' }
PyDict >> ___order___ [
	"The insertion-order key list.  One never made -- every allocation path
	(new / basicNew / a committed instance whose slot was nil) starts that
	way -- belongs to an empty dict, and READING it answers a new empty list
	without storing it: copying or iterating a committed empty dict used to
	make the list and so write the dict, and two sessions that each copied
	one (logging's loggerDict, read through a session-local attribute, D15)
	could conflict on a commit neither meant.  Only an insert stores it
	(___appendToOrder___:); clear, pop and remove find nothing to do in an
	empty one."

	order isNil ifTrue: [^ OrderedCollection new].
	^ order

]

{ #category : 'Grail-Mutation' }
PyDict >> ___popFirstKey___ [
	"Remove the first entry and answer its key, or nil when there is none: a
	set's pop().  Deleted entries stay in the order list as nil, so once they
	outnumber the live ones they are dropped, as ___appendToOrder___: does.
	Without that, emptying a set from the front walks past all of them for
	each element."

	| o i k |
	o := self ___order___.
	i := 1.
	[i <= o size and: [(o at: i) == nil]] whileTrue: [i := i + 1].
	i > o size ifTrue: [^ nil].
	k := o at: i.
	(i > 16 and: [i > self size]) ifTrue: [o removeFrom: 1 to: i - 1].
	self ___removeStored___: k.
	^ k

]

{ #category : 'Grail-Mutation' }
PyDict >> ___popLast___ [
	"Remove the last entry and answer it as an Association, or nil when the
	dict is empty.  CPython's popitem: the entries list is cut back to the
	popped one, deleted entries before it included, so the next insert takes
	its place."

	| o i k v |
	o := self ___order___.
	i := o size.
	[i > 0 and: [(o at: i) == nil]] whileTrue: [i := i - 1].
	i = 0 ifTrue: [^ nil].
	k := o at: i.
	v := self at: k.
	super removeKey: k.
	[o size >= i] whileTrue: [o removeLast].
	self ___bumpVersion___.
	^ k -> v

]

{ #category : 'Grail-Hashing' }
PyDict >> ___pythonHashOf___: aKey [
	"The key's FULL Python hash, before any reduction to a bucket index.

	hashFunction: reduces this modulo tableSize; compareKey:with: needs the
	unreduced value, because two keys sharing a bucket have equal hashes only
	modulo the table -- and CPython compares the full hashes before it is willing
	to call __eq__ at all.

	A CLASS hashes by IDENTITY.  CPython hashes a class with type.__hash__, never
	with the class's own ``__hash__'' -- that one describes its INSTANCES, and for
	a mapping type it is the None that makes them unhashable (collections.UserDict
	sets exactly that).  Reading it off the class produced nil, and the modulo in
	hashFunction: then failed with ``nil doesNotUnderstand: #\\''.  Classes ARE
	ordinary dict keys and set elements: copy.py keys its atomic-type tables as
	sets of classes.

	An unhashable key's __hash__ raises TypeError; re-raise it as CPython's rich
	``cannot use 'X' as a dict key (unhashable type: 'X')'' -- the same message
	__setitem__'s explicit ___requireHashableAsDictKey___ gate produces -- so the
	READ paths (key in d, d[key], .get/.pop/.setdefault), which reach __hash__
	through the bucketing function before any explicit gate, report it too rather
	than the bare ``unhashable type: 'X'''.  A non-TypeError from __hash__ (e.g. a
	KeyError) propagates unchanged (test_dict test_unhashable_key).

	An exact str is hashed directly, as hashFunction: explains."

	(aKey class == Unicode7 or: [aKey class == String
		or: [aKey class == Unicode16 or: [aKey class == Unicode32]]])
			ifTrue: [^ aKey hash].
	(aKey isKindOf: Behavior) ifTrue: [^ aKey identityHash].
	^ [aKey @env1:__hash__] on: TypeError do: [:ex |
		aKey @env1:___raiseUnhashableUse___: ex context: 'a dict key']

]

{ #category : 'Grail-Mutation' }
PyDict >> ___readsItsOwnTable___ [
	"Whether this dict's own table and order list are all there is to it.  A
	view of something else (PyExecGlobals, PyFrameLocals) answers false, and is
	read and changed through at:, includesKey: and removeKey: only."

	^ true

]

{ #category : 'Grail-Mutation' }
PyDict >> ___removeKeyFromOrder___: aKey [
	"Drop from the order list the key the TABLE matches, not the one the caller
	spelled.

	``remove:ifAbsent:'' compares with the Smalltalk ``='', which for a
	PythonInstance is identity; the table compares with ``compareKey:with:'',
	which is Python equality.  So a key whose class defines __eq__/__hash__ is
	removed from the table by an equal-but-not-identical probe -- ``del
	d[K(1)]'' -- while the order list keeps the key that was stored.  What the
	next walk of that list does with a key the dictionary no longer holds is
	either an uncatchable LookupError out of ``self at: k'' (values(), items())
	or, once the two sizes are compared, ``dictionary changed size during
	iteration'' about a change nobody made (keys()).

	Measured on CPython's own ipaddress, whose _collapse_addresses_internal keys
	a dict by IPv4Network and deletes through a supernet() it builds fresh each
	time, so every delete there took the broken path.

	The Smalltalk comparison goes first because it is what every str/int key
	needs and it sends no __eq__; the table's own comparison is the fallback,
	so the scan is paid only where the cheap answer was WRONG.  That fallback
	also settles the String-probe/Symbol-stored mismatch, which ``='' misses
	for the same reason and which dict>>___removeStoredKey___ has its own
	resolution ladder for.

	A ``='' hit that is not the probe itself is CONFIRMED by the table's
	comparison before it is taken, because ``='' can also be wrong the other
	way: in Unicode comparison mode two strings compare by ICU collation, so
	``'\xa8́' = '΅''' (canonically equivalent, unequal in Python).
	With both stored, deleting the second nilled the FIRST one's entry, and
	the dict went on listing the deleted key and lost the live one -- a pop()
	then died on an uncatchable LookupError.  That is what made
	test_unicode_file_functions' ``others -= files'' keep a name it had just
	removed."

	| index |

	index := self ___order___ indexOf: aKey.
	(index = 0 or: [(self ___order___ at: index) == aKey
			or: [self compareKey: aKey with: (self ___order___ at: index)]])
		ifFalse: [index := 0].
	index = 0 ifTrue: [
		index := self ___order___ findFirst: [:each |
			each ~~ nil and: [self compareKey: aKey with: each]]].
	"A deleted entry stays, as nil: see the class comment."
	index = 0 ifFalse: [self ___order___ at: index put: nil]

]

{ #category : 'Grail-Mutation' }
PyDict >> ___removeStored___: aStoredKey [
	"Remove the entry whose key is the very object aStoredKey, which
	___storedKey___: answered, and answer its value.  The table finds it by
	identity, so no key's __eq__ runs: a deletion compares its key once, in
	___storedKey___:, as CPython's does.  The order list normally holds the
	same object.  Where it holds an equal one instead,
	___removeKeyFromOrder___: finds it by comparing.

	The newest 16 entries are looked at first, as a key is often deleted soon
	after it was added.  The place stays, holding nil: a reversed iterator of
	the dict counts on positions, and finds the change by them."

	| o index last value |
	o := self ___order___.
	index := o size.
	last := index - 16 max: 0.
	[index > last and: [(o at: index) ~~ aStoredKey]] whileTrue: [index := index - 1].
	index = last ifTrue: [index := o indexOfIdentical: aStoredKey].
	index = 0
		ifTrue: [self ___removeKeyFromOrder___: aStoredKey]
		ifFalse: [o at: index put: nil].
	value := super removeKey: aStoredKey otherwise: nil.
	self ___bumpVersion___.
	^ value

]

{ #category : 'Grail-Order' }
PyDict >> ___setOrder___: anOrderedCollection [
	order := anOrderedCollection

]

{ #category : 'Grail-Mutation' }
PyDict >> ___storedKey___: aKey [
	"The key the table holds that aKey equals, or nil.  The kernel's own lookup
	(KeyValueDictionary >> at:otherwise:), answering the key and not its value."

	| slot stored bucket index |
	slot := self hashFunction: aKey.
	(stored := self keyAt: slot) == nil ifTrue: [
		(bucket := self valueAt: slot) == nil ifTrue: [^ nil].
		(index := bucket searchForKey: aKey) == nil ifTrue: [^ nil].
		^ bucket keyAt: index].
	^ (self compareKey: aKey with: stored) ifTrue: [stored] ifFalse: [nil]

]

{ #category : 'Grail-Order' }
PyDict >> ___storeWithRoom___: aSymbol put: aValue [
	"As object >> ___storeWithRoom___:put:, by a larger table: the slots of a
	dict are its hash table, so their number is not ours to change."

	self rebuildTable: 1021.
	self dynamicInstVarAt: aSymbol put: aValue

]

{ #category : 'Grail-Iteration' }
PyDict >> ___tableKeysAndValuesDo___: aBlock [
	"Evaluate aBlock with each key and value in the table's order, which hashes
	no key.  keysAndValuesDo: walks the insertion order and looks each key up."

	super keysAndValuesDo: aBlock

]

{ #category : 'Grail-Private' }
PyDict >> ___valueOfStored___: aStoredKey otherwise: aDefault [
	"The value of the entry whose key is the very object aStoredKey, which a walk
	of the order list handed over, or aDefault when the dict no longer has it.
	Found by identity, so no key's __eq__ runs: CPython's walks read the entry and
	compare nothing.  at: compared it with the keys of its collision bucket, and
	an __eq__ that removes keys made the walk fail on a missing key (#2834).  The
	order list may hold an equal key instead of the table's own; only then is it
	looked up by comparing."

	| slot bucket |
	slot := self hashFunction: aStoredKey.
	(self keyAt: slot) == aStoredKey ifTrue: [^ self valueAt: slot].
	((self keyAt: slot) == nil and: [(bucket := self valueAt: slot) ~~ nil]) ifTrue: [
		1 to: bucket tableSize do: [:i |
			(bucket keyAt: i) == aStoredKey ifTrue: [^ bucket valueAt: i]]].
	^ self at: aStoredKey otherwise: aDefault

]

{ #category : 'Grail-Order' }
PyDict >> ___version___ [
	"A monotonic counter bumped by every STRUCTURAL mutation (a key added or
	removed -- NOT a value update of an existing key).  An iterator snapshots
	it at creation and re-checks on each step; a mismatch means the dict was
	structurally changed during iteration (CPython's ``dictionary changed size
	during iteration'' RuntimeError).  A plain size compare misses ``del d[k];
	d[k]=v'' (net size unchanged) -- test_mutating_iteration_delete.  0 while
	the slot is nil (every new or never-mutated committed instance), READ
	without storing: every iterator snapshots it, and iterating a committed
	dict used to write it (see ___order___).  ___bumpVersion___ stores it."

	version == nil ifTrue: [^ 0].
	^ version

]

{ #category : 'Grail-Mutation' }
PyDict >> add: anAssociation [
	| isNew |
	rehashing == true ifTrue: [^ super add: anAssociation].
	isNew := (self includesKey: anAssociation key) not.
	super add: anAssociation.
	isNew ifTrue: [self ___appendToOrder___: anAssociation key. self ___bumpVersion___].
	^ anAssociation

]

{ #category : 'Grail-Iteration' }
PyDict >> associationAt: aKey [
	"KeyValueDictionary has no Association-based storage, so associationAt:
	is undefined here -- build one on demand from the current value.  Previously a bare printString
	of a PyDict raised ``does not understand associationAt:''.  Raises if the
	key is absent, matching the kernel associationAt: contract."
	^ aKey -> (self at: aKey)

]

{ #category : 'Grail-Iteration' }
PyDict >> associationsDo: aBlock [
	| keys i |
	rehashing == true ifTrue: [^ super associationsDo: aBlock].
	"See keysAndValuesDo:."
	keys := self ___order___.
	i := 1.
	[i <= keys size] whileTrue: [
		| k v |
		k := keys at: i.
		k == nil ifFalse: [
			"The order list stands for a missing value: no dict holds it."
			v := self ___valueOfStored___: k otherwise: keys.
			v == keys ifFalse: [aBlock value: k -> v]].
		i := i + 1]

]

{ #category : 'Grail-Mutation' }
PyDict >> at: aKey put: aValue [
	"Append the key to the order list on FIRST insertion; an update leaves
	its position unchanged (CPython semantics).  During a rebuild, re-inserted
	entries are already in `order` -- skip the bookkeeping.

	The kernel's at:put:, except that an update keeps the key the table has.  The
	kernel's stored the new one in the table slot, so the table and the order list
	held two objects, and every walk and removal had to compare them, where
	CPython finds an entry it has and runs no __eq__ (#3123).  The key is hashed
	once and looked up once, as insertdict does."

	| slot stored bucket status |
	(rehashing == true or: [aKey == nil]) ifTrue: [^ super at: aKey put: aValue].
	slot := self hashFunction: aKey.
	stored := self keyAt: slot.
	stored == nil
		ifTrue: [
			bucket := self valueAt: slot.
			bucket == nil
				ifTrue: [
					self atHash: slot putKey: aKey value: aValue.
					status := 1]
				ifFalse: [
					"0 for an update, else the bucket's new size."
					status := bucket at: aKey put: aValue keyValDict_coll: self]]
		ifFalse: [
			(stored == aKey or: [
				(self compareKey: aKey with: stored) and: [(self keyAt: slot) == stored]])
					ifTrue: [^ self atHash: slot putValue: aValue].
			"The comparison may have run Python code that moved the stored key."
			(self keyAt: slot) == stored ifFalse: [^ self at: aKey put: aValue].
			bucket := self collisionBucketClass new.
			bucket objectSecurityPolicy: self objectSecurityPolicy.
			bucket keyValueDictionary: self.
			bucket at: stored put: (self valueAt: slot) keyValDict_coll: self.
			self atHash: slot putKey: nil value: bucket.
			status := bucket at: aKey put: aValue keyValDict_coll: self].
	status == 0 ifTrue: [^ aValue].
	numElements := numElements + 1.
	status == 1 ifFalse: [
		numCollisions := numCollisions + 1.
		numCollisions > collisionLimit ifTrue: [self rebuildTable: self _nextTableSize]].
	self ___appendToOrder___: aKey.
	self ___bumpVersion___.
	^ aValue

]

{ #category : 'Grail-Hashing' }
PyDict >> collisionBucketClass [
	"Collision buckets must compare keys the same way this dict does (Python
	__eq__ for PythonInstance keys), so use a bucket that defers to our
	compareKey:with: rather than the kernel's Smalltalk-``='' bucket."

	^ PyDictCollisionBucket

]

{ #category : 'Grail-Hashing' }
PyDict >> compareKey: aKey with: hashKey [
	"Match keys by Python equality (identity first, then __eq__, a raising __eq__
	propagates).  ``aKey'' is the probe key, ``hashKey'' the stored key."

	aKey == hashKey ifTrue: [^ true].
	"TWO EXACT STRS: str.__eq__ is code-point equality and runs no user code,
	so the kernel's code-point primitive answers it here.  The rich-comparison
	dispatch at the end of this method cost about 0.35 us on every str-keyed
	dict hit, and about 40% of an import of a module already in sys.modules,
	which probes sys.modules more than once (#3378).  The kernel string classes
	only, as CharacterCollection >> ___isExactPyStr___ names them: a str
	subclass may override __eq__, and a PyStrSurrogate goes the long way as
	before.  Class tests and no temp, for the frame-size reason below."
	((aKey class == Unicode7 or: [aKey class == String or: [aKey class == Symbol
		or: [aKey class == Unicode16 or: [aKey class == Unicode32]]]])
	and: [hashKey class == Unicode7 or: [hashKey class == String
		or: [hashKey class == Symbol or: [hashKey class == Unicode16
		or: [hashKey class == Unicode32]]]]])
			ifTrue: [^ (aKey codePointCompareTo: hashKey) == 0].
	"THE FULL HASHES MUST MATCH BEFORE __eq__ IS CONSULTED AT ALL.  Sharing a
	bucket means the hashes agree modulo tableSize, which is a far weaker thing,
	and CPython compares the stored me_hash before it will call __eq__.  Without
	this, a key whose __eq__ answers something truthy for an unrelated object --
	annotationlib's _Stringifier returns a new expression object, which is truthy
	-- swallows whatever it happens to collide with, and since the collision
	depends on object ids the loss appears in roughly one run in seven.  That is
	issue #1171: ``{str: 1, x: 2}'' lost a key 400 times in 2000, and
	typing.Union[str, undefined] shrank to str, which is what
	test_annotationlib's test_partially_nonexistent_union reports.

	Recomputed rather than stored: CPython keeps me_hash per entry, which this
	table has nowhere to put.

	IT GUARDS ONLY KEYS OF A PYTHON CLASS, a subclass of str or int among them.
	Answering truthy for an unrelated object takes a user-written __eq__, so a
	built-in/built-in pair cannot exhibit the bug and the path below is left
	exactly as it was.

	Frames here are not free, and hashFunction: says why: an extra send per probe
	was enough to turn test.test_copy's test_deepcopy_reflexive_dict into
	``RecursionError: maximum recursion depth exceeded''.  That one was the
	bucketing path, not this one -- measured, by inlining hashFunction: alone and
	watching the module go back to OK 3/3 under the suite's
	GEM_MAX_SMALLTALK_STACK_DEPTH -- but the same caution applies to anything
	added on this side."
	"THE STORED KEY'S __eq__ IS ASKED FIRST, as CPython's lookup asks it
	(PyObject_RichCompare(startkey, key)); the probe's own is the reflected one
	(#2833).  A raising __eq__ propagates (test_bad_key)."
	(aKey class == SmallInteger and: [hashKey class == SmallInteger]) ifTrue: [^ false].
	((aKey isKindOf: PythonInstance) or: [(hashKey isKindOf: PythonInstance)
		or: [aKey class @env1:___grailIsPythonClass___ or: [hashKey class @env1:___grailIsPythonClass___]]])
			ifTrue: [
		(self ___pythonHashOf___: aKey) = (self ___pythonHashOf___: hashKey)
			ifFalse: [^ false]].
	"Python equality, not the kernel Smalltalk ``='', whose Boolean/Number
	comparison is asymmetric -- ``true = 1'' vs ``1 = true'' -- so 1 / 1.0 / True
	compare equal in whichever probe/stored order they meet."
	^ hashKey @env1:___pyRichEqBool___: aKey

]

{ #category : 'Grail-Copying' }
PyDict >> copy [
	"super copy shallow-copies named instVars, sharing the order list;
	give the copy its own."

	| c |
	c := super copy.
	c ___setOrder___: (self ___order___ reject: [:k | k == nil]).
	^ c

]

{ #category : 'Grail-Iteration' }
PyDict >> do: aBlock [
	"KeyValueDictionary>>do: iterates VALUES."
	rehashing == true ifTrue: [^ super do: aBlock].
	self valuesDo: aBlock

]

{ #category : 'Grail-Hashing' }
PyDict >> hashFunction: aKey [
	"Bucket EVERY key by its Python __hash__ so numeric keys collapse across
	types (1/1.0/True share a bucket) and a custom __hash__ drives lookup.  For
	str/int/tuple/plain-object keys this equals the kernel hash (no rebucketing);
	bool / non-integer float / int(-1) move to their Python-hash bucket.

	___pythonHashOf___ is the same computation, for the callers that need the
	UNREDUCED value.  It is duplicated here rather than sent to, deliberately:
	this runs on every probe of every dict, and one extra frame per probe is
	enough to change where a recursion limit bites -- it turned
	test.test_copy's test_deepcopy_reflexive_dict, whose whole subject is
	recursion depth, into ``RecursionError: maximum recursion depth exceeded''.
	Keep the two in step."

	| h |
	"AN EXACT STR: str.__hash__ is CharacterCollection >> __hash__, the kernel
	hash, and cannot raise, so it needs neither the dispatch nor the handler
	below (#3378).  The four kernel classes a str literal can be, as in
	compareKey:with:; a Symbol's __hash__ is a copy's hash, and a str
	subclass may define its own, so both go the long way."
	(aKey class == Unicode7 or: [aKey class == String
		or: [aKey class == Unicode16 or: [aKey class == Unicode32]]])
			ifTrue: [^ (aKey hash \\ tableSize) + 1].
	(aKey isKindOf: Behavior)
		ifTrue: [^ (aKey identityHash \\ tableSize) + 1].
	h := [aKey @env1:__hash__] on: TypeError do: [:ex |
		aKey @env1:___raiseUnhashableUse___: ex context: 'a dict key'].
	^ (h \\ tableSize) + 1

]

{ #category : 'Grail-Iteration' }
PyDict >> keysAndValuesDo: aBlock [
	"The order list's size is read at each step, as CPython's walks index the
	live entries: the block may run Python code that empties this dict --
	a value's __repr__ that clears it -- and the walk then ends.  The
	kernel's do: reads the size once, and went on past the end: an OffsetError
	no Python code can catch, which ended the process (#2834)."

	| keys i |
	rehashing == true ifTrue: [^ super keysAndValuesDo: aBlock].
	keys := self ___order___.
	i := 1.
	[i <= keys size] whileTrue: [
		| k v |
		k := keys at: i.
		k == nil ifFalse: [
			"The order list stands for a missing value: no dict holds it."
			v := self ___valueOfStored___: k otherwise: keys.
			v == keys ifFalse: [aBlock value: k value: v]].
		i := i + 1]

]

{ #category : 'Grail-Iteration' }
PyDict >> keysDo: aBlock [
	| keys i |
	rehashing == true ifTrue: [^ super keysDo: aBlock].
	"See keysAndValuesDo:."
	keys := self ___order___.
	i := 1.
	[i <= keys size] whileTrue: [
		| k |
		k := keys at: i.
		k == nil ifFalse: [aBlock value: k].
		i := i + 1]

]

{ #category : 'Grail-Order' }
PyDict >> rebuildTable: newSize [
	"Every grow/shrink funnels through here.  While the table is being
	rebuilt it is inconsistent (entries are mid-move), so the iteration
	overrides must fall back to super's table-order walk and the mutator
	overrides must not touch `order`.  A flag scoped to this call does both;
	`ensure:` restores it even on error."

	| bodySize tableOfSize |
	"The kernel picks the largest table that still fits in one page, which
	leaves no room for the attributes of an instance of a dict subclass, and
	the VM refuses that size with error 2484 (#4084).  1021 is the next prime
	over a page."
	tableOfSize := newSize.
	bodySize := newSize * 2 + self class instSize.
	(bodySize > 1500 and: [newSize < 1021
		and: [bodySize + (2 * self dynamicInstanceVariables size) + 8 > 2034]])
			ifTrue: [tableOfSize := 1021].
	rehashing := true.
	^ [super rebuildTable: tableOfSize] ensure: [rehashing := false]

]

{ #category : 'Grail-Mutation' }
PyDict >> removeAllKeys: aCollection [
	aCollection do: [:k | self ___removeKeyFromOrder___: k].
	self ___bumpVersion___.
	^ super removeAllKeys: aCollection

]

{ #category : 'Grail-Mutation' }
PyDict >> removeKey: aKey [
	| stored |
	stored := self ___storedKey___: aKey.
	stored == nil ifTrue: [^ super removeKey: aKey].
	^ self ___removeStored___: stored

]

{ #category : 'Grail-Mutation' }
PyDict >> removeKey: aKey ifAbsent: aBlock [
	| stored |
	stored := self ___storedKey___: aKey.
	stored == nil ifTrue: [^ aBlock value].
	^ self ___removeStored___: stored

]

{ #category : 'Grail-Mutation' }
PyDict >> removeKey: aKey otherwise: aValue [
	"The kernel's third removal spelling, overridden for the same reason as the
	two above: ``___order___'' is what iteration walks, and a key removed from
	the dictionary alone leaves the order list one entry LONGER than the
	dictionary.  The next walk then compares the two and reports ``dictionary
	changed size during iteration'' about a change nobody made -- and it says
	so however long afterwards the walk happens, so the report names the
	innocent caller.

	Measured: eval() of a top-level-await code object removes the wrapper name
	it exec'd into the caller's globals, this way, and the globals dict became
	un-iterable from that point on."

	| stored |
	stored := self ___storedKey___: aKey.
	stored == nil ifTrue: [^ aValue].
	^ self ___removeStored___: stored

]

{ #category : 'Grail-Iteration' }
PyDict >> valuesDo: aBlock [
	| keys i |
	rehashing == true ifTrue: [^ super valuesDo: aBlock].
	"See keysAndValuesDo:."
	keys := self ___order___.
	i := 1.
	[i <= keys size] whileTrue: [
		| k v |
		k := keys at: i.
		k == nil ifFalse: [
			v := self ___valueOfStored___: k otherwise: keys.
			v == keys ifFalse: [aBlock value: v]].
		i := i + 1]

]
