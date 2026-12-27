# Rebuilding the sound

Only needed if you want to change a tune or an effect. The game itself ships the finished audio in `../../audio`.

Needs Python with numpy, ffmpeg (with librubberband) and about 3 GB of free disk. Put the sources in a work folder, `$BOOM_WORK`:

- `src/`: clones of `sfzinstruments/karoryfer.black-and-green-guitars`, `sfzinstruments/virtuosity_drums`, `sgossner/VSCO-2-CE`,
  `freepats/electric-bass-YR` and `lavenderdotpet/librequake` (as `LibreQuake`)
- `dl/game-sound-effects/`: the unpacked npm package `game-sound-effects` 0.2.6
- `dl/fd/`: `dspdiehi`, `dspldeth`, `dsssdth`, `dspepain`, `dsplpain` and `dsvipain` from `freedoom/freedoom`, saved without the `ds`

| Script | Does |
|---|---|
| `songs.py` | The three tunes, written out note by note. Edit this to change the music |
| `go.py 0 play,mix` | Plays tune 0 and mixes it. `play` and `mix` can be run on their own |
| `sting.py`, `fx.py`, `vox.py` | The win and lose tags, the effects, the screams and grunts |
| `pack.py ../../audio fx song0 song1 song2` | Turns the results into the script files the game loads |
