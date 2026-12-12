## Where each TOTEM seat's ship stands on the 1280-wide stage and how big
## it is drawn, from the number of seats and which one is the local player:
## - 1 seat (Main Sendiri): the one totem in the middle, large
##   ([member TotemConfig.solo_scale]).
## - 2 seats (Lawan Bot, or two players): side by side, the same size
##   ([member TotemConfig.duel_scale]), the local player on the left.
## - 3-8 seats (multiplayer): the local player's totem in the middle
##   ([member TotemConfig.hero_scale]); the others smaller on both sides,
##   in slot order (P2 P3 P4 [P1] P5 P6 P7 P8), all at one size, at most
##   [member TotemConfig.side_max_scale].
## Each lane is a ship's hull at its scale; lanes never overlap and stay on screen.
##
## Pure data: [TotemWorld] draws the ships and [TotemHud] the boards over them.
##
## Example:
##   var l := TotemLayout.arrange(server.seats.size(), local_slot - 1, cfg)
##   var x := l.xs[seat_index]          # the lane's middle
##   var k := l.scales[seat_index]      # 1.0 = the prototype's size
class_name TotemLayout
extends RefCounted

## The stage's width.
const W := 1280.0
## Room kept at the stage's edges.
const MARGIN := 6.0
## Room between two side lanes.
const SIDE_GAP := 4.0

## Each seat's lane middle (stage x), by seat index.
var xs := PackedFloat32Array()
## Each seat's drawing scale (1.0: a container is [constant TotemArt.BOX]).
var scales := PackedFloat32Array()
## Each seat's lane width on the stage.
var widths := PackedFloat32Array()
## The seat drawn large between the others (3+ seats), or -1.
var hero := -1


## A ship's hull width at scale 1 (the container, the stern bridge beside
## it and as much deck at the bow).
static func hull_width() -> float:
	return TotemArt.HULL_W


## The lanes for [param count] seats, [param local] being the local
## player's seat index (0-based).
static func arrange(count: int, local: int, cfg: TotemConfig) -> TotemLayout:
	var l := TotemLayout.new()
	count = maxi(1, count)
	local = clampi(local, 0, count - 1)
	l.xs.resize(count)
	l.scales.resize(count)
	l.widths.resize(count)
	var hull := hull_width()
	var mid := W * 0.5
	if count == 1:
		l._place(0, mid, cfg.solo_scale, hull * cfg.solo_scale)
		return l
	if count == 2:
		var lane := hull * cfg.duel_scale
		var off := (lane + cfg.lane_gap) * 0.5
		l._place(local, mid - off, cfg.duel_scale, lane)
		l._place(1 - local, mid + off, cfg.duel_scale, lane)
		return l
	l.hero = local
	var hero_lane := hull * cfg.hero_scale
	l._place(local, mid, cfg.hero_scale, hero_lane)
	var others: Array[int] = []
	for i in count:
		if i != local:
			others.append(i)
	var left := others.slice(0, others.size() / 2)
	var right := others.slice(others.size() / 2)
	var zone := mid - hero_lane * 0.5 - cfg.lane_gap - MARGIN
	var per := zone / maxi(left.size(), right.size())
	var k := minf(cfg.side_max_scale, (per - SIDE_GAP) / hull)
	var lane := hull * k + SIDE_GAP
	var left_edge := mid - hero_lane * 0.5 - cfg.lane_gap
	for j in left.size():
		l._place(left[j], left_edge - lane * (left.size() - j - 0.5), k, lane)
	var right_edge := mid + hero_lane * 0.5 + cfg.lane_gap
	for j in right.size():
		l._place(right[j], right_edge + lane * (j + 0.5), k, lane)
	return l


func _place(i: int, x: float, k: float, w: float) -> void:
	xs[i] = x
	scales[i] = k
	widths[i] = w
