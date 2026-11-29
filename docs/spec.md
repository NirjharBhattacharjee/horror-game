# Fry Station: Dropping Fries (Prototype Spec v0.1)

## Purpose and scope

This spec covers one activity, dropping fries, built as a grey-box first-person prototype in Godot to test whether a real fast-food fry-station task is tense and fun on its own.

**Done for v0.1 means:**

- One small room: fry station, a few boxes standing in for the rest of the kitchen
- One full loop: order appears, fries are dropped, cooked, salted, bagged, handed off
- One timer that can be missed, with a clear pass or fail result
- No story, no horror, no real art

**Out of scope for now:** other stations, customers, the manager, jumpscares, menus, save system.

## Real-life reference

This is my general outline of the fry station from public knowledge, so treat every step as a draft to correct from your own shifts, since your real details are what will make the game feel authentic.

1. A fry order is called, either from the screen or a sound cue.
2. Take a frozen fry basket and fill it from the bag to the right amount.
3. Lower the basket into the hot oil and start the cook timer.
4. Wait for the timer beep while the rest of the shift keeps going.
5. Lift the basket, shake it, and hang it on the rail to drain.
6. Tip the fries into the tray, salt them.
7. Scoop them into the carton or bag and hand them over.

**Questions for you to fill in:**

**From you:**

- Fries cook for 3 minutes
- When two orders overlap it gets messy and both must be done quickly
- Burns and oil spills hurt your hand
- The beeping is crazy and obnoxious

**Still open:**

- [ ] Basket sizes and how many baskets run at once
- [ ] How long fries can sit before they must be binned
- [ ] Any other sounds that matter (alarms, headset chatter)

## Player flow

The player runs one loop per order: pick up fries, drop them, wait, finish them, hand them off.

1. **Order arrives.** A ticket shows on the screen and a beep plays.
2. **Grab a basket.** Walk to the basket rack and pick one up.
3. **Fill it.** Hold the basket under the fry chute or bag until the fill bar reaches the target zone.
4. **Drop it.** Place the basket in a free oil slot. The cook timer starts.
5. **Wait.** Do other things (later: other stations). The timer beeps when the fries are ready.
6. **Lift and drain.** Take the basket out and hang it on the rail.
7. **Salt and bag.** Tip the fries onto the tray, salt them, then scoop them into a carton.
8. **Hand off.** Put the carton on the counter. The order is scored.

**When orders overlap:** a second ticket can arrive while the first basket is still cooking, so both timers run at once. With two oil slots the player must fill, drop and watch two baskets together, and the beeps stack. v0.1 should spawn the second order partway through the first cook to test this.

## Controls and interactions

One interact key and one carry slot keep v0.1 simple: the player can hold a single item at a time.

| Input  | Action                                       |
| ------ | -------------------------------------------- |
| WASD   | Move                                         |
| Mouse  | Look                                         |
| E      | Interact: pick up, place, scoop, salt        |
| Hold E | Fill the basket (release in the target zone) |
| Q      | Drop the held item (it becomes waste)        |

| Object        | Interaction                                                       |
| ------------- | ----------------------------------------------------------------- |
| Basket rack   | E picks up an empty basket                                        |
| Fry chute     | Hold E to fill the held basket                                    |
| Oil slot (x2) | E lowers a full basket and starts its timer; E lifts a cooked one |
| Drain rail    | E hangs a lifted basket                                           |
| Tray          | E tips a drained basket onto it                                   |
| Salt shaker   | E salts the fries on the tray                                     |
| Cartons       | E scoops salted fries into a carton                               |
| Counter       | E hands off a carton                                              |

Show a short on-screen prompt when the player looks at an interactable, such as "E: lower basket". Highlight the object so the player always knows what they can use.

## Game state and timers

Each basket is a small state machine, and every timing value sits in one config file so it can be tuned without touching logic.

Cook time is confirmed by you; the other values are my starting guesses to be replaced with real numbers from your shifts.

| Value                   | Starting guess              | Notes                                 |
| ----------------------- | --------------------------- | ------------------------------------- |
| Cook time               | 180 s (3 min)               | Shorten for testing, e.g. 20 s        |
| Grace window after beep | 10 s                        | Fries still perfect                   |
| Overcook limit          | 30 s after the grace window | Past this, fries are burnt            |
| Fill target zone        | 70 to 90 % of the bar       | Under is a short portion, over spills |
| Order time limit        | 120 s                       | Counts from the ticket appearing      |
| Oil slots               | 2                           | More slots, more juggling             |

