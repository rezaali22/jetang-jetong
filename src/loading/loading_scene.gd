## A 2.5D loading scene: depth-ordered [LoadingLayer]s over a background
## colour, in 1280 x 720 design pixels. Built from the clickable prototype by
## tools/asset-pipeline/extract_loading_scenes.py.
class_name LoadingScene
extends Resource

const DESIGN_SIZE := Vector2(1280, 720)

@export var background: Color = Color("3c1361")
## Back to front.
@export var layers: Array[LoadingLayer] = []
