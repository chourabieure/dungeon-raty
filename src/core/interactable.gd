class_name Interactable
extends Area3D
## Zone d'interaction : un texte (ou un Callable qui le calcule) et une action. Texte vide = inactif.

var label: Variant = ""
var action: Callable


static func make(parent: Node3D, pos: Vector3, size: Vector3, text: Variant, act: Callable) -> Interactable:
	var i := Interactable.new()
	i.label = text
	i.action = act
	i.collision_layer = 8
	i.collision_mask = 0
	i.monitoring = false
	i.position = pos
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	i.add_child(c)
	parent.add_child(i)
	return i


func prompt(_p: Player) -> String:
	return label.call() if label is Callable else label


func interact(p: Player) -> void:
	action.call(p)
