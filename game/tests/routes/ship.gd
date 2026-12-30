extends RefCounted
## How the mission pilot takes the Resolute.

func steps() -> Dictionary:
	return {
		"chase": [["run", Vector3(0, 0, 336), {"limit": 8.0}]],
		"board": [["run", Vector3(0, 0, 62)], ["launch", Vector3(0, 0, 51), {"near": 2.0, "to": Vector3(0, 6, 34)}], ["go", Vector3(0, 6, 34), {"limit": 8.0}], ["go", Vector3(0, 6, 31), {"limit": 5.0}]],
		"mast": [["nav_to", Vector3(3.0, 6, 2.0)]],
		"dive": [["nav_to", Vector3(6.4, 6, 2.6)], ["jump", Vector3(6.9, 6, 2.6), {"near": 0.5, "limit": 3.0, "to": Vector3(16, 0, 2)}], ["swim", Vector3(24, -8, 0)], ["swimfast", Vector3(38, -32, -6)]],
	}
