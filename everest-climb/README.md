# PEAKS: NO JUMPING ALLOWED

A retro, all-studs Roblox climbing game. Three mountains (**Mount Fuji**,
**Mount Everest** and **K2, the Savage Mountain**), **no jumping and no trail**.
Each mountain is a rough, jagged pile of studded stone columns: narrow ledges and
sheer cliffs. You climb it with exactly two tools, an **ice pick** that bites into
any rock face and **one ladder** you plant against any wall. You also carry a tent
you can pitch anywhere, even hanging off a cliff. There's violent weather, falling ice, cold, exhaustion,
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
- the **Golden Ice Pick**, which climbs twice as fast
- the **Door in the Ice** behind the monastery opens, and the last mystery is inside

Along the way, every summit pays Yak Bucks (double the first time):
Fuji 150, Everest 400, K2 1,000. Secrets, Yeti clues, legends and checkpoints pay too.

## Mountains

| | Fuji | Everest | K2 |
|---|---|---|---|
| Feel | the "easy" one | the classic | savage |
| Height | 210 studs, 3,776 m | 340 studs, 8,849 m | 560 studs, 8,611 m |
| Terrain | gentle base, steep top | ledges and 15-stud cliffs | the tallest cliffs, the fewest ledges |
| Weather | mild | storms, rare Tempests | frequent Tempests, gusts, icefall |

Travel between base camps on the **Yak Express**. K2's rangers turn back anyone
who hasn't summited Everest yet.

## Checkpoints

Each mountain has **four checkpoints and no more**: Base Camp, **Low Camp** (about
a quarter of the way up), **Halfway Camp**, and **High Camp** (near the top).
Fall, freeze or reset and you go back to the last camp you reached.

### Game pass: Personal Checkpoint

Owners get a **Checkpoint Flag**. Click to plant it on the ground where you
stand; from then on you respawn at the flag. You only get **one**: click near it
(or press E on it) to pick it up, or click anywhere else and it flies back to
you, ready to plant again.

**Setup:** create a game pass in the Creator Dashboard (your game → Monetization →
Passes) and paste its id into `CHECKPOINT_PASS_ID` in `src/shared/Config.luau`.
While the id is `0`, everyone gets the flag **in Studio** so you can test it, and
nobody gets it in a live game. The shop has a "GET PASS" button that opens the
Roblox purchase prompt, and buyers get the flag straight away.

## How to climb

| Tool | How |
|---|---|
| **Ice Pick** | Equip it and walk into **any rock face**. Hold W to climb, let go to hang. At the top you haul yourself over the lip. It costs **energy**, and a lot more up high. |
| **Ladder** | Equip it, stand against a wall and **click**: your ladder appears, going up from your feet (14 studs, longer with upgrades). You only have one. Click it to pick it up, click somewhere else to move it, or **click while climbing it to leapfrog it higher**. Ladders cost no energy. |
| **Tent** | Equip and click to make camp: a tent on a ledge, or a **portaledge** bolted to the cliff while you're hanging on a rock face or ladder. |

Everyone starts with all three. If you lose them, use the gear rack at any base camp.

## Survival

- **Warmth** drains faster the higher you are, in storms and at night. Campfires, hot
  cocoa, your Thermos and sleeping fix it. At 0 you freeze into a popsicle and
  thaw at your last checkpoint or tent.
- **Energy** drains as you walk and climb, much faster up high. At low energy
  you're slow; at 0 you can't hold onto ice. Rest, sit by a fire, or sleep.
