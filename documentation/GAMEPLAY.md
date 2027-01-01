# County Heat Co-Op gameplay guide

The game runs in Godot 4.3 or later with the Compatibility renderer. Open `project.godot` or run `Start Game.bat`. The launcher accepts `GODOT_EXE` when you keep Godot in a custom location. It checks Godot's asset imports before starting from source, including after a fresh clone or pull. If you launch Godot directly from the command line, run `godot --headless --path . --import` first. The generated `.godot` cache is local to each checkout.

## Controls

| Action | Default |
|---|---|
| Move, look, jump | WASD, mouse, Space |
| Sprint or boost forward in flight | Hold Shift |
| Toggle crouch / slide in the current movement direction | C / Ctrl |
| Open or close the county map | M |
| Open the phone and view transit lines, stops and live arrivals | P |
| Board or leave a stopped bus or tram | F at the open door |
| Show the nearby property's loot pool, or the property under the map cursor | L |
| Put on or remove the mask | Hold N |
| Aim through the sights | Hold right mouse |
| Increase or decrease optic magnification while aiming | Mouse wheel up or down |
| First / third person, shoulder view | V, B |
| Main menu, co-op menu, command chat | Esc, Tab, T or / |
| Use the object under the crosshair | F |
| Inventory, draw or stow pistol | I, H |
| Clothing and equipment | O |
| Primary, secondary, throwable, melee weapon and fists | 1, 2, 3, 4, 5 |
| Fire, aim, reload, inspect, customize | Left mouse, right mouse, R, F, G |
| Hold a selected inventory item | Double right-click |
| Drop a selected inventory stack | G in the inventory |
| Charge and throw one held supply item | Hold and release right mouse |
| Quick punch / heavy punch with empty hands | Click / hold left mouse |
| Block or parry with empty hands | Hold right mouse / raise guard just before impact |
| Drive, brake | WASD, X |
| Swim, rise and dive | WASD, Space, Ctrl |

Use **Einstellungen → Tastenbelegung** to change defaults. `keybindings.gd` registers gameplay actions and saves them in `user://keybindings.cfg`. New actions must have a default, show up in the binding UI, and use `InputMap` rather than a hard-coded input event. New defaults that collide with an existing saved key receive a free key while the saved choice is preserved. Debug builds also expose the **F4** damage preview.

## Transit and roads

Press **P** to raise the phone and select **Öffentlicher Verkehr**. Click a stop or right-click a destination. Pan and zoom with the county map controls. The journey planner shows walking distance to the recommended stop, estimated wait, travel time and total distance. Some journeys change services at Hauptbahnhof. Choosing a destination places a waypoint at the recommended boarding stop.

County transit includes city lines 11–20, trams T1–T4, the regional bus corridors, four regional trains and two express routes. City and regional buses pull into roadside bays with a raised waiting area. Press **F** by the open door to board for **$2**, then press **F** at a stop to step out onto the platform or curb. The host manages seats and fares in co-op. At Hauptbahnhof, take the central descent from the glass hall or enter through the automatic doors of the south pavilion. Six platform ramps connect the lower concourse with the train platforms on level −2. The four side stairways connect level 0 with the pedestrian deck over the streets. When boarding a train, select a wagon before paying. Regional trains have three or four wagons and express trains have seven to nine. The transit app shows the next in-game departure time and any delay. Trains stay at Hauptbahnhof for at least **22 seconds** and at outside stops for at least **11 seconds**. Cinematic sequences follow you to your seat and out onto the platform. During the ride, the banner shows the departure, next stop and estimated arrival, or the station you have reached. The chosen wagon has four to seven animated passengers in varied seats.

