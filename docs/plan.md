# Plan: BOND

Source: [spec.md](spec.md). BOND replaces Fry Station, the fry-cooking prototype this repo started as. Wave 1 (#34, #35 and #36, all merged) removed that prototype and put players into a grey-box house together. This plan is everything after it: twelve PRs, B1 to B12, in merge order.

Every creative call was delegated, so section 2 makes them. Each one is a config value, a table row or a few lines.

## 1. What gets built

A first-person co-op horror game for one to four players: one house, three nights of objectives, one entity that possesses players, and friends who pull each other off the ceiling.

The rule that outranks every task: **`main` always plays in co-op.** Two people can clone it, run the play script, host and join, at every commit. A task that would break that gets cut down until it does not.

### Stack

| Piece | Choice | Why |
| --- | --- | --- |
| Engine | Godot 4.7.2-stable, GDScript with type hints | Already pinned. `tools/godot.sh` and the play scripts download it. |
| Renderer | Compatibility | The other players' machines are unknown. Spot and omni lights with shadows are enough for torchlight. |
| Networking | Godot's high-level multiplayer over ENet, UDP port 7777, direct IP | Built in. No account, no server, no SDK. |
| Authority | The host runs every rule. Solo is a host with no clients. | One code path to test. |
| Models | Blender 5.3, run headless from Python scripts, exported as `.glb` | Free, scriptable, and the script is the source. No `.blend` in the repo. |
| Sound | CC0 recordings, processed with ffmpeg, plus a synthesised drone | The spec puts sound first. CC0 can sit in a public repo. |
| Format, lint, tests, CI | Unchanged: gdtoolkit 4.5.0, `tests/run.gd`, one `checks` job running `tools/check.sh` | They work. |
| Distribution | Clone the repo and run `play.sh`, or `play.bat` (which runs `play.ps1`) | No installer, no store, no signing. |

Nothing here costs money or needs an account.

## 2. Defaults this plan chooses

| Question | Default | Where it lives |
| --- | --- | --- |
| Who the crew is | Cleaners booked by a letting agent for an end-of-lease clean | spec |
| The twist | The agent is the Occupant. The rite calls it out instead of shutting it in. One random player gets a different last line. | `night.gd`, B11 |
| A way to refuse | Walk out of the front door on night 3 without finishing. Cut this first if B11 runs long. | B11 |
| Does the Occupant chase | No. It is a position in a room graph plus a scare director. No pathfinding, no chase AI. | `occupant.gd` |
| When possession starts | When dread passes `possession_min_dread`, on any night. Night 1 caps dread just above that, so a slow crew meets it once. | config |
| Losing | Every player possessed or down: the night restarts. No lives, no timer. | `night.gd` |
| What possession timeout does | The player is dropped and is down until revived | `possession.gd` |
| Solo possession | The same rule object, with the struggle cap lifted to 1.0 whenever no other player is standing | `possession.gd` |
| Inventory | None. A player has `salt_charges` and, on night 3, `candles`. Two integers. | player |
| The name | One made-up three-syllable word per run, one syllable per clue. Never a real person's name. | `name_gen.gd` |
| Saying the name | Hold V. No microphone, no voice chat. | B9 |
| Lighting | Power on, bulbs removed. Torches, moonlight, camera flash, candles. | house |
| Sprint, crouch, jump | None. Walking speed is an `@export` on the player. | player |
| Joining mid-night | Allowed. The newcomer asks the host for a snapshot. | `main.gd` |
| Who validates a hold | The acting peer times its own hold. The host checks reach and state, not the stopwatch. This is a game for friends on a LAN. | B2 |
| What is committed | Processed audio and `.glb` files, with their `.import` files. Never `.blend`, never `.godot/`. | `AGENTS.md` |

## 3. Design

### Layout

```
project.godot
config/game_config.tres       every rule value
scenes/main.tscn              Main: menu, session, World, Players (wave 1)
scenes/house.tscn             the house, built at start by scripts/house.gd from its tables (wave 1)
scenes/player.tscn            the networked player (wave 1)
scenes/systems/*.tscn         one scene per game system, loaded when a game starts
scenes/world/*.tscn           things the crew uses: cabinet, salt line, crate, clue, candle
scenes/scares/*.tscn          one scene per scare, with its own props
scripts/main.gd, house.gd, player.gd    wave 1
scripts/core/                 rules with no scene dependency
scripts/systems/              the node around each rule object
scripts/world/                interactables
scripts/scares/               one script per scare
scripts/audio/                cue table, drone synthesis
assets/audio/                 CC0 sounds
assets/models/                .glb exported from Blender
assets/CREDITS.md             one row per third-party file
tools/                        check.sh, godot.sh, audio/build.sh, blender/*.py
tests/                        run.gd, test_case.gd, test_*.gd
```

Wave 1 is merged and this plan uses its names. `Main` (`scripts/main.gd`) holds `World`, `Players` and `UI`, starts a game in `_start()` and ends it in `show_menu()`. The house is built by `scripts/house.gd` from its `ROOMS`, `YARDS` and `OPENINGS` tables. A player node is named after its peer id and owned by that peer.

### Three layers

**Rules** (`scripts/core/`) are `RefCounted` or `Resource` scripts. They take a `GameConfig` and plain data (ids, room names, numbers), hold state, and move only on `tick(delta)`. No nodes, no `Timer`, no wall clock, no multiplayer API. Random choices come from a `RandomNumberGenerator` passed in, so a test can seed it.

**Systems** (`scenes/systems/`, `scripts/systems/`) each own one rule object. On the host a system ticks its rules from `_process`, turns their signals into RPCs, and answers requests from clients. On every peer it draws the result: HUD, lights, sound. A system's own HUD is a `CanvasLayer` inside its scene. There is no shared HUD script.

**World and scares** are what players see and touch. They hold no rules. An interactable forwards the use to its system. A scare plays when told to.

### Main and its systems

B2 adds a `Systems` node to `Main`, beside `World`. `_start()` instances every scene in `res://scenes/systems/` into it, sorted by name, and `show_menu()` frees them with the rest of the game. In an exported build the folder lists `.tscn.remap` files, so the loader strips a `.remap` suffix before loading. A task adds a system by adding a scene to that folder. No task edits a shared list.

Systems find each other with `get_node_or_null("../Night")` and do nothing when the sibling is not there yet. That is what lets B5, B6 and B7 be built side by side.

| System node | Rule object | Built in |
| --- | --- | --- |
| `Night` | `Night` | B3 |
| `Occupant` | `Occupant`, `ScareDirector` | B5 |
| `Possession` | `Possession` (one per victim) | B6 |
| `Audio` | none | B7 |

Every system has `snapshot() -> Dictionary` and `apply_snapshot(data)`. A joining peer asks the host for them once its own systems exist, and the host answers that peer. The host does not push them on `peer_connected`, which can fire before the joiner's scene is ready.

### Networking

- The host (peer 1) is the only peer that ticks rules. Every system's `_process` starts with `if not multiplayer.is_server(): return` for the rule part.
- State goes out as `@rpc("authority", "call_local", "reliable")` calls: an objective was done, a scare plays, a possession started.
- Intents come in as `@rpc("any_peer", "call_local", "reliable")` calls. The host reads the sender with `multiplayer.get_remote_sender_id()`, never from an argument, and checks that the sender's player is free and within reach of the thing they claim to use.
- A player moves itself. Wave 1's synchroniser, owned by the player's peer, carries position, look and torch. During a possession the host tells the victim's peer where to pin the body, and that peer moves it, so authority over a player never changes hands.
- What the host decides about a player (`state`, `salt_charges`, `candles`) goes through a second synchroniser on the player, owned by the host.
- With no peer set, Godot's offline peer already reports `is_server() == true`. Solo and the tests use that and open no socket.
- `default_port`, `max_players` and `join_timeout` are `GameConfig` keys already (wave 1).

### The house graph

The house is the source of truth for the layout. `scripts/house.gd` builds it at start, one `Node3D` per room: `Entrance`, `Room1`, `Living` and so on. A room's id is that node's name. B1 adds a doors table and a markers table to the script and has it create the nodes below. `HouseGraph.from_scene(house)` reads them once into plain data for the rules.

| Group | Node | Metadata |
| --- | --- | --- |
| `room` | `Area3D` with a box, under each room node | `room_id`, `surface` (`carpet`, `wood`, `tile`, `concrete`, `grass`), `reverb` (`small`, `tile`, `room`, `hall`, `outside`), `indoor` (true for the ten rooms inside the house; false for the yards, the side path, the shed and the storage room) |
| `doorway` | `Marker3D` in the opening | `rooms` (the two room ids it joins), `salt` (true where a salt line goes) |
| `cabinet_spot` | `Marker3D` | none. At least six: kitchen four, bathroom one, stained bedroom one. |
| `supply_spot` | `Marker3D` in the entrance | none |
| `clue_spot` | `Marker3D` | `clue` 0, 1, 2: back bedroom, shed, storage; `wall` true for one upright on a wall |
| `candle_spot` | `Marker3D`, five around the fireplace | none |
| `hatch_spot` | `Marker3D` at the fireplace hatch | none |
| `scare_spot` | `Marker3D` | `scare`: the scare id it belongs to |
| `spawn` | `Marker3D` (wave 1) | none |

The outdoor boxes are larger than their ground rectangles, so that every point a player can stand on is in exactly one room. `Backyard` takes everything behind the house, including the strip outside the back door.

Rooms and the ways between them, as wave 1 built them:

```mermaid
graph LR
    FrontYard --- Entrance
    Entrance --- Room1
    Entrance --- Living
    Living --- Dining
    Dining --- Room2
    Dining --- Nook
    Nook --- Bathroom
    Dining --- Corridor
    Corridor --- Kitchen
    Corridor --- Room3
    Corridor --- Backyard
    Backyard --- Shed
    Storage --- SidePath
    SidePath --- Backyard
    SidePath --- FrontYard
```

`Room1` is the front bedroom, `Room2` the stained bedroom, `Room3` the back bedroom. The crew leaves from `Entrance`. Thirteen of the fifteen edges are the doors in `OPENINGS`. The other two are open air: the side path meets both yards.

Nine doorways take salt: eight inside the house (`Entrance|Room1`, `Entrance|Living`, `Dining|Living`, `Dining|Room2`, `Bathroom|Nook`, `Corridor|Dining`, `Corridor|Kitchen`, `Corridor|Room3`) and the back door (`Backyard|Corridor`). The opening from the dining room to the nook takes none: the line at the bathroom door covers it. A doorway's id is its two room ids in alphabetical order, joined with a bar.

`HouseGraph` answers `room_at(position)`, `neighbours(room)`, `path(from, to)`, `distance(from, to)` (doors crossed) and `doorway_between(a, b)`. `Main` builds one from the house when a game starts and exposes it as `graph` (B3).

### Config

Every rule value is a `GameConfig` key. B2 adds all of them, with a `validate()` that rejects times at or below zero and fractions outside 0 to 1, so later tasks do not touch the file. A task that needs a new key adds the key, its default, its validation and its row in the README tuning table.

| Key | Default | Used by |
| --- | --- | --- |
| `gather_time` | 3 s | Night: how long everyone standing must be in the entrance to leave |
| `dread_rate` | 0.004 per s | Night: dread gained per second |
| `dread_per_objective` | 0.03 | Night: dread gained per objective step |
| `dread_starts` | 0.0, 0.3, 0.6 | Night: dread at the start of nights 1, 2, 3 |
| `dread_caps` | 0.5, 0.8, 1.0 | Night: the most dread nights 1, 2, 3 allow |
| `seal_time` | 2 s | Cabinet: hold to seal |
| `salt_time` | 1.5 s | Salt line: hold to lay |
| `salt_bag_charges` | 4 | Supply crate: charges per refill |
| `photo_cooldown` | 2 s | Camera: time between flashes |
| `clue_read_time` | 3 s | Clue: hold to read |
| `candle_light_time` | 1.5 s | Candle: hold to set and light |
| `rite_speak_time` | 8 s | Rite: how long everyone standing holds V |
| `occupant_move_interval` | 20 s | Occupant: time between roaming steps |
| `occupant_stalk_interval` | 6 s | Occupant: time per room while stalking |
| `salt_delay` | 8 s | Occupant: extra time to cross a salted doorway, which burns the line |
| `possession_min_dread` | 0.4 | Occupant: no possession below this |
| `possession_cooldown_max` | 120 s | Occupant: gap between possessions at dread 0 |
| `possession_cooldown_min` | 45 s | Occupant: the same at dread 1 |
| `possession_windup` | 5 s | Occupant: warning time in the room before it takes someone |
| `occupant_recover_time` | 30 s | Occupant: time out of play after being driven off |
| `scare_gap_max` | 50 s | Director: gap between scares at dread 0 |
| `scare_gap_min` | 15 s | Director: the same at dread 1 |
| `scare_hush_time` | 3 s | Director: silence before a loud scare |
| `false_alarm_chance` | 0.3 | Director: share of picks that are false alarms |
| `possession_time_limit` | 40 s | Possession: time until the victim is dropped, down |
| `drag_down_time` | 5 s | Possession: one rescuer, uninterrupted |
| `max_draggers` | 2 | Possession: rescuers that count |
| `rescue_decay` | 0.1 per s | Possession: progress lost per second with nobody dragging |
| `struggle_step` | 0.04 | Possession: progress per mash |
| `struggle_cap` | 0.5 | Possession: the most that struggling alone can fill while a teammate is standing |
| `fling_interval` | 9 s | Possession: time between flings |
| `fling_keep` | 0.5 | Possession: share of progress kept after a fling |
| `name_speak_time` | 2 s | Possession: hold V this long to say the name |
| `name_range` | 8 m | Possession: how close the speaker must be |
| `name_cooldown` | 30 s | Possession: shared by the crew |
| `revive_time` | 4 s | Possession: hold to revive a downed player |

Counts come from the scene, not the config: the number of cabinets is the number of `cabinet_spot` markers. Feel values (walk speed, mouse sensitivity, reach) are `@export`s on the player. Presentation timings (how fast a body rises, how long a flash lasts, footstep spacing) are `@export`s or constants on the view that uses them.

### Players

A player is `FREE`, `POSSESSED` or `DOWN`. It carries `salt_charges` and `candles`. All three are synced. A player's room is `graph.room_at(player.global_position)`. The player script exposes what the systems need and nothing else:

- `focused`: the `Interactable` under the crosshair within reach, with a prompt on the HUD.
- `set_controlled(on)`: when on, the player ignores movement and look input and goes where `pin_to(position)` sends it.

`Interactable` keeps the interface Fry Station used: `prompt_text(player)`, `interact(player)`, `interact_hold(player, delta)`, `interact_release(player)`, `set_highlighted(on)`. A hold runs on the acting peer, stepped by `delta` against a `GameConfig` duration, and shows a progress ring. When it completes, the peer sends one request to the host.

### Night

`Night` holds the night number, the objective list, dread and a state.

```mermaid
stateDiagram-v2
    [*] --> ACTIVE
    ACTIVE --> LEAVING: every objective done
    LEAVING --> ACTIVE: an objective undone
    LEAVING --> WON: everyone standing in the entrance for gather_time
    ACTIVE --> LOST: nobody standing
    LEAVING --> LOST: nobody standing
    WON --> [*]
    LOST --> [*]
```

- An objective is `{id, need, done}`. `progress(id, amount)` moves `done` and can go down (a salt line burnt away).
- `tick(delta, standing, standing_in_entrance)` raises dread, capped for the night, and runs the gather countdown.
- `WON` starts the next night after a title card. After the last night that exists, the run ends on an end card and returns to the menu. `LOST` restarts the same night.
- Starting a night resets cabinets, salt, players and the Occupant, and moves everyone to a spawn point.
- `name_known()` is false until B9 gives it something to know.

The `Night` system counts standing players from their states each tick. It exposes `salted()` (the ids of the doorways with a line) and `break_salt(doorway)`, and emits `world_event(name, position)` on every peer for `seal`, `salt`, `refill`, `photo` and `salt_burn`. The `Audio` system turns those into cues, so no world script plays a sound.

| Night | Objectives |
| --- | --- |
| 1 | `seal` (every cabinet), `salt` (every salt doorway), `photo` (every indoor room) |
| 2 | `clues` (3) |
| 3 | `ring` (1), `candles` (5), `hatch` (1), `speak` (1) |

On nights 2 and 3 the salt lines from night 1 are still there and still matter, but they are not objectives.

### The Occupant

`Occupant` holds a room, a target and a state. It is ticked with plain data: each player's id, room, state and whether their torch is on, plus which doorways are salted.

```mermaid
stateDiagram-v2
    [*] --> ROAMING
    ROAMING --> STALKING: dread and cooldown allow, a target is picked
    STALKING --> WINDUP: in the target's room
    WINDUP --> STALKING: the target left the room
    WINDUP --> POSSESSING: possession_windup ran out
    POSSESSING --> RECOVERING: the possession ended
    RECOVERING --> ROAMING: occupant_recover_time
    STALKING --> ROAMING: no free target left
```

- **Roaming.** Every `occupant_move_interval` it steps to a neighbouring room. The higher the dread, the more it leans towards rooms with players.
- **Picking a target.** Each free player scores 2 for being alone in their room and 1 for a torch that is off. The highest score is taken, ties broken by the seeded RNG. The gap between possessions runs from `possession_cooldown_max` at dread 0 to `possession_cooldown_min` at dread 1.
- **Stalking.** One room along the shortest path every `occupant_stalk_interval`. A salted doorway costs `salt_delay` more and emits `salt_broken(doorway)`.
- **Windup.** The warning. The target has `possession_windup` to leave the room.
- Signals: `moved(room)`, `windup_started(target)`, `windup_cancelled`, `possess(target)`, `salt_broken(doorway)`.

Every peer is told which room the Occupant is in. The drone needs it.

### The scare director

`ScareDirector` holds the scare table and picks from it.

- A scare is `{id, rooms, min_dread, cooldown, weight, loud, false_alarm}`.
- It waits a gap that runs from `scare_gap_max` at dread 0 to `scare_gap_min` at dread 1, then picks by weight among scares whose room has a player in it or next to it, whose own cooldown is over, and which did not play last.
- `false_alarm_chance` of picks come from the false alarms.
- A loud scare emits `hush(scare_hush_time)` first and the scare after it.
- Signals: `hush(duration)`, `scare(id, room, target)`.

A scare is a scene in `scenes/scares/` whose root extends `Scare` (`id`, `play(target)`, `reset()`), with its own props. The `Occupant` system puts each one at the `scare_spot` marker with its id and plays it on every peer. A scare changes nothing the rules can see.

| Scare id | Room | Loud | Built in |
| --- | --- | --- | --- |
| `possum` (false alarm) | roof over any indoor room | no | B5 |
| `silence` (false alarm) | everywhere | no | B5 |
| `breath` | behind a lone player | no | B5 |
| `walker` | `Corridor` | no | B5 |
| `hatch` | `Living` | no | B5 |
| `face` | one cabinet, picked per run | yes | B10 |
| `photo` | the room being photographed | yes | B10 |
| `mattress` | `Backyard` | no | B10 |
| `hands` | `Storage` | yes | B10 |
| `shadow` | `Room2` | no | B10 |
| `curtains` | `Room1` | no | B10 |
| `knocking` | `Storage` | no | B10 |
| `glimpse` | a doorway next door, at the torch's edge, seen only by its target | no | #86 |

The Occupant's body is `scenes/occupant_figure.tscn`: about 2.3 m tall, too thin, dark and unlit. Grey-box in B5. B8 may replace the mesh.

### Possession

`Possession` is one victim's ordeal: `progress` from 0 to 1, `time_left`, and a fling clock.

- `tick(delta, draggers)`: adds `min(draggers, max_draggers) * delta / drag_down_time`. With no draggers, removes `rescue_decay * delta`. Runs the fling clock and `time_left`.
- `struggle()`: adds `struggle_step`, but struggling alone cannot lift progress past the cap. The cap is `struggle_cap` while another player is `FREE`, and 1.0 when none is. That one line is solo mode.
- `salt()` and `say_name()` free the victim at once.
- Every `fling_interval`: `flung` is emitted and progress is multiplied by `fling_keep`.
- Ends with `freed(how)` at progress 1, or `taken` when `time_left` runs out. `how` is `dragged`, `struggled`, `salted` or `named`.

The `Possession` system does the rest: it tells the victim's peer to pin to the ceiling and where each fling lands (a point in the same room), counts who is dragging, takes the thrower's salt charge, checks `name_range` and `name_cooldown`, and sets the player `DOWN` on `taken`. A victim freed by struggling with nobody else standing wakes at a random spawn point. A downed player is revived by holding interact for `revive_time`.

What players see and hear is presentation: the rise, the shake, the camera roll and red edges for the victim, the scream at the victim's position.

### The name

`NameGen.make(rng)` returns three syllables from three fixed lists of invented syllables (`Mur`, `a`, `wen`) and the joined name. Reading clue `n` reveals syllable `n` to everyone. The HUD shows what is known: `MUR · _ · WEN`. Saying the name works once all three are known.

### Sound

**The cue table.** `Sfx` (`scripts/audio/sfx.gd`) maps a cue name to one or more streams and a bus. `Sfx.play_3d(parent, cue, position)` plays a random variant at a point and frees itself. `Sfx.play(parent, cue)` is the same without a position. An unknown cue does nothing, so gameplay tasks can call cues before the files exist.

**Buses.** `Ambience`, `World`, `Footsteps`, `Voices`, `Scares`, `Drone`, all into `Master`. B4 creates them empty. B7 adds a reverb bus per `reverb` value and a `Muffled` bus with a low-pass filter.

**The mix (B7).**

- Room reverb uses `Area3D`'s own reverb-bus properties on the `room` areas, set from each room's `reverb` metadata. The 3D players' `area_mask` has to include the areas' layer.
- A source in a different room from the listener goes through `Muffled`. The test is the house graph's `distance`, not a raycast.
- The ambience bed: insects and wind outside, fridge hum as a 3D source in the kitchen, room tone inside.
- The drone is synthesised. Its volume and pitch follow the graph distance from the listener's room to the Occupant's.
- On `hush`, the insects fade to nothing for the duration.
- Footsteps play at each player from their speed and their room's `surface`.
- The scream is a 3D source on the victim with a range that covers the house.

**The sound set (B4).** Loops are OGG Vorbis. One-shots are mono WAV, so they position cleanly.

| Cue | Kind |
| --- | --- |
| `amb_insects`, `amb_wind`, `amb_fridge`, `amb_room` | loops |
| `step_carpet`, `step_wood`, `step_tile`, `step_concrete`, `step_grass` | 4 variants each |
| `possum`, `creak`, `knock` | 3 variants each |
| `cabinet_shut`, `tape`, `salt_pour`, `salt_burn`, `shutter`, `match`, `hatch`, `door`, `cloth`, `thud` | one-shots |
| `breath`, `whisper` | 2 variants each, the whispers reversed |
| `scream`, `scream_low` | a human scream, and a pitched-down distorted copy |
| `stinger_hit`, `stinger_rise` | loud scare hits and a reversed riser |

Sources, in this order: OpenGameArt items marked CC0, Kenney packs (CC0), Wikimedia Commons files marked CC0 or public domain. Nothing that needs a sign-in. Nothing from a library whose licence forbids redistributing the raw files. Each file gets a row in `assets/CREDITS.md`: path, title, author, source URL, licence, what was changed. `tools/audio/build.sh` holds the download URLs and the ffmpeg commands, so the set can be rebuilt.

### Art

The house stays built by `scripts/house.gd`. Its boxes are the collision and the floor plan, and the art pass changes only what is seen.

`tools/blender/build_kit.py` builds the pieces a box cannot be: the fireplace and its hatch, a ceiling rose, cornice, the kitchen cabinet run and bench, window and door frames, skirting, the shed, the mattress, the Occupant's figure. It exports them as `assets/models/kit.glb`. `house.gd` places them from its tables and gives floors, walls and ceilings real materials. The Blender script is the source and is run by hand, not by CI.

The look: dark charcoal carpet with darker stains, white walls, ornate plaster ceiling roses and cornices, a painted brick fireplace with a small iron hatch, red-brown floorboards, cream kitchen cabinets with a black bench and white tiles, black bathroom tiles. Materials are flat colours, procedural, or CC0 textures credited in `assets/CREDITS.md`. No photograph of a real place is used, traced or sampled.

## 4. Tasks: free, in merge order

This list is the whole autopilot plan after wave 1. Each task is one PR under 30 files (a `.gd` file brings a `.gd.uid` with it, and an asset brings an `.import`). Every task passes `tools/check.sh`, adds tests for the rules it adds, keeps the invariants in `AGENTS.md`, and leaves `main` playable in co-op.

"With" names tasks that touch separate files and can be built at the same time. Three lanes run side by side: **A** (rules and netcode), **B** (the night and the mix), **C** (assets).

| # | Task | Difficulty | Depends on | With | Lane |
| --- | --- | --- | --- | --- | --- |
| B1 | House markers and the room graph | medium | #35 | B2, B4 | B |
| B2 | Game root, config and networked interaction | hard | #34 | B1, B4 | A |
| B3 | Night 1: objectives, cabinets, salt, photos, leaving | medium | B1, B2 | B4, B5 | B |
| B4 | CC0 sound set, credits and the cue table | medium | #33 | B1, B2, B3 | C |
| B5 | The Occupant and the scare director | hard | B1, B2, B4 | B3, B6 | A |
| B6 | Possession | hard | B2, B4 | B5, B7 | A |
| B7 | Sound mix: buses, room reverb, ambience, drone, footsteps | medium | B3, B4 | B5, B6, B8 | B |
| B8 | House art pass: Blender kit and materials | medium | B1 | B5, B6, B7 | C |
| B9 | Night 2: the name | medium | B3, B6 | B8, B10 | B |
| B10 | Scare set II | medium | B5, B3 | B8, B9 | C |
| B11 | Night 3: the rite and the endings | medium | B9 | B10 | A |
| B12 | Play guide and last renames | easy | B11 | | C |

The game is worth playing together after B3, frightening after B6, and finished after B11.

### B1. House markers and the room graph (medium)

Files: `scripts/house.gd`, `scripts/core/house_graph.gd`, `tests/test_house_graph.gd`.

Acceptance:

- `house.gd` gains a doors table (the two rooms each door joins, and whether it takes salt) and a markers table, and builds every group and metadata key in the house graph table: a `room` area for each of the fifteen rooms, a `doorway` marker for each of the fifteen edges, six or more `cabinet_spot`s, one `supply_spot`, three `clue_spot`s, five `candle_spot`s, one `hatch_spot`, and a `scare_spot` for `walker` (two: where it starts and ends), `hatch`, `mattress` (two: far and near), `hands`, `shadow`, `curtains` and `knocking`.
- Nothing wave 1 built is renamed or moved, and `tests/test_house.gd` passes unchanged.
- The ceiling light in each room goes: the bulbs are out. What is left is faint moonlight and just enough ambient light to make out a wall without a torch.
- `HouseGraph.from_scene(house)` returns a `RefCounted` with `room_at`, `neighbours`, `path`, `distance` and `doorway_between`. It keeps no reference to the scene.
- Tests: every room is present; the edges match the diagram exactly; exactly the nine doorways listed take salt; `path("Room3", "Room2")` goes through `Corridor` and `Dining`; `distance("Storage", "Kitchen")` is 4; each spawn point and each marker lies inside the room it should; a point just outside the back door is in `Backyard`; `room_at` of a point off the lot is empty.

### B2. Game root, config and networked interaction (hard)

Files: `scripts/core/game_config.gd`, `config/game_config.tres`, `scripts/main.gd`, `scenes/main.tscn`, `scripts/interactable.gd`, `scripts/player.gd`, `scenes/player.tscn`, `project.godot`, `tests/test_game_config.gd`, `tests/test_systems.gd`, `tests/test_interact.gd`, `README.md`.

Acceptance:

- `GameConfig` keeps wave 1's three keys and gains every key in section 3 with its default. `validate()` returns no problem for the shipped `.tres`. The README's tuning table lists every key and the Fry Station one is gone.
- `project.godot`: the input actions `photo` (left mouse) and `speak` (V) join `interact` and `toggle_flashlight`. Later tasks do not edit this file.
- `Main` has a `Systems` node. `_start()` instances every scene in `res://scenes/systems/` into it, sorted by name, stripping a `.remap` suffix from each listed file. `show_menu()` frees them. With the folder empty the game runs as wave 1 left it.
- A joining peer asks the host for the snapshots once its systems exist. The host answers that peer with each system's `snapshot()`, and the peer passes each to `apply_snapshot`.
- The player has `focused`, a prompt and highlight for it, press, hold and release of interact, the `FREE`, `POSSESSED`, `DOWN` state, `salt_charges`, `candles`, `set_controlled` and `pin_to`. State and counts go through a second synchroniser owned by the host. Wave 1's synchroniser is unchanged.
- `Interactable` has the interface in section 3. Wave 1 removed the file: restore it from `git show a27a848:scripts/interactable.gd` and trim what was Fry Station's.
- A request from a peer whose player is out of reach, not `FREE`, or not that peer's own is refused on the host. A test covers each refusal.
- Tests run on the offline peer. No test opens a socket beyond what `tests/test_net.gd` already does.

### B3. Night 1: objectives, cabinets, salt, photos, leaving (medium)

Files: `scripts/core/night.gd`, `scenes/systems/night.tscn`, `scripts/systems/night_system.gd`, `scripts/main.gd`, `scripts/world/cabinet.gd`, `scripts/world/salt_line.gd`, `scripts/world/supply_crate.gd`, `scenes/world/cabinet.tscn`, `scenes/world/salt_line.tscn`, `scenes/world/supply_crate.tscn`, `tests/test_night.gd`, `tests/test_night_system.gd`.

Acceptance:

- `Night` behaves as section 3 describes. Tests cover: each objective counting up and down; `LEAVING` only when all are done, and back to `ACTIVE` when one is undone; `WON` after exactly `gather_time` with everyone standing in the entrance, and the countdown resetting when someone steps out; `LOST` when nobody is standing; dread rising by time and by objective and stopping at the night's cap.
- `Main` builds `graph` from the house in `_start()`. On the flat fallback floor, `graph` is empty and `room_at` returns nothing.
- The `Night` system puts a cabinet at every `cabinet_spot`, a salt line at every `doorway` with `salt`, and the crate at the `supply_spot`. With no markers in the scene it spawns nothing and the night still runs.
- It has `salted()`, `break_salt(doorway)`, `name_known()` and the `world_event` signal from section 3.
- Hold interact on a cabinet for `seal_time` to seal it. Use the crate to set `salt_charges` to `salt_bag_charges`. Hold interact at a doorway for `salt_time`, with a charge, to lay the line. Each prompt says why when it refuses ("Out of salt").
- Left mouse fires the flash, a short bright light every peer sees, no more often than `photo_cooldown`. The first photo in each indoor room counts.
- The HUD lists the objectives with counts, then "Gather at the entrance". A title card opens the night. Winning the last night that exists shows an end card and returns to the menu. Losing restarts the night.
- A peer that joins mid-night sees the right cabinets sealed, lines laid and counts.
- A scene test plays night 1 to `WON` on the offline peer by calling the interactables, with time moved by `tick`.
- Cut first if the task runs long: photos.

### B4. CC0 sound set, credits and the cue table (medium)

Files: `assets/audio/**` with `.import` files, `assets/CREDITS.md`, `tools/audio/build.sh`, `scripts/audio/sfx.gd`, `default_bus_layout.tres`, `tests/test_sfx.gd`.

Acceptance:

- Every cue in the sound set table has its files under `assets/audio/`, from the allowed sources, each with a `CREDITS.md` row. A file whose licence page does not say CC0 or public domain is not used.
- A cue with no acceptable source is left out and listed at the end of `CREDITS.md` under "Missing". Nothing is synthesised to fake it.
- `tools/audio/build.sh` rebuilds every file from its URL with the ffmpeg commands used. It is not run by CI.
- No audio file is over 3 MB, and `assets/audio/` is under 25 MB.
- `default_bus_layout.tres` is new (wave 1 removed the old one) and has the six buses.
- `Sfx` behaves as section 3 describes.
- Tests: every file under `assets/audio/` has a credits row and every credits row has a file; every cue in `Sfx` loads; an unknown cue plays nothing and raises no error; a cue plays on its bus.
- The PR body lists each source page so the reviewer can check the licences.

### B5. The Occupant and the scare director (hard)

Files: `scripts/core/occupant.gd`, `scripts/core/scare_director.gd`, `scenes/systems/occupant.tscn`, `scripts/systems/occupant_system.gd`, `scripts/scares/scare.gd`, `scripts/scares/possum.gd`, `scripts/scares/silence.gd`, `scripts/scares/breath.gd`, `scripts/scares/walker.gd`, `scripts/scares/hatch.gd`, their scenes in `scenes/scares/`, `scenes/occupant_figure.tscn`, `tests/test_occupant.gd`, `tests/test_scare_director.gd`, `tests/test_occupant_system.gd`.

Acceptance:

- `Occupant` behaves as section 3 describes. Tests, with a seeded RNG and a hand-built graph: it roams one neighbour at a time; it picks the lone player with the torch off; it never targets below `possession_min_dread` or inside the cooldown; the cooldown at dread 0, 0.5 and 1; stalking follows the shortest path at `occupant_stalk_interval`; a salted doorway adds `salt_delay` and emits `salt_broken` once; leaving the room during the windup cancels it; it emits `possess` after exactly `possession_windup`; it recovers for `occupant_recover_time`.
- `ScareDirector` behaves as section 3 describes. Tests: no scare before the gap; the gap at dread 0 and 1; a scare only fires in or next to a room with a player; no scare twice running; per-scare cooldowns; `hush` comes `scare_hush_time` before a loud scare; the false-alarm share over many seeded picks.
- The `Occupant` system ticks both on the host with dread from `Night` (0 when `Night` is missing), tells every peer the Occupant's room, plays scares on every peer, calls `Night.break_salt` on `salt_broken`, and on `possess` calls `Possession.start(target)` when that system exists and otherwise goes straight to recovering.
- The five scares in the table marked B5 work, each at its `scare_spot` (or at the target player for `breath` and `possum`). A scare with no marker in the scene is skipped.
- Scares call `Sfx` cues by name and work with the files missing.
- A scene test runs ten simulated minutes on the offline peer with one fake player and checks that scares fired, none repeated back to back, and the Occupant changed rooms.

### B6. Possession (hard)

Files: `scripts/core/possession.gd`, `scenes/systems/possession.tscn`, `scripts/systems/possession_system.gd`, `scripts/player.gd`, `scenes/player.tscn`, `tests/test_possession.gd`, `tests/test_possession_system.gd`.

Acceptance:

- `Possession` behaves as section 3 describes. Tests: one dragger frees in exactly `drag_down_time`; two are twice as fast and a third adds nothing; progress decays with nobody dragging and never goes below 0; struggling stops at `struggle_cap` with a teammate standing and reaches 1.0 with none; a fling keeps `fling_keep` of the progress and comes every `fling_interval`; `salt()` and `say_name()` free at once; `taken` fires at exactly `possession_time_limit`; nothing changes after it ends.
- `Possession.start(peer_id)` on the host begins one. Only one runs at a time.
- The victim's peer loses control, rises to the ceiling and is pinned there. On a fling it is thrown to a point in the same room. Other peers see the body move.
- Rescuers: hold interact on the victim to drag; interact with salt in hand to throw it, which costs a charge; hold `speak` for `name_speak_time` within `name_range` to say the name, which the system allows only when `Night.name_known()` is true and `name_cooldown` is over. The victim mashes interact to struggle.
- A rescue bar shows on the victim's and the rescuers' screens.
- On `taken` the player is `DOWN`, lying where they fell, and anyone can revive them with a `revive_time` hold. Freed by struggling with nobody else standing, they wake at a random spawn point.
- The scream is the `scream` and `scream_low` cues, played at the victim for the whole possession and stopped when it ends.
- The Occupant is told when the possession ends.
- A scene test on the offline peer covers: start, drag free, salt free, timeout to `DOWN`, revive, and the solo struggle to a spawn point.

### B7. Sound mix: buses, room reverb, ambience, drone, footsteps (medium)

Files: `default_bus_layout.tres`, `scenes/systems/audio.tscn`, `scripts/systems/audio_system.gd`, `scripts/audio/drone.gd`, `tests/test_audio_system.gd`.

Acceptance:

- The bus layout gains one reverb bus per `reverb` value, each tuned to its room type, and `Muffled` with a low-pass filter.
- Each `room` area sends its sources to its reverb bus, set from the `Audio` system at start. `scripts/house.gd` is not edited.
- Sources in another room from the listener are muffled, by graph distance.
- The ambience bed plays: `amb_insects` and `amb_wind` outside and faint through the walls, `amb_fridge` as a 3D source in the kitchen, `amb_room` inside.
- The drone is synthesised in code and gets louder as the Occupant's room gets nearer to the listener's. It is silent when the `Occupant` system is missing.
- On the director's `hush`, the insects fade out and come back after the duration.
- Footsteps play at every player, by speed and by the `surface` of their room, with a different variant each step.
- Each `Night` `world_event` plays its cue at its position: `tape` and `cabinet_shut` for `seal`, `salt_pour`, `salt_burn`, `shutter`.
- Tests: the room-to-bus mapping; muffling at distance 0 and 1; drone level at distances 0, 2 and 5; the insects are silent during a hush and back after it; a moving player on carpet triggers `step_carpet` and a still one triggers nothing.

### B8. House art pass: Blender kit and materials (medium)

Files: `tools/blender/build_kit.py`, `assets/models/kit.glb` with its `.import`, `scripts/house.gd`, `assets/CREDITS.md`, `tests/test_house.gd`.

Acceptance:

- `build_kit.py` runs under `Blender --background --factory-startup --python` and writes `kit.glb` with the pieces listed in section 3. No `.blend` file is committed.
- `house.gd` places the pieces from its tables and hides the grey boxes they replace (the fireplace, the kitchen bench). Floors, walls and ceilings get materials for the look in section 3, per room surface.
- Collision, room areas, markers, spawn points and node names are unchanged. `tests/test_house.gd` and B1's tests still pass. `Living/Fireplace/Hatch` still exists.
- `kit.glb` is under 10 MB. Any texture is CC0 and has a `CREDITS.md` row.
- Moonlight comes through the windows. There is still no interior light, and it is dark enough that a torch matters.
- The PR body gives the kit's vertex count and file size. Nothing in it comes from a photograph.

### B9. Night 2: the name (medium)

Files: `scripts/core/name_gen.gd`, `scripts/core/night.gd`, `scripts/systems/night_system.gd`, `scripts/world/clue.gd`, `scenes/world/clue.tscn`, `tests/test_name_gen.gd`, `tests/test_night.gd`, `tests/test_night_system.gd`.

Acceptance:

- `NameGen.make(rng)` behaves as section 3 describes. Tests: the same seed gives the same name, two seeds can differ, and a name is always three syllables. The syllables are invented, and no combination spells a real name.
- Night 2 follows night 1, with the `clues` objective and its starting dread and cap.
- A clue sits at each `clue_spot`. Holding interact for `clue_read_time` reveals its syllable to everyone and shows two or three lines of the priest's notes. The second clue ends with: "do not say it at the open hatch".
- The HUD shows the known syllables. `Night.name_known()` is true once all three are found, and the name survives into night 3.
- The clue text is original, quotes no real prayer or scripture, and names no real person or place.
- A scene test plays night 2 to `WON` and checks that saying the name is refused before the third clue and allowed after it.

### B10. Scare set II (medium)

Files: `scripts/scares/face.gd`, `scripts/scares/photo.gd`, `scripts/scares/mattress.gd`, `scripts/scares/hands.gd`, `scripts/scares/shadow.gd`, `scripts/scares/curtains.gd`, `scripts/scares/knocking.gd`, their scenes in `scenes/scares/`, `scripts/core/scare_director.gd` (table rows only), `tests/test_scares.gd`.

Acceptance:

- The seven scares in the table marked B10 work as the spec's scare table describes, each with its own props at its `scare_spot`.
- `face` picks one cabinet per run and plays as that cabinet is sealed. `photo` plays on a flash. `knocking` also answers a player who interacts with the tank, with one knock more than they gave.
- `mattress` only moves while no player's camera faces it.
- Each scare has `reset()` and is back to its start state when a night restarts.
- Tests: every scare id in the director's table has a scene; each plays and resets without error with its marker present and with it missing; the mattress does not move while watched.
- This task can be split into one PR per scare if a coder is free. Each scare is its own files.

### B11. Night 3: the rite and the endings (medium)

Files: `scripts/core/night.gd`, `scripts/systems/night_system.gd`, `scripts/world/candle.gd`, `scripts/world/salt_ring.gd`, `scripts/world/hatch.gd`, their scenes in `scenes/world/`, `tests/test_night.gd`, `tests/test_night_system.gd`.

Acceptance:

- Night 3 follows night 2 with the objectives `ring`, `candles`, `hatch`, `speak`, in that order. Each unlocks the next.
- The ring is poured at the fireplace for one salt charge. Candles come from the crate, five at a time, and are set and lit at the `candle_spot`s with a `candle_light_time` hold. Each lit candle is a real light. The hatch opens with a hold at the `hatch_spot`.
- `speak` completes when every standing player holds `speak` in the living room for `rite_speak_time` without a break.
- The ending plays on every peer: the agent's message, signed with the run's name. One random player gets the other last line. Then back to the menu.
- The other ending: with the hatch not yet opened, every standing player gathered at the entrance for `gather_time` and choosing to leave ends the run with the forfeit card. Cut this first if the task runs long.
- Tests cover the objective order, a broken `speak` hold starting again, the ending choosing exactly one player, and the forfeit ending.

### B12. Play guide and last renames (easy)

Files: `README.md`, `export_presets.cfg`, `.github/workflows/export.yml`.

Acceptance:

- The README describes BOND and nothing of Fry Station: the pitch in three lines, how to play together (kept from wave 1), the controls, what to do each night, how to get someone off the ceiling, and the tuning table with every `GameConfig` key.
- A "Sound credits" line points to `assets/CREDITS.md`.
- No spoiler for the ending.
- The export presets and the export workflow still say Fry Station. They name their builds `bond-*` and `BOND` instead. That change runs the slow export workflow once.
- No gameplay changes.

## 5. Needs money (not part of the plan)

Nothing in section 4 depends on these. Each has a free route the plan already takes.

| What | Cost | Why you might want it | Free route in the plan |
| --- | --- | --- | --- |
| A store release with built-in invites | Steam is US$100 per game, and needs an account | Friends join from a friends list, with no IP address or router setup | Direct IP over ENet (#34) |
| A relay or a rented server | From about US$5 a month | Playing from different houses with no port forwarding | Forward UDP 7777 on the host's router (#36) |
| A mesh VPN | Free tiers exist, but each player needs an account | The same, with no router changes | The same |
| More sound libraries | Free with an account, or up to about US$50 for a horror pack | A wider choice than the no-sign-in CC0 sources | The CC0 set (B4) |
| App signing for macOS and Windows | US$99 a year and from about US$10 a month | Only matters once there are downloadable builds | Run from source with the play scripts (#36). Issues #13 and #14 carry over. |

Issues #15 (store page), #16 (recorded audio) and #17 (private-repo runner minutes) from the Fry Station plan still stand as written.

## 6. Needs you

These are not tasks. Nobody on the team will do them.

- **Your own screams.** Record yourself and a friend screaming and whispering, drop the files over `assets/audio/voice/`, and the game uses them. This is the single cheapest upgrade to the scares.
- **The router.** Playing from two houses with no account means forwarding UDP 7777 on the host's router. Only the person who owns the router can do that.
- **The story calls.** The twist, the Occupant's nature and the three nights were chosen for you (section 2). Change any of them.
- **The nook.** The small empty space outside the bathroom door is built as a nook off the dining room. Say if it should be something else.
- **Two doors.** The layout notes put the stained bedroom off the living room and the storage room's door on the backyard. In the floor plan as built, the stained bedroom shares only a corner with the living room, so its door is from the dining room, and the storage room opens onto the side path. The plan follows the built house. Say if the house should change instead.
- **Licence.** There is none, so the public repo is all rights reserved.
- **Repo settings.** A ruleset on `main` (require a PR, require the `checks` status, block force-pushes and deletion), squash merges only, and automatic deletion of head branches.

## 7. Out of scope

Combat, hiding, inventory screens, character customisation, saving, voice chat, matchmaking, dedicated servers, more than one house, cutscenes, installers and store builds.
