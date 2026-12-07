extends Node
## Script mínimo e tipado: o import do autoteste falha se ele não compilar.

const GREETING: String = "godot-ci ok"


func _ready() -> void:
	print(GREETING)
