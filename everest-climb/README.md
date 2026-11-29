# PEAKS: NO JUMPING ALLOWED

A retro, all-studs Roblox climbing game. Three mountains (**Mount Fuji**,
**Mount Everest** and **K2, the Savage Mountain**) and **no jumping**. You get up
with ladders, ropes, an ice axe, the odd ramp, and a tent you can pitch anywhere,
even hanging off a cliff. There's violent weather, falling ice, cold, exhaustion,
upgrades, a lot of dumb jokes and some genuinely creepy legends.

## Play it

Open `EverestNoJumping.rbxlx` in Roblox Studio and press **Play**. The whole world
is built out of studded parts by a script when the game starts, so the Workspace
looks empty in edit mode. Press Play. (Or use Rojo: `rojo serve` in this folder.)

To save progress (Yak Bucks, upgrades, summits, stones, secrets, legends), publish
the place and turn on *Game Settings → Security → Enable Studio Access to API
Services*. Without that the game still runs; it just doesn't save.

## The goal

**Summit all three mountains, take each mountain's glowing Summit Stone, and offer
all three at the Old Monastery at Everest Base Camp.** Doing that makes you a
*Legend of the Peaks*:
- 1,000 Yak Bucks
- the **Golden Ice Axe**, which climbs twice as fast
- the **Door in the Ice** behind the monastery opens, and the last mystery is inside

Along the way, every summit pays Yak Bucks (double the first time):
Fuji 100, Everest 300, K2 800. Secrets, Yeti clues, legends and checkpoints pay too.

## Mountains

| | Fuji | Everest | K2 |
|---|---|---|---|
| Feel | friendly tutorial | the classic | savage |
| Height | 7 tiers, 3,776 m | 10 tiers, 8,849 m | 17 tiers, 8,611 m (tallest in studs) |
| Climbs | mostly ramps | mix of everything | mostly ice walls |
| Camps | 2 | 5 | 4 (spread far apart, so bring your tent) |
| Weather | mild | storms, rare Tempests | frequent Tempests, gusts, icefall |
| Extra | cherry blossoms, torii gate | the hub village | crumbling narrow ledges, permit gate |

Travel between base camps on the **Yak Express**. K2 needs a permit, which you
earn by summiting Everest.

## How to climb

| You see | You need | What to do |
|---|---|---|
| Snowy ramp | nothing | walk up it |
| Grey fixed ladder | nothing | walk into it, hold **W** |
| **Orange flags** | **Ladder** (base camps) | equip, stand by the flags, **click** |
| **Rope posts** (orange tops) | **Rope** (Camp 1 / 6th Station) | equip, **click** near a post, press **E** to cross |
| **Blue ice** | **Ice Axe** (Everest Camp 2) | equip, walk into the ice; let go of W to hang |
| Tired or cold anywhere | **Tent** (everyone has one) | equip and **click** to make camp |

## Survival

- **Warmth** drains faster the higher you are, in storms and at night. Campfires, hot
  cocoa, your Thermos and sleeping fix it. At 0 you freeze into a popsicle and
  thaw at your last checkpoint or tent.
- **Energy** drains as you walk and climb, much faster up high. At low energy
  you're slow; at 0 you can't hold onto ice. Rest, sit by a fire, or sleep.
