class_name SchemaValidator
extends RefCounted
## JSON Schema subset: type, required, properties, additionalProperties (bool|schema),
## enum, items, minItems, maxItems, minimum, maximum, minLength, oneOf.
## Unknown keywords are an error (so a schema typo can't silently pass).

const KNOWN := ["type", "required", "properties", "additionalProperties", "enum", "items",
	"minItems", "maxItems", "minimum", "maximum", "minLength", "oneOf"]


static func validate(doc: Variant, schema: Dictionary, path: String = "$") -> Array[String]:
	var errors: Array[String] = []
	for k in schema:
		if not KNOWN.has(k):
			errors.append("%s: schema uses unsupported keyword '%s'" % [path, k])
	if not errors.is_empty():
		return errors

	if schema.has("oneOf"):
		var passing := 0
		var best: Array[String] = []
		for sub in schema["oneOf"]:
			var e := validate(doc, sub, path)
			if e.is_empty():
				passing += 1
			elif best.is_empty() or e.size() < best.size():
				best = e
		if passing != 1:
			if passing == 0:
				errors.append("%s: matches no oneOf branch (closest: %s)" % [path, "; ".join(best)])
			else:
				errors.append("%s: matches %d oneOf branches, expected exactly one" % [path, passing])
		return errors

	if schema.has("type") and not _type_ok(doc, schema["type"]):
		errors.append("%s: expected %s, got %s" % [path, schema["type"], type_string(typeof(doc))])
		return errors

	if schema.has("enum") and not _in_enum(doc, schema["enum"]):
		errors.append("%s: value %s not in %s" % [path, JSON.stringify(doc), JSON.stringify(schema["enum"])])

	match typeof(doc):
		TYPE_DICTIONARY:
			errors.append_array(_validate_object(doc, schema, path))
		TYPE_ARRAY:
			errors.append_array(_validate_array(doc, schema, path))
		TYPE_STRING:
			if schema.has("minLength") and (doc as String).length() < JsonUtil.as_int(schema["minLength"]):
				errors.append("%s: string shorter than %d" % [path, JsonUtil.as_int(schema["minLength"])])
		TYPE_INT, TYPE_FLOAT:
			if schema.has("minimum") and float(doc) < float(schema["minimum"]):
				errors.append("%s: %s < minimum %s" % [path, doc, schema["minimum"]])
			if schema.has("maximum") and float(doc) > float(schema["maximum"]):
				errors.append("%s: %s > maximum %s" % [path, doc, schema["maximum"]])
	return errors


static func _validate_object(doc: Dictionary, schema: Dictionary, path: String) -> Array[String]:
	var errors: Array[String] = []
	var props: Dictionary = schema.get("properties", {})
	for req in schema.get("required", []):
		if not doc.has(req):
			errors.append("%s: missing required '%s'" % [path, req])
	var addl: Variant = schema.get("additionalProperties", true)
	for k in doc:
		var sub_path := "%s.%s" % [path, k]
		if props.has(k):
			errors.append_array(validate(doc[k], props[k], sub_path))
		elif typeof(addl) == TYPE_BOOL:
			if not addl:
				errors.append("%s: unexpected property" % sub_path)
		else:
			errors.append_array(validate(doc[k], addl, sub_path))
	return errors


static func _validate_array(doc: Array, schema: Dictionary, path: String) -> Array[String]:
	var errors: Array[String] = []
	if schema.has("minItems") and doc.size() < JsonUtil.as_int(schema["minItems"]):
		errors.append("%s: fewer than %d items" % [path, JsonUtil.as_int(schema["minItems"])])
	if schema.has("maxItems") and doc.size() > JsonUtil.as_int(schema["maxItems"]):
		errors.append("%s: more than %d items" % [path, JsonUtil.as_int(schema["maxItems"])])
	if schema.has("items"):
		for i in doc.size():
			errors.append_array(validate(doc[i], schema["items"], "%s[%d]" % [path, i]))
	return errors


static func _type_ok(doc: Variant, t: String) -> bool:
	match t:
		"object":
			return typeof(doc) == TYPE_DICTIONARY
		"array":
			return typeof(doc) == TYPE_ARRAY
		"string":
			return typeof(doc) == TYPE_STRING
		"boolean":
			return typeof(doc) == TYPE_BOOL
		"number":
			return typeof(doc) == TYPE_INT or typeof(doc) == TYPE_FLOAT
		"integer":
			if typeof(doc) == TYPE_INT:
				return true
			return typeof(doc) == TYPE_FLOAT and is_equal_approx(float(doc), floorf(float(doc)))
	return false


static func _in_enum(doc: Variant, values: Array) -> bool:
	for v in values:
		if typeof(v) == typeof(doc) and v == doc:
			return true
	return false
