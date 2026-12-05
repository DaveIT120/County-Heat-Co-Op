# County Heat Co-Op

A private two-player PvE heist game for co-op play over Hamachi.

## Play the prototype

On Windows, double-click **Start Game.bat**. If prompted, select your Godot 4 executable. Set the optional `GODOT_EXE` environment variable to its full path to remember a custom installation.

Import `project.godot` in Godot 4.3 or later and press F6 with `world.tscn` open, or F5 to run the project.

Move with WASD, look with the mouse, and jump with Space. Press **V** to switch between first and third person. The 4,096 × 4,096 metre county has winding highways, narrower side roads, hillside switchbacks and six reserved building sites. Head north from spawn to pass beneath the east–west viaduct. Follow its ramps to travel across the upper deck. Falling off the map returns you to spawn.

Press **Esc** for the main menu. Under **Einstellungen → Tastenbelegung**, select an action and press a new keyboard key or mouse button. Changes are saved for this player. **Standard wiederherstellen** restores the default layout.

In third person, **B** cycles through the centered view above the head, right shoulder and left shoulder. The mouse turns the head up to 80° in either direction before the body follows. Movement starts immediately relative to the camera, with the body turning toward the new direction as the character moves.

Press **Tab** to open the co-op menu. One player selects **Hosten**. The second player enters the host's Hamachi IPv4 address and selects **Beitreten**. The host listens on UDP port 7000. For two copies on the same PC, enter `127.0.0.1` in the second copy.

The host wears amber and the guest wears teal. Each player sees the other player's movement, jump and look direction from either camera mode.

### Player HUD controls

While playing, press **1**, **2**, or **3** to select the primary, secondary, or throwable slot. In a debug build, **F4** previews a 10-point hit from the right. Turn while the red arc is visible to see it track the source.

### Cheat chat

Press **T** or **/** to open commands. Type a prefix, use the arrow keys to choose a suggestion, and press **Tab** to fill it in. **Enter** runs the command and **Esc** returns to play. Commands affect your current player.

- `/give primary_ammo 30`, `/give secondary_ammo 12`, or `/give grenade 2` adds to the corresponding HUD count.
- `/fly true` enables flight with WASD, Space to rise, and Ctrl to descend. Hold Shift while flying forward for a 4× speed boost. Use `/fly false` to return to walking.

## Development


Use the [shared workflow](documentation/AGENTS.md) for every update. Keep other project Markdown files in `documentation/`.
