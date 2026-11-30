# THE CAGE
### *"A game on Combative Sport and Prize Fighting"*

A Roblox fighting game set on **Level B3** of an underground parking garage. Two fighters, one big
white chalk circle on the concrete. You lose a round if you:

- **touch the floor outside the chalk circle** (RING OUT), or
- **get knocked down and stay down for more than 7 seconds** (KO).

Win fights to earn **REP** and climb 9 ranks, from *Fresh Meat* to *King of B3*.

R6 only. Every character is built as R6 by the server, whatever the place's avatar settings are.

---

## Quick start

**Option A: open the prebuilt place**
1. Open `build/TheCage.rbxlx` in Roblox Studio.
2. Press **Play**. For PvP testing, use **Test > Clients and Servers** with 2 players.

**Option B: sync the source with Rojo** (recommended while editing)
```bash
cd the-cage
rojo build -o build/TheCage.rbxlx   # rebuild the place file
rojo serve                          # or live-sync into Studio with the Rojo plugin
```

**To save ranks:** publish the place, then turn on *Game Settings > Security > Enable Studio
Access to API Services*. Without DataStores the game still works, but profiles only live in memory.

---

## Modes

| Mode | What it is |
|---|---|
| **Fight Club** | Bare-knuckle fight with your chosen style. **1 round** or **best of 3**. |
| **Spartan** | Both fighters get a **baton, riot shield, vest and helmet**. The vest and helmet absorb damage but break easily, then fly off. The shield blocks 95% from the front and has a longer parry window. |
| **DogFight** | The chalk circle is replaced by a **chain-link cage** (posts, rails, barbed wire). Both fighters wear **brass knuckles** (+5% punch and elbow damage, and they split skin) and take a **shot of adrenaline** in the intro: 140 HP, moves cost 40% less stamina, 40% faster stamina regen, less hitstun. There are no ring-outs and no 7-second count. **It only ends by DEATH or a SERIOUS INJURY** (fractured skull, broken ribs, a shattered arm or a broken leg). The HUD shows how close each body region is to giving out. |
| **Training** | You vs a bot at 4 levels (Rookie, Regular, Veteran, King of B3) in either mode. Gives small REP so bots can't be farmed. |

Main menu > **PLAY** has:
- **Play Online**: ranked matchmaking on the server.
- **Private Lobby**: create a lobby and share its 4-letter code, or join a friend's code. The host picks the mode and rounds, then starts.
- **Training**: fight bots.

## Controls

| Input | Keyboard / Mouse | Gamepad |
|---|---|---|
| Light | LMB | X |
| Heavy | RMB | Y |
| Kick | E | B |
| Signature special | R | RB |
| Guard (hold) / **Parry** (tap just before a hit lands) | F | LB / LT |
| Dodge (A/D sidestep, S back, W dash, no direction = slip/duck/weave) | Q | RT |
| Get up (mash while down) | Space | A |
| Move toward or away / circle | A·D / W·S | Left stick |
| Taunts | 1-8 | – |
| Menu | M | Select |

Touch devices get on-screen buttons automatically.

**Parry:** a parry stuns the attacker for 1.15 s, and your next hit within 1 s does 1.5x damage.
Spamming guard closes the parry window, so you have to time it.

## Camera & presentation
- **Side-view fight camera** like a classic 2.5D fighting game. It stays perpendicular to the
  two fighters, keeps you on the left, zooms with your distance and glides around the circle as
  you move. It shakes with trauma on hits, punches the FOV on heavy hits and parries, uses
  hit-stop freeze frames, and tilts while you're on the floor.
- The **cinematic menu camera** cycles through slow shots of the garage, with blur and depth of field.
- **Lighting:** Future lighting with no sun. Fluorescent tubes (some flicker, some are dead),
  a swaying caged work lamp over the circle, four tripod floodlights, sodium lamps on the ramp,
  burning oil drums, a green EXIT glow, dusty Atmosphere, Bloom, ColorCorrection grading and DOF.
  Combat grading adds hit flashes, desaturation at low HP and grayscale while you're down.

## Fighting styles & animations
6 selectable styles plus Spartan. The combo strings follow real systems: boxing's 1-6 punch
numbers (1-2, 1-2-3, 1-2-5, 1-1-2, 1-4, body shots), Muay Thai's 1-2-kick, elbows, knees and
clinch, and Dutch kickboxing's 1-2-3-low-kick. Brawler, Karate and MMA are also included.
Every move and combo is listed in the **MOVES** menu.