- **Camping:** on a ledge the Tent is a tent. While you're hanging on a rock face
  or a ladder it becomes a **portaledge** bolted to the cliff, like real big-wall
  climbers use. Sleep in it to restore warmth, energy and your Thermos. Tents
  are *not* checkpoints; only camps (and the game pass flag) are. Friends can
  sleep in your tent too. **When everyone on the
  server is asleep (or you're solo), the night passes and the storm blows over.**
- **Day and night:** a full day takes 24 minutes. Nights are colder and stranger.
  Set `DAY_MINUTES = 0` in Config to freeze the clock at 9:18 am, as in your
  lighting screenshot.

## Violent weather

Each mountain has its own weather: Clear, Snow, Blizzard, Whiteout, Fog and
**Tempest**. In a Tempest (and in any big K2 storm):
- **Gusts:** a warning flashes, then the wind shoves you. **Stand still to brace.**
  On a narrow ledge a gust can blow you off.
- **Icefall:** on the mountain, chunks of ice break loose above you and come down.
  A red ring shows where. If one hits you, you go flying, maybe off the ledge.

## Upgrades (Gary's Gear, Everest Base Camp)

Insulated Jacket (less cold), Oxygen Tank (less tiring), Climbing Gloves (faster
ice-pick climbing), Extendable Ladder (+6 / +12 studs), Snow Boots (faster walking), Crampons (less shoving from gusts and
ice), Climbing Helmet (ice bonks off), Thermos (carry cocoa), Headlamp (see at night).

## Legends (cryptids)

The legends are mostly rumor, and they're **rare on purpose**. Nothing spooky
happens in your first few minutes. Personal scares only happen in fog, storms or
at night, then leave you alone for 10-20 minutes. The radio reports a rumor
about every 15-25 minutes. All of this is tunable with the `RUMOR_*`, `EERIE_*`
and `KNOCK_CHANCE` settings in Config. Open the **Legends Journal** with **J**.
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

The camps are all on the side of each mountain facing its base camp. The secrets
are carved into the **far side** of each mountain, on flat ledges nobody would
climb to unless they were curious. Dave the Sherpa drops hints too.
</details>

<details>
<summary>Full list</summary>

| Where | Secret |
|---|---|
| Everest, far side, low | Lost Penguin; Yeti Clue: blurry photo |
| Everest, far side, a third of the way up | "Staff Only" door in the cliff + Yeti Clue: footprints going up the wall |
| Everest, south-east face | Chillin' Snowman |
| Everest, far side, near halfway | **An alien frozen inside the mountain wall** |
| Everest, far side, upper half | Pizza guy + Yeti Clue: fur; golden toilet + Yeti Clue: journal |
| Everest, far side, high | Vending machine + **the Yeti's Cave** (needs all 4 clues) |
| Everest, near the top (south-east) | Mountain Wi-Fi |
| Valley | Lake Brr; the Lost Sock Dimension; the telescope at the hub |
| Fuji, far side | The statue that turns to face you; lanterns into solid rock; an old photo of the Hollow Stag |
| K2, far side | Abandoned camp; numbers-station radio; old photo of the Pale Climber; the wrong shadow; mirror ice |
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

- `src/shared/Mountains.luau`: the three mountains. Size, height, roughness
  (`noise`, `ridges`, `jitter`), cliff height (`band`), where the camps and secrets
  go, weather odds and colors. Rename K2 here if you like.
- `src/shared/Config.luau`: everything else. Cold and energy rates, the day
  length, gust and icefall strength, upgrade prices, rewards, every secret, legend,
  rumor and joke.

## Code layout

```
src/shared/  Mountains (the three peaks)   Config (numbers, text, jokes)
src/server/  Main          builds the world, starts everything
             Terrain       the mountains: heightmap of studded columns, ledges, cliffs, carved pads
             Mountain      the valley floor, forests, lake
             Features      base camps, the 3 camps (checkpoints), Yak Express, summits + stones
             PersonalCheckpoint  the game pass flag
             Hub           gear shop, radio shack, monastery, Door in the Ice, telescope
             EasterEggs    every secret
             Legends       radio rumors, glimpses, unseen events, photos
             Camping       tents, portaledges, sleeping
             Hazards       gusts, icefall
             Vitals        warmth + energy      Weather   per-mountain weather + day/night
             Progress      checkpoints, Yak Bucks, upgrades, stones, saving
             Tools         ice pick, ladder placement, tent, thermos, checkpoint flag
             Models        detailed models for all the gear (held, on racks, planted ladders)
src/client/  Movement      no jumping, ice-pick climbing, wind, gusts, knockback
             Effects       local weather, stud snow, eerie effects, seals, photo walls
             Photo         the grainy analog photo renderer
             HUD / Menus   panels, toasts, subtitles, certificate, shop, journal
```
