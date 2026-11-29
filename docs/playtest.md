# Playtest checklist (v0.1)

The tests check the rules. They can't say whether the shift is fun. Play a few shifts (see [How to play](../README.md#how-to-play)), then answer below. Note which build or commit you played and the `config/game_config.tres` values you used if they weren't the defaults.

Played: <build or commit>, <date>, <defaults, or what you changed>

## What only a person can judge

### Moving and looking

How do walking speed and mouse look feel? Too slow, too twitchy, fine? Is the interact range right, or do you have to stand too close?

(`move_speed`, `mouse_sensitivity` and `interact_range` are on the Player in `scenes/main.tscn`.)

>

### The beep

The cook beep repeats until you lift the basket, and each slot has its own pitch. Is it obnoxious in the right way, the way a real fryer is? Or just annoying, or too easy to ignore? With two ready at once, does the clash add pressure?

>

### The fry colour

Can you tell from the fries alone, without the slot's countdown, when they are getting close, ready, and burning?

>

### Two orders

Does the second order landing mid-cook make the shift tense? Too easy, about right, or impossible? Did you lose an order to the timer, and did it feel fair?

>

### One carry slot

Holding one thing at a time: does it make you plan the next move, or does it just feel clumsy? Would you want two hands?

>

### Anything else

Prompts that confused you, steps that felt pointless, bugs.

>

## The spec's open questions

From [docs/spec.md](spec.md).

### Basket sizes and how many baskets run at once

v0.1 has one basket size and two oil slots.

>

### How long fries can sit before they must be binned

v0.1 has no holding time on the tray: fries wait there until scooped.

>

### Other sounds that matter (alarms, headset chatter)

v0.1 has the order beep, cook beep, sizzle, result tones and the burn.

>

### The real fry station steps and timings

What's wrong or missing compared with a real shift? v0.1 cooks for 20 s by default; the real cook is 180 s (see [Tuning](../README.md#the-real-180-s-cook)).

>

### Does one carry slot feel right or too restrictive?

See "One carry slot" above.

>

### Which station to spec next (drive-thru window, grill, drinks)

>

### How orders should ramp up: fixed pace, or rising pressure through the shift

v0.1 has a fixed shift of two orders.

>

### Can the player fail a whole shift, or only single orders?

v0.1 only fails single orders; the shift always ends with the summary.

>
