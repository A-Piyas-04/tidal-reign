# Asset Register

Every third-party or generated asset, with its source and licence.

| File or folder | Source | Author | Licence | Changes |
|---|---|---|---|---|
| assets/ui/fonts/Cinzel.ttf | https://github.com/google/fonts/tree/main/ofl/cinzel | The Cinzel Project Authors | SIL OFL 1.1 | None |
| assets/ui/fonts/Barlow-*.ttf | https://github.com/google/fonts/tree/main/ofl/barlow | The Barlow Project Authors | SIL OFL 1.1 | None |
| assets/ui/icons/*.svg, assets/ui/logo_wave.svg | Made for this project | Project | Project-owned | None |
| assets/audio/sfx/* | ElevenLabs text-to-sound v3 (paid Creator plan), prompts and generation ids in tools/art/audio/generated.json | Generated for this project | ElevenLabs terms (elevenlabs.io/terms-of-use 9 Oct 2026, sound-effects-terms): rights in output stay with the user, commercial use allowed on paid plans, only as part of a larger work such as a game, never resold or shared as stand-alone sounds | Cut, layered with our own synthesis and VSCO 2 CE notes, equalised, levelled, looped by tools/art/audio/build_sfx.py |
| assets/audio/ambience/* | Same service, plan and record as assets/audio/sfx | Generated for this project | Same terms as assets/audio/sfx | Takes joined into 50-75 s loops by tools/art/audio/build_ambience.py |
| assets/audio/voice/* | ElevenLabs text-to-speech v4 (paid Creator plan), stock premade voices: Lily (mentor), Daniel (director), Callum (operative), Sarah and Will (protagonist) | Generated for this project from our own script | ElevenLabs terms of use 9 Oct 2026: rights in output stay with the user, commercial use allowed on paid plans | Cut into lines, compressed, radio, loudspeaker, tape and headset effects by tools/art/audio/build_voice.py |
| assets/audio/music/* | Composed and rendered for this project by tools/art/audio/compose.py | Project | Project-owned; uses the samples in the next row and a few of the generated sounds above as texture | None |
| Orchestral samples inside assets/audio/music and some assets/audio/sfx | https://github.com/sgossner/VSCO-2-CE (VSCO 2 Community Edition) | Sam Gossner, Versilian Studios | CC0 1.0 | Selected notes, retuned and mixed. The samples stay in tools/downloads/vsco2ce and do not ship by themselves |
