class_name QualityProfile
extends RefCounted

const PROFILES := {
	"high": {"fps": 60, "scale": 1.0, "shadows": true, "decorations": 40},
}

# Old callers may still pass a saved quality ID; all resolve to the sole profile.
static func apply(viewport: Viewport, _id: String = "high") -> Dictionary:
	var profile: Dictionary = PROFILES.high.duplicate()
	Engine.max_fps = profile.fps
	viewport.scaling_3d_scale = profile.scale
	viewport.msaa_3d = Viewport.MSAA_4X
	return profile
