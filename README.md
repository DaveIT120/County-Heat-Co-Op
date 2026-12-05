# County Heat Co-Op

A private two-player PvE heist game for co-op play over Hamachi.

## Play the first-person prototype

On Windows, double-click **Start Game.bat**. If prompted, select your Godot 4 executable. Set the optional `GODOT_EXE` environment variable to its full path to remember a custom installation.

Import `project.godot` in Godot 4.3 or later and press F6 with `world.tscn` open, or F5 to run the project.

Move with WASD, look with the mouse, and jump with Space. Escape releases the mouse and left-click captures it again. Both players spawn on the central meadow of a 4,096 × 4,096 metre county. Follow the winding dirt trail north or south, or head into the pine woods to explore the hills and clearings. Falling off the map returns you to spawn.

Press Tab to open the co-op menu. One player selects **Hosten**. The second player enters the host's Hamachi IPv4 address and selects **Beitreten**. The host listens on UDP port 7000. For two copies on the same PC, enter `127.0.0.1` in the second copy.

The host wears amber and the guest wears teal. Each player sees the other player's movement, jump and look direction from their own first-person camera.

### Player HUD controls

While playing, press **1**, **2**, or **3** to select the primary, secondary, or throwable slot. In a debug build, **F4** previews a 10-point hit from the right. Turn while the red arc is visible to see it track the source.

### Cheat chat

Press **T** or **/** to open commands. Type a prefix, use the arrow keys to choose a suggestion, and press **Tab** to fill it in. **Enter** runs the command and **Esc** returns to play. Commands affect your current player.

- `/give primary_ammo 30`, `/give secondary_ammo 12`, or `/give grenade 2` adds to the corresponding HUD count.
- `/fly true` enables flight with WASD, Space to rise, and Ctrl to descend. Use `/fly false` to return to walking.

## Development


Use the [shared workflow](documentation/AGENTS.md) for every update. Keep other project Markdown files in `documentation/`.
