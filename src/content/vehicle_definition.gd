class_name VehicleDefinition
extends Resource

@export var id: String = ""
@export var display_name: String = ""
@export var body_color: Color = Color("208bd9")
@export var accent_color: Color = Color("ffbc55")
@export var max_speed: float = 28.0
@export var acceleration: float = 12.0
@export var steering_rate: float = 1.5
## Fraction of speed lost once on entering a shallow guardrail scrape.
@export_range(0.0, 0.5) var graze_speed_loss: float = 0.18
@export var collision_size := Vector3(1.7, 0.8, 3.0)
@export var boost_multiplier: float = 1.35
@export var boost_duration: float = 2.0
## Recharge starts when the active jet ends (or is cancelled by rescue).
@export var boost_cooldown: float = 6.0
@export var driving_description: String = "轻快出发，自由驰骋"
## Visual only: metres, +Y up, -Z forward, origin at chassis centre.
@export_file("*.tscn") var visual_scene_path: String = ""
@export var content_revision: int = 1
## Presentation only: shared FOV/pitch, per-vehicle framing, independent of speed.
@export var camera_distance: float = 7.0
@export var camera_focus_height: float = 0.8

# Five bars are derived from the same physical values used by driving and AI.
# These shared thresholds never depend on a vehicle ID or on the opponent chosen.
const STAT_KEYS := ["speed", "acceleration", "turn", "graze", "nitro"]
const STAT_NAMES := ["极速", "提速", "转向", "耐擦碰", "氮气持久"]
const STAT_THRESHOLDS := [
	[76.0,83.0,90.0,96.0,100.0], [8.0,10.0,12.0,13.0,14.0],
	[1.2,1.35,1.55,1.8,1.95], [.74,.78,.82,.90,.92], [1.6,1.8,2.0,2.4,2.6]
]

func stat_value(key: String) -> float:
	match key:
		"speed": return max_speed * 3.6
		"acceleration": return acceleration
		"turn": return steering_rate
		"graze": return 1.0 - graze_speed_loss
		"nitro": return boost_duration
	return 0.0

func stat_level(key: String) -> int:
	var index := STAT_KEYS.find(key)
	if index < 0: return 0
	var level := 1
	for i in 5:
		if stat_value(key) + .00001 >= STAT_THRESHOLDS[index][i]: level = i+1
	return level

func contact_recovery_duration() -> float:
	return [0.95, 0.75, 0.55, 0.35, 0.25][stat_level("graze") - 1]

func stat_detail(key: String) -> String:
	match key:
		"speed": return "最高 %.0f km/h\n长直道上，可以跑得更快。" % (max_speed*3.6)
		"acceleration": return "0 → %.0f km/h 约 %.2f 秒\n起步、碰慢后，更快恢复速度。" % [minf(max_speed*3.6,80.0),minf(max_speed,80.0/3.6)/acceleration]
		"turn": return "转向灵活度 %d / 5\n相同车速下，更快转过弯道。" % stat_level(key)
		"graze": return "轻擦护栏减速 %.0f%%\n减轻侧碰减速，更快恢复；正面撞墙仍会停下。" % (graze_speed_loss*100)
		"nitro": return "喷射 %.1f 秒 · 结束后回充 %.0f 秒\n加速更持久，适合在直道使用。" % [boost_duration,boost_cooldown]
	return ""

func validation_errors() -> PackedStringArray:
	var errors := PackedStringArray()
	if id.is_empty() or display_name.is_empty():
		errors.append("Vehicle id/name must not be empty")
	if not is_finite(max_speed) or not is_finite(acceleration) or not is_finite(steering_rate) or max_speed <= 0 or acceleration <= 0 or steering_rate <= 0:
		errors.append("Invalid vehicle handling: " + id)
	if not is_finite(graze_speed_loss) or graze_speed_loss < 0 or graze_speed_loss > 0.5:
		errors.append("Invalid graze resistance: " + id)
	if not is_finite(camera_distance) or camera_distance < 4.0 or camera_distance > 16.0 or not is_finite(camera_focus_height) or camera_focus_height < 0.0 or camera_focus_height > 3.0:
		errors.append("Invalid vehicle camera framing: " + id)
	if not collision_size.is_finite() or collision_size.x <= 0 or collision_size.y <= 0 or collision_size.z <= 0:
		errors.append("Invalid vehicle collision dimensions: " + id)
	if not is_finite(boost_multiplier) or not is_finite(boost_duration) or not is_finite(boost_cooldown) or boost_multiplier < 1 or boost_duration <= 0 or boost_cooldown <= 0:
		errors.append("Invalid boost settings: " + id)
	if not visual_scene_path.is_empty() and not ResourceLoader.exists(visual_scene_path):
		errors.append("Missing vehicle scene: " + visual_scene_path)
	return errors
