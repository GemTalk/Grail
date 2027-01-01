Class {
	#name : 'OrderedDictMethodsTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
OrderedDictMethodsTestCase >> testAnOrderedDictAnOlderGrailCommittedTakesThisLayout [
	"Until 2026-12-20 Grail's OrderedDict kept its order in an ``_order'' list
	of keys, and a database upgraded from then holds such instances
	(tests/scripts/run_grail_upgrade_test.sh release=c8cbc92).  The first
	read gives the dict that order -- keys ``_order'' lacks follow in the
	dict's own order, keys the dict lacks are dropped -- and removes
	``_order''.  A subclass's ``_order'' is left alone, since it may be the
	program's own attribute: such an instance has its dict's order, which
	differs only where move_to_end was called.  Grail-only: CPython never had
	the old layout."

	self
		assert: (self eval: 'import collections
OD = collections.OrderedDict
od = dict.__new__(OD)
for k, v in (("z", 1), ("a", 2), ("m", 3)):
    dict.__setitem__(od, k, v)
od._order = ["a", "z", "gone"]
out = [",".join(f"{k}={v}" for k, v in od.items()), str(hasattr(od, "_order"))]
od.move_to_end("a")
del od["z"]
od["q"] = 9
out.append(",".join(od))
k, v = od.popitem(last=False)
out.append(f"{k}={v}")
try:
    od.nope
except AttributeError as e:
    out.append(f"{e.name} {e.obj is od} {hasattr(od, e.name)}")
class Sub(OD):
    pass
s = dict.__new__(Sub)
dict.__setitem__(s, "b", 1)
dict.__setitem__(s, "c", 2)
s._order = ["c", "b"]
out.append(",".join(s))
out.append(str(s._order))
class Link:
    pass
root, one, two = Link(), Link(), Link()
root.next, one.next, two.next = one, two, root
one.key, two.key = "c", "b"
s._OrderedDict__root = root
out.append(",".join(s))
out.append(f"{s._order} {hasattr(s, ''_OrderedDict__root'')}")
" | ".join(out)')
		equals: 'a=2,z=1,m=3 | False | m,a,q | m=3 | nope True False | b,c | [''c'', ''b''] | c,b | [''c'', ''b''] False'

]

{ #category : 'Grail-Tests' }
OrderedDictMethodsTestCase >> testCopyReversedEqualityAndMergingAreCPythons [
	"tests/python/ordered_dict_missing_methods.py: OrderedDict's copy keeps
	its class and copy.copy, deepcopy and pickle each answer every key once;
	reversed follows move_to_end; == and != with another OrderedDict are
	order-sensitive; fromkeys and the | operators build OrderedDicts; and
	pprint formats a mappingproxy over one as CPython does.  Each check agrees
	with CPython 3.14."

	| fixture |
	importlib @env1:modules removeKey: #'ordered_dict_missing_methods' ifAbsent: [].
	fixture := importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/ordered_dict_missing_methods.py')
		name: 'ordered_dict_missing_methods'.
	self
		assert: (fixture @env1:___pyAttrLoad___: #SUMMARY) asString
		equals: '13 checks, 0 disagreeing [], keys match: True'

]
