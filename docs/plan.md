# Plan: Fry Station v0.1

Source: [spec.md](spec.md). This plan turns it into eleven small PRs. Where the spec is silent or contradicts itself, section 2 picks a default, and every default is cheap to change.

## 1. What gets built

A grey-box first-person Godot prototype of one fast-food task: dropping fries. One room, one station, one loop (order, fill, cook, drain, salt, bag, hand off), two overlapping orders, and a count of perfect, okay and failed orders. No story, no horror, no real art. The horror hooks are in place but nothing is wired to them.

### Stack

| Piece | Choice | Why |
| --- | --- | --- |
| Engine | Godot 4.7.2-stable, GDScript with type hints | The spec names Godot. 4.7.2 is the current stable release. |
| Renderer | Compatibility | Boxes only, so it should run on any machine. |
| Project root | The repo root (`project.godot` at the top) | Shortest paths. Godot skips dot-folders such as `.worktrees/`. |
| Format and lint | gdtoolkit 4.5.0 (`gdformat`, `gdlint`), pinned in `requirements-dev.txt` | The only GDScript formatter and linter. Free. |
| Tests | A small in-repo headless runner (`tests/run.gd`), no addon | GUT and gdUnit4 would each add hundreds of vendored files. |
| Audio | Synthesised in code as `AudioStreamWAV` | No files to license or download. |
| CI | One required job, `checks`, running `tools/check.sh` | Same command locally and in CI. |

Nothing here costs money or needs an account.

## 2. Defaults this plan chooses

The spec leaves questions open and asks to be corrected. On an unattended run someone has to pick, so these are the picks. Each one is a config value or a few lines in one function.

| Gap in the spec | Default | Where it lives |
| --- | --- | --- |
| A 180 s cook can never fit a 120 s order limit | Ship the spec's own test value, a 20 s cook, with the 120 s limit. `GameConfig.validate()` rejects any config where the limit is not longer than the cook. | `config/game_config.tres` |
| What "slightly late" means | The basket was lifted after the grace window but before it burnt. The flaw is called `overdone`. | `basket.gd` |
| More than one flaw | Still Okay. Only the clock fails an order. | `order_book.gd` |
| Burnt fries | A dead end: lift them and bin them. The order keeps running and fails only if its clock runs out. | `basket.gd` |
| Wasted items | Same as burnt: no instant fail, the lost time is the punishment. | `order_book.gd` |
| Overfilled basket ("over spills") | The portion counts as full, but the basket splashes when lowered and burns the player. | `oil_slot.gd` |
| "Dropping a basket too fast" | There is no speed mechanic with a single interact key. The overfilled-basket splash replaces it. | `oil_slot.gd` |
| "Touching hot oil the wrong way" | Pressing E on an empty oil slot with empty hands. | `oil_slot.gd` |
| How draining works | A basket hangs on the rail for `drain_time` (3 s) before it can be tipped. Set it to 0 for an instant drain. | config |
| Which basket belongs to which order | None. A carton handed off goes to the oldest open ticket. | `order_book.gd` |
| Basket sizes and how many | One size. The rack never runs out. Two oil slots, two rail hooks, one tray. | scene |
| How long fries can sit before binning | Not modelled. | (none) |
| Other sounds | Only the cues the spec lists. | (none) |
| One carry slot | Kept. | `player.gd` |
| How orders ramp up | Two scripted orders per shift, the second partway through the first cook. | `order_manager.gd` |
| Failing a whole shift | No. Orders are counted, nothing else. | (none) |
| What happens after the last order | A summary panel with the three counts and "R: restart". This is not a menu. | `hud.gd` |

## 3. Design

### Layout

```
project.godot
config/game_config.tres      every tunable rule value
scenes/main.tscn             the one scene
scripts/core/                rules with no scene dependency: game_config.gd, basket.gd, order_book.gd
scripts/stations/            one script per station
scripts/audio/               tone synthesis and the cue player
scripts/                     player.gd, interactable.gd, order_manager.gd, hud.gd, basket_view.gd
tests/                       run.gd, test_case.gd, test_*.gd
tools/                       check.sh, godot.sh
```

