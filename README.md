# BOND

BOND (working title) is a first-person co-op horror game for one to four players.
A cleaning crew spends three nights in an empty rental house, on a job that turns out to be an exorcism.
Something in the house takes one of you at a time, pins them to the ceiling, and the others have to get them down.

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
3. Everyone types a name on the menu. It shows above your head in the game.
4. One player picks **Host**. Their screen shows their IP address and UDP port 7777.
5. The others pick **Join** and type that IP address in.
6. Everyone waits in the lobby, which lists who has joined. When the crew is in, the host presses **Start night** (Esc frees the mouse to click it). Someone who joins after that still joins the game.

To play alone, pick **Solo**.

Before each session, everyone runs `git pull` in the repo folder: host and joiners need the same version. If they differ, the joiner is sent back to the menu with "Host runs a different version… Both run git pull." A ZIP download has no git history, so its version can't be checked: it plays anyway, with a warning on screen. Cloning is better.

Where you play from decides which IP to use:

- **Same Wi-Fi:** the host's local IP (it starts with `192.168.`, `10.` or `172.16.` to `172.31.`) works as it is.
- **Different houses:** pick one.
  - The host forwards UDP port 7777 on their router to their computer and shares their public IP (search "what is my IP"). If the WAN IP on the router's status page differs from that, the internet provider shares one address between customers (carrier-grade NAT) and port forwarding can't work; use a VPN instead.
  - Both players join the same VPN, such as [Tailscale](https://tailscale.com) (optional, needs a free account), and the joiner types the host's Tailscale IP.

## Controls

| Key | Does |
| --- | --- |
| W A S D | Move |
| Mouse | Look |
| E | Use what you are looking at. Hold it to seal, salt, read, light, drag or revive. Mash it to struggle when you are on the ceiling. |
| F | Torch on and off |
| Left mouse | Flash photo |
| V | Speak: hold it to say the name |
| Esc | Menu: Resume, Fullscreen, Quit to menu, Quit game. Frees the mouse; Esc or Resume to go back. |
| F11, Ctrl+Cmd+F or Alt+Enter | Toggle fullscreen (F11 is Show Desktop on macOS, so use Ctrl+Cmd+F there) |

The prompt at the bottom of the screen says what E will do on what you are looking at.

## The three nights

Each night has a list of objectives on screen. When it is done, everyone still standing gathers at the entrance to leave. If nobody is left standing, the night starts again. Dread rises with time and with every objective, and the house gets bolder as it does, so don't dawdle.

1. **The clean.** Seal every cabinet, lay salt across every doorway that needs it (refill your salt at the supply crate by the entrance), and flash a photo in every room.
2. **The name.** Three sets of notes are hidden around the house and grounds. Each one you read gives one part of a name, shown on screen. Keep the salt lines up while you search.
3. **The rite.** At the fireplace, in order: pour the salt ring, set and light the five candles (the crate hands them out), and open the hatch. Then everyone standing holds V together in the living room until it is done. Let go and it starts again.

Salt lines laid on night 1 stay down for the rest of the run, and they still slow the house down.

## Getting someone off the ceiling

When the house takes someone, they rise to the ceiling, scream, and get thrown around the room every few seconds. Their view is pinned up there and shakes, with red at the edges. Look at them and:

- **Throw salt** (E, while you carry salt). Frees them at once, for one charge.
- **Drag them down** (hold E with no salt). Two people are faster than one. A throw knocks back half the progress.
- **Say the name** (hold V near them), once all three parts are known. Frees them at once, then the whole crew waits a while before it works again.

The one on the ceiling mashes E to struggle, which fills part of the bar on its own, or all of it when nobody else is standing (if nobody else is standing, they wake somewhere else instead). If nobody gets them down in time they drop, down, until someone holds E on them to revive them. If everyone is down, the night starts again.

Solo works the same way: struggle free and you wake up somewhere else in the house.

## Get a build

Builds come from the `export` workflow, which runs on demand:

1. Open the repo's **Actions** tab, pick **export**, and click **Run workflow** on `main`.
2. When the run is green, download `bond-linux`, `bond-windows` or `bond-macos` from the run's **Artifacts**. Artifacts are kept for 7 days, so run it again for a fresh build after that.
3. Unzip and run it:
   - **Linux:** `chmod +x BOND.x86_64` (downloads drop the exec bit), then run it.
   - **Windows:** run `BOND.exe`. If SmartScreen warns about an unknown publisher, click **More info**, then **Run anyway**.
   - **macOS:** unzip `BOND.zip` too. The app is ad-hoc signed, not notarised, so the first time **right-click it and choose Open**, then **Open** again in the dialog. On recent macOS versions, if there's no Open button, go to **System Settings > Privacy & Security** and click **Open Anyway**.

A build carries the config it was exported with. To try other tuning values, play from source. Host and joiners must run the same version.

## Develop

Godot 4.7.2-stable, no install needed: `tools/godot.sh` downloads the official build once into `~/.cache/godot` and checks its SHA-512. Set `GODOT` to use your own binary.

```sh
uv run --with-requirements requirements-dev.txt tools/check.sh  # format, lint, import, tests (the CI job)
tools/godot.sh --headless --import                               # build .godot/ (first run, or after adding a class_name)
tools/godot.sh --path .                                          # play
```

## Tuning

Every rule value lives in `config/game_config.tres` (the `GameConfig` resource, `scripts/core/game_config.gd`). Times are in seconds; dread and shares are fractions from 0 to 1. `GameConfig.validate()` lists any value that would break the game, and with an invalid config the game logs each problem and quits at start. Host and joiners should use the same values.

| Key | Default | What it does |
| --- | --- | --- |
| `default_port` | 7777 | UDP port the host listens on and clients join. Editable in the menu. |
| `max_players` | 4 | Players in one game, host included. |
| `join_timeout` | 10 | Seconds a join waits for the host before giving up. |
| `gather_time` | 3 | How long everyone standing must be in the entrance to leave. |
| `dread_rate` | 0.004 | Dread gained per second. |
| `dread_per_objective` | 0.03 | Dread gained per objective step. |
| `dread_starts` | 0, 0.3, 0.6 | Dread at the start of nights 1, 2, 3. |
| `dread_caps` | 0.5, 0.8, 1.0 | The most dread nights 1, 2, 3 allow. |
| `seal_time` | 2 | Hold to seal a cabinet. |
| `hatch_open_time` | 2 | Hold to open the hatch on night 3. |
| `salt_time` | 1.5 | Hold to lay a salt line. |
| `salt_bag_charges` | 4 | Salt charges the supply crate gives per refill. |
| `photo_cooldown` | 2 | Time between camera flashes. |
| `clue_read_time` | 3 | Hold to read a clue. |
| `candle_light_time` | 1.5 | Hold to set and light a candle. |
| `rite_speak_time` | 8 | How long everyone standing holds V for the rite. |
| `occupant_move_interval` | 20 | Time between the Occupant's roaming steps. |
| `occupant_stalk_interval` | 6 | Time per room while it stalks. |
| `salt_delay` | 8 | Extra time to cross a salted doorway, which burns the line. |
| `possession_min_dread` | 0.4 | No possession below this dread. |
| `possession_cooldown_max` | 120 | Gap between possessions at dread 0. |
| `possession_cooldown_min` | 45 | Gap between possessions at dread 1. |
| `possession_windup` | 5 | Warning time in the room before it takes someone. |
| `occupant_recover_time` | 30 | Time out of play after being driven off. |
| `scare_gap_max` | 50 | Gap between scares at dread 0. |
| `scare_gap_min` | 15 | Gap between scares at dread 1. |
| `scare_hush_time` | 3 | Silence before a loud scare. |
| `false_alarm_chance` | 0.3 | Share of scare picks that are false alarms. |
| `possession_time_limit` | 40 | Time until a possessed player is dropped, down. |
| `drag_down_time` | 5 | Time for one uninterrupted rescuer to drag the victim down. |
| `max_draggers` | 2 | Rescuers that count. |
| `rescue_decay` | 0.1 | Rescue progress lost per second with nobody dragging. |
| `struggle_step` | 0.04 | Rescue progress per struggle press. |
| `struggle_cap` | 0.5 | The most struggling alone can fill while a teammate is standing. |
| `fling_interval` | 9 | Time between flings. |
| `fling_keep` | 0.5 | Share of rescue progress kept after a fling. |
| `name_speak_time` | 2 | Hold V this long to say the name. |
| `name_range` | 8 | How close, in metres, the speaker must be to the victim. |
| `name_cooldown` | 30 | Time before the crew can say the name again. |
| `revive_time` | 4 | Hold to revive a downed player. |

## Sound credits

Every sound is CC0 or made here. See [assets/CREDITS.md](assets/CREDITS.md).

## Needs you

Things the team left for the owner:

- **Your own screams.** Record screams and whispers, drop the files over `assets/audio/voice/`, and the game uses them. The cheapest upgrade to the scares.
- **The router.** Playing from two houses with no account means forwarding UDP 7777 on the host's router.
- **The story calls.** The twist, the Occupant and the three nights were chosen in [docs/plan.md](docs/plan.md). Change any of them.
- **Licence.** There is none yet, so the repo is all rights reserved.
