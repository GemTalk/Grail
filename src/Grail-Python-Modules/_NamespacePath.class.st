"A namespace package's ``__path__'': CPython's ``_NamespacePath'', which
follows the path it was found on (#2992).

A namespace package's portions are the directories of its name found on its
PARENT PATH -- ``sys.path'' for a top-level package, the parent package's
``__path__'' for a nested one.  CPython's ``__path__'' recomputes them
whenever it is read and that parent path has changed since the last read, or
``importlib.invalidate_caches()'' has run since: a directory appended to
``sys.path'' that holds a portion joins the package, one taken off leaves it,
and a nested package follows its parent's ``__path__'' as that grows.  Grail's
was a list fixed at the first import, so anything that walks ``__path__'' --
``pkgutil.iter_modules'', a submodule search through it -- missed a portion
added later.

The surface is CPython's: iteration, ``len'', ``in'' and indexing recompute
first; ``append'', item assignment and ``repr'' act on the stored list
without recomputing.  It is not a list, as CPython's is not, so
``pkgutil.extend_path'' leaves it alone.  Fields are dynamic instVars named as
CPython's attributes (``_name'', ``_path'', ``_last_parent_path'',
``_last_epoch''), read from Python through the dynamic-instVar probe, as
ModuleSpec's are.

The portions are found as the import found them (importlib class >>
___namespacePortionsFor___: and ___findViaPathHooks___:directoryPortions:...),
so a recomputed ``__path__'' is the one a fresh import would build.  When
none are left, or a module of the name is found instead, the stored list is
kept, as CPython keeps it.

The epoch ``importlib.invalidate_caches()'' advances is SESSION state
(SessionTemps), as CPython's is per process, so one session's call does not
make every other session recompute.

In Smalltalk rather than in importlib/_bootstrap_external.py because the
import machinery builds one for every namespace package it makes, and
building it from Python would run an import inside an import.
_bootstrap_external re-exports the class under CPython's name."
Class {
	#name : '_NamespacePath',
	#superclass : 'object',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Namespace Path' }
_NamespacePath class >> ___epoch___ [
	"How many times this session has run importlib.invalidate_caches(): a
	path last computed at another epoch is computed again when next read."

	^ SessionTemps current at: #'GrailNamespacePathEpoch' otherwise: 0

]

{ #category : 'Instance Creation' }
_NamespacePath class >> name: aName portions: portions [
	"The __path__ of namespace package aName, whose portions the import has
	just found.  The parent path and epoch they were found at are recorded, so
	the first read computes nothing."

	| inst |
	inst := self new.
	inst dynamicInstVarAt: #'_name' put: aName asString.
	inst dynamicInstVarAt: #'_path' put: (list withAll: portions).
	inst dynamicInstVarAt: #'_last_parent_path' put: inst @env1:___parentPath___.
	inst dynamicInstVarAt: #'_last_epoch' put: self ___epoch___.
	^ inst

]

{ #category : 'Grail-Namespace Path' }
_NamespacePath >> do: aBlock [
	"Each portion, recomputed first, for the import system's own reads of a
	__path__ (importlib class >> ___stringListFrom___:), which iterate it
	from Smalltalk."

	(self @env1:_recalculate) do: aBlock

]
