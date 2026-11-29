# Fry Station

A grey-box first-person prototype of one fast-food task: dropping fries. An order comes in, you fill a basket, lower it into the oil, wait for the beep, drain, salt, bag and hand off, while a second order lands on top of the first.

It is the first piece of a horror game. The scares will come later and will corrupt this routine, so the routine has to be tense and fun by itself first. v0.1 has no horror in it.

## Status

Not yet playable: the Godot project and its test runner are in place, the game arrives with later tasks.

- [docs/spec.md](docs/spec.md): the prototype spec
- [docs/plan.md](docs/plan.md): the design and the task list
- [AGENTS.md](AGENTS.md): the rules for anyone, human or agent, changing this repo

## Checks

```sh
uv run --with-requirements requirements-dev.txt tools/check.sh
```

## Run

Godot 4.7.2-stable, no install needed: `tools/godot.sh` downloads the official build once into `~/.cache/godot` and checks its SHA-512. Set `GODOT` to use your own binary.

```sh
tools/godot.sh --headless --import                     # build .godot/ (first run, or after adding a class_name)
tools/godot.sh --headless --script res://tests/run.gd  # run the tests
tools/godot.sh                                         # play the main scene
tools/godot.sh -e                                      # open the editor
```

## Tuning

Every rule value lives in `config/game_config.tres` (the `GameConfig` resource, `scripts/core/game_config.gd`). Times are in seconds. `GameConfig.validate()` lists any value that would break the game.

| Key | Default | What it does |
| --- | --- | --- |
| `cook_time` | 20 | Seconds in the oil until the fries are ready. The spec's real value is 180; 20 is its test value. |
| `grace_window` | 10 | Seconds after ready that a lift still counts as on time. Later is `overdone`. |
| `overcook_limit` | 30 | Seconds after the grace window until the fries burn. |
| `fill_min` | 0.70 | Lowest fill that counts as a full portion. Below it is a short portion. |
| `fill_max` | 0.90 | Highest fill that counts as a full portion. Above it the basket is overfilled. |
| `order_time_limit` | 120 | Seconds an order waits before it fails. Must be longer than `cook_time`. |
| `burn_stun_time` | 2 | Seconds the player can't act after a burn. |
| `fill_rate` | 0.4 | Basket fill gained per second of holding E at the chute. |
| `drain_time` | 3 | Seconds a basket hangs on the rail before it can be tipped. 0 drains at once. |
| `first_order_delay` | 3 | Seconds from the start of the shift to the first order. |
| `second_order_cook_fraction` | 0.5 | How far through the first cook (0 to 1) the second order arrives. |

## Licence

None yet.
