# ARVINER — BODYCAM

A Windows-first, first-person tactical body-camera game prototype built with Godot 4.

## Current development target
A grounded single-player prototype focused on camera behaviour, weapon handling, readable feedback and believable physical interaction.

## Technology
- Godot 4.x
- GDScript
- Windows x86_64 export
- GitHub Actions build pipeline

## Build locally
1. Install Godot 4.5 or a compatible Godot 4.x release.
2. Open `project.godot`.
3. Run the project.
4. For a Windows executable, install the matching export templates and use the Windows Desktop export preset.

## Controls
- WASD: move
- Mouse: look
- Left mouse: fire
- R: reload
- V: inspect weapon / magazine
- Shift: sprint
- Esc: release mouse

## Roadmap
- [x] Initial project structure
- [x] First-person movement and camera foundation
- [x] Weapon state / reload / inspection foundation
- [x] Body-camera post-processing controls
- [ ] Detailed weapon and magazine meshes
- [ ] Animation polish and audio
- [ ] Environment art and lighting pass
- [ ] Performance and Windows release validation

This is an evolving prototype. Realistic final visuals require authored or properly licensed 3D assets, materials, animation and sound; these are added in dedicated passes rather than represented as finished prematurely.
