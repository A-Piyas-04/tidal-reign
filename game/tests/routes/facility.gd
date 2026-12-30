extends RefCounted
## How the mission pilot crosses the facility.

func steps() -> Dictionary:
	return {
		"intake": [["swim", Vector3(0, -5, 50)], ["swim", Vector3(0, -5, 26)]],
		"core": [["swim", Vector3(-6, -1.5, 15), {"limit": 8.0}], ["nav", "PumpHall/Core", {"limit": 40.0}]],
		"lab": [["nav", "Zones/Lab"]],
		"recording_1": [["nav", "Lab/Recorder1"]],
		"recording_2": [["nav", "Lab/Recorder2"]],
		"breakers": [["nav_to", Vector3(13.8, 0, -30.6)], ["grasp", "Lab/Breaker1"], ["nav_to", Vector3(13.8, 0, -39.6)], ["grasp", "Lab/Breaker2"]],
		"valve_1": [["nav", "Containment/Valve1"]],
		"valve_2": [["nav", "Containment/Valve2"]],
		"valve_3": [["nav", "Containment/Valve3"]],
		"escape": [["wait", 12.0], ["swim", Vector3(-6, 6, -86), {"limit": 15.0}], ["swim", Vector3(0, 5, -91), {"limit": 10.0}], ["swim", Vector3(0, 5, -100)], ["swimfast", Vector3(0, 6, -134)]],
	}
