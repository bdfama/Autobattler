class_name SimSnapshot
extends RefCounted
## Remembers everything a fight can change, so that a dry run can play on the real BattleSim and put it back
## (TurnForecast). Every scripted object, array, dictionary and rng that hangs on the sim is remembered in
## place, so references stay what they were. Resources are data and left alone.

var _objects: Dictionary = {} ## Object id -> [object, {property: value}]
var _containers: Array[Array] = [] ## [container, copy of its contents]
var _rngs: Array[Array] = [] ## [rng, seed, state]

static var _properties: Dictionary = {} ## Script -> names of its member variables.


static func take(root: Object) -> SimSnapshot:
	var snapshot := SimSnapshot.new()
	snapshot._visit(root)
	return snapshot


func restore() -> void:
	# Units made during the dry run point at others; let go so they can be freed.
	var made: Array = []
	for row in _containers:
		if row[0] is Array:
			for item: Variant in row[0]:
				if item is BattleUnit and not _objects.has(item.get_instance_id()):
					made.append(item)
	for unit: BattleUnit in made:
		unit.target = null
	for row in _containers:
		if row[0] is Array:
			var list: Array = row[0]
			list.clear()
			list.append_array(row[1])
		else:
			var map: Dictionary = row[0]
			map.clear()
			map.merge(row[1])
	for row: Array in _objects.values():
		var object: Object = row[0]
		var values: Dictionary = row[1]
		for name: StringName in values:
			if not is_same(object.get(name), values[name]):
				object.set(name, values[name])
	for row in _rngs:
		(row[0] as RandomNumberGenerator).seed = row[1]
		(row[0] as RandomNumberGenerator).state = row[2]


func _visit(value: Variant) -> void:
	match typeof(value):
		TYPE_OBJECT:
			_visit_object(value)
		TYPE_ARRAY:
			var list: Array = value
			# One that two objects share is remembered twice; both copies are the same.
			if list.is_read_only() or list.is_empty():
				if not list.is_read_only():
					_containers.append([list, []])
				return
			_containers.append([list, list.duplicate()])
			if list.is_typed() and list.get_typed_builtin() != TYPE_OBJECT and list.get_typed_builtin() != TYPE_DICTIONARY \
					and list.get_typed_builtin() != TYPE_ARRAY:
				return
			for item: Variant in list:
				_visit(item)
		TYPE_DICTIONARY:
			var map: Dictionary = value
			if map.is_read_only():
				return
			_containers.append([map, map.duplicate()])
			for key: Variant in map:
				_visit(key)
				_visit(map[key])


func _visit_object(object: Object) -> void:
	if object == null or not is_instance_valid(object) or object is Resource or object is Node:
		return
	if object is RandomNumberGenerator:
		if not _rngs.any(func(row: Array) -> bool: return row[0] == object):
			_rngs.append([object, (object as RandomNumberGenerator).seed, (object as RandomNumberGenerator).state])
		return
	var script := object.get_script() as Script
	if script == null or _objects.has(object.get_instance_id()):
		return
	var values := {}
	_objects[object.get_instance_id()] = [object, values]
	for name: StringName in _members(script, object):
		var value: Variant = object.get(name)
		values[name] = value
		_visit(value)


static func _members(script: Script, object: Object) -> Array:
	if not _properties.has(script):
		var names: Array = []
		for property: Dictionary in object.get_property_list():
			if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				names.append(StringName(property["name"]))
		_properties[script] = names
	return _properties[script]
