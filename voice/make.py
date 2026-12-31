"""Records the host. Two steps, both offline once the models are downloaded:

    python voice/make.py --audition      design the performer from the written description, keep the best audition (host.flac)
    python voice/make.py                 have that performer read every spoken line in the game's scripts, best of several takes

Options: --takes 5, --batch 1 (lines at a time, faster with no graphics card), --only TEXT, --force. Recordings are voice/<first ten characters of the md5 of the line>.ogg
"""
import argparse, glob, hashlib, json, os, re
from difflib import SequenceMatcher
import numpy as np, soundfile as sf, torch, torchaudio, parselmouth

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEVICE = "cuda:0" if torch.cuda.is_available() else "cpu"  # without a graphics card, about a minute a line
STYLE = ("Male, late fifties, a huge deep bass-baritone voice with a thick, resonant chest and a little gravel. A bombastic old-school "
         "television game show host and ringmaster, live in front of a roaring crowd, at the top of his showmanship. Loud, proud and "
         "larger than life: he rolls and stretches his vowels, drops low for menace and then swells into a booming, triumphant finish. "
         "Low pitch throughout. Enormous energy, big theatrical pauses, a wicked grin in the voice. Never shrill, never flat, never a narrator.")
AUDITION = ("Ladies and gentlemen! Boys and ghouls! Welcome to the biggest, the loudest, the most dangerous show on television! "
            "The guns are real! The prizes are real! And tonight, somebody is going home in a bucket!")


def lines():
    src = {n: open(f"{ROOT}/scripts/{n}.gd", encoding="utf-8").read() for n in ("show", "player", "rooms")}
    s = src["show"]
    out = re.findall(r'"((?:[^"\\]|\\.)*)"(?=[,\]])', s[s.index("const LINES"):s.index("const NAMES")])
    out += re.findall(r'"yell": "([^"]+)"', src["player"]) + re.findall(r'"call": "([^"]+)"', src["rooms"])
    return list(dict.fromkeys(out))


def name(t):
    return hashlib.md5(t.encode("utf-8")).hexdigest()[:10]


def spoken(t):  # what the performer reads, where that differs from the caption
    for a, b in (("Goooood", "Goood"), ("Steeee-rike", "Steee-rike"), ("Meeee!", "Meee!"), ("Iiiii quit", "Iii quit"), ("piñata", "pinyata"), ("O'Clock", "O'clock")):
        t = t.replace(a, b)
    return t


# The audience. Paid by the hour, and it shows.
CAST = ["Female, fifties, a tired, flat, deadpan voice. Completely bored and unimpressed, reading off a card. Quiet monotone, no enthusiasm at all.",
        "Male, forties, a slow, nasal, monotone voice. Bored extra who has been sitting in a cold studio for nine hours. Deadpan and weary, no energy.",
        "Male, seventies, an old, dry, gravelly, grumpy voice. Unimpressed and matter of fact, mumbling slightly. Deadpan.",
        "Female, twenties, a flat, sarcastic, sleepy voice. Could not care less. Drawling monotone, slightly annoyed."]


def crowd_lines():
    s = open(f"{ROOT}/scripts/show.gd", encoding="utf-8").read()
    out = re.findall(r'": "([^"]+)",?\n', s[s.index("const REPLY"):s.index("# ...and what they")])
    out += re.findall(r'"([^"]+)"', s[s.index("const HECKLE"):s.index("# which cue card")])
    return [t for t in dict.fromkeys(out) if t != "!"]


def norm(t):
    t = t.lower().replace("ñ", "n").replace("pinyata", "pinata")
    t = re.sub(r"(.)\1{2,}", r"\1", t)
    t = re.sub(r"[^a-z0-9 ]", "", t.replace("-", " "))
    t = re.sub(r"\boh+\b", "oh", t).replace("over kill", "overkill")
    return t.split()


def trim(x, sr):
    e = np.convolve(np.abs(x), np.ones(480) / 480, "same")
    on = np.where(e > 0.02 * e.max())[0]
    x = x[max(0, on[0] - int(0.02 * sr)):on[-1] + int(0.12 * sr)].copy()
    n = int(0.06 * sr)
    x[-n:] *= np.linspace(1, 0, n)
    return x


