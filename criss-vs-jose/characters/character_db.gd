class_name CharacterDB
extends RefCounted
## Registro de personajes jugables.

const IDS: Array[String] = ["criss", "jose"]
const PATHS := {
	"criss": "res://characters/criss/criss_stats.tres",
	"jose": "res://characters/jose/jose_stats.tres",
}

static var _cache: Dictionary = {}


static func get_stats(char_id: String) -> CharacterStats:
	if not PATHS.has(char_id):
		char_id = IDS[0]
	if not _cache.has(char_id):
		_cache[char_id] = load(PATHS[char_id]) as CharacterStats
	return _cache[char_id]


static func is_valid(char_id: String) -> bool:
	return PATHS.has(char_id)


static func other(char_id: String) -> String:
	return "jose" if char_id == "criss" else "criss"
