# Ghillie Hunt development log

The previous Windows game was an Electron and Three.js build. Its movement sampled inputs at 30 Hz, drew the same pose for multiple frames and applied incoming snapshots over newer local positions. The new brief requires Godot and ENet. Briarfield stays separate and is not network compatible.

## Foundation

Godot 4.8 stable, Forward+, Vulkan, Jolt, fixed 60 Hz physics. The game uses native GDScript, procedural meshes, scanned materials and an animated glTF deer. Windows x64 release and debug templates are kept outside the project. No matchmaking account, web runtime or bots.

## Grass stays up 1.5.6

world/signs.gd no longer bends the tall grass or lays crushed stems, and signs.gdshader is gone. It keeps the spent cases and, on snow, the hollows. tests/grass_stands.gd walks, crawls and lies in the real grass and compares every clump. Nothing on the network changed, so R.NET_REV stays 107 and the signs rule keeps its name.

## Close shots 1.5.3

shot() builds the close reports and distant() the source for the far ones, so each can change alone. The crackle came from rounding off peaks up to twice full scale and from single spikes in the layered recordings. even() and ceiling() replace the rounding. CLOSE_DB and CLOSE_ECHO in sound.gd make close shots softer and dry, fading out between 20 and 55 m.

## The crack 1.5.1

field_audio.py no longer compresses the shots, which made them sound like a wooden block. shape() holds each octave of the recordings to a curve over time: CRACK, a wall of bright noise for 85 ms, and BLOOM, the echo that returns after 0.2 s. The curves follow a clip the player liked, which was only measured. None of its audio is in the project. The report holds the crack and the tail_ clips hold the bloom of each place. The bolt is cut from tools/recordings alone. tests/rainfall.gd walks the real map at 65,000 places and compares the roof rain with the ceilings overhead.

## Shots and rain from recordings 1.5

tools/field_audio.py builds the reports, distances, echoes, suppressed shots, brake and rain from CC0 recordings. The originals are on the branch sound-sources. tools/rifle_audio.py keeps the bolt, magazines, impacts and gear, which are unchanged. sound.gd plays three rain loops and crosses them over by the leaves and roofs around the listener. Together they always have one loudness (tests/rainfall.gd). tests/listen.gd writes the real mix to disk, and tests/reports.gd checks levels, direction, distance and muzzle devices. Nothing on the network changed, so R.NET_REV stays 107.

## Rifles, attachments and loadouts 1.4

resources/parts.gd lists what fits a rifle: five slots with two bits each in one number, the build. Kit.rifle(gun, build) returns the FieldRifle with every effect applied and keeps one of each; hunter.arm() is the one in hand. Build 0 is the 1.3 rifle, number for number. The build travels as the fourth entry of a kit, as a u16 in each snapshot (Wire.SIZE 49) and as the seventh entry of a shot. The host refuses a kit that Parts.valid does not accept. R.NET_REV is 107.

combat/smith.gd builds the rifles from side profiles (Forge.plate, outline, flow), modelled on the M24A2, Barrett MRAD and AWM. All of it is generated, no outside model is used. combat/rifle.gd slices the finished rifle into sections and lays a burlap sleeve over them, then ties foliage on top, so the wrap follows whatever is fitted. Wrap -2 in a kit, Kit.BARE on a hunter, is no wrap.

menus.gd saves each pick on the Loadouts page at once through game.choose. Preferences keep one build per rifle.

tests/loadout.gd checks the numbers, the wire, the wrap of all three rifles with six builds, the page and the start of a match. Run it without --fixed-fps: loading has a time limit in game time. tests/armory.gd and tests/loadout_views.gd take pictures. tests/optics.gd has reported the same 251 failures since before 1.4, because its limits for the rifle at the hip predate 1.3.

## Snow 0.9.9

rules.season is 0 for summer and 1 for snow. HuntRules.winter(), place() and weathers() read it. The season never touches geometry, colliders, spawns or cover: tests/winter.gd builds each map twice and compares them. valley.gd sets the global shader value "snow", and the outdoor shaders include snow.gdshaderinc. Suits and rifles share equipment.gdshader with buildings, so buildings, posts and bales use F.siding(), the same material with settle=1. A finish of F.SHELTERED keeps floors and furniture clear of snow.

SkyClock.winter gives colder light and snowfall. Heavy snow is weather 2, without the wetness of rain. world/tracks.gd lays the footprints from the same motion that sound.gd uses. tools/snow_audio.mjs makes the snow steps and gives each one the energy of the summer sound it replaces. carry() is unchanged. There is no visible breath, because it would give away a hidden hunter.

FieldPlan no longer calls Geometry2D from worker threads. They queued for it, and one path lookup took 18 µs instead of 0.8 µs.

R.NET_REV is 99. tests/party.gd --turn=1 changes to snow during warm-up. tests/atlas.gd --season=1 takes the snow pictures.

## Map#4, border and Maps tab 0.9.8

world/plan.gd holds Map#4 as data taken from a drawing: outline, woods, paths, buildings, towers, rises, bases and hills, in pixels of the drawing. FieldPlan.of(radius) scales it to the three sizes. Buildings and towers keep their real size. Everything that used to test length()<radius now asks land.beyond(x,z), the signed distance to the edge, and land.edge(angle,out) gives points on it. HuntRules.bases(), hills(), within() and reach() take the rules, because Map#4 has its own.