### Two layers

**Rules** (`scripts/core/`) are plain `RefCounted` or `Resource` scripts. They take a `GameConfig`, hold state, and move forward only when something calls `tick(delta)`. They never touch nodes, `Timer`, or the wall clock. A test can cook a basket for 180 s in no real time.

**Scene scripts** turn input into rule calls and draw the result. Whatever holds a basket ticks it from `_process`: an oil slot ticks the basket in its oil, the rail ticks the baskets hanging on it, `OrderManager` ticks the order book. A scene script may also keep a countdown of its own (the spawn schedule in `OrderManager`, the stun on the player). It takes the duration from `GameConfig` and steps it by `delta`, so a test can advance it.

There are no autoloads. Scene scripts read the config from the `config` export on `Main`.

### Scene tree

Tests find nodes by these names, so they are a contract.

```
Main (Node3D)                    @export var config: GameConfig
  Kitchen (Node3D)               floor, walls, filler boxes
    BasketRack, FryChute, OilSlot1, OilSlot2, DrainRail,
    Tray, SaltShaker, Cartons, Counter, Bin
  Player (CharacterBody3D)       camera, interact ray, held-item slot
  OrderManager (Node)
  HUD (CanvasLayer)
  AudioCues (Node)
```

### Config

Rule values live in `GameConfig`. T2 creates the tuning table in the README, with one row per key. A later task that adds a key adds its default and its row.

| Key | Default | From |
| --- | --- | --- |
| `cook_time` | 20 s | spec's test value (real: 180 s) |
| `grace_window` | 10 s | spec |
| `overcook_limit` | 30 s | spec |
| `fill_min` | 0.70 | spec |
| `fill_max` | 0.90 | spec |
| `order_time_limit` | 120 s | spec |
| `burn_stun_time` | 2 s | spec (a guess) |
| `fill_rate` | 0.4 per second | plan |
| `drain_time` | 3 s | plan |
| `first_order_delay` | 3 s | plan |
| `second_order_cook_fraction` | 0.5 | plan |

The number of oil slots is the number of `OilSlot` nodes in the scene, not a config value. Movement speed, mouse sensitivity and interact range are `@export`s on the player, because they are feel, not rules. Presentation-only timings (how long a resolved ticket stays, the red flash, the beep repeat) are `@export`s or constants on the view that uses them, for the same reason.

### Basket

One `Basket` object is one portion of fries, from the rack to the counter. The container changes (basket, tray, carton) but the object is the same.

```mermaid
stateDiagram-v2
    [*] --> EMPTY: taken from rack
    EMPTY --> FILLED: add_fill
    FILLED --> COOKING: lower
    COOKING --> READY: cook_time
    READY --> BURNT: grace_window + overcook_limit
    READY --> LIFTED: lift
    LIFTED --> DRAINING: hang
    DRAINING --> DRAINED: drain_time
    DRAINED --> IN_TRAY: tip
    IN_TRAY --> BAGGED: scoop
    BAGGED --> DELIVERED: deliver
    BURNT --> WASTED: waste
    DELIVERED --> [*]
    WASTED --> [*]
```

- `waste()` works from every state except `DELIVERED` and `WASTED`.
- `add_fill(amount)` works in `EMPTY` and `FILLED`, and clamps at 1.0. Topping up is allowed until the basket is lowered.
- `portion()` is `SHORT` below `fill_min`, `OVER` above `fill_max`, and `FULL` between them, both ends included.
- `tick(delta)` moves the cook clock in `COOKING` and `READY` and the drain clock in `DRAINING`. It does nothing in any other state. One large tick must land in the right state: from `COOKING`, a tick longer than everything lands in `BURNT`.
- `lift()` on a `READY` basket stops the cook clock, moves it to `LIFTED`, and sets `overdone` when the clock is past `cook_time + grace_window`.
- `lift()` on a `BURNT` basket returns `true` and the state stays `BURNT`, with no `state_changed`. It is the one allowed call that changes no state. The only thing left to do with that basket is waste it.
- `salt()` sets `salted` in `IN_TRAY`.
- `flaws()` returns any of `short_portion`, `unsalted`, `overdone`.
- `cook_progress()` runs from 0 to 1 over the cook. The fry colour and the sizzle volume read it.
- Any other call that is not allowed returns `false` and changes nothing. `state_changed(from, to)` fires once per change.