The county map shows transit routes, H stop symbols, emergency vehicles and transit vehicle headings. The minimap highlights the central bridge in grey. Stops have mounted nameplates and benches. City sidewalks follow both sides of the road as continuous physical meshes with lowered curbs at pedestrian crossings. They share the asphalt material settings and use a lighter color. NPC drivers reserve underground spaces and use separate lanes on the widened ramps. The station and the regional road portals use the same physical road and track geometry as their map positions. [FHWA pavement-marking conventions](https://mutcd.fhwa.dot.gov/pdfs/11th_Edition/mutcd11thedition.pdf#page=580) · [FHWA stop-line placement](https://mutcd.fhwa.dot.gov/pdfs/11th_Edition/mutcd11thedition.pdf#page=613)

## Movement, camera, and rigs

`player.gd` owns the local camera and movement. Input is relative to camera yaw and moves the character immediately while the body turns smoothly. Head yaw is independent up to 80° per side. The three third-person presets share a collision-aware spring arm. Walk speed is 6 m/s and sprint speed is 9.5 m/s. Holding Sprint applies to movement on the ground and in the air; the animation distinguishes grounded strides from airborne poses.

While aiming in third person, the body faces the camera's aim heading and can backpedal or strafe. On release the body turns toward the movement direction again. The third-person camera keeps the character in view. Full optic magnification and the lens reticle appear in first person.

Crouching lowers the camera and capsule while keeping the feet at the same height. A slide keeps the launch direction and loses speed until it ends or hits a wall. The player stays low when a ceiling blocks standing. Both poses synchronize to the other peer.

The north-up minimap follows the player using the same atlas as the county roads. **M** opens the full map with player, teammate, sedan, and range markers. The mouse wheel zooms and dragging pans.

`crew_model.gd` builds the block avatar with a square face, default hair and rectangular hands. Upper arms and forearms swing through the walking stride. Sprinting bends the elbows and drives the arms farther. The same stride blends with aiming, weapon actions, takeoff and seated poses. Remote players interpolate head and body direction, planar velocity, seat blend and weapon action.

`first_person_rig.gd` draws upper arms, forearms, hands and held gear in a transparent 3D viewport. The forearms follow the hands through walking, sprinting, and weapon animations. Sprinting changes the arm stride and lowers the weapon. In customization, the background shader runs below the rig and the menu renders above it. Closing customization restores the camera the player was previously using.

`weapon_optics.gd` supplies the optic housing and eye alignment point. When aiming, the viewmodel brings that point into the center of the camera and keeps the hands on the weapon. Iron sights use the front post, the reflex uses a dot, and the holographic sight uses an illuminated ring and center point. The 2× and 4× optics use a crosshair. The 8× and 16× scopes use a graduated reticle. The optic's lowest and highest zoom steps bound the mouse-wheel controls, and the selected step is remembered on that weapon for the session.

2× and 4× optics magnify only the glass. Their peripheral view keeps its regular brightness and field of view. 8× and 16× scopes use the magnified camera with a black surround.

## Inventory and loot

`weapon_catalog.gd` defines profiles, attachment slots, caliber stacks and item footprints. `field_inventory.gd` gives each player a 6×4 case. Items auto-place into free cells and can be dragged or rotated in the case. Pistols and rifles occupy 2×1 cells, heavy weapons 3×1, fuel lines and engine blocks 2×1, fuel cans 2×2, and ordinary items 1×1 per stack. Equipped weapons occupy their normal space. Installed weapon parts free their cells. Removed parts and excess rounds return to the case, or drop at the player's feet when they do not fit.

`field_site.gd` places the sedan and the shooting-range teleport table near spawn. The red buttons move only the player who activates them and preserve their loadout. Register starting stock through `_add_loot` with an item ID, quantity, world model and gaze collider. Each co-op player has their own starting stock. A dropped or thrown item becomes a shared rigid body with a pickup area that follows its orientation. The host resolves its movement and allows one player at a time to claim it. Dropped guns retain their loaded rounds and attachments. Inventory, loose pickups and first-pickup history reset when a session is restarted.

Dragging a stack out of the inventory panel uses the same physical drop path as the inventory drop action. Each item lists a description and rarity. Tiers 1–5 use gray, green, blue, purple, and gold.

## Clothing, equipment, and item presentation

`crew_model.gd` builds the civilian with a modeled face, T-shirt, jeans, and sneakers. Clothing adds a shirt, eyewear, and vest slot. The wardrobe opens with **O** or the inventory tab. Equipped clothing lives in its clothing slot. Unequipping puts it back in the inventory or drops a pickup if the bag is full. Coop snapshots carry the outfit and the item held in the hand.

Use `outfit_catalog.gd` for wardrobe items and game protection values. The light vest favors handgun ammo and mobility, the patrol vest offers more shotgun protection, and the heavy vest favors rifle protection at a movement cost. Protection is applied by `player.apply_damage` when the caller provides a caliber. The debug **F4** hit uses the caliber selected in the wardrobe. Ordinary co-op shots continue to use the incoming-fire cue without friendly-fire damage.

Use `item_models.gd` for shared pickup and hand geometry, and `wearable_models.gd` for worn meshes. Ammo, clothing, and attachments use distinct table and hand meshes. When a supply item is held, the character holsters its weapon model. The same configurable input customizes an equipped gun in gameplay and drops the selected stack from the inventory. Throws spend one item from the held stack.

## Arsenal and ammunition

| Ammunition | Weapons |
|---|---|
| 9 mm | County Pistol, Compact 9, Police SMG, Suppressed Police SMG |
| .45 ACP | Heavy Service .45, Compact Machine Pistol |
| .357 Magnum | Double-Action Revolver |
| .45 Colt | Frontier Revolver |
| 5.7×28 mm | Bullpup SMG |
| 12 gauge | Pump Shotgun, Semi-Auto Shotgun, Double-Barrel Shotgun |
| 5.56×45 mm | Light Carbine, Bullpup Rifle, Light Machine Gun |
| 7.62×39 mm | Full-Length Assault Rifle |
| 7.62×51 mm | Battle Rifle, Semi-Auto Marksman Rifle |
| .30-30 Winchester | Lever-Action Rifle |
| .308 Winchester | Bolt-Action Hunting Rifle |
| .50 BMG | Heavy Machine Gun |

These are game profiles. Weapon timing and handling are gameplay tuning. Universal magazine parts change capacity and reload time while the gun continues to use its original caliber. The heavy machine gun requires a stationary firing position at its range mount.

`CANNONS` in `weapon_catalog.gd` lists hand cannons (Deagle): one hit tears a body apart like buckshot at close range. The Glock 18 (`glock_auto`) is a fully automatic pistol for slot 2.

## Universal attachments

| Slot | Available on every firearm |
|---|---|
| Sight | Reflex sight, 2× compact scope, sniper scope |
| Magazine | Extended magazine, drum magazine, quick-change magazine |
| Barrel | Compensator, suppressor, tight choke |
| Penetration | Reinforced muzzle, fits together with any barrel part |

Each gun has one part per slot. The suppressor changes the muzzle model, shot sound and audible range. A compensator reduces recoil and a tight choke narrows spread. The extended magazine trades the stock capacity for more rounds. The drum carries the most rounds with a slower reload. The quick-change magazine keeps stock capacity and reloads faster. Sight choice sets the zoom and spread while aiming. These part combinations are game rules.

## Weapon template

Use the County Pistol as the reference for a new firearm:

1. Define the firearm profile and ammunition in `weapon_catalog.gd`. Reuse or extend `weapon_models.gd` for the world model and first-person rig. `pistol_spec.gd` is the County Pistol geometry reference. Give movable parts their own pivots and add mount offsets for new model families.
2. Register a pickup model and interaction area in the level. Extend the gear controller to dispatch the new item ID. Store first-acquisition state per weapon ID. The first successful pickup must equip the gun and **force the pickup cinematic**, even from third person. It temporarily takes over first-person framing and locks movement and weapon input. Restore the previous camera and input when the sequence finishes.
3. Give the gun reload and inspect poses in both perspectives. The local viewmodel owns the action timing and `crew_model.gd` uses that timing for the world model and co-op animation. Animate the magazine and support hand, or use the corresponding cylinder, break-action or internal loading pose. Transfer matching ammunition once when reload finishes. Use `FieldSite.fire` for host-side collision and feedback.
4. For a detachable magazine, use the phases in `reload_swap.gd` to drop the empty magazine and draw its replacement from the player's pocket. The replacement enters from below the first-person camera. Use `weapon_debris.gd` for temporary physical magazines and spent casings.
5. Define any factory-installed parts and provide the universal sight, magazine, and barrel mounts. The MP5SD-inspired Suppressed Police SMG ships with a removable suppressor in the barrel slot. All other guns can install the same suppressor, sights, and magazine parts. Update the first-person model, third-person model, and replicated part state together. Customize in a forced first-person presentation with the world blurred and the held model drawn above the blur.
6. Test first pickup from both camera modes, repeated equip without replaying pickup, a partially used and empty magazine, no reserve ammo, a full backpack, part removal with excess rounds, and closing inspection or customization. In co-op, verify the other player sees the relevant action.

## Shooting feedback and range targets

The range has 15 dummies arranged at three distances, three steel plates, and a backstop. The host resolves shot paths and shares their endpoints with the other peer. The tracer travels along the resolved path and stops at cover. Shots striking geometry leave up to 128 surface marks per session. Marks on the sedan, steel plates, or dummies follow that object. The host tracks and synchronizes a separate pellet and bullet hit count for each dummy.

Third-person firing uses the muzzle position on the active world weapon model. When the character is facing away from the crosshair, the shot waits briefly for the turn while movement remains camera-relative. The host checks for cover between the player and the muzzle. First-person shots use the existing eye-relative origin.

The Heavy Machine Gun can be picked up and carried. Press fire or aim while stationary on the ground to crouch and open its bipod. The field of fire is 90° to either side of the deployment heading. Use **F** or move to pack up. Spent casings and dropped magazines land in the shared scene and last up to 42 and 60 seconds respectively. The oldest debris is cleared first when the scene reaches its debris limit.

`melee_input.gd` animates the guard and alternates the punching hand. Holding the block control raises both forearms in front of the face in both views. Holding the attack control charges a heavy punch. `melee_world.gd` resolves range, cover and guard timing on the host. A front-facing guard reduces damage. A guard raised in the 185 ms window before impact parries the strike and staggers the attacker. Confirmed strikes and shots on targets produce a hit marker. Player punches can be blocked and parried in co-op.

A nearby unobstructed shot triggers an amber HUD arc pointing toward the shooter, including shots from behind the camera. Cover cuts off the warning path and the shooter is excluded. Damage feedback uses the existing red arc. The prototype does not include combat NPCs or friendly fire.

## Vehicle template

`field_car.gd` is the County Sedan reference. Place vehicle geometry and collision near ground level, then author a driver door pivot, a seated camera point, and entry, exit and dashboard targets. The shared interaction action runs from the crosshair and verifies the hit is within reach. Point at the ignition, lights, radio or inside handle and use **F**. The first-person cabin has lit instruments, animated steering and hands, engine audio, two music loops and an off position.

The driver follows a curved route through the swinging door on entry and exit, blending the player's seated pose throughout. The host owns the vehicle transform, validates driver ownership and seat availability, and accepts driving input only from the current driver. Vehicle state and steering effects update for the other peer. The driver must stop before getting out, and leaving the session releases the seat. The prototype sedan has one usable driver seat.

The driver can look 180° toward the rear bench with a small camera shift around the headrest. The other player sees the seated torso and head turn over the corresponding shoulder. Service dialogs show a looping 3D preview of the selected part moving out of and back into position.

The sedan uses arcade vehicle physics. Four ground probes drive wheel travel and align the chassis to the terrain. A grade affects traction and acceleration. The car can slide on steep ground, and the service brake holds it on an incline. The host sends the chassis pose and suspension travel to the other peer.

The sedan can step over low obstacles when the chassis has clearance. A hard wall impact sends it back along the collision normal and reduces vehicle condition. Saplings and the police mannequin can be knocked down. Their poses are shared with the other peer and reset when a session starts.

The dashboard displays body and fuel levels. At 10% body condition the car catches fire and loses health until repaired or destroyed. At 0% the explosion ejects the driver. The wreck blocks the road for ten seconds and then despawns. Wall impacts still rebound and their damage scales with impact speed and installed part durability.

Bullets damage the body or the individual tire they strike. Each wheel has its own shot collider, condition and installed part. A burst tire reduces grip and speed. Replace each damaged tire individually by selecting the wheel with **F** while holding a spare or by using the spare from your inventory beside that wheel.

Open the driver's inventory or interact with the glovebox on the dashboard to see the sedan and its installed parts, including the condition, level and rarity of each wheel. The glovebox has room for three 1×1 items. Open the trunk from behind the sedan to see the same preview alongside your inventory and the separate trunk grid.

Take standard parts from the **WERKSTATT** pallet next to the spawn car and higher tiers from the vehicle-part benches at the range. Open the hood with **F** for engine-bay work or stand beside a wheel for tires. Choose **Am Auto nutzen** or hold the matching part and interact with the hood or wheel. The part's dialog uses clicks, timing, holds, or a cross pattern for wheel bolts. You stay in the current camera perspective while the character works. Canceling keeps the item. On completion the host checks the service location and availability before installing the part. Each installed part consumes one inventory unit. Upgraded parts change durability and drift handling. Brake while steering at speed to initiate a drift.

## World, HUD, and multiplayer

- `county_landscape.gd`, `county_ground.gdshader`, and `county_roads.gd` build the terrain, woods, roads and viaduct. Use the landscape ground-height sample to place new points of interest.
- `hud.gd` tracks local health, the active slot, caliber, ammunition, throwables and directional hit feedback. Update it from gameplay state.
- `coop.gd` manages host and guest, player spawning and menus. **Lokaler Koop** uses ENet on UDP 7000 with the host's IP address (same network or Hamachi, `127.0.0.1` for two copies on one machine). **Online-Koop** needs no Hamachi, see [Online rooms](#online-rooms-version-and-saves). Both peers need the same version. Escape or **Weiterspielen** closes the session dialog and returns to gameplay once the host has started. Before the start, Escape or **Zurück** hides the lobby and keeps the connection. Reopen the co-op menu from the main menu or press **Tab** during gameplay. **Verlassen** in the session dialog disconnects.
- `cheat_chat.gd` supports local command completion, reserve supplies and flight. Do not treat the command editor as an inventory or multiplayer authority.
- Verify features in the normal scene, then test both host and guest before publishing. See the [shared Git workflow](AGENTS.md).

## City loot and parking

Parking garages are marked **P** on the county map. The three garages have three, five, and seven decks connected by ramps. The tallest buildings are offices or hotels. Hotels marked **H** have guest rooms and a rooftop spa reached by the main stairs. Most houses have a garage with a car and a door into the house. Residential interiors include a bedroom, bathroom, kitchen and living area. Gardens and some lots have pools.

Use **F** to search closets for reusable safe keys, use a lockpick, unlock safes, unhook paintings, or break vases. Collect revealed items with **F**. Rarity-colored beams mark valuables on the ground. Vases and windows break when struck or shot. Hitting a window with bare fists costs 5 HP. Slot 4 equips an available knife or brass knuckles.

Only ammunition and lockpicks stack. Paintings, briefcases, and mantel clocks occupy both hands and can be dropped with **G** or thrown by holding and releasing right mouse. They travel less far than a small item. Pressing a numbered slot puts away the held item when it fits. Heavy cargo goes on the ground if the bag is full.

The inventory and outfit menus show the character and the condition of six body regions. A hard landing injures the legs. Dead characters ragdoll with crossed eyes and drop their items. Players respawn without the equipment they dropped.

At the rear of a stopped County Sedan, press **F** to open its shared 6×4 trunk. Store hand-carried cargo with the button, or click a backpack stack to deposit it. Click a trunk stack to unload it behind the sedan, where either player can pick it up. Loot and trunk contents last for the current session.

## County clock, residents and traffic

The HUD shows the county day and time, and the FPS counter under the minimap shows the local frame rate. One real second advances one in-game minute. Use `/time day` for noon or `/time night` for 22:00. Both players share the new time, and active calls keep their existing timers. The host synchronizes the clock, which drives the sky, lighting, resident routines and intersection signals.

Near a property, the HUD shows its name and difficulty from 0.1 to 10. Press **L** there or point at a property on the expanded map and press **L** to view its ground-floor loot pool. Houses use the resident's name. Difficulty affects the loot containers and how far a witness can notice suspicious activity. A robbed building is restocked and refitted after 48 in-game hours, once visitors have left. Its saved layout revision determines the rooms and contents.

Each residence has a seeded owner and a daily schedule. Residents can sleep, use the bathroom, go to work, cook, shop, walk to parks and drive to parking garages. Office shifts last for three to four in-game hours, and cooking lasts roughly two. Distant residents and vehicle trips advance from the schedule without a full model. Moving between floors keeps the staff on their existing shift.

Drivers keep right, indicate turns, and yield to crossing pedestrians. Destinations reserve a free parking bay before residents leave. Public lots and garages share the same reservation system. Traffic cars use the County Sedan's controls, storage, and damage system. Use **F** at a stopped or slow car's driver door to take it, ejecting its visible driver if occupied. Distant sedan models are replaced by full vehicles as players approach. The county runs up to 16 civilian actors, 12 full civilian sedans and 6 active civilian trips.

Through traffic (`county_road_traffic.gd`) fills the streets around each player: up to 14 cars in town by day, 8 at night, 7 in the country and 6 during a chase from two stars. Cars appear out of sight and leave the world past 80 m, or 98 m while a player is looking at them. They obey signals, give way, pass standing vehicles, honk at players in their way and pull over for sirens. A driver who makes no progress for 13 seconds tries to turn around and disappears after 30. The host decides; other players receive the list of junctions and the progress.

Police and other pursuers leave the road when the suspect does (`county_rough_drive.gd`). They drive around houses, trees and steep slopes.

Police and ambulance units patrol periodically. Vehicles wait for a clear spawn position. A civilian fight or crash calls one police car, with an ambulance when needed. Only the nearest active siren is audible, even when several units have their lights on. Response vehicles brake behind other traffic and look for a clear way around stationary vehicles. Driverless civilian cars on the road move to an available shoulder. Officers investigate and can fire at a hostile suspect they can see. Medics treat living casualties and interrupt fights. Residents and officers can die.

Follow the **P ↓** signs beside large buildings to reach underground parking. The driveway is separate from the ground floor and main stairs. Retaining walls enclose the lower deck, including the space below the ramp. Buildings have usable front and rear entrances. Upper floors have furnished rooms with doors opening onto a corridor that connects the stair landings. Balconies have usable doors and rails. Pools use transparent water and have steps. As the sun sets, nearby building lights, neon signs and street lamps turn on.

## Masks, alarms and pursuit

Hold **N** near a property until the mask meter fills. Firearms work while masked and at the shooting range. To take property loot, put the mask on first. Residents can start a short emergency call when they see suspicious activity. If the caller dies before the meter fills, that call does not alert the police. Cameras, lasers and police witnesses can also confirm an incident.

Confirmed incidents start the wanted meter. Police replace lost units while any stars remain. A living crew continues on foot after losing its car. Distance hides their models while their pursuit continues. One star sends two to five patrol cars depending on property difficulty. At three stars a police helicopter searches from above and uses a spotlight at night. At four stars a SWAT van deploys five officers. Five stars also brings a green military jeep and a four-person team in helmets and vests. Every kill counts, also by explosion, fire and car; a massacre brings the next star after nine seconds instead of twenty-five (`RAMPAGE_GAP`). Armed civilian witnesses draw their sidearm when they see the suspect, and unarmed witnesses can still call the police.

Officers use the last sighting and search nearby blocks when they lose sight of the suspect. They use doors, corridors, stairs and balconies on foot. They return to their patrol car when the suspect drives away or opens a large enough gap on foot.

Officers finish the current flight of stairs before following a changed lead. When they regain sight, they close in on the suspect's floor. Police rounds can miss or hit cover. In a vehicle pursuit, a passenger can fire at an exposed tire while the driver follows the road. A blocked patrol car checks for room to reverse or turn, then replans from its new position.

Units responding to the same incident look for separate roadside stops. Drivers check for wrecks ahead and can take a clear path around them before returning to their lane. Officers approach doorways in line with the opening and use the balcony door to reach suspects on a balcony.

Nearby floors load their staff, cameras and lasers according to property difficulty. Press **F** on a secured door or container, then time **Space** with the green band. Distant actors use simple models, while detailed character meshes load locally nearby.

While the player is masked and has zero stars, red cones show where witnesses and sweeping security cameras can see. A masked player who enters a cone can trigger an emergency call, armed self-defense or an alarm. The map and minimap display the current floor inside a building. Police officers and patrol cars update their map positions as they move.

Homes, apartments, offices, hotels, workshops and dealerships use seeded rectangular rooms with shared doors. The floor map uses the same generation data. Workshops have work and storage spaces, and dealerships have a showroom, sales office and staff kitchenette. Vents connect all rooms and floors, see **Vents** below. Stairs and connected doors remain the standard route. Banks retain their dedicated vault and locker layouts. Use **/testsite** near a property to set its difficulty to **2.5** for the session.

Large offices, apartments and hotels have connected rooms, alternate corridors and stair flights that can change location and direction by floor. The floor map shows walls, doors, stairs and the vent entrances. Taking property loot leaves its occupants in place while the site is occupied. Sight, including sight of a masked intruder, triggers witness calls.

## Raids, trade, and witnesses

Hold the mask control outside a building to remove the mask when you have zero wanted stars. The raid meter counts collectibles actually picked up. Once 15% or less of the property's loot remains, the floor map and minimap mark the remaining search areas for the displayed floor. Loot keeps the difficulty and name of its source when picked up, dropped, or stored in a car. Large pieces occupy both hands and fit in a trunk. The equipment hotkeys leave them in your hands.

The black van at each public parking garage accepts collected property loot. Interact at its rear to load items from inventory, throw them through the rear opening, or drop them inside the cargo area. Review the price and fee, then confirm **Deal abschließen** to receive money and XP. Higher source difficulty increases both rewards. Vendors farther from the source charge a smaller share. Every 120 XP grants one level. The County Guns counter near spawn sells weapons with level requirements. Free range equipment is still available at the range.

Visible witnesses build suspicion before responding. Directional meters fill toward red, then display an exclamation mark and the remaining time until the call goes through. Nearby police shots have directional warnings. Footsteps, lockpicking, broken glass, and gunfire can prompt civilians to investigate. Floor height limits how far a sound travels vertically. Yellow question marks show investigating civilians even through ceilings. Investigating a noise by itself does not trigger a police call.

Resident trips shift property difficulty by 0.5 per occupant relative to the site's baseline. Residents can visit different shops during the same day. Responding patrol cars, SWAT vans, and military Jeeps carry four people. The response dispatcher uses fewer vehicles to deliver its officers.

Change **Gesamtlautstärke**, **Spieleffekte** and **Sirenen** independently under **Einstellungen**. Recorded footsteps vary with pace and surface. Pistols, rifles, shotguns and suppressed weapons use separate recordings. On Windows, run `& '.\Start Game.bat' --shortcut` in PowerShell from the project directory to create a desktop shortcut with the game icon. The Windows Desktop export produces `bin/County Heat Co-Op.exe`. The start batch prefers that executable when it exists.

The mask comes off on death. A fatal fist strike triggers the mask animation if the player is unmasked. The same hand animation is visible from both camera perspectives. Lockpicking, opening cabinets and cutting security cables show animated previews and progress. Movement and sprint keys leave the action running. Other keys cancel it. Space advances the lockpicking and vehicle service stages. The **Interact** binding (**F** by default) cancels either minigame.

While wearing the mask, aim at a camera housing or a laser emitter and press **F** to disable it. Press **F** again to cancel the action. Tampering is suspicious. A disabled device has a 55-second backup timer. A nearby civilian who sees the disabled equipment can repair it sooner. Solid security windows in some tower rooms allow sight through the glass.

Set or remove a waypoint by right-clicking on the county map. The compass shows its bearing and distance. In a car, the blue road guide follows the route. With the engine running, press **J** to follow the route automatically. Entering a driving input turns the autopilot off. The last waypoint is on the closest connected road. Use **Tab** from an indoor floor plan to switch the full map to the county view.

A vehicle pursuit can continue down a parking ramp. After six seconds without sight, units can search streets near the last sighting. At balconies, officers can split between the door, window, room, entrance and vehicle. Other people physically obstruct officers and can block a firing solution.

Robbed sites turn grey on the county map and remain empty for 48 in-game hours. Hover over the property or use **L** to see the countdown. Rooms and loot regenerate after the property is clear.

Loose valuables such as watches and cash can be picked up directly from furniture. The HUD shows the item, its rarity and estimated gross sale value. Large paintings can travel in a vehicle trunk and be sold from a vendor's van.

Shotguns load one shell at a time. Firing interrupts the reload and keeps the shells that were already inserted.

Use **K** to toss a $1 coin from your balance. The HUD shows your current balance beside the clock. Coins and thrown objects can draw civilians to their impact point. Civilians search the last sighting or sound and spend at least ten seconds checking the area after they arrive. Masked melee hits make a surviving civilian start their call or defend themselves immediately.

Load stolen goods into the rear of the black market van, then speak to the dealer at the front driver-side window to settle the sale. The dealer lowers the window when you approach, hands over the payment, and then briefly closes the window. Vans drive to a different parking garage after every 48 in-game hours and keep their cargo in transit.

The market also buys weapons, ammunition, clothes, vehicle parts and unmarked valuables. Stolen bundles are labeled **Gestohlenes Geld**. Documented building loot still earns difficulty-based XP and distance-based fees. Small valuables can be picked up while moving.

Three light hits, one heavy hit or one shot takes down an unprotected civilian. Officers secure weapons, ammo and valuables dropped by civilians even at incidents outside robberies. Parking garages stay available to drivers. Residents spend their leisure time at parks or shops and disperse along the sidewalk after leaving their cars.

Use **/redesign** near a property with a generated floor plan to skip that property's 48-hour cooldown and roll a new layout. An occupied property rebuilds as soon as the area is clear. In co-op the host applies the change to both players.

Cameras fill a directional detection meter while they see a masked player. Looking away or breaking line of sight drains it. A full meter sounds the alarm. Laser beams still trigger immediately. Crawl through opened room grilles and climb the physical ladder in vertical ducts.

Cafés have a stockroom behind the dining area. Searchable cupboards, drawers, safes and lockers show a rarity beam until first opened and release one collectible. Small valuables go into the inventory with the short pickup gesture. Ordinary noise from an unmasked player does not start a search. Glass damage from fists stops at 1 HP. Stair flights in the generated towers alternate across the building, so the route crosses each floor between flights.

## Traffic stops and the blue star

Patrol cars wait at junctions. Drive past a red light in front of one and it follows with blue lights: stop, stay in the car, and an officer walks to the window. **F** pays the $120 fine, **F** refuses. Refusing, driving off or not stopping gives one **blue star**: police only want to arrest you and use tasers. A hit means arrest: you wake up in the police station, lose up to $240, and your car is parked nearby.

A break-in also starts with a blue star. It turns yellow (guns) as soon as there is proof that someone was killed: a body or blood is reported, a witness saw it, or an officer dies.

Crashed cars stay with hazard lights until an officer has looked at them. After three deaths in a building, new people slowly arrive on foot through the front or back door. Sneaking up behind someone with a knife, brass knuckles or a flashlight gives each its own silent kill. Car damage no longer reduces speed; bad tyres only steer worse.

## Hiding bodies

Carry a body to a container and press **F**. Dumpsters (two bodies) and bins stand beside buildings; freezers, laundry baskets, trunks, lockers and wardrobes stand inside. Manholes near junctions take any number, but what goes in is gone for good. Nobody finds a body in a closed container. Press **F** again to take it out; a wardrobe has to be opened first, and while it is open the body can be seen.

Intimidated people (hands up, at the till, cowering) can be executed at any time, from any side and with any weapon, even while the police are after you.

Putting a body away is a fixed scene (about three seconds, `county_body_storage.gd`): the lid opens, the player lifts the body in front of the container, pushes it over the rim and drops it in from above. Lockers and closets take it from the front, manholes feet first. The player cannot move meanwhile.

Bodies and arrested people also go into the trunk of any car (`boot` functions in the same file). One takes six cells (`&"stowed_body"`, 3 by 2, with the body id in the slot), travels with the car and comes out again with **F** or by clicking it in the trunk.

## Calling the police

Phone, contacts, first row: `county_tipoff.gd` sends a patrol to the caller. It takes away the nearest thief, murderer or other culprit, whether dead, knocked out or arrested, and pays 1.5 times the base value (`VALUE`). Carrying him to the door of a police station pays twice the base value. `bodies.culprits` holds which bodies count. Nobody can call while wanted. Without a culprit the patrol only has a look.

## Action box and choices

Every prompt is drawn by `action_box.gd`: a see-through grey box with a border, and per line an icon, the key and a word. `ActionBox.sign_for()` picks the icon from the German text, so a new prompt only needs a sensible word; add new words to `SIGNS`. When several things are possible (loot, carry a body, wipe blood, execute, kill silently), the mouse wheel picks one and the use key does it. The list is built in `player_gear.gd` (`_gather_options`). Cashiers can be executed at any time, and killed silently from behind while crouching.

Settings has "Lautlos töten mit Nahkampfwaffe" (`county_play_settings.gd`): either the melee weapon's kill replaces the choke, or both are offered.

## Inventory

Double left click takes an item into the hand. F shows the item under the mouse, or the selected one, as a large model that can be turned and zoomed (`item_inspect.gd`); A and D switch items. Icons are pictures of the real models (`item_pictures.gd`), each drawn once. Clicking in a trunk, bag or glove box moves the stack to the inventory; without room it stays where it is. Weapons in slots 1 to 4 do not lie in the grid but in four boxes beside the figure (`belt` in the slot, `player_gear._arrange_belt`); one piece per slot, everything else stays in the grid. New masks go into `MASKS` and `ITEMS` in `outfit_catalog.gd` and get their own equipment slot.

## Wounds, death and arrest

- A shot into the arm can take it off: always with a shotgun, often with rifles, sometimes with pistols. Armed victims drop a rifle or shotgun, draw a pistol with the other hand and fight on, bleeding out after 22 seconds; the pistol is not dropped on death. Unarmed victims, and anyone who loses both arms, run away and bleed out after seven seconds. A shotgun blast into the chest blows the upper body apart. Military base soldiers and heist guards are not affected by arm loss.
- The player bleeds when hit and leaves a trail. On death the camera shows the fall, including lost head or torso, then the screen turns black with "K. I. A" (`county_wounds.gd`).
- A taser hit can be shaken off by hammering the jump key. There is no fixed limit: each hit needs faster pressing (with some luck involved) until nobody can win, and only losing the struggle means arrest. The screen then shows "Arrested".
- Patrols carry pistols, submachine guns or shotguns, SWAT also carbines (`_issue_weapon` in `county_population.gd`).

## Autopilot

The car autopilot (`county_waypoints.gd`) drives as fast as bends, traffic and people allow, overtakes slow cars, stops at red lights and brakes for anyone coming the wrong way.

## Police cars on scene

When the suspect is on foot and known, crews get out as soon as the car is within 17 m, or within 44 m if the car is held up for a second (`_close_in` in `county_population.gd`). With yellow stars about 15 percent of cars drive at the player once instead (`RAM_CHANCE`); the car steers slowly, so it can be dodged. Test: `tests/police_cars.gd`.

## Drivers in traffic

- A shot or punch through the window kills the driver (`kill_driver`, `strike_driver` in `county_road_traffic.gd`). The car rolls to a stop with the body at the wheel and leaves the traffic. Blood under the door is a crime scene.
- At the driver's door the action box offers getting in or only throwing the driver out (`throw_out`). With a dead driver it pulls the body out, which is then a normal body. The car stays where it is, unlocked.
- Whoever gets out looks like the figure at the wheel (`driver_looks`).

## No side jobs while someone is wanted

With a star of any colour nobody investigates or treats people nearby. Police within 150 m join the hunt (`_join_hunt`); medics within 70 m leave (`_send_medics_off`) and no new ones are sent within 150 m. During a traffic stop alone (blue star, not wanted) police just do not investigate. Test for both sections: `tests/driver_seat.gd`.

## Paint shop, gun shop and collector weapons

- **Paint shop "Lack & Chrom"**: a garage at the end of an alley next to one apartment building, marked as "Lackierwerkstatt" on the map. Drive in and stop: the door closes, the lights come on and the painting screen opens. Every zone of the car (`paint_kit.gd`, `Zone`) takes any RGB value or hex code. A respray costs $150, Esc leaves without paying. Service vehicles are refused. Street traffic uses the same zones.
- **County Guns** has a shopkeeper. He can be robbed or killed, and nobody sells anything while he is dead. The workbench paints any gun you carry for $60, part by part; "Standardfarben" restores the original colours. Paint travels with the gun when it is dropped or stored. Purchases go straight into the inventory. What does not fit, or a gun you already carry, is laid on the counter or workbench, and E picks it up there.
- **Rarity** follows the strength of a weapon (`WEAPON_RARITY` in `weapon_catalog.gd`).
- **Collector weapons** (`COLLECTORS`, `collectors.gd`) appear for each player separately until that player picks them up. A pair received from another player works but does not count as found. Once found, County Guns sells replacements for $15,000.
- **Kranichs Goldrevolver** drop next to Kranich when he dies in the Uhrwerk boss fight, also on a repeat run.
- **Encyclopedia**: third tab of the inventory. The frame shows the rarity (legendary is gold, collector items are red). The field under the picture shows the state: grey is locked, green is for sale, white still has to be found. Found items open in the large view. Each vehicle part has one entry that lists its stats per rarity. Collector items, including Vespers alter Zylinder (`KEEPSAKES`), are listed under Sammlerstücke and in their own category. Progress is saved per profile in `user://county_encyclopedia.cfg`.
- **Cheat**: `/collector <number>` gives you that entry of the Sammlerstücke tab and unlocks it at once (`/collector 1` is Kranichs Goldrevolver). Without a number it lists all entries.
- **Weapon pairs** (`PAIRS`): reload and inspect poses for both hands live in `pair_motion.gd`. The second gun is hidden whenever the first one is, and the crosshair stays visible while aiming.

## Shop lights and the death marker

- **Shops are always lit** on the ground floor (`SHOPS` in `county_lighting.gd`). At night the room shader does it, by day `shop_lights.gd` moves twelve lamps to the two nearest shops, so the number of real lights stays fixed.
- **Skull on the map** (`county_remains.gd`): your last death with items dropped. White means the items are still there. With a 75 % chance the police collect everything 75 to 140 seconds later, never while a player is within 40 m, and the skull turns red. It disappears once you have taken everything back.

## Merchants

Everyone who sells something is a character of their own (`merchants.gd`): 26 people with name, title, personality and lines for greeting, sale, empty pockets and fear. Shops of the same kind share two or three of them and swap every day; the black market has four night dealers and two van drivers, "Lack & Chrom" has Neonfuchs.

- Models: `art/blender/merchants.py` builds `models/merchants.glb` (one part per joint, material name = `<cloth>#<colour>`). `merchant_rig.gd` bakes each part into one surface with a shared material, adds swinging parts and speech.
- New merchant: add a function in `merchants.py`, export, then add the entry and the place in `merchants.gd`. `tests/merchants.gd` reports missing parts and lines.

## Small traffic and car rules

- Nobody honks while waiting at a red light, and the car in front gets a moment after it turns green.
- From inside a car the hood, trunk and wheels are not offered, only the controls you can reach.

## Car parts, workshop and mod garage

- Self-made repairs open one of seven minigames (`car_games/`, base class `car_game.gd`, same technique as the Uhrwerk minigames): dents and screws, spark plug, belt, fuel pipe puzzle, engine crane, fuel can, wheel change. `vehicle_service_dialog.gd` picks the game.
- Workshops: stop in the yellow bay and use the board. Mechanic Bolle Bremsbacke (`workshop_service.gd`) installs bought or own parts in a short scene; the host applies the result. A better part that is already fitted is kept. Painting is only possible in the mod garage.
- Attachments (`car_mods.gd`): 22 cosmetic parts in seven slots, rarities 2 to 5. They drop from containers (best odds in workshops, dealers, stashes), and about every twentieth car on the road already has some. `car_mod_rig.gd` measures each body once, so every part fits every car. Models: `art/blender/car_mods.py`.
- "Lack & Chrom" has two tabs, paint and attachments. Removed parts go back to the inventory for free.
- Inventory tab "Fahrzeug" (`car_panel.gd`) shows everything fitted to the car you sit in or stand next to. Drag a part onto its slot to install it.
- Trunk size depends on the car (`car_trunk.ROOM`, 12 to 60 cells). Workshops extend trunk and glove box step by step up to level 5 (`storage_level`, orders `trunk_l2` … `glove_l5`); the level is saved with the car.
- Cheat: `/give mod_duck 1` (all ids start with `mod_`).

## Own cars

- Every car without an owner can be bought in the mod garage: list price plus 10 percent (`Sedan.PRICES`). It keeps paint, parts and trunk, gets a permanent record (`Own_…` in `county_garage_fleet.gd`) and is stored in the save file.
- Garage menu (`car_manager.gd`): phone app "Garage" or pause menu "Meine Garage". Call a car, mark it on the map, rename it, rebuild a wreck for 25 percent, sell it for 60 percent.
- Parks have visitors at midday and in the evening too, not only in the afternoon (`tests/park_life.gd`).

## Furniture, delivery and building

- Phone app "Möbel": put up to 40 pieces into the cart, up to six orders can be on the way at once. A "Karton Express" van drives up, the courier carries up to three parcels per trip to the door (`delivery_run.gd`; everything follows from the clock, nothing is synchronised per frame).
- Parcels stack three high, then side by side. Picking one up moves the piece into the build store of that house, which has no limit.
- Inventory tab "Bauen" (`build_panel.gd`) shows the store with a large preview. Build mode (`county_furniture.gd`): click or E places, mouse wheel or R rotates, G toggles the grid, X packs a placed piece (and whatever stands on it), Tab switches, right click ends. Pieces can stand on each other.
- Old saves with a single running delivery are converted.

## Chat commands

- Commands use the names shown in the game: `/give dietrich 3`, `/give keilriemen stufe 2`, `/spawn sportwagen`. Suggestions match anywhere in the word (`/give ietri` finds "dietrich"); Tab completes, and Enter takes the best match. The old English ids still work.

## Controls since the street-life update

- **F** does every action (use, wipe blood, intimidate, pay a fine), **X** only inspects the weapon, **Z** flashlight, **Space** handbrake and drift. Saved key files from before are moved to the new defaults once (`keybindings.gd`, `LAYOUT`).
- **Q / E** lean, **ALT** leans further with a side step. Tap **CTRL** to crouch, hold it to go prone (crawl, 180° aim, release to crouch). Sprint + **CTRL** slides.
- Police take cover and lean out, or lie down on open ground (`county_cover.gd`).

## Street life, events and world progress

- `county_alleys.gd` stages the people in the alleys from `assets/street_talk.json` (`tools/city/street_talk.py`); `alley_dressing.gd` and `assets/alleys.json` (`tools/city/make_alleys.py`) hold the clutter and graffiti.
- `county_events.gd` runs the open-world events, `county_stories.gd` the side and relationship quests, `county_world_xp.gd` the shared world XP, `county_undercity.gd` the Unterstadt map (world level 1) and its quay (level 2).
- Test commands (host): `/ereignis [kind]`, `/gasse <scene>`, `/weltxp <points>`.

## Fist fights

- `county_brawl.gd`. **R** with fists locks an opponent. Hold LMB / RMB and pull the mouse: inwards = hook, down then up = uppercut, up then down = overhead. The middle mouse button kicks. **F** blocks, and the mouse has to guide the arms to the side the punch comes from; the middle parries kicks. **Q / E / ALT** dodge. The ring shows his punch, your block and your own swing. Only the one who strikes or presses **R** is held in the mode; whoever gets hit may walk away, and **R** always leaves (not in the ring).
- Balance: every hit fills the victim's balance bar (`SHOVE`). Once full, the next hit throws him over as a ragdoll for `DOWN_TIME` seconds, defenceless. The same goes for players and for player against player.
- Blood: `fight_marks.gd` paints nose, lip, brow, black eye and knuckles (one MultiMesh per figure), `crew_model.batter()` raises it, showering or healing removes it.

## City houses, start and intro

- Every house of the dense city can be entered and robbed (`row_house.gd`, built on approach by `city_infill.gd`): family houses, stairwells with flats, one-flat houses and sheds.
- New characters wear rags and only choose their face, body and boxers. `county_intro.gd` runs the intro (skip with Space, replay with `/intro`), `county_starter.gd` gives everyone a first flat with a radio. Death also ends there.
- Officers leave the car and follow on foot into alleys a car cannot enter (`county_population.gd`, `car_barred`).

## Tall houses

Every old-town house with two or more storeys has stairs. `row_house.gd` picks the style from size and height; `NARROW` houses have one steep flight along a wall and one or two rooms per floor. Houses too small for a flight are single-storey (`city_infill.gd`). The first home is a whole narrow house with two or three floors (`county_starter.gd`). Older saves are furnished again once (`PLAN`).

## Vents

`vent_plan.gd` computes a duct net per floor from the seed of the floor plan: narrow corridors under every room, grilles into the rooms, a ramp to the next floor and sometimes a grille on the outside wall. `county_vents.gd` builds it 300 m below the map at the same x/z as the house, only while someone is inside. The low grilles are entrances. From inside, **F** at a grille looks into the room; **F** again climbs out or drops down, **Space** stays. `vents.whereabouts(player)` gives the matching place in the real house; use it for anything that streams or searches by player position. The minimap shows the ducts (cyan), entrances (green), look-through grilles (pink) and ramps (purple). While crawling in, `crew_body.gdshader` presses everything behind the wall onto it (`cut`). Officers rarely crawl through as well (`_send_flanker`).

## FBI shadow

`county_fbi.gd` sends a black-clad agent with night-vision goggles, from one star on but rarely (`CHANCE`). He is on no map, prefers the vents, opens with a dropkick (ragdoll through `county_tumble.gd`, walls hurt extra), kicks the player on the ground and starts boxing. If he cannot get close he shoots with a silencer. The second hit on an arm tears it off. `/spawn fbi_ghost` places one.

## Melee weapons

The first blow outside the fight mode does almost no damage and puts the attacker into the fight mode (`county_brawl.open_with`). `melee_arms.gd` lists the weapons: they sit in the right hand and strengthen only that hand, brass knuckles strengthen both. Blades end a fight with a death instead of a knock-out. Officers and the FBI shadow fight with a baton, gang members sometimes with a bat, crowbar or knuckles. Melee kills slowly now (`harm`, capped at a sixth of the victim's health per blow); only a silent kill from behind is instant. Every melee weapon has a first-pickup animation, a silent and an open execution (`county_execution.gd`). The setting **Hinrichtung mit der Nahkampfwaffe** (`tool_finishes`) chooses between weapon and fists. Blood from silent kills alarms nobody and fades after 5 seconds. Add a weapon to `melee_arms.gd` (values and model), `city_valuables.gd` (`MELEE`, `ITEMS`) and a loot pool in `property_profile.gd`.

## Motorbike and bicycle

`field_bike.gd` extends `field_car.gd` and is registered in `/spawn` as `motorbike` and `bicycle`. The rider keeps the whole figure on the saddle, leans with the frame and is thrown off as a ragdoll by a hard impact. The motorbike takes a passenger, the bicycle needs no fuel and makes no engine noise. Parked ones lean on house walls (`county_garage_fleet._park_two_wheelers`).

## Own body

In first person only the arms are visible; on two-wheelers the whole figure sits on `OWN_LAYER`, which the first-person camera leaves out. Blood on the body also shows on the first-person arms (`arm_blood.gdshader`).

## Quest people

A merchant becomes a contact after you talk to him or buy something (`quests.spoken_to`), not by walking past. Quest givers and hit targets cannot be executed or choked (`county_quests.protected`). Hit targets are placed with `extras.fit`, which looks for free floor space away from walls and shafts.

## Patterns, stickers and clothing design
Weapons, cars and clothes can be recoloured freely, given patterns (scale and colour) and stickers. Duplicate clothes that differed only in colour are gone. Owned gun paints from older saves can land on other parts, because the gun models were rebuilt.

## Guns
Every gun has its own model. Reload and inspect animations differ by type (`gun_motion.gd`). The double-barrel breaks open and takes two shells from above, unless another magazine is mounted. Fire and smoke from the muzzle appear only for players' guns (`muzzle_blast.gd`).

## Shooting range and hospital
`/schießstand` takes you to the range and back. The old test area at the start is the County Hospital: treatment for money at the desk, beds, ambulances and a rear wing with a roof pad (`county_hospital.gd`).

## Loadouts, respawn and first fight
The phone shop tab "Loadouts" saves the outfit plus slots 1–4 and delivers all of it as one parcel that is put on when picked up. After death you wake up in your first apartment in boxer shorts. The first fight cannot be lost (at least 1 HP), and invisible walls close the alley until it ends.

## Fire and fire brigade
- Molotovs break on impact and burn the area. About a quarter of gang members carry one or two; bosses with the fire power throw them too.
- Flames that burn close together for about 4.5 seconds become a blaze (`county_fires.gd`, at most 3). A blaze grows and does not go out by itself for 7 minutes. Exploded cars often leave one.
- Injured people bring an ambulance, crimes the police, and a blaze the fire engine with three firefighters from the nearest of three stations (`fire_station.gd`). A single flame calls nobody.

## Helicopters
`aircraft_kits.gd` holds five versions of the same helicopter: civil, news, rescue, fire and military. They are sold in the phone tab "Luftfahrt" from level 6 to 14 and are listed with your own cars. Left click fires rockets, drops water or treats nearby players after landing. The news version earns money above blazes and chases. Rockets and water refill on the ground. Two military ones stand on the air base.
Spawn names: `helicopter`, `military_helicopter`, `ambulance_helicopter`, `news_helicopter`, `fire_helicopter`, `ambulance`, `fire_engine`.

## Tanks
- Tanks have 1000 armour points: a direct rocket costs 160, a near blast 60, a tank shell double. Bullets do nothing. A bar appears above police tanks after a hit.
- Any tank pushes cars in front of it, crushes them in under a second and they explode; wrecks slide aside (`county_tanks.plough`).
- `field_tank.gd` is drivable: `/spawn panzer`, or one of two on the air base. Inside there are no windows, only four screens (`tank_cabin.gd`); one small camera is drawn per frame and the normal view draws only the cabin.
- Right click aims through the gun (`tank_sight.gd`), left click fires. Alone, the driver also has the gun, and third person works.
- With friends the first passenger sits in the open hatch, has the gun and can be shot. Aiming pulls them inside and closes the lid. R moves between the hatch and an inside seat; while the hatch is empty, the driver has the gun.

## Locks, laser watch and the secret room
- Locked things show a real padlock (`county_locks.gd`, group `lockable`). Shooting it off opens it and draws people within 32 m; a silencer or the laser does not. A silencer costs $2400.
- The laser watch (`spy_watch`, `laser_beam.gd`) sits on the left wrist. Right click zooms and aims a short red beam, left click burns locks, glass and people without a sound until the battery is empty.
- `secret_agent.gd`: a metal door with a keypad in an old-town alley. The four digits are painted on the outermost alley walls in the north, east, south and west, in that order. Behind it waits Agent Null, once per player. The code belongs to the player (`user://secret_room.cfg`). `/geheim` helps with testing.

## Online rooms, version and saves
- `online_rooms.gd`: the host gets an eight-letter room code, friends enter it. Both sides ask a STUN server for their public address, exchange it through public MQTT brokers (`mqtt_client.gd`), encrypted with a key made from the code, and then send packets at the same time so both routers let the direct ENet connection through. UPnP and IPv6 are tried as well. The game itself always runs directly between the players.
- It can fail when a router uses a new port for every target (some mobile and provider networks). Then the other player should host, or use **Lokaler Koop**.
- **Öffentlich** puts the room, including its code, into a list everybody can read. It is off by default.
- A running solo game can be opened as it is, for both kinds of co-op. Friends join straight away.
- Version: one number in `project.godot` (`application/config/version`, Project Settings → Application → Config). Raise it with every build that friends receive. `game_version.gd` compares it before any other network message (`auth_callback` in `coop.gd`); a different number cannot join. From the editor, a fingerprint of the scripts also warns when the numbers match but the files differ.
- Saves (`county_checkpoint.gd`, `county_save_list.gd`): the first manual save asks for a name, **Spielstände** renames, loads and deletes. Every 15 minutes the game saves itself into one copy that belongs to the last manual save and overwrites itself; the next manual save replaces it and starts a new copy. In co-op the host saves for everybody.
- Tests: `tests/save_slots.gd`, `tests/online_room.sh` (one machine, fake broker) and `tests/online_room_nat.sh` (two simulated home routers, needs root).

## Weapon height and the influencer
- When not aiming, no weapon reaches above 61% of the screen height (`LOW_LINE` in `first_person_rig.gd`). The rig works out per weapon and attachment how far it has to sink; reloading and inspecting raise it. Test: `tests/weapon_height.gd`.
- The influencer takes a shootout within 55 m for a film set and runs there filming. At 10 m they notice the shots are real, freeze for a moment and run (`_think_influencer`, `shooting()` in `county_characters.gd`).
## Swimming and diving
- `water_body.gd` is a box of deep water (origin at the bottom centre, `build(size)`); lakes and seas can reuse it. Garden pools stay `swimming_pool.gd` and are only waist deep. Both are in the group `swimming_pool`.
- In deep water **Space** swims up, **Ctrl** down, the movement keys follow the view, **Shift** is faster but uses more air. Without input you hover; near the surface you float up. Space at an edge pulls you out. Weapons stay away while swimming.
- `county_diving.gd`: 30 s of breath, then 9 damage every 1.1 s. `air_tank` (3 min) and `air_tank_twin` (8 min) are worn in the vest slot and refill in the open air. Without a `dive_mask` (or the deep-sea helmet trophy) the view is blurry and dark (`underwater.gdshader`).
- The smugglers' quay in the undercity is a 9.5 m deep dock with a tunnel to an air-filled grotto that holds loot about every 25 minutes. `/tauchen` goes there with mask and tank, regardless of the world level.

## Enemy encyclopedia
- `bestiary.gd` lists every enemy type with name, place, life and loot; keep the loot in step with the code that drops it. `tests/bestiary.gd` compares both.
- An entry unlocks when the player defeats one of that type (`county_bestiary.gd`, host decides). Civilians and friendly people never count. Saved per profile in `user://county_encyclopedia.cfg`.
- Loot the player never had is shown as a black silhouette with `???`.

## Fist fights: attacks, kick and feints
- There is no straight punch any more. Hold a mouse button and pull sideways for a hook, down and then up for an uppercut, up and then down for an overhead punch. Pulling alone only winds up (`_load` in `county_brawl.gd`).
- The damage and balance hit depend on how far the hand was pulled back: 45 % without winding up, 145 % at full pull (`force()`, `_pull`). The ring shows the pull as a band, a filled field and "Wucht … %" (`_draw_pull`). Moving back slowly loses it again.
- Middle mouse button (`kick`, can be rebound) kicks: a little more damage than a punch and about two thirds of the balance bar. Enemies kick too. Arms in the middle of the ring parry a kick, and the kicker staggers.
- An enemy covers one direction at all times except while he attacks or staggers. The white arc in the ring and his arms show which one. He follows the player's hand after 0.2 to 0.5 s depending on skill, so a feint opens another side.

## Shooting through walls
- `PIERCING` in `weapon_catalog.gd` is a number per gun: 1 for most, 1.3 and 1.5 for stronger ones, 2 for Deagle and heavy machine gun, 3 for sniper rifles, 0 for rockets, flames and flares. A wall costs 1, a floor or ceiling 2 (`FLOOR_COST`). The reinforced muzzle (`piercer`) adds 0.5. Walls count up to 0.6 m thickness (`field_site.gd` `_out_of_wall`).
- A head shot stays deadly behind every wall the bullet gets through. Body shots keep 35 % per wall, a little more when penetration is left over. Window panes do not count as walls.
- Police who have just lost sight of a suspect nearby sometimes guess and shoot through the wall (`guess_shot`). About one in ten of those shots hits, for single-digit damage.

## Cries
- `county_cries.gd` plays pain, death, punch and burning sounds; the host decides, everybody hears them. Silent kills and head losses stay silent. Built with `tools/voices/make_figures_en.py`.

## Ten more guns, five melee weapons, ten heist masks
- Models: `more_guns.gd` (long guns) and `_flare` in `sidearm_models.gd`. Special behaviour sits in small tables in `weapon_catalog.gd`: `BURSTS` (three shots per pull), `SPIN_UP` (minigun), `HUSHED` (crossbow, silent), `WEIGHT` (slower walking), `SEALED` (no attachments there). The flare gun ignites its target, crossbow bolts can be picked up again. `tests/new_guns.gd`, `tests/gun_models.gd`.
- Melee traits in `melee_arms.gd`: `crush` (half the damage through a block), `bleed`, `gong` (blocking is free and unbalances him), `shock` (goes through a block). Each has its own finisher from the front (`OWN` in `county_execution.gd`). `tests/new_melee.gd`.
- Heist masks: items `heist_*` in `outfit_catalog.gd`, shapes in `wearable_models.gd` `_heist`. Always append new masks at the end, the index goes over the network and is limited to 63.

## Special enemies
- `county_villains.gd`: ten types, each with one announced ability and a counter. Four come with the police from three stars (Blitzer, Rammbock, Nadel, Nebelkrähe), three with a gang that is already fighting (Zündler, Knallfrosch, Einpeitscher), three hunt masked players without stars, at most one every seven minutes (Fallensteller, Kettenhund, Schattenklinge). They ignore players without mask and stars unless attacked.
- New type: row in `KINDS`, `_do_<kind>`, `drops`, `dress`, an entry in `bestiary.gd`, and the name in `SPAWN_NPCS`. `/spawn rammbock` and so on attack at once. `tests/villains.gd`.

## Gun sounds
- Every gun has its own shot, three takes each, cut from real recordings of the CC0 Free Firearm Sound Library (`assets/audio/shots`, sources in `assets/audio/SOURCES.md`). Which recording belongs to which gun is the table `G` in `tools/sounds/make_guns.py`; run it with the path of the library, then pack the takes with `pack_guns.gd`.
- `Sounds.play_shot()` in `field_audio.gd` picks the take, a silenced version, or beyond 55 m a distant one. A new gun needs a row in `G`. `tests/gun_sounds.gd` finds missing ones.

## House guests
- `house_guests.gd`: about four in ten homes have one of five special residents per day. Sleepwalker (running, shots or bumping wake him), Opa Flinte (asleep in his chair with a sawed-off), collector (intimidate her and she hands over a treasure), cleaner (running over wet floor makes you slip), gamer (hears nothing, but his stream reports masked players after nine seconds in view).

## Security devices
- `security_gadgets.gd` adds thirteen devices to cameras and lasers: tripwire, microphone, motion sensor, pressure plate, dome camera, siren, pulsing laser, fog cannon, shock grid, shutter, drone, gas nozzle, sentry gun. `KINDS` holds name, lowest difficulty, place and the hint players see the first time.
- Which devices a floor gets follows from the house name and floor, so every computer builds the same ones. Below difficulty 2.8 there are none, at most four per ground floor and three upstairs (upstairs only from 6). Shock grid, shutter, drone, gas and sentry gun never hang in ordinary homes.
- They only react to masked players. Every device has a control box with a light (red on, green off); **F** opens its own minigame, residents may repair it afterwards. Microphone, motion sensor, dome, siren, drone and sentry gun can be shot for good. A blackout stops everything, cameras and lasers included, except the tripwire.
- Siren, fog, shutter, gas and sentry gun wait until a wanted masked player is in the house (`alerts`, host decides) and warn before they act.
- Tests: `tests/security_gadgets.gd`, `tests/security_coop.gd` (host and guest).

## Vent rules
- A closed grille takes 3.6 s to unscrew and makes a little noise; it stays loose for the session. Kicking a closed one open from inside is quick and loud, so is jumping from a ceiling grille.
- From difficulty 4.5 the grilles of rooms worth robbing (`VALUABLE` in `vent_plan.gd`) are welded: look through, but use the door. One way in per floor always stays.
- Crawling normally is quiet. Holding **Shift** is faster but rattles, and residents and microphones hear it.
- Better houses have obstacles (`hazards`): a sensor from 3.4 that blinks and raises the alarm, a fan from 5.6 that turns in intervals and hurts. Wait for the pause or press **F** next to it to switch it off for a minute.
- With at least two officers at the house, wanted players get tear gas after 18 seconds in the shaft, with a warning six seconds earlier. Officers also crawl in more often. Test: `tests/vents_rules.gd`.

## Minigames at the control boxes
- Every device, the old cameras and lasers included, has its own minigame in `security_games/<kind>_game.gd` on top of `security_game.gd`: record an empty picture (camera), steer the beam with mirrors (laser), keep the wire tight (tripwire), hide noise in noise (microphone), move only while the eye is shut (motion sensor), match a weight (plate), tape the dome, follow the wire to the horn (siren), tap the beat (pulsing laser), drain the tank (fog cannon), ground the current (shock grid), hand crank (shutter), land the drone, close the bottles by pressure (gas), sort friend and foe (sentry gun).
- `level` runs from 0 to 1 with the difficulty of the house. Escape stops without consequences. Every mistake makes a small noise, the third one sets the device off: alarm, or the rattle, shock or gas of that device.
- Solved, the device is off for 55 seconds, without a mistake for 90. The world keeps running meanwhile. The host checks distance, mask and time (`_game_over` in `security_gadgets.gd`).
- New device: a row in `KINDS` and a game file with the same name. `tests/security_games.gd` plays every game with a bot on three levels.

## Proximity voice chat
- `voice_chat.gd` records, packs (`voice_codec.gd`, IMA ADPCM, 6 to 12 KB/s) and sends 40 ms blocks to the crew over transfer channel 2. The microphone only runs with crew members around, during the test in the menu, or alone when the player asks for it.
- The listener works out volume, walls, direction and range from the own settings. Vents count as the place in the house above them. Talk key: **CapsLock** (`voice_talk`), can be rebound.
- Settings > Sprachchat (`voice_menu.gd`) is built from the table `OPTIONS`: microphone, gain, talk mode, voice effects, range, falloff, walls, direction, buffer, ducking, display, plus volume and mute for each crew member. Saved in `user://county_voice.cfg`. A new setting is one row in `OPTIONS`.
- Sneaking: speech louder than the set limit counts as noise for a masked player. The packet carries how far, the host passes it to `security.hear`, so residents, guards and microphones react. The bar at the left shows the level and the limit. Every player can turn this off for the own voice ("Bewohner und Geräuschmelder hören mich").
- Tests: `tests/voice_chat.gd`, `tests/voice_coop.gd` (host and guest).

## Voices, calls and the encyclopedia (0.8)
- Every NPC says each line once (`Voices.first_time`, `fresh_line`, reset with the session). After the last one he stays quiet. Merchants too.
- While a story scene runs (`voice_chat.gd story()`), only the scene itself speaks: it sets `Voices.staged` around its own call. Crew voice chat is muted as well unless the player allows it.
- `county_cries.gd`: short spoken "Uff!", "Autsch!", "Ich blute!" for hits, screams only on fire. Nobody makes a sound when dying; last words of bosses are text only.
- A witness cannot phone while in a fist fight, for 9 s after any hit, or when knocked out. A running call ends at once (`county_crime.gd _cannot_phone`).
- Someone knocked out or arrested can be executed. That is always the second option, never the first.
- The encyclopedia belongs to the save (`progress.book`), for guests too. Older saves inherit the old profile encyclopedia once.
- Tab "Zivilisten": entries in `bestiary.gd CIVILIANS`, unlocked by seeing them within 16 m (also through a vent grille) or killing them (`county_bestiary.gd`).
- Workshops have a glass pane in front of the merchant (`vent_plan.gd panes`). During the install scene only the mechanic talks.
- First person: hands and head follow the real step (`player.gd _feel_steps`, `first_person_rig.gd _free_hand`). Head movement can be switched off in the settings.
- Test: `tests/voices_and_book.gd`.

## Races, scopes, clothes (0.9)
- Street races are laps now (`street_race.gd`). `_course` looks for a loop around a few blocks that passes the current road (430 to 1500 m, ideally 850 m) and repeats it 2 to 5 times, about 2.7 km in total. Start and finish are the same line. The host sends the points of one lap only.
- Before the start `Plan` shows the track from above, then 3, 2, 1. Arrows on the road, boards before each corner and a pink line on the map show the way. You only win after all laps (`race.done`), leaving the track shows a hint.
- Leaning in a scope tilts picture and crosshair (`player.gd lean_roll`, `scope_view.gdshader cant`). `bar_drinks.gd` adds its sway on top instead of overwriting the roll.
- Leaning out of a car window works in both views. The outside camera moves next to the window (`_sync_chase_camera`).
- Two-wheelers have their own drawing in `car_status.gd`.
- Every kind in `county_map.gd POIS` needs a shape in `county_map_pin.gd`.
- Clothes: the paint view saves exactly what the preview shows. Do not turn equal colours into a base colour, masks and hats derive other shades from it. Helper meshes on a model need the meta `glow`, otherwise `paint_kit.gd pieces` counts them.
- In exported builds a script error can crash the game. Never touch a panel again after an action that rebuilds it.
- Schattenklinge and the FBI shadow appear about once every 14 game days (`county_villains.gd rare`, saved in the checkpoint).
- Voice chat stops when a player is dead (`voice_chat.gd silenced`). Someone who is only down can still call for help.
- Test: `tests/scope_race_and_more.gd`, `tests/street_race.gd`.

## Stims, medicine slot, hiding, chase clock (0.10)
- Healing (`player_gear.gd use_medicine`) shows a meter and does not stop you walking. Only shooting, switching or similar input cancels it, the item is then kept (`interrupt`, `_while_moving`).
- Belt slot 4 is medicine on X: tap uses it, hold X and scroll changes the kind. Contents: `stims.gd MEDICINE`.
- Stims: table `stims.gd STIMS`, items in `city_valuables.gd`, found in the loot pools of `property_profile.gd`, sold at the hospital desk (`hospital_panel.gd`, `county_market.gd buy_medicine`, only inside the hospital). Several can run at once.
- "Weckruf" brings a dead teammate back on the spot. Other machines only know that someone is dead through `stims.gd down(peer)`; `player.health` of a remote player always stays 100. If a teammate nearby carries one, the dead player waits up to 16 s longer.
- Loadouts only keep guns the player may buy at his level (`loadouts.gd _drop_locked`). Found guns can always be used.
- Bribe: phone, police contact, `county_crime.gd BRIBE`. Every further time on the same day costs 50 % more.
- Chase clock: `chase_left` runs down while nobody sees you, then the escape timer starts. `chase_music.gd` fades to `chase_calm.ogg` during the escape (made from chase.ogg with `tools/music/make_calm_chase.py`).
- Hiding (`hideout.gd`): every container of `county_body_storage.gd KINDS` and car boots. A new kind needs a row in `SPOTS` (eye, body height, look limits, opening, chance to be searched) and a shape in `hide_view.gdshader`. The player really sits inside, so nobody sees him. Officers within 3.2 m may look inside; whoever was seen climbing in is always pulled out.
- Test: `tests/stims_and_hiding.gd`, two players: `tests/stims_coop.gd`.

## Kurogane, town outlines, canals (0.11)

- **Outlines:** neither town is a rectangle any more. `tools/city/plan_towns.py` writes the plan: a warped, irregular street net for Kurogane with fingers along the trunk road, and suburbs for County Heat that branch off the old ring or the trunk roads. Output: `assets/town_plan.json` (streets, junctions, outlines) and `assets/town_gap.png` (distance to the town edge). Use `roads.in_city(at, margin)`, `roads.town_at(at)` and `roads.town_gap(at)`; never test against a rectangle.
- **Rebuild order:** `plan_towns.py` → `tools/city/export_towns.gd` (inside Godot) → `pack_infill.py --kurogane` and `--vororte` → `make_alleys.py` with the same switches → `make_kurogane.py` → `join_towns.py`. Run it from the committed `city_infill.json` and `alleys.json`, and empty `town_blocks.png` before the export.
- **Saves:** every building of 0.10 keeps its name and place. The old houses search their lot on the old terrain first, then the new streets are stamped. Small houses in the way of a suburb street moved: their number in the list now belongs to a suburb house.
- **Kurogane** lies south of County Heat on the trunk road and has its own station (RE 2), shrine, pagoda, five gang areas and level crossings. Signs use a cut-down Noto Sans CJK JP (`tools/city/make_font.py`, SIL OFL); run it again after adding Japanese text.
- **Things to do** (`kuro_life.gd`, lists in `kuro_data.gd`, side stories in `assets/kuro_stories.json`): eight food stalls with 24 dishes, karaoke, two arcades, batting cage, dice, 26 hidden locker keys, a daily fortune at the shrine, 14 side stories, street brawlers who introduce themselves, the Sparkassen-Bär who carries everybody's money, and a five-round cage tournament. All names and characters are original. Progress belongs to the crew and is saved; the Kurogane-Pass pays for complete sets.
- **Glut and styles:** hits and good parries fill the Glut bar in fist fights. When it is full, the camera key (V) lands a Glutschlag. Two dojos teach the styles Wirbelwind and Bulle; switch with 1, 2 and 3 during a fight.
- **Canals:** use F at a round Gullideckel on the pavement or at a square Gully at a junction. Level 1 runs below every street of both towns, levels 2 to 8 are generated. Ladders open per level and stay open. Monsters, canal dwellers and police fight each other; police only follow when you are wanted.
- **Commands:** `/kurogane hin · schläger · bär · käfig · pass · glut · stile` (host).
- **Performance:** residents are surveyed in slices instead of all at once, distant traffic moves every second or third step, rooms are only checked near players, city asphalt uses one strip per lane, and far houses and covers are drawn in fields.

## Plots, people, raids (0.12)

- **Plots** (`plots.gd`, `plot_site.gd`, `plot_parts.gd`, `plot_editor.gd`, `plot_kits.gd`): twelve plots, sold in the phone under Estates. A plot node hangs under the city and answers the same questions as a house (`footprint`, `holds`, `floor_for`, `front_door`). Parts are plain dictionaries, chunks are built in worker threads, walking paths come from a navigation mesh (`plots.route`). A new part is a row in `plot_parts.gd KINDS` and a shape in `build`.
- **Staff** (`home_staff.gd`, `home_panel.gd`): guards, bodyguards, workers, mercenaries, three robots and residents. The list lives in `property_owners[key].staff`, so it is saved and sent like the furniture. The host spawns the figures as extras of kind `staff` when somebody is near. `data.doors = key` lets a figure open the doors of a plot. `engage()` is the shared NPC against NPC fight.
- **Looks** (`looks.gd`, `look_editor.gd`): one kit for players and staff. `fixed` keeps the head of robots and residents. `"vito:Kopf"` in a set list takes only that piece of a figure.
- **Raids** (`home_raids.gd`): thieves and gangs, every 28 to 55 minutes at most, never in the first 25. With a player within 120 m they are real figures (kind `raider`), otherwise the host calculates the result. Command: `/raid diebe` or `/raid bande`.
- **Own security** (`home_tech.gd`): the devices of `security_gadgets.gd` as furniture, section "Sicherheit" in the shop. Door devices snap into the frame. They only act on raiders. A camera reports to the phone, the police can then be called from the app "Leute".
- **Residents**: a merchant with a home gets his whereabouts from `staff.lives_at`.
- **Fuel** (`fuel_stations.gd`): every pump works. `county_city.gd STATIONS` turns six apartment houses into stations and keeps their numbers; `city_infill.gd GONE` leaves out the small houses in front.
- **Map**: quest signs move aside for shop icons (`_beside_pins`), plain-clothes police never show up. The quest trail follows every step and ends at the giver (`county_quests.gd _lead`).
- **Inventory**: medicine stacks. In trunks and cupboards drag to move, right click to turn, click to transfer (`inventory_grid.gd _transfer_input`, `car_trunk.gd arrange`).
- **Typing**: while a text field is being edited, `coop.gd _input` leaves every key to it. Only Escape ends it.
- **Underground**: `under_guide.gd` leads to the marker and to the own body. `climbing.gd` handles ladders and vertical ducts.
- Tests: `plots`, `plot_raid`, `home_raid`, `home_coop` (host and guest), `fuel`, `look_editor`, `under_guide`, `third_aim`, `mask_outside`, `show_draw`, `typing_stacks`.

## Muzzle slot, race collisions (0.12.1)

- **Slot `pierce`**: the reinforced muzzle no longer blocks the suppressor. `weapon_catalog.gd tidy_parts` moves it in old saves, loadouts and pickups. Append new slots at the end of `SLOT_ORDER`, the network kit is packed in that order.
- **Races**: `street_race.gd collide` pushes every rival out of cars, buses, trams and other rivals (flat boxes from the collision shapes). The host decides. A rival that is stuck backs up and drives around. `field_car.gd race_safe` blocks every loss of condition for all five cars until the race is over.
- Tests: `muzzle_slot`, `race_collision`.

## Voices, attachments, captives, dice (0.12.2)

- **Rule for all voice acting: spoken lines are English, every text and subtitle is German** (like Vesper). Never generate German recordings. Add the German line in the game, its English version in `tools/voices/figures_en.json`, then run `make_figures_en.py` (Kokoro, one voice per figure). `make_voices_en.py` does the same for the bar and the heist.
- **Attachments** (`attachment_models.gd`): muzzles, magazines, lamp and open sights. The same shapes are used on the gun, on the floor and in the inventory. Small parts carry the meta `detail` and do not count for paint numbers.
- **Captives**: putting one down turns the bundle back into the figure (`county_knockout.gd lay_down`), so he can be executed, carried again or left for the police.
- **Self-defence** (`county_crime.gd struck_first`, `defended`): whoever starts a fist fight brings no stars when he dies, whatever the weapon. Police always count, and so does anyone who only hits back.
- **Dice house** (`kuro_games/dice.gd`): scene on its own small stage. Space jumps to the result, a second press leaves. The host pays after the scene (`_settle_bet`).
- Tests: `knockouts`, `self_defense`, `dice_house`, `gun_models`, `voices`.

## YouTube on the home television (0.12.3)

`web_tv.gd` (shared state, sync, local page), `web_addon.gd` (browser extension), `tv_panel.gd` (remote control, opens with interact).

- Browser: gdCEF 0.20.0 (Lecrapouille/gdcef, MIT, Chromium). It is **not** in the repository. Each player fetches it once from the remote control (980 MB, SHA-256 pinned in `web_addon.gd`); only the part for the own system is unpacked to `user://fernseher`. Loaded with `GDExtensionManager` the first time a TV shows YouTube. Without it everything else works.
- The host keeps `tube` in the furniture entry: list, video, index, pos, stamp, play, round. One viewer leads (follows the playlist, reports every second); the others correct themselves when more than 2.5 s off. If the leader leaves, the next viewer takes over; with nobody watching it stands still.
- Always the official embedded player, visible, with its ads. No ad blocking, no download, no background play: walking away pauses it, after 15 s the browser closes.
- Page and player state go through a tiny server on 127.0.0.1 inside the game.
- Tests: `web_tv.gd`; real browser with `GDCEF_DIR`, `TV_VIDEO` and `-- shots`; two players `web_tv_coop.gd`. Both use a rebuilt player (`web_tv_mock.gd`), YouTube itself has to be tried in the game.

## Melee rework, gun shove (0.12.4)

- `fight_motion.gd` holds every stance, stroke (wind-up, hit, follow-through, recovery) and guard once, for the figure (`crew_model.gd _pose_fight`) and the first-person view (`first_person_rig.gd _pose_duel`). Only a Vector3 is sent: x = hand and kind, y = 2 + progress, z = stance/guard.
- Bare hands know two poses: fists close to the own face, or forearms together in front of it to block. Never hands above the head. No modelled boxing fists: figures keep their normal hands.
- `blade_trail.gd` draws the sweep of a weapon. Hits stop the swing for a moment, push the camera and throw the enemy back. Sounds: `tools/sounds/make_fight.py`.
- New weapons: `katanas` (one blade per hand), `combat_knife`. Two-handed weapons strike with both mouse buttons.
- Blocking works with the weapon in hand; a blade hurts the attacker (`county_brawl.gd _bite`, other enemies `melee_world.gd parry`).
- Enemies slip to the side like the player with Q/E (`_slip_away`), good ones more often and with a counter.
- Middle mouse with a gun drawn shoves up to eight enemies back (`gun_shove.gd`), also while reloading; constant shoving tires.
- Eyebrows of passers-by now follow their mood (`character_skin.gd` meta `cell`).
- Tests: `blade_fight.gd`, `gun_shove.gd`.

## Canal dungeon rework, TV without download (0.12.5)

- Lore: down there you are on Pilz-Paule's pills, that is why rat and mushroom people exist. `canal_trip.gd` (`canal_trip.gdshader`) wobbles picture and colours, stronger in waves; sometimes the animal heads vanish for a blink. Strength in the settings.
- Map `canal_chart.gd`, map view "Kanäle": only what you walked yourself is drawn. A room appears as a whole once you enter it, a passage piece by piece and simply breaks off where you have not been. Every player has an own map, saved with the character (`canal_chart` in `county_checkpoint.gd character`). Wheel zooms, drag pans, buttons change the floor.
- New enemies in `canal_people.gd KINDS`; `gun`/`burst`/`shot`/`keep` make a shooter. `_pick` never repeats the last two kinds and answers drawn guns with more shooters.
- Events `canal_happenings.gd`: rat flood, blackout, guarded chest, captive, turf war, trader, trip wave with illusions.
- Room furniture `canal_plan.gd scenes`, built in `county_canals.gd _scene`.
- TV: without the addon YouTube opens in everybody's own browser at the same moment. The addon is installed in the main menu (`addon_card.gd`).
- Tests: `canal_dungeon.gd`, `canal_coop.gd`.

## The facility: extraction shooter with horror (0.13.0)

Folder `facility/`. Names and designations in `teams.gd` come from the SCP wiki (CC BY-SA 3.0, credits in that file, which keeps that licence). Rooms, emblems, sounds and lines are our own; so are the creatures.

- **Way in** (`gate.gd`): Gate A in the western mountains around (-1620,-340), not on the map, and a steel door on canal levels 4 and 6. Whoever gets close is flashed, gassed and wakes up as D-class. All belongings go home as a yellow parcel (`_send_home`, picked up through `county_furniture.gd _pick`).
- **Run** (`facility.gd start_run`): the host rolls everything: layout (`plan.gd`, `CHANCE` per room), guards, prisoners, loot and at most one twist (`TWISTS`, 25 percent together, "sofort" most often). One exit and the lift to the silo always exist. Nobody is placed dead; bodies only come from people who died during the run.
- **Four creatures, always** (`teams.gd four`): drawn from the seed out of 24, all equally likely, and the layout follows them (that many chambers, AI core only with 079, stairs only with 087). 1471 and 2521 need no room. One walking creature breaks out in the same moment as the prisoners, in 15 percent of the runs two (`run.first`), the rest stay locked until somebody frees them or their timer runs out (`CELL_TIMER`, 100 to 280 s after the breach). Its first goal is always the next closed chamber (`aims.gd freeing`, `rampage`); until all are open it only kills who comes within `AWAY` metres. Creatures pick the nearest human, players have no priority (`crew.gd _target`, `nearest_soul`).
- **Warhead** (`warhead.gd`, `facility.gd set_armed`): runs 90 s once armed. Any player at the console can switch it on or off. `data.bomb` is "an", "aus" or "raus". The O5 council (3 percent of the runs, `teams.gd rat`, with three of Alpha-1) walks down, arms it, guards it and vanishes `LEAVE` seconds before the blast. `BURN` lists the groups that may want it too (GOC most of all), they try to get out in time. Everybody else disarms it: guards and task forces unless the council or the site itself ordered it, groups, as a last resort scientists. After 11 to 18 minutes the site arms it by itself, and again 4 to 6 minutes after somebody switched it off.
- **Rewards** (`PRIZES`): being alive in the site when the warhead goes off counts as a win and pays $5000, a normal escape $3000, being led out as a prisoner $1000.
- **Prisoners**: at most `PARTY` (3) follow one player, they only pick up guns and ammunition. Nobody takes a second weapon, and everybody else mostly leaves things lying (`crew.gd _grab`, `data.itch`). Who is being led out walks in a row behind the guard (`aims.gd _behind`).
- **Donnerwetter** (`storm_gun.gd`, item `arc_thrower`): always on the stand next to the warhead. Three charges of `BEATS` pulses, no reload, not for sale (`UNSOLD`). Hold fire, the arc jumps between up to five targets, 64 damage per pulse. Loot on levels 2 and 3 is laid when the first player arrives (`_lay_rest`), because there is no floor before.
- **Weapons** work inside without a mask (`county_crime.gd can_fire`). Dropped weapons need a full parts list, `Catalog.tidy_parts` fills missing slots. Test: `facility_guns.gd`.
- **Exits:** manhole (loud, 22 s), supply rail (needs all levers), Gate A (card 3, then across the yard). The warhead kills everybody inside.
- **Doors** (`door.gd`): buttons on both sides, state kept by the host. People open them, creatures break them, broken ones stay open.
- **Creatures** (`crew.gd` rules, `beast.gd` body, models from `tools/creatures/make.py`, see `facility/models/README.md`): own designs with skeleton and animations. 096 Der Lange rages when looked at, 173 Die Statue moves and changes its pose only while unseen (everybody blinks every 6.5 s), 682 Das Reptil comes back after death, 106 Der Teer-Opa walks through walls, 610 Der Fleischmensch is very slow but one touch kills and converts, 035 Die Maske lies around disguised as an item, laughs and changes place, whoever picks it up dies, 966 Der Unsichtbare is only visible in a lamp beam or one metre away, 3812 Der Fehler breaks light, rooms and gravity.
- **Ten more creatures** (`breeds.gd`, bodies from `tools/creatures/more.py`, sounds from `tools/sounds/make_facility_more.py`): 457 Der Brennende sets fires and grows with every victim; 009 Das rote Eis never moves but its ice creeps through open doors and freezes whoever stays on it; 217 Die Aufgezogenen walk in jerks and infect; 066 Das Knäuel rolls after people and deafens them with music, which also tells everybody where they are; 250 Das Skelett breaks doors; 822 Der Minenkaktus seeds mines that go off when somebody runs past; 008 Die Erwachten raise the dead and infect; 1360 Der Androide repairs itself; 3199 Die Brut lays eggs that hatch; 990 Der Traummann puts players to sleep (false exits, waking up elsewhere). What players see or suffer lives in `perils.gd`.
- **Experts** (`response.gd`): the rolled creatures decide which task forces arrive. `freed` runs when a chamber opens, the squad arrives 55 to 100 s later. A capture can fail: the beam only slows the creature (`tugged`), it keeps attacking and lashes at the people holding the beam (`_fight_back`), and every loss costs `SETBACK` of the progress. `EFFORT` sets how long each creature takes. A new squad tries again 60 to 110 s after the last one died. `EXPERTS` maps a creature to its unit, creatures without one get one of `HUNTERS`. As long as the creature the last unit came for is free, the next arrival is the same unit in 75 percent of the cases (`next_unit`, `SAME`), the same rule holds for foreign groups (`next_group`). Nine-Tailed Fox (`run.fox`) and Chaos Insurgency (`run.chaos`) each appear in a quarter of the runs, then they come first. At most `MOST` units per run. Such a squad does not shoot its target, it holds it with its tool until it is boxed (`bind`). If the squad dies, the next one follows. Anderson Robotics comes for 1360, the Church of the Broken God protects 217. A new creature needs a row in `teams.gd OBJECTS`, a model, a row in `EXPERTS` and an entry in `bestiary.gd`.
- **Prisoners** (`crew.gd NATURES`, `_search`, `_leave`, `_grab`): everybody wants out and nobody knows the map. They try the blocks they have visited least and use an exit once they see it (manhole takes time, rail needs power, Gate A needs a card of level 3). They pick up loot and drop it when killed. Unarmed prisoners never attack players; one who finds a weapon fights guards, a few turn on everybody, and rarely one wants the weapon of an armed player.
- **Goals** (`aims.gd`, host only, called from `crew.gd` when nobody is being shot at):
  - Guards and task forces bring scientists out and arrest D-class. Order, chase, butt with the gun (`facility.gd _butt`), tie up, lead to the exit on a rope (`rope.gd`). Standing still without a drawn gun means no butt. They only open fire on players who shoot at the Foundation or kill a scientist or guard in front of witnesses (`hot`, `witnessed`, `struck`), or in the twist "hart". Alpha-1 and the council always shoot.
  - Rope: 3.1 m of slack, then it pulls. Jump repeatedly to break free, harder every time. Weapons and cards go into the guard's `sack`, killing the guard frees you and drops them. Led out means outside with nothing and no reward.
  - Chaos Insurgency collects D-class, players included, hands out a gun and opens an exit. Everybody else is shot.
  - Scientists (`anlage_forscher`) hide or head for an exit they know, pull the power levers, join guards.
  - Creatures share their prey (`rally`), cut off the way and break other chambers open (`rampage`).
  - Up to four D-class trust a player (`party`), follow, pick up weapons and defend him. Trust falls when they die near him, they leave when shot at or abandoned. At the exit they come along (bonus).
  - Other groups (`teams.gd aim`, `aims.gd _errand`): hunt creatures, open their chambers (truce with the creatures), collect loot and leave with it, visit 914 and 079 first, kill people, bring people out, hand out presents. Eighteen task forces hunt creatures instead of looking for scientists first.
  - Squads enter through Gate A lift, rail or manhole (`facility.gd _entry`) and split into teams of two or three (`muster`).
  - People sprint at speed 5 and above for about seven seconds (`crew.gd _pace`). Nobody fires through his own people (`_own_in_way`).
  - Tests: `facility_aims.gd`, rope in co-op: `facility_coop.gd`.
- **Chaos:** creatures roam towards the living and kill everybody in reach.
- **Looks** (`dossier.gd`, `kits.gd`, `wardrobe.glb`, `uniform.gdshader`): every task force, group and council member wears its own uniform over the game's blocky figure. Of that figure only size, face and movement remain visible; its boxes get `layers = 0` and still define hit shapes and corpses. All clothing, armour, helmets and gear are our own models from `tools/wardrobe` (`python3 tools/wardrobe/make.py`, then import): about 110 parts made of bevelled boxes and plates, each triangle tagged with a material slot. `dossier.gd` lists parts and colours per unit, `kits.gd` merges them into one mesh per joint, shared by the unit. Samsara has four different members (`members`). Rule: the Foundation is rich, so clean elite gear, tailored suits, no rags. Emblems: `facility/emblems.png`, cut from community charts with `tools/emblems/cut.py`, CC BY-SA 3.0, credits in `dossier.gd`.
- **Start** (`plan.gd _far_start`, `facility.gd _people_in`): three or four cell blocks with ten cells each, every cell with a bunk and a toilet; 12 to 20 prisoners, one per cell, all locked in until the breach 6.5 to 9 seconds after the start (waking up takes about 6). The player wakes in the block farthest from every exit; at least `FAR_OFF` (15) rooms and straight corridor pieces lie in between, otherwise the plan is rolled again. Up to four prisoners of his block follow him as soon as the cells open (`aims.gd befriend`). Chat command `/scpgenstart` puts you straight into a cell with a new breach.
- **Death and capture** (`again.gd`): after dying inside, two buttons appear at once: **Nochmal** (alone: a new breach; in co-op with someone alive inside: back into the same one as a new prisoner) and **Zurück nach County Heat**. Until the choice you stay down and can still be revived. An arrest drops your weapons on the floor; everything else stays with you, also when the guards lead you out to the surface.
- **Encyclopedia, tab "Einheiten"** (`bestiary.gd teams`): 101 entries, opened when you see somebody of that unit.
- **Encyclopedia** (`bestiary.gd ANOMALIES`, tab "SCPs"): "??? 0/18" until the first visit (`enter_site`), entries open on meeting (`meet_scp`), stored in the savegame. `/enzyklopädie max` in the chat opens every page of the encyclopedia.
- **More anomalies (0.14.0, `wonders.gd`):** 939 Das Rudel is blind and hunts by noise (`loudness`: running, voice chat, shots; crouching is silent) and calls with stolen voices. 049 Der Arzt kills by touch and sews the dead back together (`crew.gd _doctor`, `patient`). 2521 Der Lauscher comes when somebody keeps talking and drags the talker away, silence stops it. 1471 Der Begleiter sends photos of your own back, turn round quickly or it gets closer. 087 is a dark staircase of 26 storeys below a hatch (`tower`, level 4), loot improves with depth, Das Unten climbs up and stops only in lamp light. 131 Die Äuglein follow players and stare at 173. 079 is a computer that locks doors, cuts the light, reports players to the guards, opens cells and fires the tesla gates early until somebody pulls the plug. 914 refines items (dial from very coarse to very fine, `LADDERS`).
- **Tesla gates** charge audibly and discharge when somebody walks in. Guards carry a transponder. Dead once 079 is off.
- **Phone light:** real lamps inside the facility (`wonders.gd _process`), the city version only works at night above ground.
- **Loot that lasts:** `relics.gd`. Flummi, Schlund and Frostglocke fly in `county_ordnance.gd`; "Das letzte Wort" and "Klagelied" are collector weapons.
- **Performance:** the host simulates the whole level at full rate while the city idles (`_rest_city`). About 6 ms per step with 44 people against 7 ms for the city.
- Saving inside counts as not having escaped: loading puts you outside without loot.
- Tests: `facility_plan.gd` (200 layouts), `facility.gd`, `facility_forces.gd` (the four, breakout, repeat rule, warhead, Donnerwetter), `facility_wonders.gd`, `facility_book.gd`, `facility_coop.gd`. Sounds: `tools/sounds/make_facility.py`, loudspeaker: `tools/voices/make_facility.py`.