world/hamlet.gd builds the houses, hall, barns, towers and bales from boxes with matching colliders. It fills land.doors and land.climbs for tests/farmland.gd, which walks through every door, climbs every tower and presses against the whole border with the real movement code. world/border.gd draws the wall, posts and rope .52 m outside the line where movement stops, without colliders. Grass is shorter within 1.8 m of the edge on all presets. SkyClock.thin clears the fog on Map#4 so the towers can see across.

The Maps tab reads resources/atlas.gd. tests/atlas.gd takes its pictures and layouts, tests/maps.gd checks the tab. songbird.gdshader and pelt.gdshader took pow() of an unclamped colour. Antialiasing could push it below zero, and depth of field spread that one pixel into a black dot.

R.NET_REV is 98. tests/party.gd --switch=3 changes the map during warm-up.

## Warm-up 0.9.7

Warm-up is the field stage with HuntSession.warm set and a match whose phase is "practice". People load independently: begin_level goes to each person, and client_loaded carries a level number so an answer about a replaced map is ignored. begin_match keeps the loaded map, makes a new HuntMatch and sends enter_field, which also moves guests from practice into the match. The fresh signal clears bodies, bullets, the replay, targets and held input on each machine. place() keeps people away from every spot used in warm-up.

Only a host player starts a match. Ready is information, except on a dedicated server, where everyone being ready starts the countdown. start, begin_count and stop_count run on the host only and no remote call reaches them.

world/targets.gd finds the range from the plant list: reach() works out how far each direction stays clear of trunks, boughs and bushes, and further posts take the distances the first one has no room for. The host sends the list, so all machines agree. Plates are on the hunters' collision layer: bullets hit them and nobody bumps into them.

R.NET_REV travels where older builds send MAP_REV, so both sides refuse each other with a message. Godot numbers remote functions by name. New ones must sort after "reject", or an old build's hello would reach the wrong function.

tests/warmup.gd covers the rules in one process, tests/party.gd runs several full copies, tests/server.gd needs a running dedicated server, and tests/plates.gd checks the range on every map and size.

## Bullet camera and falls 0.9.6

combat/bullet_cam.gd replays a tag on the shooter's own screen from the shot, down and impact events that every copy already receives, so the protocol is unchanged. It has its own camera and never touches Engine.time_scale, the simulation or the audio clock; only the loose body is slowed, by scaling its gravity and damping in a few steps. DISTANCE is how far the camera rides behind the bullet, .75 m. Everybody except the tagged body is hidden while it plays, so it cannot give away other hunters. meadow.gdshader lowers the grass between the camera and the body through the lane uniforms, which are 0 at all other times. Match results wait for the last tag's replay.

avatar.gd fall() gives each part a realistic weight, about 80 kg in all, and only the speed the hunter already had. Knees are hinges and the legs give way first, so the body folds. strike() pushes the part that was hit by PUNCH, sideways or down but never up. settle() raises the damping once the body is down, so it does not creep along a slope.

tests/bullet.gd covers the camera (--part=check, look or speed). tests/duel.gd runs as two copies, one with -- --host. tests/falls.gd measures how far bodies travel in ten situations; a standing shot moved them 2.1 m before and about half a metre now.

## Online play 1.2

`scripts/networking/room.gd` joins by room code. Both sides ask two STUN servers for their outside address from the port the match will use, then swap addresses through an ntfy.sh topic. Topic and keys are HMACs of a stretched code, messages are AES-CBC with an HMAC, sent with `Cache: no`. The host then sends small STUN indications towards the guest from its ENet socket (`socket_send`), so both routers let the connection through. On the same home network the local address is tried first. It uses no relay.

`scripts/networking/wire.gd` packs other hunters into 47 bytes. A player's own state keeps full precision for prediction. The match state goes along when it changes and twice a second. Clients draw others slightly in the past from timestamped reports (`Hunter.chart`, `follow`), with a delay that adapts to jitter. Commands carry the time the player was seeing. The host remembers 0.4 s of positions and checks rounds against the matching moment, at most 0.3 s back, while the round flies faster until it has caught up (`Ballistics.past`).

A random token identifies a player who reconnects. The host keeps points, falls and team for the same match, and a match with one player left waits 35 s. Goodbyes are sent before a room closes, so only real breaks cause reconnecting.

New RPC names must sort after `reject`, or older versions are not turned away with a message.

Tests: `tests/rooms.gd` (codes, lobby, break and return, two copies), `tests/lag.gd` (hits and smoothness over a bad line) and `tests/helpers.py` (stand-in message board, STUN server and bad line). `tests/board.gd` tries the real services from one PC. Measured with `tests/capacity.gd`, 16 guests: 509 kB/s from the host at 30 updates a second, 1,231 kB/s in 1.1 at 20. With 70 to 100 ms each way and 5% loss, 11 of 11 shots at a sprinting hunter counted, and 6 of 11 in 1.1.

## Online hosting 0.9.5

networking/router.gd reads the default routes from Windows, then tries UPnP and PCP/NAT-PMP on the preferred adapter, then on the others, then UPnP once more with a longer wait. A failed search takes about 16 seconds on one adapter. HuntRouter.job.stop ends it early between steps. public_port can differ from the match port with PCP and NAT-PMP. status_page reads the public address from the open status page of AT&T gateways and finds nothing on other routers. HuntRouter.manual says whether forwarding by hand would help. The game cannot detect a port forwarded by hand.

