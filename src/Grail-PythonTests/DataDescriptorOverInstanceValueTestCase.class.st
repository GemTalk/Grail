Class {
	#name : 'DataDescriptorOverInstanceValueTestCase',
	#superclass : 'PythonTestCase',
	#category : 'Grail-SUnit'
}

{ #category : 'Grail-Tests' }
DataDescriptorOverInstanceValueTestCase >> fixtureSummary [
	"Load tests/python/data_descriptor_over_instance_value.py and answer its
	summary."

	^ ((importlib
		loadModuleFromPath: (importlib grailDir , '/tests/python/data_descriptor_over_instance_value.py')
		name: 'data_descriptor_over_instance_value') @env1:___pyAttrLoad___: #SUMMARY) asString

]

{ #category : 'Grail-Tests' }
DataDescriptorOverInstanceValueTestCase >> testADataDescriptorIsReadAheadOfTheInstancesValue [
	"``obj.x'' and ``self.x'' call the __get__ of a data descriptor on the type,
	a mock.PropertyMock and an inherited @property among them, even when
	obj.__dict__ has an x; both answered the stored value.  Each check agrees
	with CPython 3.14.

	Twice: the second load builds each class over the one the first left
	behind."

	importlib @env1:modules removeKey: #'data_descriptor_over_instance_value' ifAbsent: [].
	2 timesRepeat: [
		self assert: self fixtureSummary equals: '26 checks, 0 disagreeing [], keys match: True'.
		importlib @env1:modules removeKey: #'data_descriptor_over_instance_value' ifAbsent: []]

]
