# Mapmap

A small Godot 4 platform game prototype built around six full-screen areas.

## Run

Open this folder in Godot 4 and run the project. The main scene is `node_2d.tscn`.

## Controls

- Left / A and Right / D: move. Reach a screen edge to travel to the connected area.
- Up Arrow or Space: jump.
- Enter: enter a nearby tunnel or interact with the NPC / weapon prompt.
- Enter near the NPC in Area A: talk; enter your name when prompted.
- M: open or close the area map.
- I: open or close the inventory panel.
- G: draw or holster the gun after crafting it.
- J or left click: fire while the gun is drawn.

## Area graph

The map keeps the theoretical breadth-first levels: A at level 0, B and C at level 1, and D, E, and F at level 2. Each room fills the game view. Same-level connections use screen-edge transitions. Connections between different levels use marked tunnels.

- A connects to B by tunnel.
- B connects to A by tunnel and to C horizontally.
- C connects to B horizontally and to D by tunnel.
- D connects to C by tunnel and to E horizontally.
- E connects to D and F horizontally.
- F connects to E horizontally and to A by tunnel.

The map overlay shows all six areas and highlights the current one. In Area A, the NPC asks for the player's name, answers their question, then exits to the right. The enemy is present whenever Area A loads. Five scrap metal pieces are placed on the ground and platforms. Collect all five to reveal **MAKE A WEAPON**; press Enter or click the button to craft the gun. Area B has a V-shaped staircase and two enemies that chase the player and leave poisonous slime for five seconds; the left enemy starts after two seconds and the right after six. If the player has no gun on entry, they receive one in Area B. The entrance from Area A places the player at the center of the V; defeat both enemies before leaving Area B. Areas C–F have no platforms. Press G to draw or holster the gun; firing with J or left click only works while it is drawn. Dying to the Area A enemy resets the scrap metal collection and removes the crafted gun, so all five pieces must be collected again.