tests/router.gd ran against pretend UPnP, PCP and NAT-PMP routers, a carrier-shared address and a router behind another one. Each opened port was closed again. On a real AT&T BGW620-700, which answers none of the three, it gives the hand-forwarding message. Automatic opening has not been tried on a physical router that supports it. The network protocol is unchanged from 0.9.4.

## Matching rifles, one-colour suits and crisp text 0.9.4

Every suit pick sets the wrap to -1 (match). HuntPrefs.KIT resets wraps saved before 0.9.4 once. Forge.dye recolours finished parts through Kit.coat: rifles always, clothing only from Kit.PLAIN on. Suits from Kit.STRANDS up to Kit.LEAVES are yarn and all others are leaves. Suit numbers travel between players, so add new suits at the end and place them with Kit.ORDER. Kit.cut names the older suit whose layout a one-colour set shares. Lens colours hold sizes, so dye skips them. The one-colour suits use a second equipment and scrim material with clean=1, which leaves out brown soil and warm leather. Set rain and wind through Forge.weather so both materials follow. The dyes lean slightly warm because blue sky light cools them.

The interface is laid out for 864 lines and scaled, which put letters between two screen pixels. crisp.gdshader moves labels, buttons and text boxes onto whole pixels, sideways as one piece so letter spacing stays even, and Look.pixel does it for drawn text. Give any new text control Look.crisp.

tests/suits.gd takes pictures in the field, in first person and in the menus. tests/swap.gd runs as two copies, one with -- --host, and checks that a suit change reaches the other player with its rifle.

## Loading crash and lying in water 0.9.3

The rare crash noted under 0.9.2 came from Godot 4.8. A script finishes preparing its untyped operations the first time they run, and several worker threads doing that at once can crash the engine. A small script outside the game reproduces it within seconds, and one earlier run on a single thread prevents it. Valley.share() therefore runs a spread of items before sharing out the rest, and rehearse() walks every branch of height(). Work handed to share() must be safe to run twice. Run tests/threads.gd after changing that code; with -- --cold it skips the protection and is expected to crash.

A prone eye is about 13 cm under the surface in mid-stream. underside.gdshader is the next pass of the water material and draws only back faces, so it costs nothing from above. Pools are flat discs, because the closed cylinder used in 0.9.2 showed its lower side from below. water.gd takes --map and --size.

## Speed, water and rain 0.9.2

Botany keeps three index buffers per plant: near, half and far. Half keeps every card, blade and twig and only spends fewer triangles. Foliage.shade builds a lighter mesh that draws only into the shadow map; valley.gd keeps those groups in shades. Splitting trees into 16 m groups was tried and dropped, because it doubled the draw calls and cost more CPU time than it saved on the GPU.

water.gdshader draws every pool and the river. It reads the depth and colour behind the surface for clarity and refraction, and marches the reflected ray across the screen. The ssr setting only changes the number of steps. The river pattern moves towards the pond, from the fall at its mouth. flood() builds a ribbon along stream_x. rim.gd builds each fall from two sheets with torrent.gdshader, plus mist and splash particles. fall_foot() leaves out plants where the falls land, without disturbing the random stream for the rest.

Rain used to raise SPECULAR on plants to about .35. Godot ties edge-on reflection to the square of that value, so leaves reflected roughly twelve times more sky and turned white. The wet values are now small. Keep scrim.gdshader and strands.gdshader in step with canopy.gdshader and meadow.gdshader, or suits stop matching wet cover.

Tests: profile.gd with -- --1440p for a five player match, water.gd for captures and water cost, rain.gd for how far hunters stand out dry and wet, walk.gd for plant detail jumps, flow.gd with --fixed-fps 60 for the direction of the water, restart.gd for repeated matches and map changes. One test run of 0.9.1 crashed once with no Windows crash record. 30 further match starts and five repeats of that test did not reproduce it.

## Strand suits 0.9.1

Kit.STRANDS is the first yarn suit. Ghillie.gd sends knot, spray and sprig to lock and hank for those suits, so the same attachment points on the garment and rifles carry yarn. Hank bends a cutout through five rows and lets sideways locks sag. strands.gdshader mixes a second dye per cord and rebuilds each cord's round from the atlas made by tools/strands.py. Each suit has its own material because the second dye is a uniform. A strand suit has about a fifth more triangles than a leaf suit up close. tests/gear.gd covers all 15 suits.

## Interface and sound 0.9.0

Look.gd holds the colours, fonts and boxes that menus.gd, hud.gd and radar.gd share. Stepper replaces drop-down lists and check boxes, Swatch draws a suit's real colours. HuntMenus.controls maps each setting to its control for tests. Settings rows describe themselves in the side panel.

HuntSound.hear works out every hunter's steps, landings, slides and stance changes from motion that is already replicated, so nothing was added to the network protocol. carry() is the single source for how far movement reaches: the noise meter and the audible distance both read it. Movement has its own bus and 36 voices. One ray per step decides whether it is muffled. shot() delays a report by distance over 343 m/s and plays a snap at the closest point of a near miss, unless the ground stops the round first. The ambience bus ducks under the weapon bus, movement does not.

tools/sound_design.py writes every sound outside assets/audio/wild. It layers the recorded rifle sources in tools/recordings with synthesised low end and echo. The reload parts are placed on the hand animation. tests/footsteps.gd covers which sound plays, where it comes from, its reach and shot timing. The levels have been checked by measurement, not by ear.