**204 animations** (161 hand-keyed plus 43 mirrored left/right variants) live in
`src/shared/AnimationLibrary.luau`. They cover stances, locomotion, punches, kicks, knees, elbows,
headbutts, baton and shield attacks, blocks, parries, slips, weaves, hit reactions, knockdowns,
get-ups, taunts, intros and victory/defeat poses. Since this update there are also heavy and
"rocked" reactions, doubling over, knee buckles, injury stances (limping, clutching ribs, a dead
arm, dazed), serious-injury collapses, four deaths, the adrenaline shot, cage taunts and idle fidgets.

**Loose, not stiff:** every joint follows its pose through an under-damped spring. Limbs lag,
overshoot and settle, the head trails the torso, and the torso counter-rotates against the
hips. On top of that come breathing, weight shifting, noise micro-motion and random fidgets.
Tune the feel in `SPRING` at the top of `RigAnimator.luau`: lower damping means a looser,
wobblier fighter. They are **procedural**: keyframed R6 poses that
the client animator writes straight into each `Motor6D.Transform`. Nothing needs uploading,
they work the moment the place opens, and the server reads the same data for exact hit timing.
Southpaw (Settings) mirrors every strike.

## Blood & wounds
- **Blood:** simulated droplets arc off each hit, land on the concrete and leave splats stretched
  along their direction. Wounds keep dripping. Blood can be turned off in Settings.
- **Wounds stay on the fighter for the whole match:** layered **bruises** that darken with
  repeat hits, **cuts** with dark cores and blood trickling down (elbows, headbutts, batons),
  and baton **welts**. Head damage builds up progressively into black eyes, a split lip,
  a bloody nose and swelling.
- **Dents in the body:** heavy blunt blows leave hollow impact craters on the torso and limbs.
  Blocking bruises your forearms, and landing punches bloodies your own fists.
- Head blood runs down onto the shirt. Bleeding wounds drip constantly, and a **blood pool**
  spreads under anyone lying on the floor. Big hits throw streams that paint long streaks.
- **Dents** appear on the vest and as real 3D craters on the riot helmet. The helmet has a
  shell, crown ridge, brow rim, ear guards, a curved 3-panel visor with hinge bolts, a neck
  guard, a chin strap and vents, and it flies off in one piece when it breaks.

---

## Using models from plugins or the Toolbox
I couldn't run Studio plugins from here, so the garage and everything in it is **built from
parts by script**, which means it works out of the box. To use your own models (from the
Toolbox, or built with plugins like Building Tools, Archimedes or Model Reflect), put them in
**ServerStorage > MapOverrides** and they're used automatically:

| Put in `ServerStorage/MapOverrides/` | Effect |
|---|---|
| `Cars/` (any number of car Models) | Replaces the generated cars (picked at random) |
| `Props/` (Models with a `PlaceAt` Vector3 attribute) | Spawned at that position |
| `Garage` (a Model) | Replaces the whole generated garage. The chalk circle and fight lights are still added. |

## Sounds
Sound needs audio asset IDs. Set your own in `Config.SOUNDS` (punches, blocks, armour breaks,
body falls, crowd, ambient hum). A few built-in engine sounds are wired in already.

## Tuning
All gameplay numbers are in `src/shared/Config.luau`: ring radius, the 7-second KO count,
parry window, stamina, armour durability, REP rewards and more. Moves and styles are in
`src/shared/Moves.luau`, and ranks are in `src/shared/Ranks.luau`.

## Project layout
```
src/shared/   Config, AnimationLibrary (169 anims), Moves (moves + styles + combo resolver), Ranks, Remotes
src/server/   Main, MapBuilder, LightingSetup, CharacterService (R6), CombatService (authoritative hits,
              block/parry/stun/knockdown), MatchService (queue, private lobbies, rounds, ring-out, REP),
              Armor (Spartan kit), Wounds, BotAI, DataService (DataStore + leaderboard)
src/client/   Main, RigAnimator (procedural R6 animator), InputController (combos + prediction),
              CameraController (side view / menu), FX (blood, sparks, grading, ambience),
              Menu, HUD, UIKit, ClientState
```

## Known limits
- There is **one chalk circle per server**, so matches queue up while others watch. Playing
  across servers would need TeleportService reserved servers.
- R6 has no elbows or knees, so strikes are stylised straight-limb animations, like classic
  R6 combat games.
- It hasn't been play-tested in Studio yet. It builds with Rojo and passes a syntax check, but
  expect some pose angles and balance values to need tuning after a first playtest.
