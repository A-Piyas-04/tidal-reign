extends RefCounted
## How the mission pilot crosses the island.

func steps() -> Dictionary:
	return {
		"wake": [["go", Vector3(-30, 2, 98)]],
		"climb": [
			["go", Vector3(-24, 2, 94)], ["jump", Vector3(-24, 2, 89.0), {"near": 0.7, "to": Vector3(-24, 2, 83)}], ["jump", Vector3(-24, 2, 82.4), {"near": 0.7, "to": Vector3(-24, 2, 75)}],
			["jump", Vector3(-23.5, 2, 75.4), {"near": 0.7, "to": Vector3(-23, 2, 66)}], ["go", Vector3(-22, 2, 68)], ["go", Vector3(-17, 3, 64)], ["go", Vector3(-4, 7, 63)], ["go", Vector3(8, 11, 64)]],
		"run_out": [["run", Vector3(24, 11, 46)], ["run", Vector3(33, -1, 10)]],
		"beacon_a": [["run", Vector3(56, 1, -62)]],
		"beacon_b": [["run", Vector3(50, 0, -74)], ["run", Vector3(-10, 0, -96)], ["launch", Vector3(-24, 0, -98.5), {"near": 2.0}], ["go", Vector3(-38, 3, -100)]],
		"beacon_c": [
			["go", Vector3(-38.5, 3, -95.5), {"limit": 3.0}], ["go", Vector3(-47, 3, -95), {"limit": 4.0}], ["run", Vector3(-62, 0, -78)], ["swim", Vector3(-80, -7, -57), {"limit": 20.0}], ["swim", Vector3(-95, -8, -48.5), {"limit": 15.0}],
			["swim", Vector3(-108, -5, -41), {"limit": 15.0}], ["swim", Vector3(-111, 0, -38), {"limit": 8.0}], ["go", Vector3(-114, 1, -36), {"limit": 6.0}]],
		"dive": [
			["go", Vector3(-110, 0, -40), {"limit": 5.0}], ["swim", Vector3(-108, -7.5, -41), {"limit": 10.0}], ["swim", Vector3(-95, -8, -48.5), {"limit": 15.0}],
			["swimfast", Vector3(-80, -7, -60), {"limit": 15.0}], ["swimfast", Vector3(-92, -9, -92)]],
		"wreck": [["swim", Vector3(-97, -17.5, -102)], ["swim", Vector3(-97, -17.5, -113)], ["swim", Vector3(-94, -12, -127)], ["swim", Vector3(-88, -12, -138)], ["swim", Vector3(-83, -13, -146)]],
		"shrine": [["swim", Vector3(-68, -13, -146)]],
		"razorfins": [["swim", Vector3(-44, -13, -156)]],
		"cave": [["swim", Vector3(-8, -16.4, -160)], ["swim", Vector3(5, -16, -161)], ["swim", Vector3(15, -14.8, -165.5)], ["swim", Vector3(20, -13.4, -163)], ["swim", Vector3(22.8, -11, -157)], ["swim", Vector3(26.5, -8, -153.5)], ["swim", Vector3(33, -6.8, -152)], ["swim", Vector3(44, -5, -152)]],
		"lagoon": [["swim", Vector3(56, -0.5, -147)], ["go", Vector3(60, 0, -146)]],
		"keycard": [["nav", "Outpost/Keycard"]],
		"gate": [["nav", "Outpost/GateConsole"]],
		"intake": [["go", Vector3(119, 1.6, -154.3), {"limit": 4.0}], ["go", Vector3(119, 0, -158), {"limit": 3.0}], ["swim", Vector3(119, -4, -158), {"limit": 5.0}], ["wait", 3.0], ["swim", Vector3(128, -4, -158), {"limit": 8.0}]],
	}
