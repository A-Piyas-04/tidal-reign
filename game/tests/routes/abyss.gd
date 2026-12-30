extends RefCounted
## How the mission pilot goes down the trench: under the wreck, past the vents and
## through the ribs.

func steps() -> Dictionary:
	return {
		"descend": [
			["swim", Vector3(3, -36, 172), {"near": 2.0}], ["swim", Vector3(4, -48, 154), {"near": 2.0}], ["swim", Vector3(-3, -62, 128), {"near": 2.0}],
			["swim", Vector3(-7, -74, 105), {"near": 2.0}], ["swim", Vector3(-4, -83, 85), {"near": 2.0}]],
	}
