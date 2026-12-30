"""Shape recipes: MakeHuman macro settings and sculpt targets per character.

A target name without a leading l-/r- side is applied as written; names in
SIDED form ("eyes/%-eye-scale-incr") are applied to both sides.
"""

HEROES = {
    "hero_female": {
        "height": 1.77,
        "macro": dict(gender=0.0, age=0.5, muscle=0.66, weight=0.42, proportions=1.0, height=0.62,
                      cupsize=0.92, firmness=0.80, race=dict(asian=0.0, caucasian=1.0, african=0.0)),
        "targets": {
            # Face: oval, high cheekbones, tapered jaw, calm level eyes, full lips, small straight nose.
            "head/head-oval": 0.45, "head/head-fat-decr": 0.2, "head/head-scale-horiz-decr": 0.10, "head/head-diamond": 0.12,
            "eyes/%-eye-scale-incr": 0.30, "eyes/%-eye-corner2-up": 0.62, "eyes/%-eye-corner1-down": 0.10, "eyes/%-eye-height2-decr": 0.34, "eyes/%-eye-height1-decr": 0.28,
            "eyes/%-eye-height3-decr": 0.06, "eyes/%-eye-bag-decr": 0.5, "eyes/%-eye-eyefold-angle-up": 0.25,
            "cheek/%-cheek-bones-incr": 0.60, "cheek/%-cheek-inner-decr": 0.1, "cheek/%-cheek-volume-decr": 0.25, "cheek/%-cheek-trans-up": 0.25,
            "chin/chin-triangle": 0.48, "chin/chin-width-decr": 0.42, "chin/chin-prominent-incr": 0.28, "chin/chin-bones-incr": 0.08,
            "nose/nose-scale-horiz-decr": 0.18, "nose/nose-width1-decr": 0.3, "nose/nose-point-width-incr": 0.10,
            "nose/nose-width3-decr": 0.10, "nose/nose-base-up": 0.20, "nose/nose-volume-decr": 0.2,
            "nose/nose-hump-decr": 0.3,
            "mouth/mouth-lowerlip-volume-incr": 0.10, "mouth/mouth-upperlip-volume-incr": 0.18,
            "mouth/mouth-lowerlip-height-decr": 0.12, "mouth/mouth-cupidsbow-incr": 0.35, "mouth/mouth-angles-up": 0.72, "mouth/mouth-scale-horiz-decr": 0.10,
            "eyebrows/eyebrows-angle-up": 0.15, "eyebrows/eyebrows-trans-down": 0.25, "eyebrows/eyebrows-trans-forward": 0.10,
            "neck/neck-scale-horiz-decr": 0.15, "neck/neck-scale-vert-incr": 0.25,
            # Body: tall, long-legged swimmer with a defined waist.
            "upperlegs-height-incr@legs": 0.25, "lowerlegs-height-incr@legs": 0.25,
            "torso/measure-waist-circ-decr": 0.62, "torso/measure-underbust-circ-decr": 0.35, "torso/torso-vshape-incr": 0.15,
            "buttocks/buttocks-volume-incr": 0.50, "stomach/stomach-tone-incr": 0.7, "pelvis/pelvis-tone-incr": 0.4,
            "torso/measure-shoulder-dist-incr": 0.2, "hip/hip-scale-horiz-incr": 0.32,
            "legs/%-upperleg-fat-incr": 0.10, "legs/%-upperleg-muscle-incr": 0.15, "legs/%-lowerleg-muscle-incr": 0.15,
            # Arms, hands, shoulders and back: soft and full, never stringy.
            "arms/%-upperarm-fat-incr": 0.46, "arms/%-lowerarm-fat-incr": 0.50, "arms/%-upperarm-shoulder-muscle-incr": 0.22, "arms/measure-upperarm-circ-incr": 0.20,
            "hands/measure-wrist-circ-incr": 0.26, "hands/%-hand-fingers-diameter-incr": 0.40, "hands/%-hand-scale-incr": 0.12, "torso/torso-muscle-dorsi-incr": 0.25,
            "stomach/stomach-navel-in": 0.7,
            "breast/breast-dist-decr": 0.15, "breast/breast-volume-vert-up": 0.25, "breast/breast-point-decr": 0.35, "breast/nipple-size-decr": 1.0, "breast/nipple-point-decr": 1.0,  # a smooth form under the cloth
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
