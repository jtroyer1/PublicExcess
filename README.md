# Public Excess

![Title screen](docs/title.jpg)

A twin-stick arena shooter about a deadly TV game show with no budget, broadcast live from a condemned
furniture warehouse in 1987. Clear the room, grab the prizes, survive the host.

An original homage to the arcade room-clearers of the early nineties. Everything on screen is built in code and every sound effect and
all the music is synthesised at start-up. The only asset files are the host's recorded lines (`voice/`).

| | |
|---|---|
| ![A crowded beach room](docs/fight.jpg) | ![The Couch Potentate](docs/boss.jpg) |
| ![The gift shop and the exits](docs/shop.jpg) | |

**It is gory, in a cheap way.** Cartoon blood, a lot of it.

## Play

**Windows:** download `PublicExcess-windows.zip` from [Releases](../../releases/latest), unzip the whole folder and run
`PublicExcess.exe`. It is not signed, so Windows may warn you the first time.

**From the source:** double-click `play.bat`, or open the folder in Godot 4.8 and press F5.

| | Keyboard + mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Aim and fire | Mouse + left button, or arrow keys | X (fires the way you run), or right stick (fires where you push) |
| Dash (through bullets) | Space or right button | RB or A |
| Showstopper | E or Q | LB or RT |
| Pause | Esc or P | Start |
| Fullscreen | F11 | |

The big arrow over your head can be switched off in Settings (player arrows).

Two contestants: player 1 on keyboard and mouse, player 2 on a gamepad, or two gamepads.

## The show

- Kills wind the studio clock. At twelve it is **Overkill O'Clock**: ten seconds of x10 clout, endless ammo, and everything you kill explodes.
- A hit is a strike, and winds the clock back. Three strikes costs a life.
- Clear a room and up to three doors open. The symbol on each shows what is behind it: ten settings, each with its own floor, scenery and
  rule. A purple `?` door means the Wheel of Oh No and a double bonus. You always move across the floor plan; the boss is at the far side.
- While the doors are open, so is **Dazz's gift shop**: stand on something to buy it with your clout. Guns, armour, extra lives, and
  things of no use whatsoever. Prices only go up. Spending never lowers your final score.
- 15 rounds in 3 acts with 4 bosses, then endless syndication.
- 17 kinds of enemy, 10 pick-up weapons, 3 showstoppers, 6 power-ups, 8 prizes, and bonus challenges.
- The arena is bigger than the screen. The camera follows you (or frames both of you), and scraps of tape at the edges point at what is
  out of shot: red for enemies, green for weapons, gold for everything else.
- The studio audience is paid by the hour. They react to cue cards, with a delay, and answer back.
- The extras heckle you on their way in, and stop mid-word if you shoot them. Losing a life means paperwork.
- Dazz, your host, gets winched down on an old television at the big moments. He has a line for everything: see `voice/README.md` for how he was recorded. His volume is in Settings, along with
  shake, flashes and film grain.

## Where things are

| | |
|---|---|
| `scripts/main.gd` | running order and menus |
| `scripts/world.gd` | the simulation (2D): spawning, shots, hazards, pick-ups |
| `scripts/studio.gd` | the 3D set, lighting and actors that mirror the simulation |
| `scripts/kit.gd` | every costume, prop and boss, built from primitives |
| `scripts/rooms.gd` | rounds, settings, the floor plan, enemy mixes, wheel twists |
| `scripts/shop.gd` | the gift shop: stock, prices, jokes |
| `scripts/gags.gd` | the arrows and what is taped to them, what the extras shout, incident forms |
| `scripts/show.gd` | host, clock, challenges, prizes, chat |
| `scripts/sfx.gd` | synthesised sound and music |
| `voice/` | the host's recordings, and the script that makes them |
| `web/` | what the browser version needs: page, fonts, build script |

## Making a release

Push a tag such as `v1.0`. GitHub builds the Windows version and puts it under Releases (`.github/workflows/release.yml`).

**For a browser:** `web/build.sh <folder> [path to Godot 4.8]` (needs Godot's web export templates) writes a folder of plain
files that any web host can serve. The page is `web/shell.html`. Sounds are made during the build, because a browser takes too
long to make them itself, and `web/fonts/` stands in for the Windows fonts. Licences for those are in `web/licenses.txt`.

## Tests

```
tools/godot/Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/check.tscn   # every script and shader loads
tests/run.sh input --input --secs=120                                                       # keyboard, mouse, gamepad, menus
tests/run.sh demo --round=5 --secs=60 --god                                                 # a bot plays; screenshots go to shots/
```

## License

MIT. See `LICENSE`.
