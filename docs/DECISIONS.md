# Implementation decisions
- **2.5D approach:** real 3D terrain and buildings with nearest-filtered textures;
  characters, creatures and plants are upright billboards lit like the ground.
- **Sprites are baked from posed 3D figures** (`tools/art/render3d.py`), so all facings and
  frames keep the same proportions.
- **Weapons are separate sheets** drawn over the body by `shaders/actor.gdshader`, with hand
  positions from `animations.json`. A new weapon needs one sheet, not a new character.
- **One texel density** (about 61-64 px per metre): large things get large canvases rather
  than stretched small ones.
- **GL Compatibility renderer:** widest Android support. 3D is capped at 1080 lines.
- **Terrain has no physics mesh:** height comes from the same function that builds it.
- **The dungeon is far to the east** of the map (x > 5000) on flat ground, generated from the
  world seed and floor number.
- **Nodes are built in code;** `scenes/main.tscn` is only the entry point.
- **Player reads a `PlayerInput` object,** which touch, keyboard and gamepad write.
- **Co-op is host-authoritative** for monsters, loot, story and storage; each device moves its
  own character. ENet on UDP 24565, discovery broadcast on 24566. A guest's pack is kept in
  the host's save under their name.
- **Alone, the world pauses** while the pack, menu or a conversation is open; with friends it
  cannot.
- **The signing key is not in the repository.** Updates must be signed with the same key to
  install over an existing copy and keep its saves.
