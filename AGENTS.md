# AGENTS.md

## What this is

Fry Station v0.1: a grey-box first-person Godot prototype of one fast-food task, dropping fries. It exists to test whether the routine is tense and fun on its own. The horror comes later and corrupts this routine. v0.1 has none.

- [docs/spec.md](docs/spec.md): what the game is.
- [docs/plan.md](docs/plan.md): the design, the defaults chosen where the spec is open, and the tasks in merge order.

## What lives here

| Path | Holds |
| --- | --- |
| `project.godot` | The Godot project (4.7.2-stable, GDScript, Compatibility renderer). The repo root is `res://`. |
| `config/game_config.tres` | Every tunable rule value |
| `scenes/main.tscn` | The one scene |
| `scripts/core/` | Game rules with no scene dependency |
| `scripts/` | Scene scripts: player, stations, HUD, audio |
| `tests/` | The headless test runner and `test_*.gd` |
| `tools/` | `check.sh` (the CI job) and `godot.sh` (the pinned engine) |
| `docs/` | Spec and plan |

## Hard invariants

Stop and report `BLOCKED` before crossing any of these.

1. **Original and unbranded.** The game's world uses no real restaurant's or food brand's names, logos, mascots, slogans, menu-item names or trade dress, and recreates nothing from an existing game (names, characters, art, music, levels). This covers code, scenes, assets, UI text, docs, commit messages and PRs. The restaurant is fictional and unnamed.
2. **v0.1 scope.** One room, one station, one loop. No story, scares, other stations, customers, manager, menus or save system.
3. **One config.** Every rule value (times, thresholds, rates) lives in `GameConfig`. No timing number is written into logic. Timings that are presentation only (how long a resolved ticket stays, the red flash, the beep repeat) are `@export`s or constants on the view that uses them, not `GameConfig` keys.
4. **Rules run on `tick(delta)`.** Scripts in `scripts/core/` use no nodes, no `Timer`, no `await` on timers and no wall clock. Scene scripts tick the core objects they hold from `_process`. They may also keep countdowns of their own (the `OrderManager` spawn schedule, the player's burn stun), as long as the duration comes from `GameConfig` and the countdown is stepped by `delta`, so a test can advance it. Beyond that, scene scripts only translate input and draw state.
5. **Grey-box and generated.** Built-in meshes and CSG only. Sounds are synthesised in code. No imported model, texture, font or audio file, and no addon.
6. **Free and offline.** No paid service, SDK, asset or CI runner. No account sign-up. No network call or telemetry in the game.
7. **Hooks stay, switched off.** Every station keeps its `event` signal, each audio cue keeps its own bus, and `OrderManager.inject_fake_order()` stays. Nothing in v0.1 uses them to scare.
8. **Never committed:** `.godot/`, export builds, credentials, signing keys.

## Checks

One command, the same one CI runs as the required `checks` job:

```sh
uv run --with-requirements requirements-dev.txt tools/check.sh
```

It runs `gdformat --check`, `gdlint`, and (from task T1) the headless Godot tests. `tools/godot.sh` downloads the pinned engine the first time it runs.

Run everything headless. Never open the Godot editor or a game window from an agent session.

The export workflow (task T10) is slow. Run it only for a change to `export_presets.cfg` or the workflow itself.

## Conventions

- GDScript with type hints, formatted by `gdformat`. If gdtoolkit cannot parse a new syntax, don't use that syntax.
- A PR that adds or changes a rule adds a test for it.
- A test moves time with `tick(delta)`. It never waits for real seconds.
- Tests find scene nodes by the names in the scene tree in `docs/plan.md`. Renaming one is a plan change.
- Branches, PRs, commits and reviews follow the dev-team rules.
