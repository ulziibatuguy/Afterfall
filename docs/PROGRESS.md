# AFTERFALL progress

## Version 0.3: implemented and checked on desktop
154 automated checks in one game. Host and guest as two separate programs: 48 checks over the
local network and 52 through a relay broker on the same machine. 18 checks of the relay itself
(TLS, encryption, failover, reconnecting).

- Mongolian: menus, HUD, items, creatures, story, dialogue, chat buttons; language button
- Online play with room codes through public MQTT brokers
- Chat with quick phrases, and a session-only developer command
- Signed APK (version code 3, same key as 0.2); the files packed inside it start on desktop

### Not tested in 0.3
- The real public brokers: they cannot be reached from the build machine, so no game has
  been played over the internet yet
- A real Android phone, including whether text fields stay above the on-screen keyboard
- Mongolian wording has not been read by a native speaker

## Version 0.2: implemented and checked on desktop
119 automated checks in one game, plus 44 checks with a host and a guest running as two
separate programs on one machine.

- All 40 story steps play through to the third ending using the game's own functions
- All 10 dungeon floors: every room reachable over 5 seeds, guardians seal the stairs
- All 28 weapons damage an enemy and appear in the character's hands
- Inventory, 50 recipes, trading, shared storage, side jobs, hunting, gathering
- Saving: 3 slots, checksum, backup copy, restore after quitting
- Touch: movement, looking, every main button, hotbar, minimap, inventory, layout editor
- Co-op: join, movement, combat, monsters, loot, story, storage, gifts, revive, dungeon,
  leave and rejoin with the same pack
- Signed APK (version code 2); the files packed inside it start on desktop

## Story length: an estimate, not a measurement
No person has played 0.2 from start to end. The estimate for a first run is about 1 to 2
hours, more with side jobs, exploring and deaths. The automated run skips walking, aiming
and dying, so it says nothing about duration. The two-hour target is not confirmed.

## Not tested
- A real Android device for 0.2 or 0.3: frame rate, heat, vibration, notches, app switching, sound
- Co-op between real phones, over real Wi-Fi or a hotspot (only tested within one computer)
- Difficulty balance, especially dungeon floors 6 to 10
- Gyroscope aiming (an axis may need flipping) and gamepad controls
- The "Android AAB" export preset (needs Google's SDK and Gradle)

## Not built yet (asked for in the original brief)
- Matchmaking, friend lists and invites (online play is by room code only)
- A game server of our own (the free brokers promise nothing)
- Fishing, farming, base building
- Temperature and fatigue
- Weapon durability and attachments
- Snow mountains, industrial zones, rivers and lakes as separate regions
- Random world events beyond wandering monsters
- Voices

## Known limits
- 180 to 600 draw calls per frame in desktop screenshots. If a phone drops frames, choose
  Medium or Low in Settings; combining plant textures is the next optimisation
- Not ready for Google Play: the APK targets API 34 (Play needs 36) and Godot 4.4.1's native
  library is 4 KB page aligned (Play also wants 16 KB). Needs a newer Godot and a Gradle build
