HIGH ORBIT - humanity's last stand (Godot 4.7 version)
Ameen Yousuf Taher, 012300660

A 5 km human warship, the ESV MERIDIAN, hangs in high orbit above a planet. Press J and the alien fleet jumps in,
one ship after another, over about 12 seconds: five destroyers (3 km) first, then three battleships (6 km), and
the 15 km carrier last. The aliens are far too strong for one cruiser: heavy plasma the guns cannot stop, and a
beam from the carrier's horn that burns through her shield and cuts across her hull. The Meridian burns, her
reactor fails, and she breaks in two.
Then press U: the human support fleet drops out of slipspace - six destroyers, two cruisers and last the 16 km
supercarrier ESV DAWNBREAKER - and you take command of the flagship to finish the fight. Scale: 1 unit = 5 m.
Everything is built in code - the ships, the planets, the sky, every texture and every sound. There are no image,
model or sound files.

HOW TO RUN
1. Download Godot 4.7 (the standard version, not .NET) from https://godotengine.org/download and unzip it.
2. Start Godot, click Import, and pick the file project.godot in this folder.
3. Press F5 (or the Play button at the top right). The first start takes a few seconds while the shaders compile.
On a laptop with two graphics cards, set Godot to "High performance" (Windows: Settings > System > Display >
Graphics). The top left of the screen shows which GPU is being used and the frame rate.

CONTROLS
W / S  speed        A / D  turn        R / F  up / down        mouse  look round the ship     wheel  zoom
SPACE  main gun (charges, then fires)   click or M  missile salvo   V  bow rail cannons / secondary MACs
hold B  broadsides   P  pod barrage (every pod fires)   N  warhead   hold G  point-defence guns at the target
T  next target     J  call the alien fleet     U  call the support fleet (you take command of the flagship)
H  automatic show (the whole story)     X  reset      C  next camera shot
Q  graphics quality (cinematic / high / fast)   F1  hide the display   K  sound on / off   + / -  display size
Enter  type a command: jump, support, fire, show, reset, rail, broadside, pods, nuke

WHAT IS IN IT
- ESV MERIDIAN (5 km): a long hull cut into metal plates; each plate gets its own random detail from the hull shader
  (hatches, vents, rivets, lamps, windows, grime), so nothing repeats. One big engine and two smaller ones.
  The main gun is a hollow tube of polished black metal whose collars light up while it charges.
  Missile pods with blast doors that open, fire and close; 4 bow rail cannons; 6 broadside turrets; a warhead silo;
  25 point-defence turrets that shoot down plasma.
- Battle damage: every hit on a bare hull leaves a scorched crater with glowing edges, and some start fires. At zero
  hull the lights fail, explosions run along the ship, then the reactor goes and she breaks in two. The halves
  drift apart and tumble, glowing where they tore, still burning.
- Three classes of human ship, each with its own shape, proportions and look:
  Meridian class cruiser (5 km): light grey, worn, busy with hatches and windows. ESV MERIDIAN and her sisters
  ESV HALCYON and ESV ORISON, each in her own livery colour (blue, orange, teal) and hull number.
  Lance class destroyer (2.6 km): long, low and narrow with a knife-edged ram bow, a tall bridge tower set far back,
  a fin, a blade under the keel, two engines, twin rail guns along the ram and two deck turrets. Blue-grey, small
  panels, battle-worn, red chevrons.
  Supercarrier ESV DAWNBREAKER (16 km): dark gunmetal, clean, long raised armour strakes, gold bands.
- Textures: every hull plate works out its own detail in the shader - its own grid size, row offset, number of
  features and split into sub-panels - so nothing repeats like wallpaper: hatches, vents, lamps, windows, rivets,
  stencilled markings, hazard stripes, grime, streaks and scorch marks, in a different mix for each class.
- ESV DAWNBREAKER (16 km): the flagship, three times the size of the Meridian.
  Its main gun is built INTO the hull: the muzzle opens in the bow face under a pointed armoured prow, and the
  accelerator coils show in a trench along the spine - they light up blue-white from the back while it charges
  (2.4 s), then it fires a shell that can break the carrier. Two secondary MAC guns are inside the hull too: their
  muzzles open in the corners of the bow face, one on each side of the main gun, ringed with blue light.
  10 broadside batteries; 38 missile pods; a warhead silo; 33 point-defence turrets; a three-tier command tower;
  one big engine and four medium ones.
- The support fleet: six destroyers (DD LANCE, RAPIER, SABRE, VALIANT, TEMPEST, HALBERD) and the cruisers
  ESV HALCYON and ESV ORISON. They keep station round the flagship and fight on their own (gun turrets, missile
  volleys, the destroyers' rail guns, the cruisers' main guns). They can be destroyed too. If the Meridian is still alive when you take command of
  the flagship, she joins the fleet: she takes station on the flagship's left flank, follows wherever you fly,
  and fights on her own (broadsides, missile volleys, her main gun).
- Energy shields (ours and the aliens') that are invisible until something hits them; then the hexagons light up
  round the hit and a ripple runs over the bubble. A shield that collapses stays down for a few seconds.
- The alien fleet: every ship has its own shield and hull, fires plasma, and can be destroyed into tumbling, glowing
  wreckage. Destroyers circle the ship they attack; battleships fire pairs of heavy bolts; the carrier fires heavy
  volleys and its beam. When the carrier dies the rest jump away.
- Sound effects, all made by code when the program starts (no sound files): missile launches, small, big and
  warhead explosions, the main guns charging up and then firing, rail cannons, broadsides, point defence, alien
  plasma, the alien beam, shield hits, blast doors, ships jumping in, alarms, and an engine hum that follows the
  throttle. Sounds get quieter with distance from the camera. K turns them on and off.
- The display grows with the window (it is drawn for a 640-pixel-high screen and scaled up); + and - change it.

FILES
project.godot, main.tscn      the project and its (almost empty) main scene - everything is built by the scripts
scripts/main.gd               the game loop (60 steps a second), keys, typed commands, the automatic show
scripts/globals.gd            G: lets every part reach the others
scripts/space.gd              sky, sun, planets, look of the picture (tone mapping, glow, shadows)
scripts/warship.gd            both human capital ships: flight, guns, turrets, pods, shield, damage, breaking apart
scripts/warship_build.gd      the Meridian's shape: hull, tower, engines, fittings (ported from the Processing version)
scripts/flagship_build.gd     the flagship's shape: the same code with its own tables, the prow, the muzzles, the spine coils
scripts/destroyer_build.gd    the destroyers' shape: the same code with its own tables, tower, fin and keel blade
scripts/support.gd            the support fleet: the call, the jump in, the four escorts
scripts/mesh_kit.gd           builds meshes from boxes, tubes and faces with a push/pop matrix stack
scripts/combat.gd             missiles, shells, rail rounds, warhead, plasma, point defence, damage
scripts/fleet.gd              the alien carrier (and its beam), battleships and destroyers
scripts/fx.gd                 glows, explosions, wreckage, flash lights
scripts/camera_rig.gd         the camera shots        scripts/hud.gd   the cockpit display
scripts/sfx.gd                all the sound effects (made from sine waves and noise) and the engine hum
scripts/test_scenes.gd        only used to make test pictures from the command line
shaders/                      hull (with damage and the wreck cut), windows, guns, engines, exhaust, shields,
                              alien shell, sky, planets, clouds, rings, glows

AI use: [write your own sentence here]
