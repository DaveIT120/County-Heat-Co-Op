# County Heat Co-Op

A PvE heist game for up to three players for online co-op with a room code, or local co-op over LAN or Hamachi.

## Play the prototype

On Windows, double-click **Start Game.bat**. If prompted, select Godot 4.5 or a newer 4.x release. You can also place the extracted Godot executable (for example, `Godot_v4.5-stable_win64.exe`) in `bin/`. Godot 4.3 can crash during startup. Set the optional `GODOT_EXE` environment variable to its full path to remember a custom installation.

On Linux, install Godot 4.5 or later and run `sh start.sh` from the repository root. The launcher finds `godot4` or `godot` on your PATH, imports the assets, and starts the game. For a standalone download, run `GODOT_EXE="/full/path/to/Godot" sh start.sh`.

On either platform, you can also import `project.godot` in the Godot editor and press F5.

Move with WASD, look with the mouse, and jump with Space. Press **V** to switch between first and third person. The 4,096 × 4,096 metre county has winding highways, narrower side roads, hillside switchbacks and a connected downtown street network. Head north from spawn to pass beneath the east–west viaduct. Follow its ramps to travel across the upper deck. Falling off the map returns you to spawn.

Press **Esc** for the main menu. Under **Einstellungen → Tastenbelegung**, select an action and press a new keyboard key or mouse button. Changes are saved for this player. **Standard wiederherstellen** restores the default layout.

In third person, **B** cycles through the centered view above the head, right shoulder and left shoulder. The mouse turns the head up to 80° in either direction before the body follows. Movement starts immediately relative to the camera, with the body turning toward the new direction as the character moves.

Hold **Shift** to sprint. At spawn, look at the red button on the table marked **SHOOTING RANGE** and press **E**. The range has all 21 firearms, caliber-specific ammunition, and universal attachments. Use **E** to pick up items and **I** to open your 6×4 inventory. Drag items inside the case to rearrange them or outside the panel to drop them. Select an item to read its description or rotate it. Use **left mouse** to shoot, **right mouse** to aim, **R** to reload, **F** to inspect, **G** to customize, and **H** to stow or draw. The heavy machine gun fires from its marked mount.

Every sight, magazine, and barrel part fits every gun. Put a sniper scope on a pistol, a drum on a revolver, or a suppressor on a machine gun. The suppressed police SMG comes with its suppressor installed and you can remove or swap it. Drum magazines hold the most rounds and reload more slowly. Quick-change magazines preserve capacity and speed up reloads.

Press **C** to toggle crouch and **Ctrl** while moving on the ground to slide. The minimap follows you. Press **M** for the county map, scroll to zoom, and drag to pan.

The range stocks reflex and holographic sights plus 2×, 4×, 8× and 16× optics. Hold **right mouse** to aim and scroll the **mouse wheel** to change the optic's magnification. Zoom controls can be rebound in Settings. First person shows the full optic view. In third person, the character keeps facing the target while aiming. A hip-fired shot briefly turns the character to face the target, and its tracer starts at the weapon's muzzle.

With empty hands, click **left mouse** for a quick punch or hold it for a heavy strike. Hold **right mouse** to block. Raise the guard just before impact to parry. Hit markers confirm punches and shots on valid targets.

The clothing table at the range stocks a Hawaiian shirt, sunglasses, and three protective vests. Press **O** for **Kleidung & Ausrüstung**. In the inventory, double right-click an item to hold it, or press **G** to drop the selected stack. While holding supplies, hold **right mouse** to charge a throw and release to throw one item. Drops and throws become physical pickups shared in co-op. Reloading and inspecting use the current camera perspective.

Nearby shots leave visible tracers and show an amber direction cue for the player under fire. The range has 15 dummies in three rows, each with a hit counter, plus three steel plates. Use the red **RETURN TO SPAWN** button near the range entrance when you're done.

The sedan is parked to the left of the spawn road. Look at the driver's door and press **E** to enter. From the seat, look at the ignition, light switch or radio and press **E** to use that control. Use **WASD** to drive and **X** to brake. Stop and look at the inside door handle to exit.

Hard impacts damage the sedan. It catches fire at 10% body condition and explodes at 0%. The **WERKSTATT** pallet next to the car supplies spares and fuel. The range stocks tier 2–5 upgrades. Open the hood with **E** for engine-bay work or stand at a wheel to replace tires. Choose **Am Auto nutzen** in the inventory and complete the part's installation steps. Close the hood before starting the engine.

Press **Tab** to open the co-op menu. **Online-Koop:** one player selects **Raum erstellen** and sends the code, up to two friends enter it and select **Beitreten**. No Hamachi needed. **Lokaler Koop:** one player selects **Hosten**, the guests enter the host's LAN or Hamachi IPv4 address and select **Beitreten**. The host listens on UDP port 7000 and can start with one or both guests. For local testing, enter `127.0.0.1` in each guest window.

Use a separate profile for each player so the host can restore their progress. All three players can share a car. Guests use the passenger door in turn to take the front and rear seats.

### Player HUD controls

While playing, press **1**, **2**, or **3** to select the primary, secondary, or throwable slot. The ammo counter displays the caliber of your selected firearm. In a debug build, choose a test caliber in the clothing menu, close it, and press **F4** to see how much of a 10-point hit the equipped vest absorbs. The stationary County Police officer is by the spawn table.

### Cheat chat

Press **T** or **/** to open commands. Type a prefix, use the arrow keys to choose a suggestion, and press **Tab** to fill it in. **Enter** runs the command and **Esc** returns to play. Commands affect your current player.

- `/give <item_id> <amount>` accepts all inventory items, including weapons, ammunition, attachments, clothing, grenades and vehicle parts. Examples include `/give compact_pistol 1`, `/give patrol_vest 1`, and `/give spark_plug 2`. Type `/give ` to browse the item IDs. Grants respect available grid space and weapon ownership. The shortcuts `primary_ammo` and `secondary_ammo` select the caliber for that weapon slot.
- `/fly true` enables flight with WASD, Space to rise, and Ctrl to descend. Hold Shift while flying forward for a 4× speed boost. Use `/fly false` to return to walking.

## Development

The stairway along the side wall leads upstairs in apartments, offices, terraced homes and villas. Each landing opens onto a furnished floor. Upper rooms load around nearby players as they climb.

The city around spawn has 22 connected local streets and avenues, with sidewalks, walk-in shops, County Trust banks, and office towers. Mid-rise apartment blocks transition into lower terraced neighborhoods toward the western and southern edges. Follow the county roads to find residential neighborhoods, villas, Copper Cup cafés, Opal & Ore jewelers, police stations, fuel stops, markets, and a garage. Storefront entrances face their road.


Use the [shared workflow](documentation/AGENTS.md) for every update. Keep other project Markdown files in `documentation/`.

The [gameplay implementation guide](documentation/GAMEPLAY.md) documents controls, feature ownership, and the templates for new guns, inventory items and vehicles.
