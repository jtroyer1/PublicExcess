# Boomsaddle

![Swinging round a post at the drive-in as another rider goes out](docs/drivein.jpg)

Rocket riders, steel cables, last one in wins. A homage to the rocket-riding, rope-slinging arena games of the mid-nineties,
with its own name, riders, arenas and surf-rock tunes. Cel shaded in dirty ink, rust and smoke. Every model is built in code.
The tunes are original, played on sampled guitars, drums, bass and trumpets, and the effects and screams are real recordings.

| | |
|---|---|
| ![Neon Block](docs/neon.jpg) | ![Buzzard Basin](docs/basin.jpg) |
| ![Ball mode at the drive-in](docs/ball.jpg) | |

## Play

Open `index.html` in a browser. Nothing to install or build, and it works offline.

| | On a rocket | On foot |
|---|---|---|
| W A S D | Steer, faster, slower | Run |
| Q or left click | Left cable (tap on, tap off) | Fire a hook |
| E or right click | Right cable (tap on, tap off) | Fire a hook |
| Space | One rival hooked: yank. Both cables hooked: tie the two together. Ball hooked: heave it where your nose points | Dive. On a wire: zip along it. Being dragged: mash to break free |
| Shift | Boost | |
| Mouse wheel, C | Camera distance, also in Settings | Same |
| Esc, F, R | Pause, full screen, ride again once you are out | |

Gamepad: LB/RB cables and hooks, triggers for speed, A yank or dive, X boost, right stick aims. Touch controls appear on a phone.

## Rules

- **Elimination** is the main game. Every rider has grip. Rams, walls, cables and explosions wear it down; at zero you are off.
- Knocked off, you have **three hooks**. Hook a passing rocket to shake its rider and reel in, an empty rocket to reel
  yourself aboard, or a post to leave a trip wire. Get run over, blown up or dragged too far on foot and you are out.
- **Cables bite into the rocket**, not the rider: you drag the machine about and shake them loose. Point blank, or aiming high
  on foot, they catch the rider instead, which is worth twice the tug.
- **Posts and walls cut lines.** So does a crossbar.
- Rockets soak up several hard knocks. An empty one smokes, then burns, then blows; one with a rider on never does.
- After a couple of minutes it is sudden death: lose your seat and you are out.
- **Race** is four laps of Neon Block. Being flattened only costs you time.
- **Ball** is five a side at the drive-in, Cobalt against Sulphur. Ram the iron wrecking ball, or hook it and tow it, into the other
  team's goal. The ball is live: current creeps up any line hooked to it, and after three seconds it shocks whoever is holding,
  takes half their grip and burns the line off. Every rider has their own clock. Tie the ball to a rival and the shock is theirs.
  First to five, or most goals in three minutes; level scores go to a golden goal. Nobody is ever out, team-mates
  cannot hurt each other, and a stolen rocket turns your team's colour.

| Arena | Riders | |
|---|---|---|
| Sundown Drive-In | 10 | Flat, open, full of speaker posts: elimination or ball |
| Neon Block | 8 | City blocks after dark: street race or elimination |
| Buzzard Basin | 24 | Rolling ground, free-for-all |

## Where things are

| | |
|---|---|
| `js/sim.js` | the rules, physics, cables and rivals; no drawing |
| `js/ball.js` | ball mode: the ball, goals, kickoffs and team play |
| `js/arenas.js` | the three arenas and their colliders |
| `js/kit.js` | rockets, riders, poses, effects |
| `js/render.js` | cel shading, grime, ink lines, smoke |
| `js/audio.js` | plays the band, the effects and the screams, and balances them |
| `audio/` | the finished tunes and effects, with [credits and licences](audio/CREDITS.md) |
| `tools/audio/` | the tunes note by note, and the scripts that render them; not needed to play |
| `js/game.js`, `js/hud.js`, `js/input.js` | running order and camera, overlay, controls |
| `vendor/` | three.js (MIT) and two fonts (OFL) |

## Tests

```
node tests/soak.js 3     # bots play whole matches with no graphics
node tests/soak.js 8 ball  # just one arena or mode
node tests/physics.js 3  # referees bot matches: lines through posts, bodies in walls, anything that jumps
node tests/play.js       # real keys and mouse check every cable trick (needs Playwright); add main or ball for one half
```
