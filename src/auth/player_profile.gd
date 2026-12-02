## The public face of a player: the nickname others see and the chosen
## character. Holds no personal data.
class_name PlayerProfile
extends RefCounted

var nickname: String = ""
var character_id: String = ""


static func make(p_nickname: String, p_character_id: String) -> PlayerProfile:
	var p := PlayerProfile.new()
	p.nickname = p_nickname
	p.character_id = p_character_id
	return p


func to_dict() -> Dictionary:
	return {"nickname": nickname, "character_id": character_id}


## A profile from [method to_dict] output, or null when [param d] has no
## nickname.
static func from_dict(d: Dictionary) -> PlayerProfile:
	if String(d.get("nickname", "")).is_empty():
		return null
	return make(String(d.get("nickname", "")), String(d.get("character_id", "")))
