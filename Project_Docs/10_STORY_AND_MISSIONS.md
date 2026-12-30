# 10 — Story and Missions

**Status:** provisional. All names are placeholders until the owner locks them. Names live only in
`CharacterProfile` resources. Voiced lines never speak a character's name, so renaming needs no re-recording.

## Cast (id -> provisional display name)

| id | Name | Role |
|---|---|---|
| protagonist_female | Maris Vael | Playable |
| protagonist_male | Kai Vael | Playable, same story and lines |
| mentor | Dr. Ines Calloway | Radio voice. Left the facility; knows what it did |
| director | Aldous Renn | Runs Blackwater. Heard over loudspeakers |
| operative | Operative | Armed marine security |
| sovereign | The Sovereign | Ancient deep-sea leviathan. Final boss |

Organisation: Meridian Deepworks. Place: Blackwater Island.

## Premise

Meridian found a leviathan whose song moves the tides. They bolted a control harness, the Crown, to its
skull to steer the sea and hold coastlines to ransom. The Crown is driving it mad and the storms are growing.
The protagonist was pulled from the same water as a child and has carried its gift ever since. They come to
Blackwater to stop the storms, learn that the creature is a prisoner, and must break the Crown in a fight
the creature cannot help but wage. Freed, it returns the sea's calm and leaves the tide in their keeping.

## Chapters

### Chapter 1 — Landfall (scene `island`, 6 min) — sunrise after a storm
1. Wake on the beach. Move, look, jump. Reach the wrecked lifeboat.
2. Climb the shore path over rocks to the headland. Sprint and jump.
3. Interact with the radio. Mentor makes contact. Objective: silence the three tide beacons offshore.

### Chapter 2 — Open Water (same scene, 8 min)
4. Run into the sea and surf. Learn surface sprint and water launch.
5. Reach and shut down beacons A, B and C on sea stacks. Each needs a different traversal: a surf run through
   buoy gates, a launch up onto a ledge, a dive through a sea arch. Collectibles reward detours.

### Chapter 3 — The Reef (same scene, underwater, 8 min)
6. Dive to the reef. Swim through the kelp and wreck. Learn dash.
7. Touch the resonance shrine: unlocks Hydro Shot. Shoot three crystal targets.
8. First razorfins attack: 2, then 3. Follow the cave to the lagoon.

### Chapter 4 — The Outpost (same scene, 9 min)
9. Surface in the lagoon beside Meridian's pier outpost. Unlock Tidal Blade; first operatives, in twos.
10. Hydro Shield unlocks when the first riflemen fire from cover. Clear the yard: three small waves with a
    flanking water route.
11. Take the keycard, open the sea gate, enter the intake tunnel.

### Chapter 5 — Blackwater Facility (scene `facility`, 10 min)
12. Flooded intake, then the pump hall. Sentinel drones appear. Vortex unlocks at the pump core.
13. Laboratory ring: recordings reveal the Sovereign is a prisoner. Water Grasp unlocks; use it to pull
    breaker levers and throw canisters.
14. Overload the containment pumps (three valves, mixed enemies). The director floods the ring. Swim out.

### Chapter 6 — The Resolute (scene `ship`, 7 min) — storm, night
15. The control ship is leaving with the Crown's transmitter. Surf through the swell to board it.
16. Fight up the tilting deck to the mast and destroy the transmitter. The ship breaks up; dive as it sinks.

### Chapter 7 — The Sovereign (scene `abyss`, 10 min)
17. Descend past the wreck to the trench arena.
18. Boss, three phases, one Crown pylon broken at the end of each.

### Chapter 8 — Slack Tide (cutscene and credits, 2 min)
19. The Sovereign surfaces at dawn beside the protagonist. Far below, six other voices answer.

## Boss: the Sovereign

| Phase | Health band | Attacks | Opening |
|---|---|---|---|
| 1 The Leash | 100-66% | Lunge bite, tail sweep, homing sound orbs | Stunned 5 s after a missed lunge hits a pillar |
| 2 The Storm | 66-33% | Adds whirlpool drag and falling debris | Vortex or Grasp on a loose pylon cable |
| 3 The Crown | 33-0% | Faster chains, sweeping resonance beam with safe gaps | Beam overheats the Crown for 6 s |

Every attack has a telegraph of at least 0.7 s with its own sound and glow. No unavoidable damage.

## Dialogue

The full script is `game/resources/dialogue/lines.json`. Subtitles always show.
