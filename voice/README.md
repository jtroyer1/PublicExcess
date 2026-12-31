# The host

One recording per spoken line, named by the first ten characters of the md5 of its text. If a recording is missing the
line still appears as a caption, silently.

After changing a line in `scripts/show.gd` (LINES), a weapon's `yell` or a round's or twist's `call`, record it again:

    uv venv --python 3.12 env
    uv pip install torch torchaudio --index-url https://download.pytorch.org/whl/cu128
    uv pip install qwen-tts soundfile praat-parselmouth faster-whisper speechbrain
    python voice/make.py

    python voice/make.py --crowd     (the audience: four bored extras, described in CAST)

Without a graphics card, leave off the cu128 address and add `--takes 4 --batch 2`: about 40 seconds a line, 15 GB of memory.

Only missing lines are recorded, and recordings nobody uses any more are removed. For a different host altogether, change
`STYLE` in `make.py`, run `python voice/make.py --audition`, then `python voice/make.py --force`.

The voice is synthetic. Qwen3-TTS VoiceDesign (Apache 2.0) invented the performer from the written description in `make.py`;
the audition was then deepened (`host.flac`) and Qwen3-TTS Base performs every line from it. It is not modelled on any real person.
