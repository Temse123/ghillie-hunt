# Ghillie Hunt 1.0: the sniper overhaul

The player's brief: overhaul the sniper sounds; crisp, smooth character animation; about three
times as many roaming animals; and above all make it FUN, a game about sneaking around and being a
sniper, hyper realistic and military, with game and maps changed to fit exactly that.

## Rules that never bend
- PvP between friends. No bots, ever. A decoy or target is an object, never something that acts.
- Animals can never be hurt or scored. They give players away; that is their job.
- Battle Royale is only there to keep players moving. No loot.
- All 21 suits, 3 rifles, 4 maps in 2 seasons, 6 modes, warm-up, bullet camera and settings stay.
- Cover, tracks and signs look the same on every quality preset. Nothing may show a hidden player
  that the shared world would not show.
- No gore. Frame rate on Medium at 1440p stays within 10 % of 0.9.9.
- Host authoritative. Clients send intent, the host decides. Validate everything a client sends.

## The loop
Stalk, read the signs, find a hide, range, dial, hold, fire once, move before they find you.

## Work and files. Only touch your own files; ask the lead for anything else.
| Branch | Where | Owns |
|---|---|---|
| cloud/sound | cloud | scripts/audio/*, assets/audio/*, tools/*audio*, tools/sound_design.py, tools/recordings/* |
| cloud/wildlife | cloud | scripts/world/fauna.gd, critter.gd, songbirds.gd, wildlife.gd, assets/animals |
| cloud/marksman | cloud | scripts/combat/flight.gd, NEW combat/wind.gd, NEW ui/scope.gd, NEW ui/glass.gd, movement/hunter.gd, networking/session.gd shot and input path, view.gd ONLY sway, zero and glass zoom |
| cloud/stalk | cloud | scripts/game_modes/*, resources/rules.gd, NEW world/signs.gd, NEW ui/field_notes.gd, menus.gd rule rows, session.gd event and rpc additions at the end of the file |
| pc/motion | PC | movement/avatar.gd, tailor.gd, combat/hands.gd, combat/rifle.gd animation, view.gd first-person motion |
| pc/maps | PC | world/valley.gd, plan.gd, hamlet.gd, forge.gd, foliage.gd, botany.gd, border.gd, targets.gd, NEW world/hides.gd |
| pc/look | PC | shaders, sky_clock.gd, combat/smith.gd, ui/look.gd, hud.gd layout, military kit detail |
| lead | both | game.gd wiring, version, README, merge, network number |

## Shared names, fixed now so everyone can build at once
Hunter: `glass:bool` (binoculars up), `brace:float` 0..1 (rifle rested), `zero:int` metres (50..300,
local only), `heart:float` 0..1 (exertion). Input bits: `GLASS=128`, `THROW=256`; valid range 0..511.
`packet()` appends glass, brace, heart at the END, after posture.
Rules, appended to DEFAULT: `wind` 0 off, 1 light, 2 full (default 1); `signs` true; `restless` seconds
after a shot before crows gather (default 30, 0 off); `glint` true. Mode 6 "Stalk" is appended to MODES.
Default changes, still host options: mode 6, hopping false, stamina 9.0, radar limited to your own team.
Wind: `Wind.at(rules:Dictionary, clock:float)->Vector3` m/s, deterministic, same on every peer.
"shot" event gains one trailing argument: the wind vector used for that round.
New broadcast kinds: "stone" [pid, from, velocity], "stone_land" [pos], "crows" [pid, pos, on],
"medal" [pid, key, metres], "mark" [pid, pos] (own team only), "contract" [target pid] (owner only).
New sound keys through `sound.emit(key,pos,...)` or `sound.ui(key)`: stone_throw, stone_land, casing,
crows, dial, glass_up, glass_down, range, medal, mark, contract. Missing keys must fail silently.

## What makes it fun
1. **Stalk**, the new default mode. Every hunter has one contract: another player. You get a rough
   sector for them every 25 s, never a position. Your contract is worth 3, anyone else 1. You know
   someone holds yours, not who. With two players it is a duel, with teams off.
2. **Shoot and move.** Waiting is fine. Firing and staying within 15 m for `restless` seconds brings
   crows circling overhead, with a warning first. Moving on sends them away.
3. **Signs.** Trampled grass and crawl trails that fade in 40 s, a flattened hide where someone lay for
   10 s or more, a spent case at each firing spot, startled animals and birds, prints in snow.
4. **Marksmanship.** Wind drift, holdover, a dial for zero, mil marks, binoculars with a rangefinder,
   breath, heart rate and a rested rifle that steadies on logs, sandbags and walls.
5. **Counter-sniping.** Scope glint when you aim toward the sun, dust or snow kicked up by a prone shot,
   crack before thump so distance can be judged by ear.
6. **Tricks.** Throw a stone to make noise elsewhere.
7. **Stories.** Distance and short medals (Cold Bore, Long Shot, Counter-Sniper, Ghost, Close Stalk), and an
   after-match card with the longest shot and the closest stalk.
Your own exposure (light, stance, movement, cover) is shown only to you and changes nothing for others.
