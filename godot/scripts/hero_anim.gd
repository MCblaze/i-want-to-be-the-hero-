class_name HeroAnim
extends RefCounted
## Port of web/animations.js AnimationPlayer. All time is simulation time.

var definition: Dictionary
var clips: Dictionary = {}
var clip_name: String = ""
var clip: Dictionary
var time: float = 0.0


func _init(def: Dictionary) -> void:
	definition = def
	for c in def["clips"]:
		clips[c["name"]] = c
	play("idle")


func play(clip_id: String, restart: bool = false) -> HeroAnim:
	assert(clips.has(clip_id), "Unknown %s animation: %s" % [definition["id"], clip_id])
	if clip_name != clip_id or restart:
		clip_name = clip_id
		clip = clips[clip_id]
		time = 0.0
	return self


func update(dt: float, rate: float = 1.0) -> HeroAnim:
	time += maxf(0.0, dt) * maxf(0.0, rate)
	if not clip["loop"]:
		time = minf(time, duration())
	return self


func seek(seconds: float) -> HeroAnim:
	time = maxf(0.0, seconds)
	return self


func duration() -> float:
	return float(clip["frames"].size()) / float(clip["fps"])


func finished() -> bool:
	return not clip["loop"] and time >= duration()


func frame() -> int:
	var frames: Array = clip["frames"]
	var position := int(floor((time + 1e-9) * float(clip["fps"])))
	var index: int = position % frames.size() if clip["loop"] else mini(position, frames.size() - 1)
	return int(frames[index])
