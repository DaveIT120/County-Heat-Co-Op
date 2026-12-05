# County Heat Co-Op gameplay guide

The game runs in Godot 4.3 or later with the Compatibility renderer. Open `project.godot` or run `Start Game.bat`. The latter accepts `GODOT_EXE` when you keep Godot in a custom location.

## Controls

| Action | Default |
|---|---|
| Move, look, jump | WASD, mouse, Space |
| Sprint or boost forward in flight | Hold Shift |
| First / third person, shoulder view | V, B |
| Main menu, co-op menu, command chat | Esc, Tab, T or / |
| Use the object under the crosshair | E |
| Inventory, draw or stow pistol | I, H |
| Primary, secondary and throwable HUD slots | 1, 2, 3 |
| Fire, reload, inspect, customize | Left mouse, R, F, G |
| Drive, brake | WASD, X |

Use **Einstellungen → Tastenbelegung** to change defaults. `keybindings.gd` registers gameplay actions and saves them in `user://keybindings.cfg`. New actions must have a default, show up in the binding UI, and use `InputMap` rather than a hard-coded input event. New defaults that collide with an existing saved key receive a free key while the saved choice is preserved. Debug builds also expose the **F4** damage preview.

## Movement, camera, and rigs

`player.gd` owns the local camera and movement. Input is relative to camera yaw and moves the character immediately while the body turns smoothly. Head yaw is independent up to 80° per side. The three third-person presets share a collision-aware spring arm. Walk speed is 6 m/s and sprint speed is 9.5 m/s. Holding Sprint applies to movement on the ground and in the air; the animation distinguishes grounded strides from airborne poses.

`crew_model.gd` builds the world avatar. It blends walk and run cadence using measured speed, keeps the stride phase through turns, and layers in look direction, takeoff, seated posture, and weapon gestures. The authoritative player's motion samples carry head and body direction, planar velocity, seat blend and weapon action. Remote players interpolate those values.

`first_person_rig.gd` draws hands and held gear in a transparent 3D viewport. Empty hands sway in opposite phases with the current gait. Weapon actions animate the gun, hands, slide or magazine in the same rig. In customization, the background shader runs below the rig and the menu renders above it. Closing customization restores the camera the player was previously using.

## Inventory and loot

`field_inventory.gd` defines item IDs, labels and stack sizes. Each player owns six slots. A pistol uses a slot even while equipped and ammunition stacks to 24. Installed parts are stored on the pistol and free their inventory slot. Removing a part returns it to inventory only when there is room. Removing an extended magazine also returns any excess loaded rounds instead of deleting them.

`field_site.gd` places the supply table, its loot, the sedan and the reactive targets near spawn. Register new loot through `_add_loot` with an item ID, starting quantity, world model and gaze collider. Pickups belong to each player for the current session, so both co-op players can collect their starting gear. Inventory, attachments and first-pickup history reset when a session is restarted.

## Weapon template

Use the County Pistol as the reference for a new firearm:

1. Define the gun and ammunition in the item catalog with stack limits. Add a specification like `pistol_spec.gd` for the asset, magazine capacity, supported slots, timings, range and balance. Give the world model and viewmodel a shared geometry source or matching mounts. The magazine and slide have separate pivots.
2. Register a pickup model and interaction area in the level. Extend the gear controller to dispatch the new item ID. Store first-acquisition state per weapon ID. The first successful pickup must equip the gun and **force the pickup cinematic**, even from third person. It temporarily takes over first-person framing and locks movement and weapon input. Restore the previous camera and input when the sequence finishes.
3. Give the gun an inspect animation, a reload animation and shot feedback. Animate the magazine and support hand during reload. Transfer rounds from the inventory exactly once, when reload finishes. Check reserve ammo, loaded ammo and the active action before firing or reloading. The existing hit path is used by the steel targets and has co-op hit feedback.
4. Define supported parts and their install/removal rules. The pistol exposes a sight/visor, magazine and barrel. Its reflex sight tightens spread, extended magazine increases capacity from 12 to 18, and compensator reduces view kick. Customize in a forced first-person presentation with the world blurred and the held model drawn above the blur. Update visible meshes and gameplay state in the same change.
5. Test first pickup from both camera modes, repeated equip without replaying pickup, a partially used and empty magazine, no reserve ammo, a full backpack, part removal with excess rounds, and closing inspection or customization. In co-op, verify the other player sees the relevant action.

The current pistol can shoot the steel plates. The prototype does not yet include combat NPCs or friendly fire.

## Vehicle template

`field_car.gd` is the County Sedan reference. Place vehicle geometry and collision near ground level, then author a driver door pivot, a seated camera point, and entry, exit and dashboard targets. The shared interaction action runs from the crosshair and verifies the hit is within reach. Point at the ignition, lights, radio or inside handle and use **E**. The first-person cabin has lit instruments, animated steering and hands, engine audio, two music loops and an off position.

The driver follows a curved route through the swinging door on entry and exit, blending the player's seated pose throughout. The host owns the vehicle transform, validates driver ownership and seat availability, and accepts driving input only from the current driver. Vehicle state and steering effects update for the other peer. The driver must stop before getting out, and leaving the session releases the seat. The prototype sedan has one usable driver seat.

## World, HUD, and multiplayer

- `county_landscape.gd`, `county_ground.gdshader`, and `county_roads.gd` build the terrain, woods, roads and viaduct. Use the landscape ground-height sample to place new points of interest.
- `hud.gd` tracks local health, the active slot, ammunition, throwables and directional hit feedback. Update it from gameplay state. Its values are presentation, except for the reserved primary slot still used by the cheat preview.
- `coop.gd` manages host and guest, player spawning and menus. ENet uses UDP 7000. Use the host's Hamachi IPv4 address or `127.0.0.1` for two copies on one machine. Use the same build on both peers.
- `cheat_chat.gd` supports local command completion, reserve supplies and flight. Do not treat the command editor as an inventory or multiplayer authority.
- Verify features in the normal scene, then test both host and guest before publishing. See the [shared Git workflow](AGENTS.md).
