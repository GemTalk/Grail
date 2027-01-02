Extension { #name : 'ShimForeignBytes' }

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> ___hasIndexDunder___ [
	^ self @env0:___foreignSelf___ ___hasIndexDunder___

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> ___pyAttrDelete___: aName [
	^ self @env0:___foreignSelf___ ___pyAttrDelete___: aName

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> ___pyAttrLoad___: aSym [
	"Asked of C, whose type has more attributes than bytes -- numpy's ``dtype''
	and ``item'' -- and which reads bytes's own from the value it holds."

	^ self @env0:___foreignSelf___ ___pyAttrLoad___: aSym

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> ___pyAttrStore___: aName put: aValue [
	^ self @env0:___foreignSelf___ ___pyAttrStore___: aName put: aValue

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> ___pyMetaclass___ [
	"type(self): the C type, numpy.bytes_."

	^ self @env0:___foreignSelf___ ___pyMetaclass___

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> ___pyTypeNameForError___ [
	^ self @env0:___foreignSelf___ ___pyTypeNameForError___

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __add__: other [
	^ self @env0:___foreignSelf___ __add__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> __class__ [
	^ self @env0:___foreignSelf___ ___pyMetaclass___

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __contains__: value [
	^ self @env0:___foreignSelf___ __contains__: value

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> __dir__ [
	^ self @env0:___foreignSelf___ __dir__

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __eq__: other [
	^ self @env0:___foreignSelf___ __eq__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> __format__: aSpec [
	^ self @env0:___foreignSelf___ __format__: aSpec

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __ge__: other [
	^ self @env0:___foreignSelf___ __ge__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __getitem__: key [
	^ self @env0:___foreignSelf___ __getitem__: key

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __gt__: other [
	^ self @env0:___foreignSelf___ __gt__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __hash__ [
	^ self @env0:___foreignSelf___ __hash__

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __iter__ [
	^ self @env0:___foreignSelf___ __iter__

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __le__: other [
	^ self @env0:___foreignSelf___ __le__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __len__ [
	^ self @env0:___foreignSelf___ __len__

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __lt__: other [
	^ self @env0:___foreignSelf___ __lt__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __mod__: other [
	^ self @env0:___foreignSelf___ __mod__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __mul__: other [
	^ self @env0:___foreignSelf___ __mul__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __ne__: other [
	^ self @env0:___foreignSelf___ __ne__: other

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> __repr__ [
	^ self @env0:___foreignSelf___ __repr__

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __rmod__: other [
	^ self @env0:___foreignSelf___ __rmod__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __rmul__: other [
	^ self @env0:___foreignSelf___ __rmul__: other

]

{ #category : 'Grail-Python Operators' }
ShimForeignBytes >> __setitem__: key _: value [
	^ self @env0:___foreignSelf___ __setitem__: key _: value

]

{ #category : 'Grail-Python Protocol' }
ShimForeignBytes >> __str__ [
	^ self @env0:___foreignSelf___ __str__

]
