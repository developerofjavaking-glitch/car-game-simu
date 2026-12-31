class_name CharacterModel
extends Node3D
# one rigged character (model forward is +Z)

const LOOPS := ["idle", "walk", "run", "swim", "tread", "sit"]
var anim: AnimationPlayer
var current := ""

func setup(kind: String, colors := {}):
	var inst = G.scene(kind).instantiate()
	add_child(inst)
	anim = inst.find_children("*", "AnimationPlayer", true, false)[0]
	for a in anim.get_animation_list():
		anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR if a in LOOPS else Animation.LOOP_NONE
	var mi: MeshInstance3D = inst.find_children("*", "MeshInstance3D", true, false)[0]
	mi.visibility_range_end = 90.0
	mi.mesh = G.merged(mi.mesh, colors)
	play("idle", 0.0)

func play(n: String, blend := 0.18, speed := 1.0, restart := false):
	anim.speed_scale = speed
	if current == n and not restart:
		return
	current = n
	anim.stop(true)
	anim.play(n, blend)

# a fixed wardrobe, so the merged meshes can be shared
static var _outfits: Array = []

static func random_colors(rng: RandomNumberGenerator) -> Dictionary:
	if _outfits.is_empty():
		var shirts := ["2e86c1", "27ae60", "f39c12", "ecf0f1", "c0392b", "8e44ad", "16a085", "e75480"]
		var pants := ["2c3e50", "34495e", "5d4037", "616a6b", "1b2631", "2c3e50", "7b6d55", "34495e"]
		var skins := ["bd8c6c", "a87455", "cfa283", "8a5d43"]
		var hairs := ["17100d", "2b1b12", "4a3326", "17100d", "77706a"]
		for i in 8:
			_outfits.append({"shirt": Color(shirts[i]), "pants": Color(pants[i]), "skin": Color(skins[i % 4]), "hair": Color(hairs[i % 5])})
	return _outfits[rng.randi() % _outfits.size()].duplicate()
