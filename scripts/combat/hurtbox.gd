class_name Hurtbox
extends Area2D
## Damage receiver. Forwards hits to `entity.take_hit(hit, source) -> float`.

const LAYER_HERO := 8    # physics layer 4
const LAYER_ENEMY := 16  # physics layer 5

var team := "hero"
var entity: Node = null
var enabled := true
var _shape: CollisionShape2D


static func attach(owner_node: Node2D, team_name: String, size: Vector2, offset: Vector2) -> Hurtbox:
	var h := Hurtbox.new()
	h.team = team_name
	h.entity = owner_node
	h.monitoring = false
	h.monitorable = true
	h.collision_mask = 0
	h.collision_layer = LAYER_HERO if team_name == "hero" else LAYER_ENEMY
	h._shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	h._shape.shape = r
	h._shape.position = offset
	h.add_child(h._shape)
	owner_node.add_child(h)
	return h


func set_box(size: Vector2, offset: Vector2) -> void:
	(_shape.shape as RectangleShape2D).size = size
	_shape.position = offset


func receive(hit: Dictionary, source: Node) -> float:
	if not enabled or entity == null or not is_instance_valid(entity):
		return 0.0
	return float(entity.take_hit(hit, source))
