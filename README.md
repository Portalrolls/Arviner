# ARVINER — BODYCAM

A first-person body-camera tactical shooter prototype built with Godot 4.5.

## Current prototype

- First-person movement, sprinting, mouse look and camera bob.
- Body-camera post-processing: lens distortion, chromatic aberration, vignette and sensor noise.
- Three weapon slots: carbine, service pistol and breach shotgun.
- Separate ammo pools per weapon, reload timing, weapon inspection, recoil and muzzle flash.
- Health, damage feedback, grenade inventory and throwable timed grenades with area damage.
- Damageable range targets and hostile units that can damage the player.
- Procedurally assembled urban training range with cover, concrete-like surfaces, noise-based ground material and mixed lighting.
- Tactical HUD with health, ammo, grenade count, status and active weapon slot.
- Windows x86_64 build through GitHub Actions.

## Controls

| Input | Action |
|---|---|
| WASD | Move |
| Shift | Sprint |
| Mouse | Look |
| Left mouse | Fire |
| R | Reload |
| V | Inspect weapon |
| 1 / 2 / 3 | Select weapon slot |
| G | Throw grenade |
| Esc | Release mouse |

## Build

Open the project in Godot 4.5 or download the Windows executable from the latest successful Build Windows workflow artifact:

https://github.com/Portalrolls/Arviner/actions

The workflow validates the project, exports Arviner-BODYCAM.exe, and uploads it as Arviner-BODYCAM-Windows.

## Development status

This is an actively developed prototype, not a finished photorealistic commercial game. Current weapon meshes and map props are procedural blockout assets; the combat loop and animation hooks are being established before replacing them with detailed authored models, material maps, sound design, character rigs and finished levels.
