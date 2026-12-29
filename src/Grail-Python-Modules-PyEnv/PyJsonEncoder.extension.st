Extension { #name : 'PyJsonEncoder' }

{ #category : 'Grail-Constructors' }
PyJsonEncoder class >> __new__ [
	^ self _new: #() kw: nil

]

{ #category : 'Grail-Constructors' }
PyJsonEncoder class >> __new__: markers _: default _: encoder _: indent _: keySeparator _: itemSeparator _: sortKeys _: skipkeys _: allowNan [
	"make_encoder with its nine arguments, as JSONEncoder.iterencode calls it."

	^ self _new: { markers. default. encoder. indent. keySeparator. itemSeparator.
		sortKeys. skipkeys. allowNan } kw: nil

]

{ #category : 'Grail-Constructors' }
PyJsonEncoder class >> _new: positional kw: kwargs [
	"make_encoder(markers, default, encoder, indent, key_separator,
	item_separator, sort_keys, skipkeys, allow_nan): encoder_new."

	| args encoder |
	args := self @env0:arguments: positional kw: kwargs
		names: #('markers' 'default' 'encoder' 'indent' 'key_separator'
			'item_separator' 'sort_keys' 'skipkeys' 'allow_nan')
		function: 'make_encoder'.
	encoder := self @env0:new.
	encoder @env0:setArguments: args.
	^ encoder

]

{ #category : 'Grail-Calling' }
PyJsonEncoder >> ___call__: positional kw: kwargs [
	"``encoder.__call__(obj, level)'' is ``encoder(obj, level)''."

	^ self value: positional value: kwargs

]

{ #category : 'Grail-Calling' }
PyJsonEncoder >> value: positional value: kwargs [
	"_iterencode(obj, _current_indent_level) -> (text,): encoder_call."

	| args level |
	args := PyJsonEncoder @env0:arguments: positional kw: kwargs
		names: #('obj' '_current_indent_level') function: '_iterencode'.
	level := PyJsonEncoder @env0:ssize: (args @env0:at: 2) ___asIndex___.
	^ tuple @env0:with: ((PyJsonEncode @env0:on: self)
		@env0:encode: (args @env0:at: 1) level: level)

]
