@tool
extends Node3D
## Each hewn piece has its own grain direction baked into the imported UVs.

const TIMBER: Material = preload("res://assets/placeholder/households/worn_timber.tres")


func _ready() -> void:
	PaintedCrop.paint(self, TIMBER)