**Basket states:** empty, filled, cooking, ready, drained, in tray, bagged, delivered. Two side exits: burnt (from cooking or ready, if left too long) and wasted (dropped at any point).

Read the top row left to right, then the bottom row; the two failure exits apply from any state.

## Success, failure and feedback

An order is judged on speed and quality when the carton reaches the counter, and every mistake is visible or audible so the player learns why.

| Result  | Condition                                                     | Feedback                       |
| ------- | ------------------------------------------------------------- | ------------------------------ |
| Perfect | Cooked inside the grace window, salted, full portion, on time | Green ticket tick, short chime |
| Okay    | One flaw: short portion, unsalted, or slightly late           | Yellow ticket, flat tone       |
| Fail    | Burnt, wasted, or past the order time limit                   | Red ticket, buzzer             |

**Cues to build early** (they matter more than visuals for this loop):

- Cook timer beep: loud, shrill and repeating until the basket is lifted, with two timers beeping at once as the stress peak
- Oil sizzle that rises while the basket is cooking
- A visible fry colour change: pale, golden, dark
- A ticket countdown bar on the order screen

v0.1 tracks a simple count of perfect, okay and fail orders. No money, no rank.

**Hazards (proposed, tell me what to change):**

- Hand burn: touching hot oil or a hot basket the wrong way flashes the screen red, plays a hiss and a grunt, and makes the player drop the held item (guess: 2 s of lost control)
- Oil spill: dropping a basket too fast, or into an occupied slot, splashes the player and counts as a burn
- Burnt fries can't be saved: bin them at a bin station, and the order restarts with its clock still running

## Godot prototype build plan

One scene, a handful of scripts, and only built-in shapes: the whole thing can be built in a few sittings.

**Scene tree (suggested):**

```
Main (Node3D)
  Kitchen (Node3D)          floor, walls, counters as CSG/box meshes
    OilSlot1, OilSlot2      Area3D + timer + label
    BasketRack, FryChute, DrainRail, Tray, SaltShaker, Cartons, Counter
  Player (CharacterBody3D)  camera, interact ray, held-item slot
  OrderManager (Node)       spawns and times orders
  HUD (CanvasLayer)         ticket, prompt text, result counts
  Config (Resource)         all timing values from the previous section
```

**Scripts:**

1. `player.gd`: move, look, raycast for the object in view, call its `interact()`
2. `interactable.gd`: base class every station extends, with `interact(player)` and `prompt_text`
3. `basket.gd`: holds the state and drives it from the timers
4. `order_manager.gd`: creates an order, runs its countdown, scores the handoff

**Build order:**

- [ ] Walk around a grey room with a camera
- [ ] Look at a box, see a prompt, press E
- [ ] Pick up a basket and put it down
- [ ] Fill, drop and cook with a visible timer
- [ ] Lift, tray, salt, carton, hand off
- [ ] Order ticket, score, fail on timeout
- [ ] Beeps and sizzle
- [ ] Export once to Mac, Windows and Linux to check it runs

Initialise a local Git repo before the first commit.

## Horror hooks (parked)

The scares should corrupt this exact routine, so the station is built with a few hooks in place but nothing scary switched on for v0.1.

Ideas to try once the loop is fun:

- The timer beep fires with no basket in the oil
- A ticket appears for an order nobody placed
- The sizzle keeps going after the basket is lifted
- The carton on the counter is gone when you look back
- Something stands at the window when you glance up from the oil

Design hooks to leave in now: an `OrderManager` that can inject a fake order, an audio bus per cue so sounds can be swapped or distorted, and a single `event` signal on each station that a scare script can listen to.

## Open questions and next steps

The next step is to correct the real-life details from your shifts, then build the first three items on the build order.

- [ ] Correct the fry station steps and timings from your own experience
- [ ] Decide if one carry slot feels right or too restrictive
- [ ] Choose which station to spec next (drive-thru window, grill, drinks)
- [ ] Decide how orders should ramp up: fixed pace, or rising pressure through the shift
- [ ] Decide whether the player can fail a whole shift, or only individual orders
