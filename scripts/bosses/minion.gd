extends Node2D
## Small summoned monster: walks to the hero, contact damage, squids spit ink.

var kind := "spider"
var cfg: Dictionary = {}
var hp := 60.0
var facing := -1
var sprite: Sprite2D
var hurtbox: Hurtbox
var _cd := 0.8
var _shoot_cd := 2.0
var _t := 0.0
var _dead := false


func setup(k: String) -> void:
	kind = k
	cfg = GameManager.bosses.minions.get(k, {})
	hp = float(cfg.get("hp", 60)) * float(GameManager.diff().boss_hp)


func _ready() -> void:
	sprite = Sprite2D.new()
	var p := str(cfg.get("texture", ""))
	sprite.texture = load(p) if ResourceLoader.exists(p) else VFXManager.square_tex
	var s := float(cfg.get("scale", 2.0))
	sprite.scale = Vector2(s, s)
	sprite.offset = Vector2(0, -sprite.texture.get_height() / 2.0)
	add_child(sprite)
	var h := sprite.texture.get_height() * s
	hurtbox = Hurtbox.attach(self, "boss", Vector2(sprite.texture.get_width() * s, h), Vector2(0, -h / 2.0))
	scale = Vector2(0.1, 0.1)
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	VFXManager.burst(global_position, "dust", 0.6)
	_t = randf() * 3.0


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var b = GameManager.battle
	if b == null or not is_instance_valid(b.hero) or b.enemies_frozen:
		return
	_t += delta
	_cd -= delta
	var hx: float = b.hero.global_position.x
	var dx := hx - global_position.x
	facing = 1 if dx > 0.0 else -1
	sprite.flip_h = facing < 0
	var spd := float(cfg.get("speed", 250))
	if cfg.get("shoots", false):
		_shoot_cd -= delta
		if absf(dx) < 450.0:
			spd *= -0.4
		if _shoot_cd <= 0.0:
			_shoot_cd = 2.4
			Projectile.fire({"team": "boss", "owner": self, "pos": global_position + Vector2(facing * 40, -50),
				"vel": Vector2(facing * 600, -100), "gravity": 600.0, "life": 2.0, "radius": 16.0, "visual": "ink",
				"impact": "ink", "sfx": "ink", "hit": {"damage": 30.0, "dir": facing, "knockback": Vector2(150, 0), "slow": 1.5}})
	if absf(dx) > 40.0:
		global_position.x += facing * spd * delta
	global_position.x = clampf(global_position.x, GameManager.ARENA_LEFT, GameManager.ARENA_RIGHT)
	sprite.position.y = -absf(sin(_t * 12.0)) * 8.0
	if absf(dx) < 70.0 and _cd <= 0.0:
		_cd = 0.9
		b.hero.take_hit({"damage": float(cfg.get("damage", 40)), "knockback": Vector2(250, 0), "hitstun": 0.25}, self)


func take_hit(hit: Dictionary, _source: Node) -> float:
	if _dead:
		return 0.0
	var dmg := float(hit.get("damage", 10))
	hp -= dmg
	global_position.x += float(hit.get("dir", 1)) * 30.0
	sprite.modulate = Color(3, 3, 3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.15)
	if hp <= 0.0:
		_dead = true
		hurtbox.enabled = false
		VFXManager.explosion(global_position + Vector2(0, -30), 0.4, Color(3, 1.5, 0.5), false)
		AudioManager.play_sfx("minion_die")
		if GameManager.battle:
			GameManager.battle.add_score(250, global_position + Vector2(0, -80))
		queue_free()
	return dmg
