## Sends finished minigames to the server and reads the rankings
## (supabase/migrations/20261203050000_rooms_and_scores.sql). The server
## decides the ranking points from its game_rules table, so the game only
## reports what happened: which minigame, the score, the place.
##
## Example:
##   var scores := ScoreService.new(SupabaseAuthService.new(auth_config, store, get_tree()))
##   var r := await scores.submit_bot("egrang", 80, "jago", 1, 4)
##   if r.ok: print("+%d poin" % r.points)
##   var board := await scores.leaderboard(ScoreService.Period.WEEK)
class_name ScoreService
extends RefCounted

enum Period { ALL, WEEK }

var auth: SupabaseAuthService


func _init(p_auth: SupabaseAuthService) -> void:
	auth = p_auth


## Main Sendiri: one minigame finished with [param score].
func submit_solo(minigame_id: String, score: int) -> Dictionary:
	return await _submit({"p_minigame": minigame_id, "p_mode": "solo", "p_score": score})


## Lawan Bot: [param place] among [param players] (the player plus the
## bots); [param difficulty] is an id from bot_config.tres.
func submit_bot(minigame_id: String, score: int, difficulty: String, place: int, players: int) -> Dictionary:
	return await _submit({"p_minigame": minigame_id, "p_mode": "bot", "p_score": score,
			"p_difficulty": difficulty, "p_place": place, "p_players": players})


## Main Bareng: round [param round_no] of the room's match [param match_id].
func submit_group(minigame_id: String, score: int, place: int, match_id: String, round_no: int) -> Dictionary:
	return await _submit({"p_minigame": minigame_id, "p_mode": "group", "p_score": score,
			"p_place": place, "p_match": match_id, "p_round": round_no})


## The top [param limit] players. Returns {ok, status: RoomResult.Status,
## rows: Array of {rank, nickname, username, character_id, points,
## games_played, wins, is_me}}.
func leaderboard(period: Period = Period.ALL, limit: int = 50) -> Dictionary:
	var r := await _call("leaderboard", {"p_period": _period(period), "p_limit": limit})
	r["rows"] = r.data if r.ok and r.data is Array else []
	return r


## The player's own place: {ok, status, rank (null without points),
## points, players}.
func my_rank(period: Period = Period.ALL) -> Dictionary:
	var r := await _call("my_rank", {"p_period": _period(period)})
	var d: Dictionary = r.data if r.ok and r.data is Dictionary else {}
	r["rank"] = d.get("rank")
	r["points"] = int(d.get("points", 0))
	r["players"] = int(d.get("players", 0))
	return r


## {ok, status, points, total_points, week_points, best, new_best}.
## A round sent twice answers ok with already_sent true (it was counted
## the first time).
func _submit(args: Dictionary) -> Dictionary:
	var r := await _call("submit_score", args)
	var d: Dictionary = r.data if r.ok and r.data is Dictionary else {}
	for key: String in ["points", "total_points", "week_points", "best"]:
		r[key] = int(d.get(key, 0))
	r["new_best"] = d.get("new_best") == true
	return r


func _call(fn: String, args: Dictionary) -> Dictionary:
	var r: Dictionary = await auth.request(HTTPClient.METHOD_POST, "/rest/v1/rpc/%s" % fn, args)
	if r.has("status"):
		var offline: bool = r.status == AuthResult.Status.OFFLINE
		return {"ok": false, "status": RoomResult.Status.OFFLINE if offline else RoomResult.Status.NO_SESSION, "data": null}
	var reply: Dictionary = r.reply
	if SupabaseApi.ok(reply):
		return {"ok": true, "status": RoomResult.Status.OK, "data": reply.data}
	if reply.text.contains("already_sent"):
		return {"ok": true, "status": RoomResult.Status.OK, "data": null, "already_sent": true}
	push_warning("Score call %s failed (%d): %s" % [fn, reply.code, reply.text])
	return {"ok": false, "status": RoomResult.status_from_reply(reply.data, reply.text), "data": null}


static func _period(p: Period) -> String:
	return "week" if p == Period.WEEK else "all"
