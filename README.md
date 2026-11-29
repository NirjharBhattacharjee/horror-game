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

## Licence

None yet.