## Full suit foliage 0.8.2

Each suit has a second layer of broad leaves and short sprays fitted around the pack, vest, belt, knee pads, elbows, glove backs and boots. A low detail layer retains coverage at distance. The player mesh and first-person sleeves share the same foliage generator. The glove backs follow the existing animated hands. The original hitboxes, weapon animations and movement settings are unchanged.

Run tests/kit_gallery.gd with -- --probe --suits for standing, crouched and prone previews. Use tests/rifle_views.gd for first-person reload and scope views.

## Windows patch 0.8.2

Packaged the latest 0.8.1 updates as a standalone release. The main menu reads the version from project.godot. The meadow shader now responds to the wind alone. Run tests/grass_motion.gd with a graphics device to check grass movement in dry and rainy weather.

## Hood crown 0.8.1

The hood now has crossed strips and short tufts over the crown. The gear test checks all four quadrants on each suit. Run kit_gallery.gd with the --crown user argument for overhead views.

## Full face cover 0.8.1

All ten hoods use continuous netting with overlapping rows of foliage. Removed the goggles and visor opening. The rest of the suit and the rifle wraps are unchanged. The gear test checks the face coverage of each suit and kit_gallery renders the front and side profiles.

## Uniform, hood and handling update for 0.8.1

Black gloves and boots share meshes across all ten suit options. The uniform has a separate ripstop finish. The hood has a flared skirt, brow fringe and hanging face veil. The body and rifle use the original foliage patterns. Both viewpoints use the same bolt and magazine movement. The match and client use advance_clock for the ten-minute cycle. Run tests/handling.gd to verify clock timing and hand contact. The kit_gallery and rifle_views tests save preview frames in builds.

## Full ghillie wraps 0.8.1

Each rifle has a fitted wrap over the stock, action, handguard, barrel and scope using the suit's foliage generator and palette. Separate finishes distinguish hardware from clothing. Updated the hunter's hood, goggles, gloves and sleeve fringe. Run tests/gear.gd for all 30 combinations, tests/kit_gallery.gd for close-ups and tests/rifle_views.gd for first-person checks.

## Movement, rifles and wildlife 0.8.0

- `hunter.gd` moves a simulated `posture` value between the stances. Capsule height, eye height and walking speed follow it, it is part of the movement packet, and prediction replays it. Map revision is 4.
- `smith.gd` builds the three rifles from turned, milled and swept parts. `hands.gd` builds each glove with open and holding blend shapes. `rifle.gd` runs one timeline for the magazine, bolt, spent case and both hands. The body and first-person view share it.
- `fauna.gd` runs on the host at 60 Hz. It sends 231 bytes about 7 times a second on the default field. Guests interpolate and derive the calls from state changes. Animals notice hunters by distance, speed and posture, and never call without a hunter or a shot. They have no colliders.
- Bird, pheasant and deer calls are synthesised by `tools/wildlife_audio.py`.
- `tests/wildlife.gd` covers roaming, reactions and a second copy fed only by snapshots. `tests/network.gd` checks the same between two processes in all six modes.
- Not yet checked: frame rate on a real graphics card with the new animals, how loud the calls feel with real speakers, and online play between homes.

## Larger valleys 0.7.0

Field radii are 128, 184 and 256 m. `MAP_REV` is 3, so older builds are refused at the handshake.

Design reading and how it was used:

