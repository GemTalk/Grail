"html.escape and html.unescape take any str: one holding a lone surrogate, or a
str subclass's instance.

Grail's native escape sent the kernel's copyReplaceAll:with: to its argument, a
method a str holding a lone surrogate (a PyStrSurrogate) does not have, and the
MessageNotUnderstood is no Python exception.  http.server's directory listing
escapes the request path after decoding it with errors='surrogatepass', so a
directory whose name is not UTF-8 killed the server's request thread, and
test_httpservers hung until the conformance suite's timeout.

The test loads tests/python/html_escape_any_str.py and compares every check with
CPython's answer."
Class {
	#name : 'HtmlEscapeAnyStrTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
HtmlEscapeAnyStrTestCase >> fixtureCheckCount [

	^ 9

]

{ #category : 'Grail-Fixture' }
HtmlEscapeAnyStrTestCase >> fixtureModuleName [

	^ 'html_escape_any_str'

]

{ #category : 'Grail-Fixture' }
HtmlEscapeAnyStrTestCase >> fixturePath [

	^ 'tests/python/html_escape_any_str.py'

]
