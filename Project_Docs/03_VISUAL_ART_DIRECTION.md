# 03 — Visual Art Direction

## 1. Chosen direction

**Premium stylized hybrid 3D.**

The game should feel detailed, polished, and believable without aiming for photorealism. Avoid both simplistic low-poly placeholder aesthetics and generic “realistic asset pack” assembly.

Visual target:
- Natural but art-directed proportions.
- Expressive, well-modelled characters.
- Detailed clothing, armour, props, and creatures.
- Rich environment composition.
- High-quality material response.
- Deliberate lighting and colour grading.
- Cohesive stylization across characters, environments, water, UI, and VFX.

The visual style should be internally consistent. Do not mix cartoon characters with photorealistic scenery unless a deliberate art test proves the combination works.

## 2. Art direction rules

### Characters
- Clean silhouettes readable at gameplay distance.
- Believable anatomy and appealing proportions.
- Proper topology and deformation around shoulders, elbows, knees, hips, and face.
- Detailed but controlled materials.
- Avoid excessive glowing lines, random armour plates, or generic superhero costume tropes.
- Female and male protagonists should share the same design language and gameplay proportions where practical.
- Character selection should not imply different abilities or stats.

### Environments
- Strong composition and navigational readability.
- Layered foreground, midground, and background.
- Distinct land, surface, shallow-water, and deep-water visual identities.
- High-quality rocks, cliffs, vegetation, architecture, wreckage, and facility props.
- Reusable modular kits with consistent scale and texel density.
- Avoid repetitive tiling and visibly duplicated props.

### Materials
Use PBR workflow where appropriate:
- Albedo/base colour.
- Normal maps.
- Roughness maps.
- Metallic maps only where physically appropriate.
- Ambient occlusion maps where useful.
- Consistent texel density.
- Correct material scale.
- Avoid overly shiny materials and noisy roughness.

### Water
Water is a signature visual feature.
- Layered wave detail.
- Readable highlights.
- Controlled reflections.
- Foam and wake interaction.
- Depth-dependent colour and visibility.
- Underwater light attenuation.
- Bubbles, particles, and caustic-like effects where affordable.
- Water abilities must have a coherent visual language.

## 3. Lighting and post-processing vocabulary

Use these concepts intentionally:
- Physically Based Rendering (PBR).
- Normal mapping.
- Roughness and metallic response.
- Ambient occlusion.
- Global illumination.
- Reflection probes.
- Screen-space reflections.
- Bloom / glow.
- HDR.
- Tone mapping.
- Colour grading.
- Directional light.
- Area/local lights.
- Cascaded shadow maps.
- Contact shadows where appropriate.
- Volumetric fog.
- Depth fog.
- Underwater light attenuation.
- Caustics or caustic-like projected patterns.
- LOD and occlusion culling.

Do not enable all effects by default. Make comparison screenshots and profile performance.

## 4. Absolute no-motion-blur rule

Motion blur is prohibited in every scene and every quality preset. Do not add camera motion blur, post-process motion blur, object motion blur, or a motion-blur shader.

Use alternative speed cues:
- Character lean and pose.
- Animation acceleration.
- Particle trails.
- Water wake.
- Camera framing and controlled camera movement.
- Sound design.
- Brief, restrained hit-stop for major impacts.

## 5. Bloom and post-processing discipline

Bloom is allowed but restrained. It should emphasize bright water magic, highlights, and selected lights, not wash out the entire image.

Avoid:
- Excessive bloom.
- Over-saturated blue everywhere.
- Crushed blacks.
- Flat ambient lighting.
- Excessive sharpening.
- Heavy vignette.
- Excessive chromatic aberration.
- Noisy screen-space effects.
- Unreadable dark underwater scenes.

## 6. UI direction

UI must look designed, not like default debug controls or unstyled geometric placeholders.

Requirements:
- Consistent typography hierarchy.
- Clear icon family.
- Intentional spacing and alignment.
- Cohesive colour palette.
- Clear health and stamina indicators.
- Ability icons with cooldown/availability feedback.
- Legible text at 1080p and scalable resolution.
- Subtle transitions and feedback.
- No excessive decorative panels.
- Do not obscure the player or important combat information.

## 7. Asset quality gates

Before an asset enters the final build, check:
- Correct scale and orientation.
- Clean topology where deformation matters.
- UVs and material assignments.
- Texture resolution and compression.
- Normal map correctness.
- Rig and animation quality.
- Collision mesh quality.
- LOD or visibility strategy where needed.
- Licensing and source recorded.
- Visual consistency with the art bible.

## 8. Visual target approval

Create a small visual target scene before full asset production:
- One protagonist model.
- One small ocean section.
- One island cliff or beach section.
- One underwater rock/ruin section.
- One water projectile and splash.
- One human enemy.
- One lighting setup.

Use this scene to approve materials, lighting, water, character proportions, UI and post-processing before producing large quantities of content.