class Booth:
    def __init__(self):
        from faster_whisper import WhisperModel
        from speechbrain.inference.speaker import EncoderClassifier
        from speechbrain.utils.fetching import LocalStrategy
        self.ear = WhisperModel("small.en", device="cpu", compute_type="int8")
        cache = os.path.join(os.environ.get("HF_HOME", os.path.expanduser("~/.cache")), "ecapa")
        self.spk = EncoderClassifier.from_hparams(source="speechbrain/spkrec-ecapa-voxceleb", savedir=cache, local_strategy=LocalStrategy.COPY)

    def who(self, x, sr):
        e = self.spk.encode_batch(torchaudio.functional.resample(torch.tensor(x)[None], sr, 16000)).flatten()
        return e / e.norm()

    def judge(self, x, sr, text, like=None):
        p = parselmouth.Sound(x.astype(np.float64), sr).to_pitch(pitch_floor=60, pitch_ceiling=500).selected_array["frequency"]
        p = p[p > 0]
        st = 12 * np.log2(p / 100) if len(p) > 4 else np.zeros(5)
        heard = " ".join(s.text for s in self.ear.transcribe(torchaudio.functional.resample(torch.tensor(x), sr, 16000).numpy(), language="en")[0]).strip()
        return dict(words=SequenceMatcher(None, norm(text), norm(heard)).ratio(), f0=float(np.median(p)) if len(p) else 0.0,
                    span=float(np.percentile(st, 95) - np.percentile(st, 5)), dur=len(x) / sr,
                    same=float(like @ self.who(x, sr)) if like is not None else 0.0, heard=heard)


def deepen(x, sr, f0):
    """A bigger man: longer throat, lower pitch, slightly wider swings. Only the audition is treated; the lines are performed from it."""
    from parselmouth.praat import call
    s = parselmouth.Sound(x.astype(np.float64), sr)
    y = call(s, "Change gender", 75, 600, 0.90, f0 * 0.72, 1.15, 1.0)
    clean = call(call(y, "To Harmonicity (cc)", 0.01, 75, 0.1, 1.0), "Get mean", 0, 0)
    y = np.asarray(y.values[0], dtype=np.float32)
    return y / np.abs(y).max() * 0.9, float(clean)


def ending(x, sr):
    """Level just before the final fade, in dB against the whole line. Above about -14 he was cut off mid-sound."""
    rms = lambda a: 20 * np.log10(np.sqrt((a ** 2).mean()) + 1e-6)
    return float(rms(x[-int(0.12 * sr):-int(0.06 * sr)]) - rms(x))