### Orders

`OrderBook` holds `Order`s: `id`, `time_left`, `result` (`PENDING`, `PERFECT`, `OKAY`, `FAIL`), `flaws`, `is_fake`.

- `add_order(is_fake := false)` starts an order with `order_time_limit` on its clock.
- `tick(delta)` runs every pending clock. An order that reaches zero becomes `FAIL`.
- `hand_off(basket)` takes a `BAGGED` basket, delivers it against the oldest pending real order, and sets `PERFECT` with no flaws or `OKAY` with any. With no pending real order it returns `null` and leaves the basket alone.
- `counts()` returns perfect, okay and fail, real orders only.
- Fake orders are the horror hook. They show a ticket, are never matched by a hand-off, and are never counted. Nothing creates one in v0.1.

`OrderManager` is the node around the book. It spawns order 1 after `first_order_delay`. It spawns order 2 when the first lowered basket has cooked for `second_order_cook_fraction` of `cook_time`, or when order 1 resolves, whichever comes first. When both are resolved the shift is over.

### Stations

Every station extends `Interactable`:

```gdscript
signal event(name: StringName, data: Dictionary)   # the hook a scare script listens to
func prompt_text(player) -> String                 # the action on offer, or why it is blocked
func interact(player) -> void                      # E pressed
func interact_hold(player, delta: float) -> void   # E held
func interact_release(player) -> void              # E released
func set_highlighted(on: bool) -> void
```

The player holds one `Basket` or nothing (`player.held`). A carton is a basket in `BAGGED`.

| Station | Player holds | E does |
| --- | --- | --- |
| Basket rack | nothing | Take a new `EMPTY` basket |
| Basket rack | `EMPTY` basket | Put it back |
| Fry chute | `EMPTY` or `FILLED` basket | Hold to fill at `fill_rate`, release to stop |
| Oil slot, free | `FILLED` basket | Lower it. An `OVER` portion also splashes (T8) |
| Oil slot, free | nothing | Burn (T8) |
| Oil slot, occupied | `FILLED` basket | Splash burn, and the held basket is wasted (T8) |
| Oil slot, `COOKING` | nothing | Nothing. The prompt shows the time left |
| Oil slot, `READY` or `BURNT` | nothing | Lift it into the hand |
| Drain rail, free hook | `LIFTED` basket | Hang it |
| Drain rail | nothing | Take a `DRAINED` basket |
| Tray, empty | `DRAINED` basket | Tip it. Hands are now empty |
| Salt shaker | anything or nothing | Salt the batch on the tray |
| Cartons | nothing | Scoop the tray's batch into a carton, now held |
| Counter | carton | Hand off to the oldest open order |
| Bin | any item | Waste it |
| (anywhere) Q | any item | Waste it |

Any other combination does nothing, and the prompt says why ("Fill the basket first", "Tray is full").

### Burns

`player.burn(cause)` wastes the held item, ignores all input for `burn_stun_time`, and emits `burned(cause)`. The HUD flashes red. The three causes are in the table above.

### Feedback

| Cue | Behaviour | Audio bus |
| --- | --- | --- |
| Order beep | Once when a ticket appears | `OrderBeep` |
| Cook beep | Repeats while a basket sits `READY` or `BURNT` in the oil, stops on lift. Each slot has its own pitch, so two at once clash. | `CookBeep` |
| Sizzle | Loops while a basket is in the oil, louder as `cook_progress` rises, stops on lift | `Sizzle` |
| Result | Chime for perfect, flat tone for okay, buzzer for fail | `Result` |
| Burn | Hiss and a grunt | `Burn` |
| Fry colour | Pale to golden over the cook, golden to dark until burnt | (visual) |
| Ticket | Countdown bar, then green, yellow or red with the flaws listed | (visual) |

