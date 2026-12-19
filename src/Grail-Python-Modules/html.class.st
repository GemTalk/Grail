"Python html module.

Provides functions for manipulating HTML.

Functions:
- escape(s, quote=True): Replace special characters with HTML entities.
- unescape(s): Convert HTML entities back to characters.

Submodule:
- entities: html.entities (name2codepoint, codepoint2name, entitydefs, html5).

See https://docs.python.org/3/library/html.html for documentation.

"
Class {
	#name : 'html',
	#superclass : 'NativeModule',
	#category : 'Grail-Modules'
}

{ #category : 'Grail-Module Registry' }
html class >> ___isPythonPackage___ [
	"CPython's html is a package (html/__init__.py, entities.py, parser.py), so
	``html.__path__'' is a list.  Grail implements html here and ports
	html/parser.py, so the list names the directory that holds it."

	^ true

]