- [DICE on Battlefield 2042 maps](https://forums.ea.com/blog/battlefield-game-info-hub-en/battlefield-core-feedback---maps-next-steps/6701230): long walks, too little cover between objectives, unclear paths and unbroken sight lines hurt its large maps. Here cover, tors and stone walls line three clear routes, and raised ground blocks the longest views.
- [PC Gamer with the Hunt: Showdown 1896 director](https://pcgamer.com/games/this-is-the-most-polished-map-we-ve-ever-shipped-hunt-showdown-1896-director-goes-deep-on-hunt-s-first-new-map-in-3-years): the best vantage points are the most exposed, thinner woods open scoped shots, and dense woods let players move unseen. The ridge is thinned and the south is thicker.
- [Deathmatch map design](https://www.gamedeveloper.com/design/deathmatch-map-design-the-architecture-of-flow): strong points need several ways in, and landmarks guide players. Crossing trails reach every hill. The lookout, pond and falls sit in different directions.
- [Gears of War map theory](https://docs.unrealengine.com/udk/Three/GearsMultiplayerMapTheory.html): high ground needs a tradeoff, and flanks should take effort.
- [Halo 3 spawn weighting](https://halo.bungie.org/misc/fyrewulff_spawnsystem): spawns weigh nearby allies and enemies. `spawn_point` now aims for 65 to 95 m from the nearest rival and marks down places in terrain view.

Implementation:

- `valley.gd` holds the layout tables. `open_ground` is the natural surface, `height` adds level pads, water and the cliff step. `trail` in GDScript and `land.gdshader` must stay the same.
- `rim.gd` builds the cliff, its plants and five waterfalls. It is cosmetic. Players stop at the field radius.
- Beyond the cliff is a 12 m grid of mountains with simple crossed conifers.
- Height rows, grass, cliffs and mountains are calculated on worker threads. Collision uses one static body for each 32 m block, because a single body exceeded Jolt's compound shape limit at 512 m.
- `tests/layout.gd` checks walking distances for both teams, cliff height in every direction, spawn spacing and that the bases cannot see each other over the ground.

## Visual overhaul 0.6.0

- `tools/foliage.py` draws two 4096 x 2048 cutout atlases with normal maps. Broadleaf twigs place about a hundred scanned leaves each. Needle boughs, grass, seed heads and fern fronds are drawn blade by blade. Run it with Python, pillow and numpy.
- `botany.gd` builds folded cards with normals that lean away from the plant's center, a sky exposure value and a two-triangle distant version. Trees carry several hundred small sprays in place of the old large ones. Trunk collision, placement and random streams for the map are untouched.
- Main grass has 69,347 clumps, 62,206 of them at least 1 m tall with a 1.27 m mean top. The previous build had 62,173 and 1.27 m.
- Leaves and grass transmit sunlight. Vegetation, bark and soil no longer reflect open sky under the canopy. Moss follows damp, shaded and upward surfaces. The ground uses refined parallax, a second texture scale against repetition, scours, pools in worn mud, and more fallen leaves, needles and sticks.
- Sunlight is stronger and warmer against a lower ambient level. Fog is thinner near the camera and gathers in hollows.
- Suits have finer cord, frayed ends, projecting stems, faded dye and soil. Rifles have brushed metal and dust. Deer have nine fur shells and a grey-brown coat.
- Frame times on a physical GPU have not been measured for this version. The last figures below are for 0.5.0.

## Online setup 0.5.3

`scripts/networking/router.gd` asks the router for a UDP port mapping through the engine's UPNP class. Calls run on one worker thread at a time. The mapping uses a one-hour lease, renewed every 25 minutes, with a permanent mapping as the fallback for routers that refuse leases. It is removed when the host leaves or quits. Addresses in private, link-local and carrier-shared ranges are reported as unreachable. The lobby and match menu show the state, a retry button and separate online and local addresses. No outside service is contacted. The network protocol and map revision are unchanged from 0.5.2.

`tests/router.gd` checks the address ranges and failure path. On a network with UPnP, `-- --expect=open` opens, renews and closes real mappings on UDP 31950 and 31952. During development it ran against a simulated router that accepted, refused, reported a conflict, had no public address, or allowed only permanent mappings. It has not been tested with a physical router or a join from another network.

## Character, environment and sound update 0.5.2

The hood, body, sleeves and trousers are shaped from fitted sections. The shoulders and elbows bend to meet glove contacts on the rifle. Separate boots follow the ankles. The existing ten physics bodies carry the clothing, hands and boots when the player falls. Camera framing, collision sizes, movement, weapon timing, hit detection and map generation keep their existing gameplay values.

The ten palettes use different mixtures of bent textured strips and leaf clusters. The rifles use cord bindings, net sleeves and shorter ties near the optic and action. All thirty combinations support matching or independent wraps. Cloth motion is a wind and movement effect, without individual thread physics. Other players remain fully rendered. There is no automatic change to another palette or visibility bonus.

### Research behind the graphics

- The [Dundee Heritage Trust jute suit](https://www.dhtcollections.com/item/Brand_JuteGhillieSuit_356_0_34984_4.html) uses bundled fibers in several shades on a net. The model separates the fitted garments, supporting mesh and loose ends.
- [Disruptive camouflage impairs object recognition](https://pubmed.ncbi.nlm.nih.gov/24152693/) and [Quantifying camouflage](https://link.springer.com/article/10.1186/s12862-016-0854-2) describe visual searches where the pattern at the outline mattered. Angled sprays cross the shoulders and hood. Broad patches continue across multiple knots.
- [How background complexity impairs target detection](https://www.sciencedirect.com/science/article/pii/S0003347224000447) examines relationships between nearby shades in controlled search tasks. The grass, low plants and soil use a shared map of tree cover and drier patches. Their colors and textures overlap with the available suit palettes.
- [Distance-dependent pattern blending](https://pmc.ncbi.nlm.nih.gov/articles/PMC5524484/) describes the loss of fine pattern detail at distance. The lower detail model keeps the larger sprays while shedding fine ends. [A lighting study](https://pubmed.ncbi.nlm.nih.gov/29515822/) motivated checks under different skies. A fixed suit remains visibly different in sun and shadow.
- [Camouflage, detection and identification of moving targets](https://pubmed.ncbi.nlm.nih.gov/23486439/) distinguishes detecting motion from recognizing a shape. The suit and plants share a gust field. Players remain visible while moving.

These are art decisions informed by perception studies and a museum example. The game has no measured concealment score. The outfit test captures rendered images for inspection.

### Sound and checks

Five selectable sets cover close and distant shots, separate bolt cycles and magazine changes. Bolt audio starts with the animated lift. Playback speed follows the weapon's cycle and reload duration. The existing 6 dB shot trim applies to near and distant voices. Handling sounds have their own peak ceiling. The audio menu can preview each of the three effects without starting a match.

`tests/outfits.gd` produces game captures in the same clearing, including all ten suits, crouching, prone, a side view, daylight and rain. `tests/gear.gd` checks the thirty combinations, wrist positions, scope clearance, independent wraps and ragdolls. `tests/reports.gd` checks the effects and gain. `tests/visual.gd` also exercises the sound selector, all three preview controls and cancel.

## Movement, camera and rifle update 0.5.1

- The camera follows mouse yaw independently of the distance to scenery. A swept camera volume pulls the view forward near walls. The avatar and radar use the same heading as the camera. Ground strafing rotates lateral motion with the view and cancels the opposing component on reversal. Air control, slide momentum, speed limits and acceleration settings are unchanged.
- The usual command still uses eight values. A shoulder shot on the updated host can also carry the three coordinates of the crosshair target. The host fires from the simulated eye after movement and runs the same collision and gravity calculations as before. An older host receives the original command format. Update both sides for matching movement.
- The first-person rifle pivots at the eyepiece. Its screen position accounts for the weapon field of view, aspect ratio and HUD scale. Aiming centers the glass and clears the shoulder offset before the scope appears. The new hip pose leaves space beneath the reticle.
- Near and far shots get a 6 dB reduction in both the source gain and close-range ceiling. Pooled voices restore their normal settings before playing other sounds.

### 0.5.1 verification

The repeated seven-second A/D and mouse turn test used the saved graphics options with 8× MSAA and an offscreen 2560×1421 viewport. The largest additional yaw change fell from 5.20° to less than 0.001°. The final run recorded 948 frames with no stationary frames while moving. A separate flat-ground test covered 400 strafing steps, reversals, yaw wraps, collision, crosshair convergence and leg movement. Host and guest ran as separate processes on this PC. Both confirmed the same five guest shoulder shots during the six-mode test. The dummy audio device measured roughly 6 dB less peak output across all three rifles at 1 m and 56 m.

## Woodland update 0.5.0

- All nine biome and field size combinations retain their 0.4.0 placements, spawn sampler and physics. The terrain render patches now follow the same X/Z indexing as the existing Jolt heightfield. The old mesh read the height samples from opposite corners. The default start hour is 8. Hosts retain the full clock controls.
- Terrain blends three sets of 2K albedo, normal, roughness, occlusion and height maps. The shader follows both trails and the waterline. Close-up parallax and sub-centimetre surface relief leave collision unchanged. Roots, pebble clusters, sticks, needles, folded leaves and ferns use a separate random stream.
- MultiMesh groups use shared geometry, frustum culling and simpler distant index buffers. Main grass placement persists across all five quality levels. Only detail layers have density or range cutoffs. Per-vertex wind and displacement react to the viewed character. The sky uses warm sunlight, cool skylight, shadows, fog and drifting pollen with a height-dependent ground haze. Exposure follows a precomputed canopy map. Medium and higher enable volumetric light. High enables SSIL and reflections. Ultra also enables SDFGI on Forward+.
- Player equipment uses a shared shader for fabric, scrim, grip rubber, wood, metal and glass. Individual curved strips and fibres move from fixed roots. The 0.5.1 section describes the subsequent camera changes.
- Up to 0.7.0, two cosmetic roe deer walked the footpaths. Four animation clips are layered with a procedural alert pose, breathing, head motion, ear flicks and blinking. Their trail movement responds to nearby local activity. They have no colliders, peer IDs, scoring or replication. They can differ between clients.
- [Source and asset credits](ASSETS.md) list the imported art.

## Field layout introduced in 0.4.0

Fern Hollow replaces Briar Valley as the default field. The radius was reduced from 92 m to 64 m, reducing the playable area by 51.6%. The three available diameters are 128, 184 and 256 m. The old wide-area settings and the sparse terrain generator have been retired in both hosting modes. A map revision check prevents mismatched layouts in the same session.

### Density in the same central 128 m diameter

| Measurement | Previous | Fern Hollow |
|---|---:|---:|
| Trees | 144 | 454 |
| Bushes | 216 | 434 |
| Main grass clumps | 24,976 | 69,347 |
| Clumps with tips at least 1 m tall | 4,608 | 62,173 |
| Mean clump top | 0.73 m | 1.27 m |

Measurements count placed objects with centers inside the circle. Height uses each clump's highest point at rest. The base grass layer excludes the shorter optional tufts. The previous figures were read from the Vulkan multimeshes. The new counters run as the same transforms are generated.

New pine limbs start higher so branches leave openings at standing height. The main grass stays loaded for every preset. Spawns check nearby trunks, rocks, logs, bushes, occupied positions, water and cabin entrances.

This is a playable Windows development build. The game can be hosted directly or run as a headless server. It needs remote internet playtests, additional art and animation work, and wider hardware testing before a production release.

### Implementation

- `scenes/range.tscn` and `scripts/game.gd` coordinate the local view, simulation, menus, lobby and dedicated-server entry point. The main scene constructs most of the world at runtime. Open it with F6 or use F5 to run the whole project.
- `scenes/hunter.tscn` uses a CharacterBody3D with a variable capsule. At 60 simulation steps per second the controller processes normalized movement, acceleration, braking, air steering, sprint, optional stamina, crouch, crawl, jump, chained hops and slide. Render interpolation, local input prediction and correction smoothing decouple the view from packet arrival. The mouse updates the view between simulation ticks.
- `scripts/movement/view.gd` places the rifle below the reticle, then centers the optic while raising the rifle. Scope FOV is derived from horizontal FOV using focal-length ratios. The same camera renders 4×, 8× and 12×. Third person uses a collision-aware shoulder offset and converges the shot on the reticle. A centered reticle shows initial aim. Gravity and target motion still matter.
- `resources/` contains tunable rules, color palettes and rifle resources. Loadout supports 10 suits, 3 bolt actions and 30 rifle/wrap pairs plus independent sleeve selection. The preview uses the in-game meshes. AnimationPlayer and AnimationTree drive the idle and bolt cycles. Locomotion and hand placement use procedural limb posing. On elimination a local ten-bone physical skeleton takes over with a bounded impact impulse. The server supplies the elimination and impact event.
- `scripts/combat/flight.gd` simulates server-side bullets with speed, gravity and lifetime. Swept ray segments of at most 1/120 second prevent missed collisions between frames. A bounded latency allowance catches up by at most 85 ms over several steps. The server checks magazine size, bolt timing, reload, teams, lives, collision and protection. Visual tracers are cosmetic. There is no historical player hitbox rewind.
- `scripts/world/` builds deterministic landscapes, grass, shrubs, tree species, logs, boulders, trails, cabins and water. All playable sizes use a 1.5 m heightfield. Terrain surface patches use the same triangle diagonal as Jolt. Grass tiles, tree groups and collision are built before play, so traversal and respawning do not regenerate the cover. Day length defaults to 60 minutes. A cycle of zero fixes the hour. Start hour 24 picks a random time.
- `scripts/networking/` uses ENet with MultiplayerSpawner, MultiplayerSynchronizer for appearance, reliable events, and sequenced unreliable snapshots and commands. The server checks command shape, sequence, life, rate credit and allowed values. It drives health, respawns, scores, clock, teams, flags, zone and results. Distant players receive fewer position updates. Commands are redundantly sent and acknowledged. The default snapshot rate is 20/s, adjustable separately from physics. Peer relay is disabled. Server lists refresh after disconnect batches settle.
- `scripts/game_modes/match.gd` implements Free for All, King of the Hill, Team Deathmatch, Capture the Flag, Infection and Battle Royale. One player can explore in warm-up. Live rounds need human participants. The LAN list is opt-in and discovery uses expiring UDP announcements. The server has no public directory dependency.
- `scripts/ui/` supplies the lobby, setup screens, settings, rotating loadout, radial selection, scoreboard, spectator and tactical interfaces. The minimap bakes a terrain image and overlays permitted information in 2D. Enemy identities and positions stay off the HUD. Flag carriers are represented by the objectives allowed for each team.
- `scripts/settings/preferences.gd` uses InputMap and ConfigFile. Five presets plus Custom control the actual renderer. Features include SSAO, SSIL, dynamic shadows, FXAA, MSAA, TAA, spatial FSR, scene scale, surface detail, cloud and rain detail, SSR, tone mapping, depth of field, camera-turn blur, HUD, scope AA and separate audio buses. Optional volumetric haze supplements the base atmosphere. Server weather and core grass are independent of graphics quality.
- `scripts/audio/sound.gd` uses spatial audio, near and far reports, bolt and reload cues, ground-dependent footsteps and day, night, wind, water and rain loops. The sound bank is synthesized. See [asset notes](ASSETS.md).

### Rebuilding

Import `project.godot` in Godot 4.8 stable. Wait for the initial audio, shader and font import. The project is editable without any third-party plugins. **Windows installed templates** uses the editor's matching Windows export templates. **Windows Desktop** uses the sibling `GodotTools` folder prepared on this workstation. The source archive includes the optional Node script for retrieving the matching Windows templates from the official Godot build archive. Export to `builds/windows/Ghillie Hunt.exe`. The same binary accepts `--headless -- --server` for dedicated hosting. Include the licenses when sharing the executable.

From the project folder with the Godot console executable on the path, substitute its command name for `godot` if necessary.

```powershell
godot --headless --editor --import --path .
godot --headless --path . --script res://tests/motion.gd --fixed-fps 60
godot --headless --path . --script res://tests/rules.gd --fixed-fps 60
godot --headless --path . --script res://tests/gear.gd --fixed-fps 60
godot --headless --path . --script res://tests/valley.gd
godot --headless --path . --script res://tests/cover.gd
godot --headless --path . --script res://tests/expedition.gd
godot --headless --path . --script res://tests/optics.gd
godot --headless --path . --script res://tests/router.gd
godot --headless --path . --script res://tests/alignment.gd --fixed-fps 60
godot --headless --path . --audio-driver Dummy --script res://tests/reports.gd
godot --path . --script res://tests/strafe.gd -- --probe --saved-video
godot --path . --script res://tests/rifle_views.gd -- --probe
godot --path . --script res://tests/quality.gd -- --probe
godot --path . --script res://tests/visual.gd -- --probe
godot --path . --script res://tests/profile.gd -- --probe
godot --path . --script res://tests/woodland.gd -- --probe
godot --path . --resolution 1920x1080 --script res://tests/woodland.gd -- --probe --ultra
godot --headless --path . --export-release "Windows installed templates" "builds/windows/Ghillie Hunt.exe"
```

Run the paired process test in two terminals. Start the listener first.

```powershell
godot --headless --path . --script res://tests/network.gd -- listen
godot --headless --path . --script res://tests/network.gd -- join
```

The capacity test connects to a local server on a separate port. Start the game command before running the test command in a second terminal.

```powershell
& '.\builds\windows\Ghillie Hunt.exe' --headless --quit-after 1800 -- --server --local --port=31947 --password=test
godot --headless --path . --script res://tests/capacity.gd
```

## Test record

Windows, Godot 4.8 stable, Vulkan Forward+, Radeon RX 7900 GRE. Network tests use local loopback and the engine's real ENet connections. Automated input fixtures are confined to the test scripts and excluded from Windows export.

| Area | Observed result |
|---|---|
| Motion | Slide initiated, three chained jump impulses, 0.794 m peak and 8.882 m/s maximum horizontal speed in the fixture. Reconciliation preserved the confirmed position. |
| Rules and flight | All 26 checks passed. Six distinct mode results, contested hill, flag pickup and return, one-life elimination, moving-target miss and finite flight. |
| Travel at 12 m / 70 m | Alder 41.7 / 208.3 ms, Merlin 41.7 / 233.3 ms, Cairn 33.3 / 175.0 ms. Measured at the simulation step that reported impact. |
| Customization and physics | Built 30 suit/rifle pairs. All ten physical bones started. The test body settled with the root about 0.20 m above the ground. |
| Camera | 270 checks across three rifles, three world and weapon field-of-view settings, all three zooms, and five sizes from 1280×720 to 3440×1440. The hip firing line stayed centered and the muzzle cleared the reticle by at least 7% of screen height. |
| Terrain | The default region in each biome passed a surface/collision check. All nine map/size pairs passed objective and base checks. Across the three fields, three diameters, solo and team spawns, 288 placements passed the clearance and separation checks. |
| Paired host and guest | Both processes entered all six modes and observed 12 shot events. Both observed the same FFA hit, elimination and score. |
| Dedicated capacity | Exported server rejected an incorrect password. All 16 loopback peers joined and fired. All 256 shot deliveries arrived. Simultaneous disconnect returned the server to its empty lobby. |
| Renderer and controls | Thirteen views captured with the Vulkan renderer. Exercised a shot, return to lobby, exit, ten wheel choices, settings cancellation, separate settings-file round trip, conflicting key rejection, six AA methods, rain, CTF and five times of day. |
| Preset fairness | Each of the five presets retained 941 mapped cover objects and 69,347 base grass clumps in the default test region. Scale changed from 65% through 78% to 100%, with SSAO enabled from Medium. This checks the data layer. Visual parity still needs human comparison. |
| Woodland | The default field matched the height grid at all 86,436 render vertices, counting shared patch edges. Both ambient deer stayed on the trails through idle, graze, walk, alert and escape states. Checked close views, daylight and cover on High and at 1080p on Ultra. |

### Frame times for the 0.5.0 woodland build

The 10-second gameplay workload used 1360×816, Medium, a 144 FPS cap, one rendered host plus four additional local ENet clients, a hill objective, rain, accelerated lighting changes, 27 shots, three simultaneous ragdolls, first/third person and scoped views. The woodland build averaged 143.99 FPS across 1,441 frames. Median frame time was 6.94 ms, P95 was 8.76 ms and P99 was 9.12 ms. The previous 0.4.0 scene averaged 144 FPS with a median of 6.94 ms, P95 of 8.84 ms and P99 of 9.05 ms on this workload. Both runs reached the frame cap. The new mean render CPU time was 0.59 ms and GPU time was 3.14 ms, up from 0.46 ms and 2.38 ms. Peak reported video memory rose from 156 to 322 MB. These render measurements exclude some simulation and presentation costs.

In a separate uncapped 1920×1080 camera sweep, the released Windows executable reported 334 FPS, 3.3 ms P95 and 2.6 ms average GPU time. This built-in benchmark uses a single moving camera without a match or network guests.

The render tests ran offscreen with dummy audio. Cold starts, screenshot capture, shader changes and map creation can introduce larger frame spikes outside the measured gameplay window. They do not establish visible-window input latency, real display refresh, or sustained performance on other machines.

## Packaging checks

The Windows and source archives were extracted in a separate workspace folder. The Windows game matched the exported executable by SHA-256. A clean import created the engine cache without editor errors, and the extracted project passed the scene and menu tests. The accelerated headless UI tests explicitly wait for the audio mixer on shutdown because simulated frames can outrun it. Run `tools/package.ps1` in PowerShell after export to reproduce both archives.

## Remaining work and known limits

- No external WAN session, public matchmaking, NAT relay, persistent accounts, seamless reconnect, host migration or 32–64 player verification. Current capacity is 16. Treat it as a private friends build. The host has authority. Public server hardening remains open.
- Three procedural biome variations share an overall terrain and landmark layout. Decorative ferns and flowers have distance limits. Very thick grass may obscure the view when crouched or prone. Loudness, foot contact, camera clearance, stance animation, distant concealment and deaths need more human playtesting. Occasional spawn or scope transitions can show mesh intersections.
- Ragdolls are local effects. Exact limb positions can differ. Projectiles use current collisions and capped latency catch-up. High packet loss, congestion, late-join edge cases and long-running servers need further tests. Optional Battle Royale loot is absent.
- Graphics use grouped controls. There are no separate character and weapon texture packs, independent contact-shadow or reflection-probe controls, full per-object motion vectors, dynamic resolution or separate picture-in-picture scope. Fullscreen refresh follows Windows. The frame-time test covers the default size. The other two sizes have headless checks. The hardware sample is one AMD desktop GPU. Ultrawide was checked through camera projection tests. Its GPU load remains unmeasured.
- Local builds are unsigned. No external services were deployed. Some visible limitations remain on close inspection, particularly branch planes, procedural hands, deer turns and intersections with grass. Production character art, voice, sound mixing and cross-device playtesting remain open.