`AudioCues` only listens to signals. No station calls audio directly, so a later scare script can swap or distort one bus without touching a station.

### Horror hooks, all switched off

- `OrderManager.inject_fake_order()`
- One audio bus per cue
- One `event` signal on every station

## 4. Tasks: free, in merge order

This list is the whole autopilot plan. Each task is one PR, well under 30 files. "With" names a task that touches separate files and can be built at the same time.

| # | Task | Difficulty | Depends on | With |
| --- | --- | --- | --- | --- |
| T1 | Godot project, headless test runner, tests in CI | medium | plan PR | |
| T2 | Core rules: `GameConfig` and the `Basket` state machine | hard | T1 | T3 |
| T3 | Player, grey room, look-at prompt and highlight | medium | T1 | T2 |
| T4 | Order book and scoring | medium | T2 | T5 |
| T5 | Stations I: rack, chute, oil slots, bin, drop | hard | T2, T3 | T4 |
| T6 | Stations II: drain rail, tray, salt, cartons, counter | medium | T5 | |
| T7 | Orders in the room: `OrderManager`, tickets, shift flow | hard | T4, T6 | |
| T8 | Hazards: burns and splashes | medium | T7 | |
| T9 | Audio cues on separate buses | medium | T8 | |
| T10 | Export presets and the export smoke workflow | medium | T1 | T5 to T9 |
| T11 | Play guide and playtest checklist | easy | T9, T10 | |

Every task also has to pass `tools/check.sh`, add tests for the rules it adds, and keep the invariants in `AGENTS.md`.

### T1. Godot project, headless test runner, tests in CI (medium)

Files: `project.godot`, `scenes/main.tscn`, `tools/godot.sh`, `tools/check.sh`, `tests/run.gd`, `tests/test_case.gd`, `tests/test_smoke.gd`, `.github/workflows/checks.yml`, `README.md`.

Acceptance:

- `project.godot` targets Godot 4.7.2: name "Fry Station", Compatibility renderer, main scene `res://scenes/main.tscn`, `rendering/textures/vram_compression/import_etc2_astc=true` (the macOS export in T10 needs it), no autoloads, no icon.
- Input actions exist: `move_forward`, `move_back`, `move_left`, `move_right` (WASD), `interact` (E), `drop` (Q), `restart` (R).
- `scenes/main.tscn` is a bare `Node3D` named `Main`.
- `tools/godot.sh <args>` runs the pinned Godot. It uses `$GODOT` if set. Otherwise it downloads the official 4.7.2-stable build for the host (Linux x86_64 or macOS universal) from the `godotengine/godot` GitHub release into `${XDG_CACHE_HOME:-~/.cache}/godot/4.7.2-stable/`, and checks it against the SHA-512 from that release's `SHA512-SUMS.txt`, pinned in the script.
- `tests/run.gd` extends `SceneTree`. It finds every `res://tests/test_*.gd`, runs every `test_*` method (awaiting it, so a test may wait for frames), prints one line per test, and exits 0 when all pass and 1 when any fails.
- `tests/test_case.gd` is the base class for tests, with `check(condition, message)` and `check_eq(got, want, message)` that record failures. GDScript's `assert` is not used, because it does not fail a headless run.
- `tests/test_smoke.gd` loads the main scene, checks its root, and checks the seven input actions.
- `tools/check.sh` runs format, lint, `tools/godot.sh --headless --import`, then the test runner. The `checks` job runs that script with the Godot download cached by `actions/cache`, pinned to a commit SHA.
- The PR body shows the runner's output on a pass, and on a deliberately failing test that is not committed.
- `README.md` gains a "Run" section.

