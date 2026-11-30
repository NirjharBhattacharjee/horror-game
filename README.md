# BOND

BOND (working title) is a first-person co-op horror game for one to four players; work in progress. A cleaning crew spends three nights in an empty rental house doing a job that is really an exorcism.

- [docs/spec.md](docs/spec.md): what the game is
- [docs/plan.md](docs/plan.md): the design and the task list
- [AGENTS.md](AGENTS.md): the rules for anyone, human or agent, changing this repo

## How to play

1. Install [git](https://git-scm.com/downloads), then clone the repo:
   ```sh
   git clone https://github.com/NirjharBhattacharjee/horror-game.git
   ```
2. Start the game. The first run downloads Godot 4.7.2 once and checks it.
   - **macOS or Linux:** run `./play.sh` in the repo folder.
   - **Windows:** double-click `play.bat`.

   When you host, Windows Firewall or macOS asks whether to accept incoming connections. Allow it.
3. One player picks **Host**. Their screen shows their IP address and UDP port 7777.
4. The other player picks **Join** and types that IP address in.

Before each session, both players run `git pull` in the repo folder: host and joiner need the same version.

Where you play from decides which IP to use:

- **Same Wi-Fi:** the host's local IP (it starts with `192.168.`, `10.` or `172.16.` to `172.31.`) works as it is.
- **Different houses:** pick one.
  - The host forwards UDP port 7777 on their router to their computer and shares their public IP (search "what is my IP"). If the WAN IP on the router's status page differs from that, the internet provider shares one address between customers (carrier-grade NAT) and port forwarding can't work; use a VPN instead.
  - Both players join the same VPN, such as [Tailscale](https://tailscale.com) (optional, needs a free account), and the joiner types the host's Tailscale IP.

## Fry Station (old prototype)

The rest of this README describes Fry Station v0.1, the prototype BOND replaces. It will be rewritten.

A grey-box first-person prototype of one fast-food task: dropping fries.

## Status

v0.1 is playable: one room, one fry station, two overlapping orders per shift.

## Controls

| Key | Does |
| --- | --- |
| W A S D | Move |
| Mouse | Look |
| E | Use what you are looking at. Hold it at the fry chute to fill a basket. |
| Q | Waste whatever you hold |
| R | Restart the shift, at any time |
| Esc | Pause and free the mouse. The menu has Resume, Fullscreen/Windowed and Quit. Esc again or a click outside the buttons resumes. Works while burn-stunned. |
| F11, Ctrl+Cmd+F or Alt+Enter | Toggle fullscreen, at any time (F11 is Show Desktop on macOS, so use Ctrl+Cmd+F there) |

Look at a station and the prompt at the bottom of the screen says what E will do there, or why it can't. You carry one thing at a time.

## A shift

A shift is two orders. The first arrives a few seconds in. The second lands while your first basket is cooking.

1. **Take a basket** from the basket rack.
2. **Fill it** at the fry chute: hold E and let go inside the marked zone on the fill bar. Below it is a short portion; above it the basket is overfilled and will splash.
3. **Lower it** into a free oil slot. The slot counts down the seconds left. Don't reach into hot oil with empty hands, and don't drop a basket into a slot that's already in use: both burn you.
4. **Lift it** when the beep starts and the slot says READY. Lift within the grace window or the fries are overdone; leave them longer and they burn and can only be binned.
5. **Hang it** on the drain rail and wait until it has drained, then take it back.
6. **Tip it** onto the tray.
7. **Salt** the fries with the salt shaker, then **scoop** them into a carton.
8. **Hand off** the carton at the counter. It goes to the oldest open order.

Each order scores Perfect (no flaws), Okay (short portion, unsalted or overdone), or Fail (its timer ran out). When both orders are done, a summary shows the counts. Press R to go again.

## Get a build

Builds come from the `export` workflow, which runs on demand:

1. Open the repo's **Actions** tab, pick **export**, and click **Run workflow** on `main`.
2. When the run is green, download `fry-station-linux`, `fry-station-windows` or `fry-station-macos` from the run's **Artifacts**. Artifacts are kept for 7 days, so run it again for a fresh build after that.
3. Unzip and run it:
   - **Linux:** `chmod +x FryStation.x86_64` (downloads drop the exec bit), then run it.
   - **Windows:** run `FryStation.exe`. If SmartScreen warns about an unknown publisher, click **More info**, then **Run anyway**.
   - **macOS:** unzip `FryStation.zip` too. The app is ad-hoc signed, not notarised, so the first time **right-click it and choose Open**, then **Open** again in the dialog. A double-click only offers to move it to the bin. On recent macOS versions, if there's no Open button, go to **System Settings > Privacy & Security** and click **Open Anyway**.

A build carries the config it was exported with. To try other tuning values, play from source.

## Checks

```sh
uv run --with-requirements requirements-dev.txt tools/check.sh
```

## Run

Godot 4.7.2-stable, no install needed: `tools/godot.sh` downloads the official build once into `~/.cache/godot` and checks its SHA-512. Set `GODOT` to use your own binary.

```sh
tools/godot.sh --headless --import                     # build .godot/ (first run, or after adding a class_name)
tools/godot.sh --headless --script res://tests/run.gd  # run the tests
tools/godot.sh --path .                                # play the main scene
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

### The real 180 s cook

The default `cook_time` of 20 s is for testing. For the real 3-minute cook, edit `config/game_config.tres`:

```
cook_time = 180.0
order_time_limit = 300.0
```

`order_time_limit` has to go up too: it must be longer than `cook_time`, and an order also has to survive draining, salting and the walk to the counter. With an invalid config the game logs each problem and quits at start. Then play from source (see Run).

## Licence

None yet.
