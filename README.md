# Afterfall

A 2.5D open-world pixel-art survival RPG for Android, made in Godot 4.4.1 (GDScript).
You are a survivor at Relay Nine. A radio is using a dead woman's voice to call people
underground. Find out why, and switch it off.

## Play on your phone
1. **[Download AFTERFALL-0.3.apk](https://github.com/ulziibatuguy/Afterfall/raw/main/apk/AFTERFALL-0.3.apk)** (31 MB).
2. Open it and allow "install unknown apps" if Android asks.

It is signed with a test key, so Android may say the developer is unknown.
It installs over 0.1 and 0.2 and brings your old save with it.

## Монгол хэл
Гарчгийн дэлгэц дээрх **Монгол хэл** товчийг дарна уу. Тохиргооноос мөн сольж болно.
If the phone itself is set to Mongolian, the game starts in Mongolian.

## What is new in 0.3
- The whole game in Mongolian, with a language button
- Play with friends far away, using a room code
- Chat, with quick phrases

## Also in the game
- A story in 40 steps with choices and three endings, plus three side jobs
- A 10-floor dungeon, each floor harder, with a guardian on every floor and bosses
- 28 weapons: guns, bows, melee and four magic weapons
- Minecraft-style inventory: hotbar, 3x3 crafting table, recipe book, armour, storage, trading
- Animals, monsters, a village, a ruined city, a fort, random houses in the woods
- Day and night, rain, sun glare, shadows, minimap and full map
- Co-op for 2 to 4 players
- Three save slots

## Controls
| Do | How |
|---|---|
| Move / look | Left stick / drag on the right side |
| Fire or swing, aim, reload | Buttons on the right |
| Use, open, talk | The button that appears when you are near something |
| Change weapon | Tap a hotbar slot, or the arrows button |
| Heal | The `+` button left of the hotbar |
| Inventory and crafting | The pack button right of the hotbar |
| Map | Tap the minimap |
| Chat | The speech bubble button |
| First / third person | The eye button |

`Settings > Move buttons` lets you drag the layout.

**Inventory:** tap a stack, then tap where it goes (or drag it). Hold to take half.
Tap the crafting result to make one, hold to make as many as you can. Tapping a recipe
in the book lays it out on the table for you.

## Multiplayer
Everyone needs the same version (0.3).

**Far away (internet):**
1. Host: `Multiplayer`, then `Far away (internet)`: `Host my world` or `Host a new world`.
2. Send the room code (like `AK7-M2QX`) to your friends. The pause menu shows it again.
3. Friends: `Multiplayer`, type or paste the code, `Join`.

Keep the game open while your friend joins.

**Same Wi-Fi or hotspot:** host with `Same Wi-Fi`; friends tap the game under
"Games found on this Wi-Fi", or type the host's address.

The host's world and story are shared. Stand next to a fallen friend and press use to revive
them, or press use on a friend to hand them what you are holding.

**About online play:** game data passes through free public test servers
(broker.emqx.io, broker.hivemq.com, test.mosquitto.org). They are run by others, promise
nothing, and may be slow or down. Messages are encrypted with a key made from the room code,
so anyone who has the code can join. Do not send private things in chat.

A headless server mode exists (`godot --headless --path . -- --server`, UDP port 24565).

## Build it yourself
1. Open `project.godot` in Godot 4.4.1.
2. Regenerate art and audio (optional; needs Python with numpy and Pillow): run the scripts
   in `tools/art`.
3. Export with the "Android" preset using your own keystore. The key used for the released APK
   is deliberately not in this repository.

## Tests
- `godot --fixed-fps 60 res://tests/tests.tscn` needs a window; exit code = failures
- `tests/coop.sh path/to/godot` runs a host and a guest against each other
  (add `--relay=127.0.0.1:1883`, with a local MQTT broker running, to test the online path)
- `tests/relay.sh path/to/godot` checks the online relay over TLS (needs `mosquitto` and `openssl`)
- `godot --fixed-fps 60 res://tests/shots.tscn -- /some/folder` saves screenshots

See [docs/PROGRESS.md](docs/PROGRESS.md) for what is done, what is not, and what is untested.
