Extension { #name : 'ShimForeignStr' }

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> ___hasIndexDunder___ [
	^ self @env0:___foreignSelf___ ___hasIndexDunder___

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> ___pyAttrDelete___: aName [
	^ self @env0:___foreignSelf___ ___pyAttrDelete___: aName

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> ___pyAttrLoad___: aSym [
	"Asked of C, whose type has more attributes than str -- numpy's ``dtype''
	and ``item'' -- and which reads str's own from the value it holds."

	^ self @env0:___foreignSelf___ ___pyAttrLoad___: aSym

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> ___pyAttrStore___: aName put: aValue [
	^ self @env0:___foreignSelf___ ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> ___pyMetaclass___ [
	"type(self): the C type, numpy.str_."

	^ self @env0:___foreignSelf___ ___pyMetaclass___

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> ___pyTypeNameForError___ [
	^ self @env0:___foreignSelf___ ___pyTypeNameForError___

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __add__: other [
	^ self @env0:___foreignSelf___ __add__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> __class__ [
	^ self @env0:___foreignSelf___ ___pyMetaclass___

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __contains__: value [
	^ self @env0:___foreignSelf___ __contains__: value

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> __dir__ [
	^ self @env0:___foreignSelf___ __dir__

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __eq__: other [
	^ self @env0:___foreignSelf___ __eq__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> __format__: aSpec [
	^ self @env0:___foreignSelf___ __format__: aSpec

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __ge__: other [
	^ self @env0:___foreignSelf___ __ge__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __getitem__: key [
	^ self @env0:___foreignSelf___ __getitem__: key

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __gt__: other [
	^ self @env0:___foreignSelf___ __gt__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __hash__ [
	^ self @env0:___foreignSelf___ __hash__

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __iter__ [
	^ self @env0:___foreignSelf___ __iter__

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __le__: other [
	^ self @env0:___foreignSelf___ __le__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __len__ [
	^ self @env0:___foreignSelf___ __len__

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __lt__: other [
	^ self @env0:___foreignSelf___ __lt__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __mod__: other [
	^ self @env0:___foreignSelf___ __mod__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __mul__: other [
	^ self @env0:___foreignSelf___ __mul__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __ne__: other [
	^ self @env0:___foreignSelf___ __ne__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> __repr__ [
	^ self @env0:___foreignSelf___ __repr__

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __rmod__: other [
	^ self @env0:___foreignSelf___ __rmod__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignStr >> __rmul__: other [
	^ self @env0:___foreignSelf___ __rmul__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignStr >> __str__ [
	^ self @env0:___foreignSelf___ __str__

]
