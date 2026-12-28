"A line that starts with ``match'' and a star with no comma after it is
CPython's expression statement, not a match statement (#3295).  A star is a
subject only in a tuple (subject_expr), so without a comma match_stmt fails
and ``match'' is read as a name that the star multiplies: ``match *a b:'' is
invalid syntax at the ``b''.  Grail read every line that started with
``match'' and ended with a colon as a match statement, and refused the star.

The test loads tests/python/match_lone_star_subject.py and compares every
check with CPython's answer."
Class {
	#name : 'MatchLoneStarSubjectTestCase',
	#superclass : 'CPythonFixtureTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Fixture' }
MatchLoneStarSubjectTestCase >> fixtureCheckCount [

	^ 38

]

{ #category : 'Grail-Fixture' }
MatchLoneStarSubjectTestCase >> fixtureModuleName [

	^ 'match_lone_star_subject'

]

{ #category : 'Grail-Fixture' }
MatchLoneStarSubjectTestCase >> fixturePath [

	^ 'tests/python/match_lone_star_subject.py'

]