- **Camping:** on flat ground the Tent is a tent. While you're on an ice wall or a
  ladder it becomes a **portaledge** bolted to the cliff, like real big-wall
  climbers use. Sleep in it to restore everything, refill your Thermos, and make it
  your respawn point. Friends can sleep in your tent too. **When everyone on the
  server is asleep (or you're solo), the night passes and the storm blows over.**
- **Day and night:** a full day takes 24 minutes. Nights are colder and stranger.
  Set `DAY_MINUTES = 0` in Config to freeze the clock at 9:18 am, as in your
  lighting screenshot.

## Violent weather

Each mountain has its own weather: Clear, Snow, Blizzard, Whiteout, Fog and
**Tempest**. In a Tempest (and in any big K2 storm):
- **Gusts:** a warning flashes, then the wind shoves you. **Stand still to brace.**
  On K2's narrow ledges a gust can blow you off.
- **Icefall:** near a cliff, chunks of ice break off the top and come down at you.
  A red ring shows where. If one hits you, you go flying, maybe off the ledge.

## Upgrades (Gary's Gear, Everest Base Camp)

Insulated Jacket (less cold), Oxygen Tank (less tiring), Climbing Gloves (faster
ice and ropes), Snow Boots (faster walking), Crampons (less shoving from gusts and
ice), Climbing Helmet (ice bonks off), Thermos (carry cocoa), Headlamp (see at night).

## Legends (cryptids)

The legends are mostly rumor. Open the **Legends Journal** with **J**.
- **Radio rumors:** every few minutes the expedition radio reports a sighting
  ("a guy called Steve saw something very tall on K2's Shoulder...") and everyone
  gets the rough, grainy analog photo they took. Nobody sees the thing again.
  The latest photos get pinned to the Rumor Board in the radio shack.
- **Glimpses:** in fog, storms or at night *you* might see one, far away, for a
  second. Your camera goes off and you get your own terrible photo, which
  documents that legend. Then it's gone.
- **Things you never see:** a voice calls your name from the fog, footsteps crunch
  up behind you and stop, lights appear on cliffs nobody could reach, and
  something knocks on your tent at night. Three times.

The legends: the Yeti, the Tall Man of the Ridge, the Pale Climber, the Knocker,
the Hollow Stag, the Thing Under Lake Brr, and one more you only meet at the end.

## Secrets (spoilers!)

<details>
<summary>Hint</summary>

On every terrace the trail goes UP at a ladder, ice wall or ramp. Don't go up.
Keep walking **past it** and round the next corner. Dave the Sherpa drops hints too.
</details>

<details>
<summary>Full list</summary>

| Where | Secret |
|---|---|
| Everest: Khumbu Icefall, past the ladder | Lost Penguin |
| Everest: Camp 1, past the marker | Yeti Clue: blurry photo |
| Everest: Western Cwm, past the ramp | "Staff Only" door + Yeti Clue: footprints up the wall |
| Everest: Camp 2, past the ice | Chillin' Snowman |
| Everest: Lhotse Face, past the ice | **An alien frozen inside the mountain wall** |
| Everest: Camp 3, past the marker | Frozen pizza guy + Yeti Clue: fur |
| Everest: Camp 4, past the ramp | Golden toilet + Yeti Clue: journal |
| Everest: The Balcony, past the ice | Vending machine + **the Yeti's Cave** (needs all 4 clues) |
| Everest: The Step, past the ladder | Mountain Wi-Fi |
| Valley: follow the "Lake Brr" sign | The Thing Under Lake Brr |
| Valley: far side of the forest | The Lost Sock Dimension |
| Hub: the scenic telescope | Something on K2's ridge |
| Fuji: 6th Station, past the truss | The little statue that turns to face you when you look away |
| Fuji: 8th Station, past the ramp | Freshly lit lanterns leading into solid rock |
| Fuji: 9th Station | An old photograph of the Hollow Stag |
| K2: House's Chimney | An abandoned camp, the tent cut open from the inside |
| K2: The Ice Slopes | A radio broadcasting numbers |
| K2: The Shoulder | An old photograph of the Pale Climber |
| K2: Serac Alley | A shadow with nobody casting it |
| K2: The Traverse | Mirror ice, where your reflection is a second late |
| Behind the monastery | The Door in the Ice (Legends only) |
</details>

## Lighting

`src/server/LightingSetup.luau` uses the values from your Studio screenshots:
Lighting, Atmosphere, Clouds, Sky, Bloom, ColorCorrection and SunRays. The
skybox asset ids in your screenshot were cut off, so paste the full ids into
`SKYBOX` at the top of that file to use them. Each player's client fades
Atmosphere, Clouds and Brightness for the weather on the mountain they're
standing on.

## Tweaking

- `src/shared/Mountains.luau`: the three mountains. Size, height, which climb uses
  which tool, crevasses, camps, weather odds, colors. Rename K2 here if you like.
- `src/shared/Config.luau`: everything else. Cold and energy rates, the day
  length, gust and icefall strength, upgrade prices, rewards, every secret, legend,
  rumor and joke.

## Code layout

```
src/shared/  Mountains (the three peaks)   Config (numbers, text, jokes)
src/server/  Main          builds the world, starts everything
             Mountain      valley floor, cliffs, terraces, crevasses, narrow ledges, rough terrain
             Features      base camps, ascents, crevasses, camps, checkpoints, Yak Express, summits + stones
             Hub           gear shop, radio shack, monastery, Door in the Ice, telescope
             EasterEggs    every secret
             Legends       radio rumors, glimpses, unseen events, photos
             Camping       tents, portaledges, sleeping
             Hazards       gusts, icefall
             Vitals        warmth + energy      Weather   per-mountain weather + day/night
             Progress      checkpoints, Yak Bucks, upgrades, stones, saving
             Tools         ladder, rope, ice axes, tent, thermos
src/client/  Movement      no jumping, climbing, ropes, wind, gusts, knockback
             Effects       local weather, stud snow, eerie effects, seals, photo walls
             Photo         the grainy analog photo renderer
             HUD / Menus   panels, toasts, subtitles, certificate, shop, journal
```
