"""Shape recipes: MakeHuman macro settings and sculpt targets per character.

A target name without a leading l-/r- side is applied as written; names in
SIDED form ("eyes/%-eye-scale-incr") are applied to both sides.
"""

HEROES = {
    "hero_female": {
        "height": 1.77,
        "macro": dict(gender=0.0, age=0.5, muscle=0.68, weight=0.42, proportions=1.0, height=0.62,
                      cupsize=0.52, firmness=0.9, race=dict(asian=0.0, caucasian=1.0, african=0.0)),
        "targets": {
            # Face: oval, high cheekbones, tapered jaw, large eyes, full lips, small straight nose.
            "head/head-oval": 0.45, "head/head-fat-decr": 0.25, "head/head-scale-horiz-decr": 0.15,
            "eyes/%-eye-scale-incr": 0.42, "eyes/%-eye-corner2-up": 0.45, "eyes/%-eye-height2-decr": 0.35, "eyes/%-eye-height1-decr": 0.25,
            "eyes/%-eye-height3-decr": 0.15,
            "cheek/%-cheek-bones-incr": 0.45, "cheek/%-cheek-inner-decr": 0.2, "cheek/%-cheek-volume-decr": 0.35,
            "chin/chin-triangle": 0.35, "chin/chin-width-decr": 0.25, "chin/chin-prominent-incr": 0.2,
            "nose/nose-scale-horiz-decr": 0.4, "nose/nose-width1-decr": 0.35, "nose/nose-point-width-decr": 0.45,
            "nose/nose-width3-decr": 0.35, "nose/nose-base-up": 0.15, "nose/nose-volume-decr": 0.2,
            "nose/nose-hump-decr": 0.3,
            "mouth/mouth-lowerlip-volume-incr": 0.55, "mouth/mouth-upperlip-volume-incr": 0.5,
            "mouth/mouth-lowerlip-height-incr": 0.35, "mouth/mouth-upperlip-height-incr": 0.4,
            "mouth/mouth-cupidsbow-incr": 0.35, "mouth/mouth-angles-up": 0.1,
            "eyebrows/eyebrows-angle-up": 0.25,
            "neck/neck-scale-horiz-decr": 0.15, "neck/neck-scale-vert-incr": 0.3,
            # Body: tall, long-legged swimmer.
            "upperlegs-height-incr@legs": 0.25, "lowerlegs-height-incr@legs": 0.25,
            "torso/measure-waist-circ-decr": 0.3, "torso/torso-vshape-incr": 0.2,
            "buttocks/buttocks-volume-incr": 0.1, "stomach/stomach-tone-incr": 0.6,
            "torso/measure-shoulder-dist-incr": 0.2, "hip/hip-scale-horiz-incr": 0.1,
        },
        "eyebrows": "eyebrow002", "eyelashes": "eyelashes02", "skin": "young_caucasian_female", "shoes": "shoes04",
    },
    "hero_male": {
        "height": 1.85,
        "macro": dict(gender=1.0, age=0.5, muscle=0.83, weight=0.52, proportions=1.0, height=0.62,
                      cupsize=0.5, firmness=0.5, race=dict(asian=0.0, caucasian=1.0, african=0.0)),
        "targets": {
            "head/head-rectangular": 0.25, "head/head-fat-decr": 0.35, "head/head-square": 0.15,
            "eyes/%-eye-scale-incr": 0.3, "eyes/%-eye-corner2-up": 0.15, "eyes/%-eye-height2-decr": 0.45, "eyes/%-eye-height1-decr": 0.3, "eyes/%-eye-height3-decr": 0.25,
            "cheek/%-cheek-bones-incr": 0.35, "cheek/%-cheek-volume-decr": 0.45,
            "chin/chin-prominent-incr": 0.3, "chin/chin-width-incr": 0.25, "chin/chin-bones-incr": 0.35,
            "chin/chin-cleft-incr": 0.15,
            "nose/nose-scale-horiz-decr": 0.2, "nose/nose-point-width-decr": 0.3, "nose/nose-width1-decr": 0.15,
            "nose/nose-hump-decr": 0.15,
            "mouth/mouth-lowerlip-volume-incr": 0.3, "mouth/mouth-upperlip-volume-incr": 0.15,
            "eyebrows/eyebrows-angle-up": 0.2, "eyebrows/eyebrows-trans-forward": 0.3,
            "eyebrows/eyebrows-trans-down": 0.3,
            "neck/neck-scale-horiz-incr": 0.15, "neck/neck-scale-vert-incr": 0.15,
            "upperlegs-height-incr@legs": 0.2, "lowerlegs-height-incr@legs": 0.2,
            "torso/torso-vshape-incr": 0.4, "torso/torso-muscle-pectoral-incr": 0.2,
            "torso/torso-muscle-dorsi-incr": 0.2, "torso/measure-shoulder-dist-incr": 0.2,
            "torso/measure-waist-circ-decr": 0.25, "stomach/stomach-tone-incr": 0.7,
        },
        "eyebrows": "eyebrow012", "eyelashes": "eyelashes01", "skin": "young_caucasian_male", "shoes": "shoes04",
    },
}
HEROES["operative"] = {
    "height": 1.84,
    "macro": dict(gender=1.0, age=0.6, muscle=0.75, weight=0.6, proportions=0.8, height=0.6,
                  cupsize=0.5, firmness=0.5, race=dict(asian=0.0, caucasian=1.0, african=0.0)),
    "targets": {"torso/torso-vshape-incr": 0.2},
    "eyebrows": "eyebrow012", "eyelashes": "eyelashes01", "skin": "young_caucasian_male", "shoes": "shoes04",
}