### T2. Core rules: `GameConfig` and the `Basket` state machine (hard)

Files: `scripts/core/game_config.gd`, `config/game_config.tres`, `scripts/core/basket.gd`, `tests/test_game_config.gd`, `tests/test_basket.gd`, `README.md`.

Acceptance:

- `GameConfig` is a `Resource` with the keys and defaults in section 3.
- `README.md` gains a tuning table: every `GameConfig` key, its default and what it does.
- `GameConfig.validate()` returns a list of problems: a time that is zero or negative (`drain_time` may be zero), a fill zone that is not `0 < fill_min < fill_max <= 1`, `order_time_limit <= cook_time`, a `second_order_cook_fraction` outside 0 to 1. The shipped `.tres` returns none.
- `Basket` is a `RefCounted` built from a `GameConfig`. It behaves exactly as section 3 describes and uses no node, timer or clock API.
- Tests cover every allowed transition, at least one refused transition per state, and these edges:
  - fill clamps at 1.0, and topping up works until the basket is lowered;
  - a fill of exactly `fill_min` or `fill_max` is `FULL`;
  - `READY` arrives at exactly `cook_time`;
  - a lift at exactly `cook_time + grace_window` is not overdone;
  - `BURNT` arrives at `cook_time + grace_window + overcook_limit`;
  - one large tick from `COOKING` lands in `BURNT`;
  - `lift()` on a `BURNT` basket returns `true`, the state stays `BURNT`, and `state_changed` does not fire;
  - `tick` changes nothing in untimed states;
  - `drain_time = 0` drains on the next tick;
  - `waste()` from every state that allows it;
  - `DELIVERED` and `WASTED` refuse everything.
- No number in `basket.gd` duplicates a config value.

### T3. Player, grey room, look-at prompt and highlight (medium)

Files: `scripts/player.gd`, `scripts/interactable.gd`, `scripts/hud.gd`, `scenes/main.tscn`, `tests/test_player_interact.gd`.

Acceptance:

- The room has a floor, four walls, a light, and one counter-height box for each station name in the scene tree, plus a few filler boxes. Built-in meshes or CSG only. The player cannot leave the room or walk through a box.
- The player moves with WASD and looks with the mouse, with pitch clamped. The mouse is captured on start, Esc frees it, a click captures it again. `move_speed`, `mouse_sensitivity` and `interact_range` are `@export`s.
- `Interactable` has the interface in section 3.
- The interactable the camera points at, within range, becomes `player.focused`. It is visibly highlighted and the HUD shows its prompt. Looking away clears both.
- Pressing, holding and releasing E call `interact`, `interact_hold` and `interact_release` on the focused object.
- Until later tasks replace them, the stations are plain `Interactable`s with the prompt "E: use <name>", and they emit `event(&"used", {})`.
- A headless test aims the camera at a station and checks focus, prompt, highlight and the `event` signal, then aims at a wall and checks that all three are cleared.

### T4. Order book and scoring (medium)

Files: `scripts/core/order_book.gd`, `tests/test_order_book.gd`.

Acceptance:

- `OrderBook` and `Order` behave as section 3 describes, with signals `order_added(order)` and `order_resolved(order)`, each fired once per order.
- Tests cover:
  - a hand-off goes to the oldest pending real order;
  - no flaws gives `PERFECT`, and each single flaw and each mix of flaws gives `OKAY` with the flaws recorded;
  - an order fails when its clock reaches exactly zero;
  - a hand-off after a timeout goes to the next pending order;
  - a hand-off with no pending real order returns `null` and leaves the basket `BAGGED`;
  - a fake order is never matched and never counted;
  - `counts()`.

### T5. Stations I: rack, chute, oil slots, bin, drop (hard)

Files: `scripts/stations/basket_rack.gd`, `scripts/stations/fry_chute.gd`, `scripts/stations/oil_slot.gd`, `scripts/stations/bin.gd`, `scripts/basket_view.gd`, `scripts/player.gd`, `scripts/hud.gd`, `scenes/main.tscn`, `tests/test_stations_cook.gd`.