def pace(x, sr, text, ear):
    """Rests belong between his sentences, not inside them. Finds the end of each sentence by ear and sets the pause there;
    a hesitation anywhere else is tightened."""
    y = torchaudio.functional.resample(torch.tensor(x), sr, 16000).numpy()
    heard = [w for s in ear.transcribe(y, language="en", word_timestamps=True)[0] for w in s.words]
    said, ends = [], {}
    for s in re.findall(r"[^.!?]+[.!?]+", text):
        said += norm(s)
        ends[len(said) - 1] = len(norm(s))
    said_at = {}  # word of the script -> when it finished, when the next began
    flat = [(n, w) for w in heard for n in norm(w.word)]
    for a, b, n in SequenceMatcher(None, said, [f[0] for f in flat]).get_matching_blocks():
        for q in range(n):
            if a + q in ends and b + q + 1 < len(flat):
                said_at[a + q] = (flat[b + q][1].end, flat[b + q + 1][1].start)
    n = int(0.01 * sr)
    e = np.array([np.sqrt((x[i:i + n] ** 2).mean()) for i in range(0, len(x) - n, n)])
    quiet = e < 0.045 * np.percentile(e, 95)
    spans, i = [], 0
    while i < len(quiet):
        j = i
        while j < len(quiet) and quiet[j]:
            j += 1
        if j - i >= 5 and i > 8 and j < len(quiet) - 8:
            spans.append((i, j))
        i = max(j, i + 1)
    rest = {}  # one rest for each sentence end: the longest quiet spot near it
    for a, (t0, t1) in said_at.items():
        near = [s for s in spans if s not in rest and s[0] / 100 < t1 + 0.12 and s[1] / 100 > t0 - 0.12]
        if near:
            rest[max(near, key=lambda s: s[1] - s[0])] = a
    out, last = [], 0
    for i, j in spans:
        now = (j - i) / 100
        if (i, j) in rest:  # a big finish! word! by! word! keeps moving
            nxt = min((ends[b] for b in ends if b > rest[(i, j)]), default=9)
            want = 0.26 if min(ends[rest[(i, j)]], nxt) == 1 else 0.46
        else:
            want = min(now, 0.13)
        if abs(want - now) < 0.02:
            continue
        f = min(int(0.02 * sr), (j - i) * n // 4)
        keep = int(min(now, want) * sr / 2)
        a, b = x[last:max(last, i * n + keep)].copy(), max(j * n - keep, i * n + keep)
        if len(a) > f:
            a[-f:] *= np.linspace(1, 0, f)
        x[b:b + f] *= np.linspace(0, 1, f)
        out += [a, np.zeros(int(max(0.0, want - now) * sr), dtype=x.dtype)]
        last = b
    return np.concatenate(out + [x[last:]])


def crowd(a, booth):
    from qwen_tts import Qwen3TTSModel
    tts = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map=DEVICE, dtype=torch.bfloat16)

    def take(t, who, seed):
        torch.manual_seed(seed)
        wavs, sr = tts.generate_voice_design(text=[t] * a.takes, language=["English"] * a.takes, instruct=[CAST[who]] * a.takes)
        best = None
        for x in wavs:
            x = np.asarray(x, dtype=np.float32)
            if len(x) < sr * 0.2 or np.abs(x).max() < 0.01:
                continue
            x = trim(x, sr)
            m = booth.judge(x, sr, t)
            n = len(norm(t))
            m["score"] = 3 * m["words"] - m["span"] / 12 - max(0.0, m["dur"] - 0.7 - 0.45 * n) - max(0.0, ending(x, sr) + 14) * 0.1
            if best is None or m["score"] > best[0]["score"]:
                best = (m, x)
        return best[0], best[1], sr

    for i, t in enumerate(crowd_lines()):
        f = f"{a.out}/{name('crowd:' + t)}.ogg"
        if os.path.exists(f) and not a.force:
            continue
        if t in ("Woo.", "Yay."):  # all together now, more or less
            got = [take(t, w, 50 + w) for w in range(4)]
            sr = got[0][2]
            x = np.zeros(int(3.0 * sr), dtype=np.float32)
            for k, (_, y, _) in enumerate(got):
                o = int([0.0, 0.17, 0.62, 0.3][k] * sr)
                y = y[:len(x) - o]
                x[o:o + len(y)] += y / (np.abs(y).max() + 1e-6) * [0.8, 0.7, 0.9, 0.6][k]
            x, m = trim(x, sr), got[0][0]
        else:
            m, x, sr = take(t, i % 4, 70 + i)
        sf.write(f, master(x) * 0.9, sr, format="OGG", subtype="VORBIS")
        print(f"{i:2} words={m['words']:.2f} span={m['span']:.1f} {len(x) / sr:.1f}s  {t}   [{m['heard']}]", flush=True)


def master(x):
    x = x / (np.sqrt(np.mean(x ** 2)) + 1e-9) * 0.17
    x = np.tanh(x * 1.15) / 1.15
    return x / max(1.0, np.abs(x).max() / 0.97)


