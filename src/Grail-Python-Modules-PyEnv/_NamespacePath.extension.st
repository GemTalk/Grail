Extension { #name : '_NamespacePath' }

{ #category : 'Grail-Namespace Path' }
_NamespacePath class >> ___invalidate___ [
	"What CPython's PathFinder.invalidate_caches does to every _NamespacePath:
	advance the epoch, so each recomputes its portions when next read.
	importlib.invalidate_caches() and machinery.PathFinder.invalidate_caches()
	call it, from Python and from Smalltalk."

	SessionTemps @env0:current
		@env0:at: #'GrailNamespacePathEpoch'
		put: self @env0:___epoch___ @env0:+ 1.
	^ None

]

{ #category : 'Grail-Namespace Path' }
_NamespacePath >> ___parentPath___ [
	"CPython's _get_parent_path, as an Array of strings: sys.path for a
	top-level package, the parent package's __path__ for a nested one, which
	recomputes first when it is a namespace path too.  Read as the import
	system reads them, so a rebound sys.path counts (importlib class >>
	___sysPathEntries___), and a parent that is not loaded reads as empty."

	| name |
	name := self @env0:dynamicInstVarAt: #'_name'.
	(name @env0:includes: $.) ifFalse: [^ importlib ___sysPathEntries___].
	^ importlib ___stringListFrom___: (importlib ___parentSearchPathFor___: name)

]

{ #category : 'Grail-Namespace Path' }
_NamespacePath >> ___portions___ [
	"The portions an import of the name would find now: its directories on
	the search path, then what the path hooks make of the other entries (a
	zip archive's portions), as importlib class >>
	___loadNamespacePackageIfAny___: finds them.  Empty when there are none,
	or when a module of the name is found instead: CPython's _recalculate
	keeps its path in both cases."

	| name dirs |
	name := self @env0:dynamicInstVarAt: #'_name'.
	dirs := importlib ___namespacePortionsFor___: name.
	^ importlib ___findViaPathHooks___: name directoryPortions: dirs
		ifModule: [:spec | #()]
		ifPortions: [:found | found]

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> __contains__: item [

	^ self _recalculate __contains__: item

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> __getitem__: index [

	^ self _recalculate __getitem__: index

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> __iter__ [

	^ self _recalculate __iter__

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> __len__ [

	^ self _recalculate __len__

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> __repr__ [
	"CPython's: the stored list, not recomputed."

	^ '_NamespacePath(' @env0:,
		((builtins @env0:___instance___) @env1:repr: (self @env0:dynamicInstVarAt: #'_path')) @env0:asString
		@env0:, ')'

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> __setitem__: index _: value [
	"Into the stored list, as CPython's does, without recomputing."

	(self @env0:dynamicInstVarAt: #'_path') __setitem__: index _: value.
	^ None

]

{ #category : 'Grail-Namespace Path' }
_NamespacePath >> _recalculate [
	"CPython's: find the portions again when the parent path differs from
	the one they were last found on, or importlib.invalidate_caches() has run
	since, and answer the stored list.  Finding none keeps the list."

	| parentPath epoch portions |
	parentPath := self ___parentPath___.
	epoch := self @env0:class @env0:___epoch___.
	(parentPath @env0:= (self @env0:dynamicInstVarAt: #'_last_parent_path')
		and: [epoch @env0:= (self @env0:dynamicInstVarAt: #'_last_epoch')])
			ifFalse: [
				portions := self ___portions___.
				portions @env0:isEmpty ifFalse: [
					self @env0:dynamicInstVarAt: #'_path' put: (list @env0:withAll: portions)].
				self @env0:dynamicInstVarAt: #'_last_parent_path' put: parentPath.
				self @env0:dynamicInstVarAt: #'_last_epoch' put: epoch].
	^ self @env0:dynamicInstVarAt: #'_path'

]

{ #category : 'Grail-Python Protocol' }
_NamespacePath >> append: item [
	"Onto the stored list, as CPython's does, without recomputing."

	(self @env0:dynamicInstVarAt: #'_path') append: item.
	^ None

]