Acceptance:

- The player has one carry slot (`player.held`). Q wastes the held item.
- The rack, chute, oil slot and bin rows of the station table work. The three burn rows do nothing yet, and their prompts say why.
- While the player fills at the chute, the HUD shows a fill bar with the `fill_min` to `fill_max` zone marked.
- Each oil slot shows the seconds left while cooking, then "READY", then "BURNT".
- The fries in a basket change colour: pale to golden over the cook, golden to dark until burnt. The colour comes from one pure function, tested at the start, at `cook_time` and at the burn point.
- An oil slot ticks its basket from `_process`. Nothing else moves the cook clock.
- Stations emit `event`: `basket_taken`, `fill_stopped`, `basket_lowered`, `basket_lifted`, `item_binned`.
- A headless test runs rack, chute, slot 1, a tick of `cook_time`, and a lift, with a second basket in slot 2 at the same time. It also checks that lowering an `EMPTY` basket and lifting while `COOKING` are refused (lowering into an occupied slot splashes since T8), and that the bin and Q both waste the held basket.

### T6. Stations II: drain rail, tray, salt, cartons, counter (medium)

Files: `scripts/stations/drain_rail.gd`, `scripts/stations/tray.gd`, `scripts/stations/salt_shaker.gd`, `scripts/stations/cartons.gd`, `scripts/stations/counter.gd`, `scripts/basket_view.gd`, `scenes/main.tscn`, `tests/test_stations_finish.gd`.

Acceptance:

- The rail, tray, salt, cartons and counter rows of the station table work. The rail holds two baskets and ticks them. The tray holds one batch.
- The player can see fries on the tray, whether they are salted, a carton in the hand and a carton on the counter.
- Until T7, the counter delivers any carton.
- Stations emit `event`: `basket_hung`, `basket_tipped`, `fries_salted`, `fries_scooped`, `handed_off`.
- A headless test takes a `LIFTED` basket through to `DELIVERED`. It checks that each of these is refused with a prompt: tipping an undrained basket, taking a basket that is still draining, tipping onto a full tray, salting or scooping an empty tray.

### T7. Orders in the room: `OrderManager`, tickets, shift flow (hard)

Files: `scripts/order_manager.gd`, `scripts/hud.gd`, `scripts/stations/counter.gd`, `scenes/main.tscn`, `tests/test_full_loop.gd`.

Acceptance:

- `OrderManager` owns an `OrderBook`, ticks it from `_process`, and spawns the two orders as section 3 describes. `inject_fake_order()` exists and nothing calls it.
- The HUD shows one ticket per open order with a countdown bar. A resolved ticket turns green, yellow or red, lists its flaws, and stays for about three seconds. The perfect, okay and fail counts are always visible.
- The counter hands off through `OrderManager`. With no open order it refuses and the prompt says so.
- When both orders are resolved, a summary panel shows the counts and "R: restart". R reloads the scene at any time.
- A headless test on the main scene, with no real waiting, covers: a perfect order 1; order 2 appearing at the scripted point; an unsalted order scoring Okay; an idle shift ending with two fails and the summary; a fake order showing a ticket and changing no count.

### T8. Hazards: burns and splashes (medium)

Files: `scripts/player.gd`, `scripts/stations/oil_slot.gd`, `scripts/hud.gd`, `tests/test_hazards.gd`.

Acceptance:

- `player.burn(cause)` behaves as section 3 describes, and the HUD flashes red.
- The three burn rows of the station table work: an empty hand in an empty slot, a basket lowered into an occupied slot (the basket is wasted), and an overfilled basket lowered (the basket still cooks).
- The prompts warn before the player commits ("Hot oil!", "Slot occupied").
- Tests cover each cause, input being ignored during the stun, and the stun ending after `burn_stun_time`.

### T9. Audio cues on separate buses (medium)

