# BOND (working title): game spec

BOND is a first-person co-op horror game for one to four players. A cleaning crew spends three nights in an empty rental house, doing a job that turns out to be an exorcism. One of them at a time gets possessed, pinned to the ceiling and thrown around the room, screaming, and the others have to get them down.

Everything here was decided for an unattended build. Each choice is a default, written down so it can be changed.

## The pitch

- **One house.** A single-storey suburban rental, empty, at night. Fictional and unnamed.
- **Three nights.** The clean, the name, the rite. About fifteen minutes each.
- **One entity.** The Occupant. Mostly unseen. It wants a body to leave in.
- **Friends free each other.** Nobody fights the Occupant. The crew's job is to finish the work and to pull each other off the ceiling.
- **Sound first.** Positional audio, room reverb and silence do most of the scaring.

## Premise

You work for a cleaning company. A letting agent has a rental nobody stays in, and has booked your crew for an end-of-lease clean, three nights, cash. The job sheet is odd:

> Seal every cabinet. Salt every doorway. Photograph each room for the condition report.
> Do not open the hatch in the fireplace until the last night.
> Do not work alone.

It is not a clean. Crews have been sent in before. The dark stains in the bedroom carpet are where some of them lay.

### The Occupant

The house's first tenant never moved out. Decades ago a priest shut what was left of them behind the small iron hatch in the living-room fireplace. The seal is failing.

What the crew can learn about it, by playing:

- It is in one room at a time, and it moves through doorways like anyone else.
- The insects outside go quiet when it is close. A low drone rises.
- It goes for whoever is alone, and whoever is in the dark.
- Fresh salt across a doorway holds it for a few seconds. Crossing burns the line away.
- It answers to its name.

It is tall and thin and wrong in outline. The crew glimpses it: outside the corridor windows, in a cabinet, at the edge of a camera flash. It never chases anyone down a hallway and it cannot be hurt.

### The title

Three bonds: the rental bond the agent keeps promising to return, the bond between the crew, and whatever binds the Occupant to the house.

## The three nights

Each night has a list of objectives on screen. When the list is done, everyone who is still standing gathers at the entrance to leave. If nobody is left standing, the house keeps the crew and the night starts again.

**Dread** is one number from 0 to 1. It rises with time and with each objective done, and the Occupant gets bolder as it rises. Each night starts higher and is allowed to climb higher than the last. A slow crew meets more of the Occupant.

### Night 1: the clean

Learn the house.

- Seal every cabinet (hold to tape it shut).
- Salt every interior doorway (carry salt from the supply crate at the entrance).
- Photograph every room with the flash.

The Occupant watches. There are noises, false alarms and a few sightings. Dread is capped low, but a crew that dawdles can still lose someone to the ceiling once, late in the night.

### Night 2: the name

The priest's notes were split up and hidden: a diary in the tiny back bedroom, a tin in the shed, a page nailed inside the storage room. Each one gives one part of the Occupant's name. The name is different every run.

- Find all three parts.
- Keep working while the Occupant starts taking people.

Once the name is known, the crew can say it to make the Occupant let go of someone.

### Night 3: the rite

At the fireplace:

- Pour the salt ring.
- Set and light the five candles.
- Open the hatch.
- Everyone standing says the name together.

The Occupant is at full strength and breaks salt lines as fast as they are laid.

### The ending

The rite works exactly as the job sheet said it would. The Occupant comes when it is called. The agent's last message arrives:

> Thank you. Bond returned in full.

It is signed with the name the crew just spoke. The agent who hired them is the thing behind the hatch. It could not open its own seal, and it could not leave without living voices to call it out. The earlier crews were the ones who worked this out and stopped.

The crew walks out of the front door. One player, chosen at random, sees a different last line on their own screen: they are not alone in there. In solo, that player is you.

**The other ending.** The second clue ends with a line in a different hand: *do not say it at the open hatch.* A crew that believes it can walk out of the front door on night 3 without finishing. The bond is forfeited, the house stays shut, and everyone goes home as themselves.

### The rite is invented

Salt, candles and a name. No real prayer, scripture, ritual text or religious order is quoted or depicted.

## Possession

The Occupant picks someone, favouring a player who is alone in a room or has their torch off. That room goes quiet first: the insects stop, the torch flickers, and the player has a few seconds to get out of the room.

If they do not:

1. **Levitate.** They are lifted off the floor and pinned to the ceiling. They lose control of their body.
2. **Scream.** They scream, loudly and for the whole time. Everyone in the house hears where it is coming from.
3. **Fling.** Every few seconds they are thrown across the room and pinned again. Anyone holding on loses their grip.

### Getting them down

| Way | How | Cost |
| --- | --- | --- |
| Drag them down | Stand under them and hold interact. Two people are faster than one. | Slow, and you have to be in the room. A fling knocks back half the progress. |
| Salt | Throw salt at them. Instant. | One charge of salt, which the doorways also need. |
| Say the name | Hold the speak key within earshot. Instant. | Only once the name is known, and it has a cooldown the whole crew shares. |