def audition(a, booth):
    from qwen_tts import Qwen3TTSModel
    tts = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-VoiceDesign", device_map=DEVICE, dtype=torch.bfloat16)
    best = []
    for b in range(5):
        torch.manual_seed(100 + b)
        wavs, sr = tts.generate_voice_design(text=[AUDITION] * 8, language=["English"] * 8, instruct=[STYLE] * 8)
        for k, x in enumerate(wavs):
            x = trim(np.asarray(x, dtype=np.float32), sr)
            m = booth.judge(x, sr, AUDITION)
            # a deep voice pushed hard: middle pitch near 185 Hz, wide swings, every word clear, not rushed
            m["score"] = 4 * m["words"] + min(m["span"], 17) / 17 - 1.6 * abs(np.log2(max(m["f0"], 60) / 185)) - 0.15 * abs(m["dur"] - 15) / 3
            best.append((m["score"], b * 8 + k, m, x))
            print(f"{b * 8 + k:2} score={m['score']:.2f} words={m['words']:.2f} f0={m['f0']:.0f} span={m['span']:.1f} {m['dur']:.1f}s", flush=True)
    best.sort(key=lambda q: -q[0])
    calls = []
    for i, q in enumerate(best[:4]):  # callbacks: deepened, then the cleanest voice with the widest swing gets the job
        y, clean = deepen(q[3], sr, q[2]["f0"])
        m = booth.judge(y, sr, AUDITION)
        calls.append((min(m["span"], 17) / 17 + clean / 8 + 2 * m["words"], y))
        sf.write(f"{a.out}/_audition{i}.wav", y, sr)
        print("callback", i, "= take", q[1], round(calls[-1][0], 2), round(clean, 1), m, flush=True)
    sf.write(f"{a.out}/host.flac", max(calls, key=lambda q: q[0])[1], sr)


def record(a, booth):
    from qwen_tts import Qwen3TTSModel
    tts = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-Base", device_map=DEVICE, dtype=torch.bfloat16)
    ref, sr = sf.read(f"{HERE}/host.flac", dtype="float32")
    like = booth.who(ref, sr)
    prompt = tts.create_voice_clone_prompt(ref_audio=(ref, sr), ref_text=AUDITION)
    every = lines()
    todo = [t for t in every if not a.only or a.only.lower() in t.lower()]
    log = []
    if not a.force:
        todo = [t for t in todo if not os.path.exists(f"{a.out}/{name(t)}.ogg")]
    if a.batch > 1:  # alike in length, so nobody waits for the slowest
        todo.sort(key=len)
    wavs, sr = [], 0
    for i, t in enumerate(todo):
        f = f"{a.out}/{name(t)}.ogg"
        if i % a.batch == 0:
            torch.manual_seed(1000 + i)
            say = [spoken(q) for q in todo[i:i + a.batch] for _ in range(a.takes)]
            wavs, sr = tts.generate_voice_clone(text=say, language=["English"] * len(say), voice_clone_prompt=prompt)
        k = i % a.batch * a.takes
        best = None
        for x in wavs[k:k + a.takes]:
            x = np.asarray(x, dtype=np.float32)
            if len(x) < sr * 0.4 or np.abs(x).max() < 0.01:
                continue
            x = trim(x, sr)
            m = booth.judge(x, sr, t, like)
            slow = m["dur"] / max(1, len(norm(t)))  # seconds a word; a stuck take drones on
            m["score"] = 4 * min(m["words"], 0.95) + min(m["span"], 16) / 16 + 1.5 * m["same"] - max(0.0, slow - 0.75) * 2
            m["end"] = ending(x, sr)
            m["score"] -= max(0.0, m["end"] + 18) * 0.2
            if best is None or m["score"] > best[0]["score"]:
                best = (m, x)
        m, x = best
        sf.write(f, master(pace(x, sr, t, booth.ear)), sr, format="OGG", subtype="VORBIS")
        log.append(dict(text=t, file=name(t), **m))
        print(f"{i + 1:3}/{len(todo)} words={m['words']:.2f} f0={m['f0']:.0f} span={m['span']:.1f} same={m['same']:.2f} end={m['end']:.0f} {m['dur']:.1f}s  {t}   [{m['heard']}]", flush=True)
    if a.out == HERE and not a.only:
        want = {name(t) for t in every} | {name("crowd:" + t) for t in crowd_lines()}
        for f in glob.glob(f"{HERE}/*.ogg"):  # lines nobody says any more
            if os.path.basename(f)[:-4] not in want:
                os.remove(f)
    json.dump(log, open(f"{a.out}/_log.json", "w", encoding="utf-8"), indent=1, ensure_ascii=False)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--audition", action="store_true")
    p.add_argument("--crowd", action="store_true")
    p.add_argument("--takes", type=int, default=5)
    p.add_argument("--batch", type=int, default=1)
    p.add_argument("--only")
    p.add_argument("--force", action="store_true")
    p.add_argument("--out", default=HERE)
    a = p.parse_args()
    (audition if a.audition else crowd if a.crowd else record)(a, Booth())
