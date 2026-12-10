extends RefCounted
## Base for test scripts: extend it, write `test_*` methods, call `expect`.

var failures: Array[String] = []


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
