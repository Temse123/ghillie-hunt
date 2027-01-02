# Ghillie Hunt 1.5.6

Windows x64 • Godot 4.8 • Forward+ / Vulkan • Jolt • ENet • 2–16 people

## Downloads

| Version | What it is |
|---|---|
| [**1.5.6**](https://github.com/Temse123/ghillie-hunt/raw/main/download/Ghillie-Hunt-1.5.6.zip) | The newest version, as one zip. Unzip it and open **Ghillie Hunt.exe**. It also plays with 1.4 to 1.5.5. |
| [0.9.9](https://github.com/Temse123/ghillie-hunt/raw/main/download/Ghillie-Hunt-0.9.9.exe) | The last version with Map#1 to Map#3. |

Older test builds are in [download](download).

## Grass stays up   ·   1.5.6

- **Grass no longer gets crushed.** Walking, crawling, sliding and lying in grass leave it standing, so nobody leaves a trail through it. It still moves in the wind.
- Footprints in snow, hollows where somebody lay in snow and spent cases are unchanged.
- **Plays with 1.4 to 1.5.5,** but everyone who wants the grass to stay up needs 1.5.6.

## Fewer freezes   ·   1.5.5

- **Quicker start.** The title picture shows first and the game loads behind it. On the test PC it took 1.4 to 1.7 seconds to the first picture instead of 3.1 to 3.7, and the longest stop after it is 0.2 seconds or less.
- **No freeze when a match opens.** Suits, rifles, shots and effects are made ready behind the loading screen. On the test PC no frame took longer than 28 ms from entering the field through aiming, shooting and a fall.
- **New suits and rifles** are made in the background, also when somebody joins or changes loadout.
- **The map picture** no longer holds up the end of loading.
- The picture, grass and lighting are unchanged, and so is the average frame rate. Edge smoothing costs the most: MSAA 2× or FXAA instead of MSAA 4× saves 2 to 3 ms a frame at 1440p.

## One package   ·   1.5.4

The same game as 1.5.3, packed in one zip with the dedicated server launcher, the notes and the licenses.

## Cleaner close shots   ·   1.5.3

- **Your own rifle and shots close to you** are about 30% quieter, no longer crackle and have only a trace of echo.
- **Shots from about 55 m and further** sound as they did.

## A softer crack   ·   1.5.2

- **The crack of every sniper shot is 40% weaker.** The echo and the bass stay as they were.

## A real crack   ·   1.5.1

- **Sniper shots rebuilt again.** A hard, bright crack, a short breath, then the echo comes back almost as loud and rolls away. The Merlin is the shortest and sharpest, the Cairn the longest and deepest.
- **Bolt, magazine and brass** lost their made-up rings and thuds. The bolt is now all recorded steel.
- **Rounds passing close** crack like the real recordings too.
- **Roof rain** plays only while there is a roof over your head, and changes the moment you step in or out.

## Real gunfire and real rain   ·   1.5

- **New sniper sounds.** Every shot is now built from recordings of real bolt-action rifles: a hard crack, a deep push and a long roll across the land. The Alder is full and round, the Merlin short and sharp, and the Cairn the deepest and longest.
- **Shots from afar** roll across the valley and get duller with distance. You can still tell where they come from.
- **Echoes** in woods, open ground, between buildings and in snow come from real recordings too.
- **Suppressor and heavy brake** have sounds of their own.
- **New rain,** recorded in real rain. It sounds different in the open, under trees and under a roof, and changes as you walk. It is as loud as before, so it hides footsteps no better and no worse.
- **Plays with 1.4.** Only the sounds changed.

## Real rifles, attachments and loadouts   ·   1.4

- **New rifles.** The Alder is modelled on the M24A2, the Merlin on the Barrett MRAD and the Cairn on the AWM, with their own stocks, actions, bolts, magazines, rails and muzzles. Steel, aluminium, polymer and rubber each look different and carry dust and wear. With nothing fitted they shoot as they did in 1.3.
- **Full ghillie wraps.** Burlap and foliage now cover each rifle from the butt to the muzzle and around the scope. Only the glass, scope dials, bolt, trigger, magazine and open muzzle brakes stay clear. **No wrap** shows the bare rifle.
- **Attachments** in five places, two choices each: suppressor or heavy brake, short or long barrel, 2–8× or 6–20× scope, bipod or hand stop, extended or quick-pull magazine. They change bullet speed, drop and drift, kick, sway, time to aim, reload, rounds and how far a shot carries. Each rifle keeps its own set.
- **Loadouts** in the main menu is where you choose your suit, wrap, rifle and attachments. Every pick is saved at once, and you start the match with it.
- **Stones** fly about 3 m further (23 m instead of 20 on level ground) and are a little louder, both the throw and the landing.
- **No heartbeat while running.** You only hear your heart when the breath you hold in the scope runs out.
- **Stamina lasts 30% longer:** 11.7 seconds of sprinting instead of 9. The host can still change it.
- **Everyone needs 1.4.** Older versions cannot join a 1.4 room, or the other way round. The game says so.

## Keep the hunt moving   ·   1.3

- **No camping in Stalk.** After a minute within 20 m of one place, your hunter gets reports about you every 12 seconds instead of 25. You are told. In the last two minutes everyone gets them every 10 seconds.
- **Overtime.** A tie gets one more minute, and the next to take the lead wins. Infection and Battle Royale end as before.
- **What showed you.** After a tag you see what showed you most, such as moving, standing tall or having just fired.
- **How to play** in the main menu and the match menu explains the hunt, the tools and the keys on one page.
- **Wins** are counted in the lobby until the host closes the room.
- **Your match rules are remembered.** **Default rules** on the host page resets them.
- **Fairer tall grass.** It hides a crouched hunter about as well as it did in 1.0.2, on every quality preset.
- **Clearer view.** The rifle sits lower at the hip, short grass on paths looks like real tufts, and the shades behind the compass and the contract are soft.
- **Fixed:** picking a room from the local server list could fill in an old room code.
- **Everyone needs 1.3.** Older versions cannot join a 1.3 room, or the other way round. The game says so.

## Online play made easy   ·   1.2

- **Room codes.** The lobby shows a code such as **K7MP-2XQD**. Friends choose **Join match** and type it. Most routers need no setup. Joining by address still works.
- **Dropped players get back in.** If your connection breaks, the game reconnects by itself for up to a minute. You keep your score, falls and team, and a duel waits for you.
- **Fair hits with lag.** The host checks a shot against what the shooter saw. On a test line with 180 ms delay and lost packets, 11 of 11 shots at a sprinting hunter counted. In 1.1 it was 6 of 11.
- **Smoother hunters.** Others move evenly on uneven connections instead of jumping ahead and back.
- **Less upload for the host.** About 4 Mbit/s with 16 guests instead of 10, although updates now go out 30 times a second instead of 20.
- **See the connection.** The scoreboard and the lobby show everyone's delay. A warning appears while your connection is slow or interrupted, and the game says when the host closes the room.
- **Everyone needs 1.2.** Older versions cannot join a 1.2 room, or the other way round. The game says so.

## Tidied up   ·   1.1

- Plays the same as 1.0.3. The leftover code of Map#1 to Map#3 is gone.
- **Everyone needs 1.1.** Older versions cannot join a 1.1 room, or the other way round.

## Clear light, living grass and real movement   ·   1.0.3 test build

- **Less white from the sun.** The sun and the sky around it keep their colour at every time of day, and clear weather has less haze, so towers, houses and hills are easier to make out.
- **Body animations.** Feet plant on the ground and follow slopes, steps match the real speed, and hunters lean as they start, stop and turn. They go prone over a knee and a hand, crawl with opposite arm and leg, and fall heavily. You can see others work the bolt, reload, raise binoculars and throw.
- **Grass and trees.** Mixed grasses of different heights and colours, varied trees, and gusts that follow the same wind that moves your bullet.
- **Light and effects.** New sky, ground and rifle materials, lamps in some houses at night, and dust, snow and splashes where rounds land.
- **Known:** the yellow field still has flat petals up close. Tall grass hides a crouched hunter better than before.
- **Everyone needs 1.0.3.** Older versions cannot join a 1.0.3 room, or the other way round.

## A real main menu, one map and a rifle with weight   ·   1.0.2 test build

- **Main menu.** The game opens on a still picture from the field. Look closely. No map loads until you host or join.
- **One map.** Map#4 is the only map now, in summer and snow. Map#1 to Map#3 are still in 0.9.9 and 1.0.1.
- **The rifle in your hands.** It lags and settles when you turn or stop, and each rifle does so differently. Your hand works the bolt, and an empty rifle reloads differently from one with rounds left.
- **Camera.** It dips when you land, leans in turns and moves with your steps. **Camera motion** in the settings turns that down or off. Rounds still go exactly where the scope points.
- **Everyone needs 1.0.2.** Older versions cannot join a 1.0.2 room, or the other way round.

## Weight and danger   ·   1.0.1 test build

- **Bullet tracers are off** unless the host turns them on.
- **Slower movement.** Sprinting is 5.5 m/s instead of 7, and only forward. Walking is 3.5, crouching 1.9 and crawling 0.95. A slide only uses up the speed you had.
- **Real weight.** Hunters push off, brake and turn with force and grip. Mud, snow and water are slippery and slow. Climbing costs speed, and a hard landing takes some of it away.
- **Stalk: 10 seconds until you are back.** You see about how far away the shot came from, and nothing about where. Other modes keep 3 seconds. The host can change both.
- **Smoother rivals.** Other hunters move evenly between network updates at any frame rate, and a guest's landing no longer needs correcting.
- **Everyone needs 1.0.1.** Older versions cannot join a 1.0.1 room, or the other way round. The game says so.

## The sniper update   ·   1.0

- **Stalk**, the new main mode. You hold a contract on one other hunter, and someone holds one on you. Every 25 seconds you get a rough direction and distance, never a position. Your contract is worth 3 points, anyone else 1. The first to 15 wins. With two players it is a duel. All six earlier modes are still there under **Match rules**.
- **Shoot and move.** Stay within 15 m of the spot you fired from for 30 seconds and crows gather over you. You are warned first. Waiting without firing never brings them.
- **Signs.** Grass leans where someone passed and rises again within about 40 seconds. A flattened patch shows where someone lay, and a spent case where they fired.
- **Wind and zero.** Rounds drift a little in the wind. **E** and **Q** set the scope zero from 50 to 300 m. The scope has mil marks.
- **Binoculars** on **B**. Fire measures the distance. **X** marks a spot for your team.
- **Steady aim.** Lie down, rest the rifle on something solid, and hold your breath. Sprinting makes your aim shake for a while.
- **Glint.** A scope at high zoom can flash when you aim toward the sun.
- **Throw a stone** with **T** to make a noise somewhere else.
- **New rifle sounds.** Each rifle has its own shots, echoes for woods, open ground, buildings and snow, and a crack before the thump when a round passes close.
- **About three times as many animals**, with boar, badgers, squirrels, ducks and owls. They notice careless hunters and give them away. They still cannot be hurt.
- **New defaults:** jumping in a chain is off, sprinting uses stamina, and the map shows your own team only. The host can change all of these.
- **Everyone needs 1.0.** Older versions cannot join a 1.0 room, or the other way round. The game says so.

## Every map in snow   ·   0.9.9

- **Season.** The host picks **Summer** or **Snow** next to the map. A snow map is shown as **Map#1 Snow** and so on in the lobby, the server list and the match.
- **Same map, new look.** Ground, paths, spawns, buildings, trees, grass and cover are exactly where they are in summer. Snow lies on the ground, branches, roofs, rocks, logs, cliffs and the border. The ground stays bare under the thickest trees, grass is dry and frosted, leaves are brown, and ice grows from the banks of ponds and rivers. Icicles hang beside the waterfalls.
- **Weather.** Light snow falls in clear weather and heavy snow takes the place of rain. Every quality preset shows the same number of flakes.
- **Sound.** Snow crunches when you walk, crawl or land. It carries exactly as far as footsteps do in summer.
- **Footprints.** Hunters leave shallow prints in open snow, which fade within a minute. Everyone sees them. There are none in water, indoors or under thick trees.
- White suits blend into open snow, grey ones into frosted grass, and darker ones work best in the woods. Rabbits, foxes and deer have paler winter coats.
- The **Maps** tab shows every map in both seasons.
- Map#4 loads about a third faster.
- **Everyone needs 0.9.9.** Older versions cannot join a 0.9.9 room, or the other way round. The game says so.

## Map#4, a clear border and the Maps tab   ·   0.9.8

- **Map#4** is open farmland with long views. A village with a two-storey hall lies in the west, houses in the east and barns in the south, and you can walk into every building. Four 26 m towers have ramps up to a sniping deck. Tall grass, a yellow flower field, lone trees, boulders and dense woods along the north and east give cover on the way.
- **A border on every map.** A low mossy wall with posts, ropes and orange markers now shows exactly where the field ends. Across water the rope lies on floats. You cannot get onto or behind it, and shots pass over it. The minimap and the large map draw it as an orange line. The Battle Royale circle is blue.
- **Maps tab.** The main menu has a **Maps** tab with a picture, a layout and a description of every map, and a button to host on it.
- The maps are now called **Map#1, Map#2, Map#3** and **Map#4** everywhere. The first three keep their layout.
- Fixed small black dots that could flash up where a bird was in view.
- **Everyone needs 0.9.8.** Older versions cannot join a 0.9.8 room, or the other way round. The game says so.

## Warm-up before the match   ·   0.9.7

- **Practice while people join.** Creating or joining a room now puts you straight onto the map. Everyone can shoot everyone, you are back within two seconds, and nothing counts.
- **Steel targets** hang at marked distances from 25 m up. They ring, swing and show the range when you hit them. Orange marks on the compass and the map lead to them.
- **Only the host starts the match**, with **Start match** in the lobby panel. Everyone sees a five second countdown, and only the host can cancel it. Press **Y** to show that you are ready. That is a sign for the host and does not start anything.
- **L** opens and closes the lobby panel: players, who is ready, the address to share, loadout and teams. The host can change mode, map and rules there with **Match rules**.
- The match starts with new places, full health and ammunition and no score. Anyone still loading joins as soon as the map is open. In Battle Royale that works for the first 30 seconds.
- After a match everyone returns to warm-up. Set **Warm-up** to **Off** when hosting for the menu lobby of earlier versions.

## Bullet camera and heavier falls   ·   0.9.6

- **Bullet camera.** When you tag another hunter, the view rides just behind your bullet in slow motion and shows the fall. It lasts about three seconds, less for close shots.
- Only you see it, and the match keeps running, so you can still be tagged meanwhile. Any key, button or a real turn of the mouse skips it at once. The last tag of a match plays for everyone.
- Turn it off under **Settings, Camera & HUD, Bullet camera**.
- **Falls.** A tagged hunter now goes limp and drops where they stood instead of flying away. Someone who was running stumbles on a little.
- 0.9.6 plays together with 0.9.5 and 0.9.4. Older copies keep the old falls and have no bullet camera.

## Easier online hosting   ·   0.9.5

- Hosting now tries more ways to open the port: every network adapter in turn, newer and older UPnP routers, then PCP and NAT-PMP.
- If none of them work, the lobby says why and shows what to forward by hand. **Copy online address** appears when the router shows its public address.
- 0.9.5 and 0.9.4 can play together.

## Matching rifles, six new suits and sharper text   ·   0.9.4

- **Your rifle changes with your suit.** Pick a suit in **Loadout** or with **G** in a match, and the rifle takes the same colours straight away, for you and for everyone else. The stock, barrel, scope, bolt and magazine are now painted to match under the wrap, on every suit.
- You can still choose another **Rifle wrap** afterwards. It stays until your next suit change. A wrap saved in an earlier version goes back to **Match suit** once.
- **White, Black** and **Gunmetal** come as **Leaf** and as **Strand** suits. Each is one colour from hood to boots, gloves and rifle included. **Loadout** and the **G** wheel list the leaf suits first, then the strand suits.
- Text in the menus, loading screens and match display lines up with the pixels of your screen, so letters have cleaner edges at 1440p and other sizes. The tip on the loading screen is larger and brighter.
- Everyone in a match needs 0.9.4 or newer. An older host turns away players who wear a new suit.

## Loading crash and lying in water   ·   0.9.3

- Fixed a rare crash while a map loads. It could happen on any PC and in earlier versions too.
- When you lie down in the river or a pond, you now look out through a clear, rippling surface. In 0.9.2 the ponds showed upside-down ground from below, and in earlier versions the water vanished.
- The performance overlay no longer covers your call sign in the menus.
- 0.9.3 uses the same plants, maps and rules as 0.9.2.

## Speed, water and rain   ·   0.9.2

Everyone in a match should use 0.9.2 or later. A few plants next to the waterfalls differ from 0.9.1, so mixed versions would not see quite the same cover there.

- **Faster.** Trees, grass and shadows cost the graphics card less at every distance and on every preset. In the same test match at 2560 × 1440, a Radeon RX 7900 GRE went from about 103 to 148 frames per second on Medium, the default, and from about 69 to 92 on High. Other PCs will differ.
- **Water.** The river flows downstream with moving ripples. You can see the bed in the shallows and it darkens with depth. Water reflects the sky and the banks, and foam gathers along the edges and under the falls. The waterfalls break into streaks and spray, with mist at the foot. Water level, map and collision are unchanged.
- **Rain.** Wet leaves, ferns and grass turn darker and slightly glossy. They no longer turn white, which made hunters easier to pick out in rain. Suits follow the same change on every preset.
- **Settings, Reflections.** The lowest choice is now called **Basic**, because the river and ponds always reflect a little.
- Suits, rifles, controls, sounds, match rules and the network protocol are unchanged.

## Strand ghillies   ·   0.9.1

Five new suits hang in long, tangled yarn instead of leaves: **Tan, Olive, Timber, Straw** and **Ash Strand**. They follow the ten leaf suits in **Loadout**, which are unchanged. Each has a matching rifle wrap for the Alder, Merlin and Cairn. Leave **Rifle wrap** on **Match suit**, or mix any wrap with any suit. The quick wheel shows all fifteen; keys 1 to 0 still pick the first ten.

Everyone in a match needs 0.9.1. A 0.9.0 host turns away players who wear a strand suit.

## New interface and sound   ·   0.9.0

Extract the Windows ZIP to its own folder and open **Ghillie Hunt.exe**. Look for **Version 0.9.9** at the bottom right of the main menu.

- **Menus.** Play, Loadout and Settings share one bar. Settings explains the option under the pointer and what it costs. Values change with arrows or a slider instead of drop-down lists. Moving to another tab keeps what you chose; Cancel discards it.
- **In a match.** The map moved to the top left with the clock and score under it. A compass runs across the top with objectives and teammates on it. Tags appear in a feed at the lower left. Rounds, rifle and zoom are at the lower right. The compass and map never show rivals.
- **Noise meter.** Five bars beside your stance show how far your own movement carries, on open ground: about 36 m sprinting, 22 m walking, 11 m crouching, 4 m crawling, nothing when still.
- **Footsteps.** You now hear every other hunter move from where they are. Leaves, paths and water sound different, tall grass brushes, and landings, slides, crouching and lying down can be heard. Hills and trunks in the way muffle them. Your own steps are quieter so they do not cover a rival's.
- **Shots.** Fuller reports with longer echoes. A distant shot arrives late, as it would outdoors, and a round that passes within about 5 m snaps past your ear.
- **Hits.** A tag has its own marker and sound. Only the shooter sees the range.
- **Wind, rain, water and night** were remade without rustles or snaps. If something sounds like a person, it is one. Owls call at night, crows and woodpeckers by day.
- **Settings, Audio** has a separate level for footsteps and movement.
- Controls, maps, rifles, movement speeds and match rules are unchanged.

## Patch 0.8.2

Extract the Windows ZIP to its own folder and open **Ghillie Hunt.exe**. Look for **v0.8.2** on the main menu. This standalone release includes the latest 0.8.1 updates and needs no previous installation.

- Wind still moves grass in clear weather and rain. Hunters no longer push grass aside when they walk, sprint, crouch or crawl.
- All ten camouflage patterns include overlapping leaves from hood to boots. The foliage follows the wrists, elbows, hips and knees as the hunter moves. Shorter leaves cover the glove backs and boot uppers, leaving the fingertips and soles exposed. The rifle wraps, bolt and reload animations and ten-minute day and night cycle carry over.
- Use 0.8.2 on each PC to see the same cover behavior. This package keeps the existing controls, maps and match rules.

## Uniform, hood and rifle handling   ·   0.8.1 update

- Black tactical gloves, black boots and an olive uniform sit underneath the existing camouflage. All ten hoods have a continuous layer of netting and foliage from the crown to the shoulders, with no goggles or eye openings.
- The support hand pulls and seats the magazine. The shooting hand follows the bolt as it lifts, pulls back, pushes forward and locks. Running out of rounds holds the bolt open until the next magazine is in. Rifle speeds and reload durations are unchanged.
- New sessions start at dawn. The sun sets after about five minutes and rises again after another five. The cycle repeats during play, including warm-up. The host can adjust **Full cycle (min)** or choose **0** to hold the start hour. The separate round timer still defaults to eight minutes. Choose a longer match to see several cycles.

## Full ghillie wraps   ·   0.8.1

In **Loadout → Rifle camouflage**, select **Match suit** to use your suit's foliage on the rifle. You can also choose any of the ten patterns independently.

- The Alder, Merlin and Cairn carry layered foliage from the buttstock along the barrel to the muzzle hardware, with separate wraps around the scope. The glass, bolt, trigger and magazine stay clear.
- The hardware has separate steel, anodized metal, rubber, polymer and walnut finishes. The hunter has a fully covered hood and reinforced leather gloves.
- Movement, weapon timing and multiplayer rules are unchanged.

## Movement, rifles and wildlife   ·   0.8.0

Matches are hunter against hunter only. The animals are there to give people away. They cannot be shot and never score.

- **Listen to the birds.** Small flocks sit round bushes all over the map. A hunter who comes too close puts them up with an alarm call you can hear from about 100 m. Sprinting gives you away at about 18 m, walking at 10 m, crouching at 6 m and crawling at under 4 m. A shot also puts nearby flocks up.
- **Deer, rabbits and pheasants** roam freely with no set paths. Deer bark and run, pheasants burst out loudly, and rabbits bolt. Everyone in the match sees and hears the same animals.
- **Crouching, lying down and getting up** now take a moment and are animated. Your eye height, silhouette and hit area move together. You have to get up from prone before you can jump.
- **Hands** pull, swap and seat the magazine, and work the bolt after each shot and reload.
- **New rifle models.** The Alder is a walnut sporter, the Merlin a modern folding-stock rifle and the Cairn a heavy precision rifle with a folded bipod. Damage, speed and timing are unchanged.

## Larger valleys   ·   0.7.0

All three maps are rebuilt. The default field is 256 m across, four times the old area, and the other two sizes grew to 368 m and 512 m. The ground is about a quarter gentler on average, with a high north ridge, scattered knolls and forested mountains beyond the edge.

- Three routes link the team bases: the open **ridge**, the mixed **meadow** and the close **woods**. Crossing trails join them. A fire lookout on the ridge, cabins, boulder tors, old stone walls, a pond and a stream help you find your way.
- Mossy cliffs with vines and waterfalls close the field. The pale bubble is gone. Battle Royale still draws its circle once it starts to shrink.
- You arrive within a short stalk of the nearest rival, usually hidden from everyone. King of the Hill has five positions. Matches default to 8 minutes, and the host can still change that.

## Visual overhaul   ·   0.6.0

New trees, needles, leaves, grass, ferns, forest floor, lighting, suit, rifle finish and deer fur. Controls and rules are unchanged.

The first launch adopts the new color grading unless you had changed those sliders. Use **Settings → Performance** to measure your PC. If it is slower than you like, lower the preset in **Settings → Quality**.

## Online setup   ·   0.5.3

**Host game** now asks your router to open the match port, using UPnP. The lobby shows the address to send to friends, or the reason it could not be set up. See [Across the internet](#across-the-internet).

## Suits and rifle sounds   ·   0.5.2

Open **Loadout** to rotate the new character and view a rifle separately. All ten suits include a fitted hood, jacket, gloves, trousers, boots and several layers of tied camouflage. **Match suit** follows the fabric choice. Choose a separate rifle wrap to mix the two. The grass, ground and low plants now show differences between the shaded woods and sunny clearings.

In **Settings → Audio → My rifle sounds**, choose **Classic**, **Sharp**, **Heavy**, **Dry** or **Muted**. Listen with **Shot**, **Bolt cycle** and **Magazine reload**, then select **Apply settings**. **Match rifle** defaults to Classic for the Alder, Sharp for the Merlin and Heavy for the Cairn. This choice changes what you hear from your own rifle. Everyone still hears other players by rifle model, at the usual ranges.

## Movement and rifle update   ·   0.5.1

Turning while strafing now keeps the character aligned with the view. The shoulder camera clears obstacles without turning toward trees or players. In first person the scope sits lower on the right until you aim. The reticle marks the initial firing direction. Nearby obstacles, bullet drop and travel time still matter.

All three rifle reports are 6 dB quieter at close and long range. The existing volume sliders and key bindings are preserved. Use this build on the host and guests to get the same strafe response.

## Woodland lighting and materials

**Map#1** opens in early morning light. The host can change **Field width** from 256 m to 368 m or 512 m and choose the time and weather.

Grass sways in the wind and stays in place when hunters pass through it. Leaves and clothing move in the wind, and rain darkens the ground and equipment. Animals have no hitboxes or scores. Matches are for people only.

**Medium** includes moving foliage, contact shading and volumetric light. **High** adds screen-space indirect lighting and reflections. **Ultra** adds distance-field global illumination and the highest shadow resolution. Existing settings are preserved. Select a preset in **Settings → Quality** and apply it to load the updated defaults. The **V** key switches first and third person with default bindings.

## First run

Unzip the Windows package to a writable folder. Double-click **Ghillie Hunt.exe**. The game data is embedded. You can run it without installing Godot, Node, a browser or a game launcher. A Windows PC with a Vulkan-capable GPU and current graphics drivers is required. This local build is unsigned.

The **Maps** tab in the main menu shows a picture, the layout and a short description of every map. **Host on this map** opens the host page with that map chosen. **View maps** on the host page and under **Match rules** opens the same pictures without losing your rules.

For a quick solo test, choose **Host match → Create lobby**, then **Practice**. There are no bots. The warm-up goes on until you start a match with at least one friend. Press **V** to switch between first person and the over-the-shoulder camera.

## Play a private match

1. Everyone should use the same build. The host chooses **Host game**, sets a call sign, mode, map, password if desired and match rules, then selects **Create lobby**. The scrollable right column has the additional movement, visibility, timing and equipment rules.
2. Use **Copy room code** and send the code to your friends. They type it into **Join match**, and the password separately if there is one. **Copy local network address** is for friends on the same network who want to join by address. Enabling **List game on LAN** also advertises the room in the local server browser.
3. Guests can choose a loadout, switch teams in team modes, and practise on the map. **Y** shows the host that they are ready. Only the host starts the match, whether or not everyone is ready. A late Battle Royale arrival spectates until the next game.
4. The match menu does not stop other players. Press Escape to return everyone to the warm-up as host or leave the match. After a result everyone returns to the warm-up in 12 seconds.

### Across the internet

Keep **Open to friends online** on when you host. The lobby then shows a room code. The code stays the same until you close the game.

The PCs connect directly to each other over UDP. By default the host listens on **UDP 29836**. To find each other they use three free public services, which see the players' internet addresses like any website does:

- **stun.l.google.com** and **stun.cloudflare.com** tell a PC how the internet sees it.
- **ntfy.sh** passes two or three short messages between host and guest. They are encrypted with a key made from the room code, and the game asks ntfy.sh not to store them. The match itself never goes through it.

With **Open to friends online** off, and when friends join by address, none of them are used. The game also asks your router to open the port with UPnP, PCP or NAT-PMP, which helps friends behind strict networks. The port is closed again when you leave.

If Windows asks about network access for Ghillie Hunt, allow it on the network you are using. Anyone with the code can try to join and can see the players' internet addresses, so share it only with people you trust, and set a password if it might spread.

**If a friend cannot get in:** some networks, such as mobile hotspots, offices and a few routers, do not allow direct connections. Try again once, then let someone else host. If that does not help either, forward the UDP port to the hosting PC by hand.

If the lobby reports a problem:

- **The service that matches room codes cannot be reached.** Check your internet connection, then choose **Try again**. Friends can still join by address if your router opens the port, or if you forward it by hand.
- **Your router is strict.** Turn on UPnP in the router settings if it has it, or forward the UDP port to the hosting PC by hand.
- **AT&T gateways** have no automatic setup. Open the router address shown in the lobby, then **Firewall → NAT/Gaming → Custom Services**. Add a UDP service for port 29836, then assign it to the hosting PC. The page asks for the access code on the router's label.
- **A VPN is carrying this PC's internet traffic.** Turn the VPN off while hosting.
- **Windows Firewall** remembers the game by its folder. Allow it again if you move the game or unpack a new version somewhere else.
- **No public internet address.** Your provider shares one address between homes, or there is a second router in front of yours. Port forwarding on your router alone cannot fix this. Let a friend host, ask the provider for a public address, or use a private virtual network.
- **Another device already uses this port.** Host again with a different UDP port.

The game never changes Windows firewall settings. The optional LAN browser uses UDP 29837 on the local network. There is no relay, public directory or account. Two networks that both refuse direct connections can only meet through a forwarded port or a private virtual network shared by friends.

ENet traffic here is unencrypted, and the password is only a room access check. The host owns the match, so leaving as host closes the room.

## Controls

| Action | Default |
|---|---|
| Move and look | WASD and mouse |
| Sprint, slide | Shift, then Ctrl while moving fast |
| Jump and bunny hop | Space. Hold for chained jumps when enabled |
| Crouch and prone | C and Z toggle each stance |
| Shoot and reload | Left mouse and R. The bolt cycles automatically |
| Scope and zoom | Right mouse and wheel for 4×, 8× or 12× |
| Hold breath | Alt while scoped |
| Change ghillie suit | Hold G and point, then release or click. Keys 1–0 select a wedge |
| Change rifle | 1, 2 or 3 outside the wheel |
| Change camera | V |
| Map and scoreboard | M and Tab |
| Next spectator view | F when eliminated in Battle Royale |
| Lobby panel and ready, in warm-up | L and Y |
| Match menu, performance overlay, fullscreen | Escape, F3, F11 |

In **Loadouts**, drag on the right to rotate the character or inspect the rifle. Equip a matching wrap or choose a different suit pattern. Server rules can limit changes to spawn or require seven seconds out of combat. A forced rifle rule overrides the saved choice during that match.

## Winning

- **Free for All** awards individual tags. Reach the limit or lead when the timer runs out.
- **King of the Hill** awards a point per second to the uncontested team meeting the required occupancy. Rotation zero keeps the hill still.
- **Team Deathmatch** counts enemy tags for each side. Friendly fire is disabled.
- **Capture the Flag** uses automatic pickup. Touch a dropped friendly flag to recover it. Bring the enemy flag to your base while your own flag is home.
- **Infection** converts eliminated survivors to the infected side. Convert everyone or survive to the end of the timer.
- **Battle Royale** gives one life. Stay in the contracting circle. Four consecutive seconds outside eliminate you. Play solo or in teams.

## Display and performance

Start at Medium. **Settings → Performance** includes a 16-second camera run on the home map. F3 shows frame time, CPU and GPU rendering times, draws, memory and ping. Reduce shadow quality, SSAO quality or 3D scale to lower the rendering cost. Display mode changes require confirmation within 15 seconds. The fullscreen mode follows the display's resolution and refresh rate. Hover over graphics labels for a description.

Settings and keybinds are stored in `%APPDATA%\Godot\app_userdata\Ghillie Hunt\field.cfg`. Use **Restore defaults** and **Apply settings** to reset them. If a display configuration prevents startup, close the game and rename that file to keep a backup.

## Dedicated server

Run **Start Dedicated Server.cmd** in the Windows package. The same executable runs with graphics and sound disabled. People practise in the warm-up as in any other room. A dedicated server has no host player to press Start, so the match starts when two or more people are connected and **everyone is ready**. If someone stops being ready during the countdown, it stops. Use Task Manager or close the server process to stop it. The launcher records the server log under the Windows temporary folder as `GhillieHunt-server.log`.

For a custom instance, run this in PowerShell from the game folder.

```powershell
& '.\Ghillie Hunt.exe' --headless -- --server --port=29836 --mode=1 --map=0 --season=0 --size=0 --max=12
```

Mode IDs 0–5 follow the order above. Season 0 is summer and 1 is snow. Size IDs 0–2 select the 256 m, 368 m and 512 m widths. Optional arguments are `--online` to request the router port, `--lan`, `--local` for loopback only, `--warmup=0` for the menu lobby without practice, and `--password=...`. A command-line password can appear in local process lists. The dedicated server uses defaults for the remaining rules.

## Project files

The source package opens through `GhillieHunt/project.godot`. See [development and testing](documentation/PROGRESS.md) and [asset information](documentation/ASSETS.md).