The possessed player is not just waiting: mashing interact struggles, which fills part of the rescue bar on its own.

If nobody gets them down in time, the Occupant drops them. They are **down** where they fall until someone revives them. If every player is possessed or down, the night is lost.

### Solo

There is nobody to drag you down. Struggling alone can fill the whole bar: mash to break free while the camera spins, then wake up somewhere else in the house. Run out of time and the night is lost. The same rule applies in co-op whenever the possessed player is the last one standing.

## Scares

A scare director picks what happens and when, so no two nights play the same. It keeps a gap between scares that shrinks as dread rises, never repeats one back to back, and goes quiet before anything loud.

| Scare | Where | What happens |
| --- | --- | --- |
| Possums | The roof | Something heavy runs across the ceiling. A false alarm, mostly. |
| Silence | Everywhere | The insects stop. Nothing else happens. |
| Breath | Behind a lone player | Someone breathes out, close. |
| The walker | Corridor windows | A figure passes the windows outside. Its head is too high. |
| The hatch | Living room | The fireplace hatch is open. It shuts when someone comes near. |
| The face | One cabinet, different each run | A pale face inside, for a moment, as the door is taped. |
| The photo | Any room | The flash shows a figure at the far end of the room. It is gone when the light is. |
| The mattress | Backyard | A mattress left in the long grass is standing upright when nobody is looking. Later it is closer to the back door. |
| Hands | Storage room | Hands come through between the bare wall studs. |
| The shadow | Stained bedroom | A shadow lies on the carpet where a body would be. It slides away from torchlight. |
| Curtains | Front bedroom | The bay window curtains move with the windows shut. Something stands behind them. |
| Knocking | Hot-water unit, storage room | The pipes knock. Knock on the tank and it knocks back, one more than you did. |
| The glimpse | A doorway off to the side | The figure stands at the edge of the torch for a moment. It is gone when you look. Only you saw it. |

Loud stingers are kept for the face, the photo, the hands and possession. Everything else is quiet.

## Sound direction

Sound is the top priority. Recorded sounds, not beeps.

- **Everything is positional.** Every source is a 3D source in the house. Players find the screaming friend by ear.
- **Rooms sound like rooms.** Tile echo in the bathroom, a dead little box of a back bedroom, open air in the yard. A sound from another room is muffled.
- **An ambience bed.** Night insects and wind in the grass outside, the fridge humming in the kitchen, the house settling, possums in the roof.
- **A drone that means something.** A low tone rises as the Occupant gets closer to you. Players learn to trust it.
- **Silence before a scare.** The insects cut out a few seconds before anything loud.
- **Footsteps per surface.** Carpet, floorboards, tile, concrete, grass.
- **The scream.** A human scream layered with a pitched-down copy and distortion. It carries through the whole house.

Samples are public-domain (CC0) recordings, processed: pitched down, reversed, layered. The drone is synthesised.

## The house

Single storey. The power is on but the agent had every bulb taken out, so the fridge hums and the crew works by torchlight, moonlight, camera flash and, on the last night, candles.

- **Front yard**, with a side path along the house to the backyard.
- **Entrance.** The supply crate is here, and this is where the crew gathers to leave. Doors to the front bedroom and the living room.
- **Front bedroom.** Bay window with curtains.
- **Living room.** Painted brick fireplace with a small iron hatch. A door to the dining room.
- **Stained bedroom.** Off the dining room. Dark carpet with darker stains.
- **Dining room.** Doors to the stained bedroom and the corridor, and a small empty nook with the bathroom door in it.
- **Bathroom.** Black tiles.
- **Corridor.** A long run of windows onto the backyard. Doors to the kitchen, the back bedroom and the back door.
- **Kitchen.** A narrow galley: cream cabinets, black bench, white tiles.
- **Back bedroom.** Tiny, at the end of the corridor.
- **Backyard.** Long grass, a clothesline, a shed at the back fence, a mattress someone dumped.
- **Storage room.** Bare stud walls, concrete floor, the hot-water unit. Its only door is outside, on the side path.

## Players and controls

One to four players. One of them hosts; the others join by IP address on the same network, or across the internet with a forwarded port. There are no accounts, no servers and no matchmaking. Solo is hosting with nobody else in the room.

Every player has a torch and a camera with a flash, and can carry salt.

| Key | Does |
| --- | --- |
| W A S D, mouse | Move, look |
| E | Use what you are looking at. Hold it to seal, salt, drag, revive. Mash it to struggle when possessed. |
| F | Torch on and off |
| Left mouse | Flash photo |
| V | Say the name (hold) |
| Esc | Menu |

There is no voice chat in the game. Friends sit in the same room or use whatever call they already have.

## Out of scope

Combat, weapons, hiding spots, inventory screens, character customisation, save files, voice chat, matchmaking, dedicated servers, more than one house, and a story told through cutscenes.
