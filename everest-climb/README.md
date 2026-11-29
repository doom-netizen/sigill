# EVEREST: NO JUMPING ALLOWED

A retro, all-studs Roblox climbing game. Hike from Base Camp (5,364 m) to the
summit of Mount Everest (8,849 m) **without jumping**: jumping is turned off, so
you get up the mountain with ladders, ropes, an ice axe and the odd ramp.
Along the way there are snowstorms, freezing cold, a Yeti mystery, an alien frozen
in the ice and a lot of other dumb secrets.

## Play it

**Easy way:** open `EverestNoJumping.rbxlx` in Roblox Studio and press **Play**.
The whole mountain is built out of studded parts by a script when the game starts,
so the Workspace looks empty in edit mode. That's expected. Press Play.

**Rojo way:** `rojo serve` in this folder, then connect from the Rojo plugin in Studio.

To save progress (summits, secrets, Yeti clues) between sessions, publish the
place and turn on *Game Settings → Security → Enable Studio Access to API Services*.
Without that the game still runs; it just doesn't save.

## How to climb

| You see | You need | What to do |
|---|---|---|
| Snowy ramp | nothing | walk up it |
| Grey fixed ladder | nothing | walk into it, hold **W** |
| **Orange flags** at a cliff or crevasse | **Ladder** (Base Camp) | equip it, stand by the flags, **click** |
| **Rope posts** (orange tops) at a gap | **Rope** (Camp 1) | equip it, **click** near a post, then press **E** at the post to cross |
| **Blue ice** on a cliff | **Ice Axe** (Camp 2) | equip it, walk into the ice. Let go of W to hang |

- **Cold:** your Warmth bar drains faster the higher you go and the worse the
  weather. Stand by a campfire or drink hot cocoa at a camp. At 0 you freeze
  into a popsicle and thaw out at your last checkpoint.
- **Weather:** Clear, Snow, Blizzard, Whiteout and Fog cycle server-wide.
  Snowflakes are real 1×1 studded plates. Walking into a blizzard wind is slow.
- **Checkpoints:** the gold pads with prayer flags at the top of every climb.
- **Crevasses:** falling in sends you back to your checkpoint (a penguin will judge you).
- **Summit:** you get an official certificate, confetti, a time and the
  Emergency Sled back down.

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
| Base Camp forest (follow the "Lake Brr" sign) | The Thing Under Lake Brr (an ice worm swimming under the ice) |
| Base Camp forest, far side | The Lost Sock Dimension |
| Khumbu Icefall, past the ladder | Lost Penguin |
| Camp 1, past the ladder marker | Yeti Clue: blurry photo |
| Western Cwm, past the ramp | "Staff Only" door + Yeti Clue: footprints going up the wall |
| Camp 2, past the ice wall | Chillin' Snowman on a beach chair |
| Lhotse Face, past the ice wall | **Alien frozen in the mountain wall** + its crashed saucer |
| Camp 3, past the ladder marker | Frozen pizza delivery guy + Yeti Clue: fur |
| Camp 4, past the ramp | World's Highest (golden) Toilet + Yeti Clue: journal |
| The Balcony, past the ice wall | Altitude vending machine + **the Yeti's Cave** (sealed until you have all 4 clues) |
| The Step, past the ladder | Mountain Wi-Fi (5 bars!) |

Cryptid sightings: during blizzards a huge pale figure sometimes appears in the
distance and vanishes if you get close. In fog, glowing eyes watch you. Unsolved.
</details>

## Lighting

`src/server/LightingSetup.luau` uses the values from your Studio screenshots:
Lighting (Brightness 3.2, ClockTime 9.3, GeographicLatitude 92.048, colour shifts,
OutdoorAmbient, ShadowSoftness 0.11, Realistic style), Atmosphere (Density 0.526,
Offset 0.25), Clouds (Cover 0.711, Density 0.137), Bloom, ColorCorrection, SunRays
and the Sky (1500 stars, sun 1, moon 5). The skybox asset ids in your screenshot
were cut off, so paste the full ids into `SKYBOX` at the top of that file to use them.
The weather system tweens Atmosphere, Clouds and Brightness away from those values
during storms and back again when it clears.

## Tweaking

Everything tunable is in `src/shared/Config.luau`: mountain size, which climb uses
which tool, crevasse types, cold rate, weather odds, every secret's text and every joke.

## Code layout

```
src/shared/Config.luau      numbers, weather, secrets, jokes
src/server/Main.server.luau builds the world, starts the systems
  Mountain   studded cliffs, terraces, crevasse gaps, rough terrain, forest
  Features   base camp, ascents, crevasses, camps, checkpoints, signs, summit
  EasterEggs every secret and Yeti clue
  Tools      Ladder / Rope / Ice Axe (server-side deploys)
  Weather    weather cycle      Cold     warmth + freezing
  Cryptids   sightings          Progress checkpoints, secrets, summits, saving
src/client/
  Movement   no jumping, ice-axe climbing, rope crossing, wind
  Effects    stud snow, storm shake, ice worm, Yeti TV, seal, confetti
  HUD        altitude/temp/warmth, popups, certificate
```
