"A module's ``__loader__', and importlib.machinery.SourceFileLoader itself:
the facade takes this class rather than defining one (#3041), as it takes
ModuleSpec, because the import gives every module loaded from a .py file one
before any .py has run.  With two classes, a module's loader was no instance
of machinery.SourceFileLoader, and a loader built for its file was not equal to
it (FileLoader.__eq__ compares classes), so pydoc.importfile's spec differed
from the import's.  The Python class's surface is env-1 methods here:
``SourceFileLoader(fullname, path)', FileLoader's __eq__ and __hash__,
get_data, exec_module, load_module.  A Python subclass reads its source
through its own get_data, as CPython's SourceLoader does.

Grail set ``__name__', ``__package__' and ``__file__' on every module but no
``__loader__', and the absence was not cosmetic.  CPython resolves a filename
that is not on disk through the CALLING module's loader:

    linecache.getlines(filename, module_globals)
      -> updatecache(filename, module_globals)
           os.stat(filename) raises OSError
           -> _make_lazycache_entry(filename, module_globals)
                loader = module_globals['__loader__']
                get_source = loader.get_source        # <- was always absent
                -> answers the CALLER's source

That is the documented PEP 302 path, and it is how a traceback shows source for
a frame whose co_filename does not name a readable file -- a frozen module, a
zipimport, a REPL entry, or a synthetic name.  With no ``__loader__'
_make_lazycache_entry answered None, updatecache fell through to the sys.path
scan, and every such lookup silently answered [] -- an empty ``line' with no
error to say why.

``get_source' reads the file at ``__file__' rather than the name it is passed:
Grail has one loader instance per module, created when that module is built, so
the path is already known and does not have to be re-resolved through the finder.
The name is still accepted and checked, because CPython raises ImportError when a
loader is asked for a module it does not handle, and callers (linecache included)
rely on that being an ImportError rather than a wrong answer.

"
Class {
	#name : 'PySourceFileLoader',
	#superclass : 'object',
	#category : 'Grail-Import'
}

{ #category : 'Grail-Python Attribute Hook' }
PySourceFileLoader class >> ___pythonValueAttrs___ [
	"``name'' and ``path'' are CPython''s attributes on a FileLoader, and both
	are values -- a read answers the string, not a BoundMethod.  So is
	``__dict__'', the view of them (see __dict__)."

	^ IdentitySet new
		add: #'__dict__';
		add: #'name';
		add: #'path';
		yourself

]

{ #category : 'Instance Creation' }
PySourceFileLoader class >> name: aName path: aPath [
	"The loader for the module ``aName'' whose source is at ``aPath''.  Both are
	stored as dynamic instVars under their CPython attribute names, so
	``loader.name'' / ``loader.path'' read as values."

	| inst |
	inst := self new.
	inst dynamicInstVarAt: #'name' put: aName.
	inst dynamicInstVarAt: #'path' put: aPath.
	^ inst

]