Files: `default_bus_layout.tres`, `scripts/audio/tone.gd`, `scripts/audio/audio_cues.gd`, `scenes/main.tscn`, `tests/test_audio.gd`.

Acceptance:

- The five buses in the feedback table exist, and each cue plays on its own.
- Every sound is built in code as an `AudioStreamWAV`. No audio file is committed.
- The cues behave as the feedback table describes.
- `AudioCues` connects only to signals (station `event`, the order signals, `burned`). No other script plays a sound.
- Headless tests check that the right player on the right bus is playing in each state, that the sizzle is louder at full cook progress than at zero, and that two ready slots mean two beep players playing.

### T10. Export presets and the export smoke workflow (medium)

Files: `export_presets.cfg`, `.github/workflows/export.yml`.

Acceptance:

- Three presets: Linux x86_64, Windows x86_64, macOS universal. The macOS build uses Godot's built-in ad-hoc signing: no Apple account, no notarisation.
- `export.yml` runs on `workflow_dispatch` and on PRs that touch `export_presets.cfg` or the workflow itself. It is never part of `checks`.
- It exports the three builds on `ubuntu-latest` with the export templates cached, and uploads them as workflow artifacts kept for 7 days.
- Three more jobs, on Ubuntu, Windows and macOS runners, each download their build and run it with `--headless --quit-after 120`, expecting exit code 0.
- It creates no tag and no GitHub release.
- It follows the workflow rules: `contents: read`, actions pinned to commit SHAs, a concurrency group.
- The PR links a green run.

### T11. Play guide and playtest checklist (easy)

Files: `README.md`, `docs/playtest.md`.

Acceptance:

- The README has the controls, the loop in eight steps, how to get a build from an export run (with the macOS "right-click, Open" note), and a tuning table with every `GameConfig` key, its default and what it does, including how to set the real 180 s cook.
- `docs/playtest.md` lists what only a person can judge (how moving and looking feel, how obnoxious the beep is, whether the colour change reads, whether two orders are tense, whether one carry slot is right) and the spec's open questions, with space for answers.
- No code changes.

## 5. Needs money (not part of the plan)

Nothing in section 4 depends on these. Each has a free route that the plan already takes.

| What | Cost | Why you might want it | Free route in the plan |
| --- | --- | --- | --- |
| macOS signing and notarisation | Apple Developer Program, US$99 a year | Without it, other people's Macs block a double-click and they must right-click and choose Open | Ad-hoc signed build (T10) |
| Windows code signing | From about US$10 a month (Azure Trusted Signing) to a few hundred US$ a year (an OV certificate) | Removes the SmartScreen "unknown publisher" warning | Unsigned build (T10) |
| A store page | itch.io is free but needs an account in your name. Steam is US$100 per game. | Somewhere for other people to download it | Workflow artifacts (T10) |
| Recorded sound effects or a voice for the grunt | Free to about US$50 for a pack. Most free libraries need an account. | The spec says the cues matter more than the visuals | Synthesised cues (T9) |
| Export workflow on a private repo | macOS runner minutes count ten times against the free quota | Only matters if the repo is made private | Free while the repo is public |

## 6. Needs you

These are not tasks. Nobody on the team will do them.

- **Repo settings.** A ruleset on `main` (require a PR, require the `checks` status, block force-pushes and deletion), squash merges only, and automatic deletion of head branches.
- **Licence.** There is none, so the public repo is all rights reserved. Choosing one is yours to do.
- **The spec's open questions.** Section 2 lists the defaults that stand in for your answers.
- **Cook time against the order limit.** The real 180 s cook needs an order limit longer than 180 s. Say which number you want.
- **One phrase of the spec changed.** `docs/spec.md` says "a real fast-food fry-station task" where your `specs.md` names the chain, because the repo is public and `AGENTS.md` keeps real brands out of it. Your original file is untouched and untracked in the main checkout.

## 7. Out of scope

Other stations, customers, the manager, story, scares, menus, saving, money, rank, real art, and anything not on the spec's v0.1 list.
