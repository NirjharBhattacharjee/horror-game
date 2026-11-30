# AGENTS.md

## What this is

BOND (working title): a first-person co-op horror game for one to four players, in Godot. A cleaning crew spends three nights in an empty rental house doing a job that is really an exorcism. An entity, the Occupant, possesses one player at a time, and the others get them down.

It replaces Fry Station, the prototype this repo started as.

- [docs/spec.md](docs/spec.md): what the game is.
- [docs/plan.md](docs/plan.md): the design, the defaults chosen, and the tasks in merge order.

## What lives here

| Path | Holds |
| --- | --- |
| `project.godot` | The Godot project (4.7.2-stable, GDScript, Compatibility renderer). The repo root is `res://`. |
| `config/game_config.tres` | Every tunable rule value |
| `scenes/` | `main.tscn` (menu, session, `World`, `Players`), `house.tscn`, `player.tscn`, and `systems/`, `world/`, `scares/` |
| `scripts/core/` | Game rules with no scene dependency |
| `scripts/` | Scene scripts: `main.gd`, `house.gd` (builds the house from its tables), `player.gd`, and `systems/`, `world/`, `scares/`, `audio/` |
| `assets/` | `audio/` (CC0 sounds), `models/` (`.glb`), and `CREDITS.md` |
| `tests/` | The headless test runner and `test_*.gd` |
| `tools/` | `check.sh` (the CI job), `godot.sh` (the pinned engine), `audio/`, `blender/` |
| `play.sh`, `play.bat`, `play.ps1` | How players start the game from a clone |
| `docs/` | Spec and plan |

Some of these paths do not exist yet. Each is listed where the plan's tasks will put it.

## Hard invariants

Stop and report `BLOCKED` before crossing any of these.

1. **Original and unbranded.** The game uses no real brand's or company's names, logos, slogans or trade dress, and recreates nothing from an existing game, film or book (names, characters, art, music, levels, plot). The rite is invented: no real prayer, scripture or ritual text. This covers code, scenes, assets, UI text, docs, commit messages and PRs.
2. **The house is fictional.** No real address, street, suburb or town, and no photograph of a real place, goes into the repo, a PR, an issue, an artifact or any outside service. Nothing is traced or sampled from a photograph. Docs describe rooms generically.
3. **`main` always plays in co-op.** At every commit, two people can clone, run the play script, host and join. A change that would break that is cut down until it does not.
4. **CC0 or made here.** Every third-party file (sound, texture, model) is CC0 or public domain, comes from a source that needs no sign-in, and has a row in `assets/CREDITS.md`: path, title, author, source URL, licence, what was changed. Anything else is made in this repo by a script or by hand.
5. **Models are `.glb` from a script.** A model is exported from Blender by a script in `tools/blender/`, and both are committed. No `.blend` file is.
6. **LAN and direct IP only.** Multiplayer is Godot's ENet over UDP, host to clients, by IP address. No relay, lobby server, matchmaking, account, platform SDK or third-party network service. The game makes no other network call, sends no telemetry and depends on no third-party service. Players may use their own VPN such as Tailscale, outside the game.
7. **Free.** No paid service, SDK, asset or CI runner, and no account sign-up, by the game or by an agent building it.
8. **One config.** Every rule value (times, thresholds, rates, ranges) lives in `GameConfig`. No such number is written into logic. Presentation timings (how fast a body rises, how long a flash lasts) are `@export`s or constants on the view that uses them. Feel values (move speed, mouse sensitivity) are `@export`s on the player.
9. **Rules run on `tick(delta)`.** Scripts in `scripts/core/` use no nodes, no `Timer`, no `await`, no wall clock and no multiplayer API, except that a core script may read a scene once in a static constructor and keep no node reference (`HouseGraph.from_scene`). Randomness comes from a `RandomNumberGenerator` passed in. Scene scripts tick the rule objects they hold from `_process`, and any countdown of their own takes its duration from `GameConfig` and is stepped by `delta`.
10. **The host decides.** Only the host ticks rules. Clients send requests. The host takes the sender's id from the multiplayer API, never from an argument, and checks the request before acting on it. Solo is a host with no clients, not a second code path. Each peer moves its own player (position, look, flashlight). The host never takes that over; during a possession it tells the victim's peer where to pin the body.
11. **Small enough to clone.** No file over 10 MB, no audio file over 3 MB, and `assets/` under 60 MB.
12. **Never committed:** `.godot/`, export builds, `.blend` files, photographs, credentials, signing keys.

## Checks

One command, the same one CI runs as the required `checks` job:

```sh
uv run --with-requirements requirements-dev.txt tools/check.sh
```

It runs `gdformat --check`, `gdlint`, a headless import and the headless Godot tests. `tools/godot.sh` downloads the pinned engine the first time it runs.

Run everything headless. Never open the Godot editor or a game window from an agent session.

The export workflow is slow. Run it only for a change to `export_presets.cfg` or the workflow itself.

`tools/audio/build.sh` and `tools/blender/*.py` are run by hand when an asset changes. CI does not run them and needs neither ffmpeg nor Blender.

## Conventions

- GDScript with type hints, formatted by `gdformat`. If gdtoolkit cannot parse a new syntax, don't use that syntax.
- A PR that adds or changes a rule adds a test for it.
- A test moves time with `tick(delta)` and seeds its own `RandomNumberGenerator`. It never waits for real seconds.
- Tests run on Godot's offline multiplayer peer. Only a test of the connection itself opens a socket, and only on loopback.
- Tests find scene nodes by the names and groups in `docs/plan.md`. Renaming one is a plan change.
- A new system is a scene in `scenes/systems/`. Systems look each other up with `get_node_or_null` and do nothing when the other is missing.
- Commit an asset's `.import` file and a script's `.gd.uid` file with it.
- Branches, PRs, commits and reviews follow the dev-team rules.
