# Boomsaddle

![On foot at the drive-in with a hook in a passing rider](docs/drivein.jpg)

Rocket riders, steel cables, last one in wins. A cel-shaded homage to the rocket-riding, rope-slinging arena games of the
mid-nineties, with its own name, riders, arenas and music. Every model is built in code and every sound is synthesised.

| | |
|---|---|
| ![Neon Block](docs/neon.jpg) | ![Buzzard Basin](docs/basin.jpg) |
| ![Ball mode at the drive-in](docs/ball.jpg) | |

## Play

Open `index.html` in a browser. Nothing to install or build, and it works offline.

| | On a rocket | On foot |
|---|---|---|
| W A S D | Steer, faster, slower | Run |
| Q or left click | Left cable (hold) | Fire a hook |
| E or right click | Right cable (hold) | Fire a hook |
| Space | One rival hooked: yank. Both cables hooked: tie the two together. Ball hooked: heave it where your nose points | Dive. On a wire: zip along it. Being dragged: mash to break free |
| Shift | Boost | |
| Esc, F, R | Pause, full screen, ride again once you are out | |

Gamepad: LB/RB cables and hooks, triggers for speed, A yank or dive, X boost, right stick aims. Touch controls appear on a phone.

## Rules

- **Elimination** is the main game. Every rider has grip. Rams, walls, cables and explosions wear it down; at zero you are off.
- Knocked off, you have **three hooks**. Hook a rider to pull them down, an empty rocket to reel yourself aboard, or a post to
  leave a trip wire. Get run over, blown up or dragged too far on foot and you are out.
- After a couple of minutes it is sudden death: lose your seat and you are out.
- **Race** is four laps of Neon Block. Being flattened only costs you time.
- **Ball** is five a side at the drive-in, Grape against Lime. Ram the giant jawbreaker, or hook it and tow it, into the other
  team's goal. First to five, or most goals in three minutes; level scores go to a golden goal. Nobody is ever out, team-mates
  cannot hurt each other, and a stolen rocket turns your team's colour.

| Arena | Riders | |
|---|---|---|
| Sundown Drive-In | 10 | Flat, open, full of speaker posts: elimination or ball |
| Neon Block | 8 | City blocks: street race or elimination |
| Buzzard Basin | 24 | Rolling ground, free-for-all |

## Where things are

| | |
|---|---|
| `js/sim.js` | the rules, physics, cables and rivals; no drawing |
| `js/ball.js` | ball mode: the ball, goals, kickoffs and team play |
| `js/arenas.js` | the three arenas and their colliders |
| `js/kit.js` | rockets, riders, poses, effects |
| `js/render.js` | cel shading and ink lines |
| `js/audio.js` | the three tunes (written as text) and all effects |
| `js/game.js`, `js/hud.js`, `js/input.js` | running order and camera, overlay, controls |
| `vendor/` | three.js (MIT) and two fonts (OFL) |

## Tests

```
node tests/soak.js 3     # bots play whole matches with no graphics
node tests/soak.js 8 ball  # just one arena or mode
node tests/play.js       # real keys and mouse check every cable trick (needs Playwright); add main or ball for one half
```
