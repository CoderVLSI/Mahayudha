class_name AstraGestures
extends RefCounted
## How the hero moves when he invokes each astra. Played by HeroPoseModifier over the running clips.
## A key: time, right hand, left hand, where the bow's face looks, hips (offset), spine (pitch, yaw, roll in
## degrees, forward/left/right positive), right foot (offset). In the hero's own space: x right, y up, -z forward.
## `loose` is when the astra leaves; the game waits for it. `draw` nocks an arrow and pulls it until then.

const REST_R := Vector3(0.42, 1.12, -0.22)
const REST_L := Vector3(-0.42, 1.12, -0.26)
const F := Vector3(0, 0, -1)
const U := Vector3(0, 1, 0)

const ALL := {
	# A low lunge, the arrow dragged up out of the fire.
	"agneyastra": {"loose": 0.30, "draw": true, "keys": [
		[0.12, Vector3(0.30, 0.95, -0.10), Vector3(-0.15, 0.95, -0.62), Vector3(0, -0.45, -1), Vector3(0, -0.24, 0.05), Vector3(22, -24, 0), Vector3(0.05, 0, 0.30)],
		[0.30, Vector3(0.24, 1.38, 0.10), Vector3(-0.10, 1.36, -0.74), Vector3(0, 0.05, -1), Vector3(0, -0.20, 0.02), Vector3(-4, -30, 0), Vector3(0.05, 0, 0.36)],
		[0.44, Vector3(0.55, 1.45, 0.30), Vector3(-0.12, 1.42, -0.78), Vector3(0, 0.1, -1), Vector3(0, -0.16, -0.08), Vector3(2, -36, 0), Vector3(0.05, 0, 0.36)]]},
	# Both arms scoop the sea up from one side and throw it forward.
	"varunastra": {"loose": 0.32, "keys": [
		[0.14, Vector3(0.62, 0.72, 0.20), Vector3(0.10, 0.85, -0.10), Vector3(1, 0, -0.3), Vector3(0.06, -0.22, 0.04), Vector3(16, -48, -10), Vector3(0.10, 0, 0.12)],
		[0.32, Vector3(0.05, 1.45, -0.62), Vector3(-0.42, 1.50, -0.55), Vector3(-0.4, 0.2, -1), Vector3(-0.04, -0.08, -0.12), Vector3(-2, 26, 4), Vector3(0.10, 0, 0.20)],
		[0.50, Vector3(-0.20, 1.30, -0.66), Vector3(-0.68, 1.35, -0.32), Vector3(-1, 0.1, -0.5), Vector3(-0.05, -0.06, -0.12), Vector3(6, 40, 6), Vector3(0.10, 0, 0.20)]]},
	# The right hand rises as a cobra's hood, sways, and strikes.
	"nagastra": {"loose": 0.36, "keys": [
		[0.12, Vector3(0.34, 1.75, 0.02), Vector3(-0.42, 1.10, -0.30), Vector3(-0.3, 0, -1), Vector3(0, -0.05, 0.06), Vector3(-10, -16, 8), Vector3(0, 0, 0.10)],
		[0.25, Vector3(0.10, 1.88, 0.08), Vector3(-0.46, 1.12, -0.22), Vector3(-0.4, 0, -1), Vector3(0, -0.05, 0.10), Vector3(-14, 10, -8), Vector3(0, 0, 0.10)],
		[0.36, Vector3(0.10, 1.42, -0.78), Vector3(-0.50, 1.15, -0.02), Vector3(-0.6, 0, -1), Vector3(0, -0.16, -0.16), Vector3(20, 34, 0), Vector3(0, 0, 0.26)],
		[0.50, Vector3(0.12, 1.38, -0.74), Vector3(-0.50, 1.15, -0.02), Vector3(-0.6, 0, -1), Vector3(0, -0.14, -0.14), Vector3(18, 30, 0), Vector3(0, 0, 0.26)]]},
	# The bow is held up to the storm, then brought down.
	"indrastra": {"loose": 0.32, "keys": [
		[0.16, Vector3(0.46, 1.05, 0.10), Vector3(-0.22, 2.12, -0.18), Vector3(0, 1, -0.4), Vector3(0, 0.03, 0.03), Vector3(-16, 0, 6), Vector3(0.06, 0, 0.10)],
		[0.32, Vector3(0.12, 1.40, -0.72), Vector3(-0.22, 1.98, -0.36), Vector3(0, 0.7, -1), Vector3(0, -0.08, -0.08), Vector3(8, 20, 0), Vector3(0.06, 0, 0.22)],
		[0.48, Vector3(0.14, 1.22, -0.72), Vector3(-0.30, 1.72, -0.52), Vector3(0, 0.4, -1), Vector3(0, -0.12, -0.10), Vector3(14, 24, 0), Vector3(0.06, 0, 0.22)]]},
	# Hands joined in prayer, then everything is opened to it.
	"brahmastra": {"loose": 0.40, "keys": [
		[0.14, Vector3(0.045, 1.34, -0.30), Vector3(-0.075, 1.32, -0.30), Vector3(-1, 0, -0.2), Vector3(0, -0.10, 0.02), Vector3(16, 0, 0), Vector3(0, 0, 0)],
		[0.27, Vector3(0.045, 1.42, -0.32), Vector3(-0.075, 1.40, -0.32), Vector3(-1, 0, -0.2), Vector3(0, -0.12, 0.02), Vector3(10, 0, 0), Vector3(0, 0, 0)],
		[0.40, Vector3(0.62, 1.92, -0.22), Vector3(-0.62, 1.92, -0.22), Vector3(-0.3, 0.6, -1), Vector3(0, 0.03, -0.04), Vector3(-20, 0, 0), Vector3(0, 0, 0)],
		[0.62, Vector3(0.70, 1.80, -0.20), Vector3(-0.70, 1.80, -0.20), Vector3(-0.3, 0.4, -1), Vector3(0, 0.01, -0.04), Vector3(-16, 0, 0), Vector3(0, 0, 0)]]},
	# Fingers to the third eye, then the open palm.
	"pashupatastra": {"loose": 0.36, "keys": [
		[0.15, Vector3(0.10, 1.80, -0.24), Vector3(-0.60, 1.00, 0.05), Vector3(-0.5, 0, -1), Vector3(0, -0.10, 0.06), Vector3(4, -10, 0), Vector3(0.12, 0, 0.10)],
		[0.25, Vector3(0.14, 1.78, -0.18), Vector3(-0.62, 0.98, 0.08), Vector3(-0.5, 0, -1), Vector3(0, -0.14, 0.10), Vector3(-6, -22, 0), Vector3(0.12, 0, 0.16)],
		[0.36, Vector3(0.10, 1.48, -0.82), Vector3(-0.60, 1.05, 0.22), Vector3(-0.8, 0, -0.6), Vector3(0, -0.20, -0.16), Vector3(12, 38, 0), Vector3(0.12, 0, 0.38)],
		[0.54, Vector3(0.10, 1.48, -0.80), Vector3(-0.60, 1.05, 0.22), Vector3(-0.8, 0, -0.6), Vector3(0, -0.18, -0.14), Vector3(10, 36, 0), Vector3(0.12, 0, 0.38)]]},
	# The bow lies flat and five are let go in one sweep.
	"narayanastra": {"loose": 0.28, "draw": true, "flat": true, "keys": [
		[0.10, Vector3(0.20, 1.30, -0.05), Vector3(-0.12, 1.22, -0.62), Vector3(0.4, 0, -1), Vector3(0, -0.08, 0.04), Vector3(4, -26, -6), Vector3(0.08, 0, 0.16)],
		[0.28, Vector3(0.30, 1.32, 0.12), Vector3(-0.06, 1.26, -0.74), Vector3(0, 0.02, -1), Vector3(0, -0.10, 0.02), Vector3(0, -32, -8), Vector3(0.08, 0, 0.20)],
		[0.46, Vector3(0.70, 1.40, 0.05), Vector3(-0.34, 1.28, -0.66), Vector3(-0.5, 0, -1), Vector3(0, -0.08, -0.04), Vector3(2, 4, 6), Vector3(0.08, 0, 0.20)]]},
	# Hurled like a hammer.
	"vajrastra": {"loose": 0.34, "keys": [
		[0.20, Vector3(0.36, 1.98, 0.30), Vector3(-0.36, 1.45, -0.56), Vector3(-0.3, 0.2, -1), Vector3(0, -0.02, 0.14), Vector3(-24, -30, 6), Vector3(0.08, 0, 0.26)],
		[0.34, Vector3(0.16, 1.62, -0.72), Vector3(-0.52, 1.08, -0.05), Vector3(-0.6, 0, -1), Vector3(0, -0.14, -0.18), Vector3(20, 30, -4), Vector3(0.08, 0, 0.36)],
		[0.48, Vector3(-0.10, 0.92, -0.62), Vector3(-0.52, 1.02, 0.05), Vector3(-0.6, 0, -1), Vector3(0, -0.20, -0.20), Vector3(36, 40, -4), Vector3(0.08, 0, 0.36)]]},
	# Arms wind a circle and push the air away.
	"vayavyastra": {"loose": 0.32, "keys": [
		[0.11, Vector3(0.64, 1.50, 0.02), Vector3(-0.58, 0.92, -0.20), Vector3(-0.8, -0.2, -1), Vector3(0.03, -0.08, 0.05), Vector3(0, -30, 8), Vector3(0.10, 0, 0.10)],
		[0.22, Vector3(0.18, 1.98, 0.02), Vector3(-0.10, 0.98, -0.40), Vector3(0.4, -0.3, -1), Vector3(0, -0.10, 0.08), Vector3(-10, 0, 0), Vector3(0.10, 0, 0.14)],
		[0.32, Vector3(0.24, 1.42, -0.78), Vector3(-0.26, 1.38, -0.76), Vector3(0, 0, -1), Vector3(0, -0.18, -0.14), Vector3(14, 0, 0), Vector3(0.10, 0, 0.32)],
		[0.52, Vector3(0.40, 1.40, -0.70), Vector3(-0.42, 1.36, -0.68), Vector3(-0.2, 0, -1), Vector3(0, -0.16, -0.12), Vector3(12, 0, 0), Vector3(0.10, 0, 0.32)]]},
	# Arms open as wings and beat once.
	"garudastra": {"loose": 0.34, "keys": [
		[0.20, Vector3(0.80, 1.95, 0.05), Vector3(-0.80, 1.95, 0.05), Vector3(-0.8, 0.8, -0.6), Vector3(0, 0.05, 0.04), Vector3(-18, 0, 0), Vector3(0.04, 0, 0.06)],
		[0.34, Vector3(0.70, 1.02, -0.32), Vector3(-0.70, 1.02, -0.32), Vector3(-0.5, -0.1, -1), Vector3(0, -0.20, -0.08), Vector3(24, 0, 0), Vector3(0.04, 0, 0.26)],
		[0.52, Vector3(0.62, 1.10, -0.10), Vector3(-0.62, 1.10, -0.10), Vector3(-0.5, 0, -1), Vector3(0, -0.10, -0.06), Vector3(12, 0, 0), Vector3(0.04, 0, 0.22)]]},
	# The sun is lifted on the open hand and laid on the string.
	"suryastra": {"loose": 0.36, "keys": [
		[0.20, Vector3(0.18, 2.12, -0.06), Vector3(-0.50, 1.05, -0.22), Vector3(-0.4, 0, -1), Vector3(0, 0.04, 0.02), Vector3(-18, -8, 0), Vector3(0.04, 0, 0.06)],
		[0.36, Vector3(0.12, 1.50, -0.80), Vector3(-0.34, 1.34, -0.56), Vector3(-0.1, 0.1, -1), Vector3(0, -0.10, -0.14), Vector3(8, 22, 0), Vector3(0.04, 0, 0.24)],
		[0.52, Vector3(0.18, 1.44, -0.76), Vector3(-0.40, 1.30, -0.52), Vector3(-0.1, 0.1, -1), Vector3(0, -0.08, -0.12), Vector3(6, 18, 0), Vector3(0.04, 0, 0.24)]]},
	# Knee up, stamp, and the mountain is heaved into the air.
	"parvatastra": {"loose": 0.36, "keys": [
		[0.15, Vector3(0.50, 1.30, -0.15), Vector3(-0.50, 1.30, -0.15), Vector3(-0.5, 0, -1), Vector3(-0.05, 0.03, 0.02), Vector3(-6, 0, 4), Vector3(0.04, 0.48, -0.30)],
		[0.24, Vector3(0.40, 0.72, -0.40), Vector3(-0.40, 0.72, -0.40), Vector3(-0.4, -0.4, -1), Vector3(0, -0.30, -0.02), Vector3(34, 0, 0), Vector3(0.10, 0, -0.16)],
		[0.40, Vector3(0.42, 2.02, -0.24), Vector3(-0.42, 2.02, -0.24), Vector3(-0.4, 0.9, -0.8), Vector3(0, 0.02, 0.02), Vector3(-18, 0, 0), Vector3(0.10, 0, -0.10)],
		[0.60, Vector3(0.46, 1.96, -0.20), Vector3(-0.46, 1.96, -0.20), Vector3(-0.4, 0.9, -0.8), Vector3(0, 0.0, 0.02), Vector3(-15, 0, 0), Vector3(0.10, 0, -0.10)]]},
	# A handful of petals, blown from the palm.
	"sammohanastra": {"loose": 0.36, "keys": [
		[0.18, Vector3(0.07, 1.50, -0.34), Vector3(-0.50, 1.00, -0.02), Vector3(-0.6, 0, -1), Vector3(0, -0.03, 0.04), Vector3(4, 14, 5), Vector3(0, 0, 0.06)],
		[0.36, Vector3(0.10, 1.52, -0.66), Vector3(-0.56, 1.06, 0.08), Vector3(-0.8, 0, -0.8), Vector3(0, -0.05, -0.10), Vector3(14, 10, 4), Vector3(0, 0, 0.14)],
		[0.60, Vector3(0.48, 1.50, -0.56), Vector3(-0.58, 1.08, 0.08), Vector3(-0.8, 0, -0.8), Vector3(0, -0.04, -0.08), Vector3(6, -14, -4), Vector3(0, 0, 0.14)]]},
	# Leaning back, the bow bent at the sky.
	"bhargavastra": {"loose": 0.32, "draw": true, "keys": [
		[0.12, Vector3(0.20, 1.30, -0.10), Vector3(-0.18, 1.62, -0.50), Vector3(0, 0.6, -1), Vector3(0, -0.08, 0.06), Vector3(-8, -24, 0), Vector3(0.08, 0, 0.20)],
		[0.32, Vector3(0.24, 1.40, 0.14), Vector3(-0.14, 2.02, -0.40), Vector3(0, 1.4, -1), Vector3(0, -0.14, 0.08), Vector3(-24, -28, 0), Vector3(0.08, 0, 0.30)],
		[0.50, Vector3(0.52, 1.30, 0.32), Vector3(-0.14, 2.06, -0.42), Vector3(0, 1.4, -1), Vector3(0, -0.10, 0.08), Vector3(-26, -34, 0), Vector3(0.08, 0, 0.30)]]},
	# Karna's spear: a long run-up of the whole body, thrown once.
	"vasavishakti": {"loose": 0.42, "keys": [
		[0.26, Vector3(0.46, 1.84, 0.50), Vector3(-0.28, 1.62, -0.66), Vector3(-0.2, 0.3, -1), Vector3(0, -0.10, 0.22), Vector3(-22, -46, 8), Vector3(0.06, 0, 0.36)],
		[0.42, Vector3(0.14, 1.72, -0.80), Vector3(-0.52, 1.10, 0.10), Vector3(-0.8, 0, -0.6), Vector3(0, -0.20, -0.28), Vector3(22, 44, -4), Vector3(0.06, 0, 0.44)],
		[0.62, Vector3(-0.14, 1.00, -0.70), Vector3(-0.52, 1.10, 0.18), Vector3(-0.8, 0, -0.6), Vector3(0, -0.24, -0.30), Vector3(34, 54, -4), Vector3(0.06, 0.03, 0.44)]]},
	# Down to the earth on one hand, then the four heads are sent up.
	"brahmashirsha": {"loose": 0.42, "keys": [
		[0.20, Vector3(0.16, 0.34, -0.52), Vector3(-0.52, 0.95, -0.05), Vector3(-0.6, 0.2, -1), Vector3(0, -0.46, 0.02), Vector3(44, 14, 0), Vector3(0.08, 0, 0.42)],
		[0.30, Vector3(0.18, 0.42, -0.50), Vector3(-0.52, 0.98, -0.05), Vector3(-0.6, 0.2, -1), Vector3(0, -0.44, 0.02), Vector3(40, 10, 0), Vector3(0.08, 0, 0.42)],
		[0.44, Vector3(0.36, 2.10, -0.18), Vector3(-0.58, 1.90, -0.16), Vector3(-0.4, 0.9, -0.7), Vector3(0, 0.02, 0.0), Vector3(-24, -6, 0), Vector3(0.08, 0, 0.16)],
		[0.66, Vector3(0.42, 2.02, -0.14), Vector3(-0.60, 1.84, -0.14), Vector3(-0.4, 0.9, -0.7), Vector3(0, 0.0, 0.0), Vector3(-20, -6, 0), Vector3(0.08, 0, 0.16)]]},
}


## Seconds between the button and the astra leaving.
static func windup(id: String) -> float:
	return ALL.get(id, {}).get("loose", 0.3)


static func length(id: String) -> float:
	return float(ALL[id]["keys"][-1][0]) + 0.28


## Every channel at a moment, as an array in key order (without the time).
static func sample(id: String, t: float) -> Array:
	var keys: Array = ALL[id]["keys"]
	var last: Array = [0.0, REST_R, REST_L, F, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for k: Array in keys:
		if t < k[0]:
			var s: float = (t - last[0]) / (k[0] - last[0])
			# Strikes speed up into the pose; the rest eases.
			s = s * s * (3.0 - 2.0 * s) if k[0] < windup(id) - 0.01 or k[0] > windup(id) + 0.05 else pow(s, 1.7)
			var out := []
			for i in range(1, 7):
				out.append((last[i] as Vector3).lerp(k[i], s))
			return out
		last = k
	return last.slice(1)
