## One layer of a 2.5D loading scene ([LoadingScene]).
##
## [member kind] says what it is:
## - "slice": a cropped SVG ([member texture]) drawn at [member rect];
## - "twinkle" / "bokeh": dots the game draws itself ([member dot_positions]);
## - anything else is a group whose [member children] move together:
##   "spin", "spinr", "bob", "swing", "fly", "flame", "rise", "rock", "wave"
##   move as in the prototype (see [LoadingMotion]); "far", "mid", "near"
##   stand still and only mark a depth.
##
## Written by tools/asset-pipeline/extract_loading_scenes.py.
class_name LoadingLayer
extends Resource

@export var kind: String = "slice"

@export_group("Slice")
@export var texture: Texture2D
## Where the slice sits, in the scene's 1280 x 720 design pixels (in the
## parent group's coordinates).
@export var rect: Rect2

@export_group("Group")
## Seconds; shifts the motion's phase like CSS animation-delay.
@export var delay: float = 0.0
## The point the group turns or stretches around, in its own coordinates.
@export var pivot: Vector2
## Static placement of the group inside its parent (SVG wrapper transforms).
@export var parent_transform: Transform2D = Transform2D.IDENTITY
@export var opacity: float = 1.0
## [LoadingLayer]s. Typed as Resource: a script whose typed array names
## itself keeps itself alive and leaks at exit.
@export var children: Array[Resource] = []

@export_group("Depth")
## Parallax depth for top-level layers: 0 never moves (the sky), 1 moves the
## full camera offset, above 1 is in front of the scene (bokeh).
@export var depth: float = 0.0

@export_group("Dots")
@export var dot_positions: PackedVector2Array = PackedVector2Array()
@export var dot_radii: PackedFloat32Array = PackedFloat32Array()
@export var dot_colors: PackedColorArray = PackedColorArray()
@export var dot_delays: PackedFloat32Array = PackedFloat32Array()
## 1 = drawn as a soft glow instead of a solid dot.
@export var dot_glow: PackedByteArray = PackedByteArray()
