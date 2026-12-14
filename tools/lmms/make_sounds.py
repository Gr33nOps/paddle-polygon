"""Makes every sound in the game with LMMS.

Each sound is an LMMS project (tools/lmms/projects/<name>.mmp) built only
from LMMS's own instruments and effects: TripleOscillator (glassy sine and
triangle tones), Kicker (pitch sweeps, clicks and soft thumps) and the CAPS
Plate reverb that ships with LMMS. The projects open in LMMS as normal, so
any sound can be tweaked there by hand.

This script writes the projects, has LMMS render each one
(`lmms render <project>`), then trims the silence LMMS leaves at the end,
fades the tail out smoothly, evens out the loudness and saves
assets/audio/<name>.ogg with ffmpeg.

The sound of the game: clean, glassy and geometric. Everything is tuned to
A major pentatonic (A, B, C#, E, F#), so any sounds that overlap stay in
tune with each other. Hits are short crystal "toks", menus are soft blips,
knockouts fall down the scale and wins climb it.

Run from the project folder (LMMS 1.2 and ffmpeg needed):
    python tools/lmms/make_sounds.py
    python tools/lmms/make_sounds.py paddle wall   # just these
"""

import array
import math
import os
import subprocess
import sys
import tempfile
import wave

LMMS = os.environ.get("LMMS", r"E:\programs\LMMS\lmms.exe")
HERE = os.path.dirname(os.path.abspath(__file__))
PROJECTS = os.path.join(HERE, "projects")
AUDIO = os.path.join(HERE, "..", "..", "assets", "audio")

BPM = 140
TICKS_PER_BAR = 192
SECONDS_PER_TICK = 60.0 / BPM / 48.0

# A major pentatonic, by name -> MIDI-style key (LMMS: 57 is A4, 440 Hz).
A4, B4, CS5, E5, FS5 = 57, 59, 61, 64, 66
A5, B5, CS6, E6, FS6 = 69, 71, 73, 76, 78
A6, CS7, E7 = 81, 85, 88
A3, E4, A2 = 45, 52, 33

SINE, TRIANGLE, SAW, SQUARE, MOOG, EXP, NOISE = 0, 1, 2, 3, 4, 5, 6
# How oscillator 1 shapes 2, and 2 shapes 3.
PM, AM, MIX, SYNC, FM = 0, 1, 2, 3, 4


def ticks(ms):
    return max(1, round(ms / 1000.0 / SECONDS_PER_TICK))


def knob_time(seconds):
    """LMMS envelope knobs are 0..2 and mean 5 * value^2 seconds."""
    return round((max(seconds, 0.0) / 5.0) ** 0.5, 4)


# --- building blocks ------------------------------------------------------------

def envelope(tag, attack=0.0, hold=0.0, decay=0.1, sustain=0.0, release=0.05, amount=1.0):
    # sustain is the level held after the decay: 0 fades to silence.
    return (f'<{tag} amt="{amount}" att="{knob_time(attack)}" hold="{knob_time(hold)}" '
            f'dec="{knob_time(decay)}" sustain="{sustain}" rel="{knob_time(release)}" '
            'pdel="0" lpdel="0" latt="0" lamt="0" lspd="0.1" lshp="0" x100="0" ctlenvamt="0" '
            'lspd_numerator="4" lspd_denominator="4" syncmode="0" userwavefile=""/>')


def plate(blend, tail=0.6, damping=0.4, bandwidth=0.75):
    return ('<effect name="ladspaeffect" on="1" wet="1" gate="0" autoquit="8000" '
            'autoquit_numerator="4" autoquit_denominator="4" syncmode="0">'
            '<ladspacontrols ports="4">'
            f'<port02 data="{bandwidth}"/><port03 data="{tail}"/>'
            f'<port04 data="{damping}"/><port05 data="{blend}"/>'
            '</ladspacontrols><key><attribute name="file" value="caps"/>'
            '<attribute name="plugin" value="Plate2x2"/></key></effect>')


def triple(oscillators, mod1=MIX, mod2=MIX):
    """oscillators: up to three (wave, semitones, volume 0..100, cents)."""
    oscillators = list(oscillators) + [(SINE, 0, 0, 0)] * (3 - len(oscillators))
    parts = []
    for index, (wave_type, coarse, volume, cents) in enumerate(oscillators):
        parts.append(f'wavetype{index}="{wave_type}" coarse{index}="{coarse}" vol{index}="{volume}" '
                     f'finel{index}="{cents}" finer{index}="{-cents}" pan{index}="0" '
                     f'phoffset{index}="0" stphdetun{index}="0" userwavefile{index}=""')
    return (f'<instrument name="tripleoscillator"><tripleoscillator {" ".join(parts)} '
            f'modalgo1="{mod1}" modalgo2="{mod2}" modalgo3="2"/></instrument>')


def kicker(start_hz, end_hz, decay_ms, click=0.0, noise=0.0, dist=0.0, slope=0.06, env=0.16, gain=1.0):
    return ('<instrument name="kicker"><kicker version="1" '
            f'startfreq="{start_hz}" endfreq="{end_hz}" decay="{decay_ms}" '
            f'click="{click}" noise="{noise}" dist="{dist}" distend="{dist}" '
            f'slope="{slope}" env="{env}" gain="{gain}" startnote="0" endnote="0" '
            'decay_numerator="4" decay_denominator="4" syncmode="0"/></instrument>')


def track(name, instrument, notes, volume=100, amp=None, cutoff=None, effects=""):
    """notes: (start ms, length ms, key, velocity 0..100)."""
    amp = amp or envelope("elvol", decay=0.2)
    if cutoff:
        hz, resonance, sweep = cutoff
        filter_data = f'ftype="0" fcut="{hz}" fres="{resonance}" fwet="1"'
        cut = envelope("elcut", decay=sweep, amount=0.5)
    else:
        filter_data = 'ftype="0" fcut="14000" fres="0.5" fwet="0"'
        cut = envelope("elcut", amount=0)
    note_xml = "".join(
        f'<note pos="{ticks(start) if start else 0}" len="{ticks(length)}" key="{key}" vol="{velocity}" pan="0"/>'
        for start, length, key, velocity in notes)
    fx = f'<fxchain enabled="1" numofeffects="{effects.count("<effect ")}">{effects}</fxchain>'
    return (f'<track type="0" name="{name}" muted="0" solo="0">'
            f'<instrumenttrack vol="{volume}" pan="0" pitch="0" pitchrange="1" fxch="0" basenote="57" usemasterpitch="1">'
            f'{instrument}<eldata {filter_data}>{amp}{cut}{envelope("elres", amount=0)}</eldata>'
            '<chordcreator chord="0" chordrange="1" chord-enabled="0"/>'
            '<arpeggiator arp="0" arprange="1" arptime="100" arpgate="100" arpdir="0" arpmode="0" '
            'arp-enabled="0" arptime_numerator="4" arptime_denominator="4" syncmode="0"/>'
            f'{fx}</instrumenttrack>'
            f'<pattern type="1" name="{name}" pos="0" len="{TICKS_PER_BAR * 2}" muted="0" steps="16">{note_xml}</pattern>'
            '</track>')


def project(tracks):
    return ('<?xml version="1.0"?>\n<!DOCTYPE lmms-project>\n'
            '<lmms-project version="1.0" creator="LMMS" creatorversion="1.2.2" type="song">'
            f'<head bpm="{BPM}" mastervol="100" masterpitch="0" timesig_numerator="4" timesig_denominator="4"/>'
            '<song><trackcontainer type="song">' + "".join(tracks) + '</trackcontainer></song></lmms-project>\n')


# --- the sounds -------------------------------------------------------------------
# Each: tracks, peak level (dBFS) and the longest it may be (seconds).

def glass(decay=0.14, release=0.06):
    """A glassy tone: sine with a quiet sine two octaves and a fifth up."""
    return triple([(SINE, 0, 100, 0), (SINE, 19, 28, 0), (TRIANGLE, 12, 22, 4)])


SOUNDS = {
    # A ball off a paddle: a crystal "tok" with a quick click on top.
    "paddle": ([
        track("tok", glass(), [(0, 60, A5, 100)], amp=envelope("elvol", decay=0.16, release=0.08), effects=plate(0.06, tail=0.25)),
        track("click", kicker(2400, 700, 28, click=0.5), [(0, 30, A4, 70)], volume=60),
    ], -2.0, 0.4),
    # A ball off a corner or side: lighter and higher.
    "wall": ([
        track("tink", triple([(TRIANGLE, 0, 100, 0), (SINE, 24, 30, 0)]), [(0, 40, E6, 100)],
              amp=envelope("elvol", decay=0.09, release=0.05), effects=plate(0.05, tail=0.2)),
    ], -4.0, 0.3),
    # A player is out and the court folds: three glass notes falling, over a thump.
    "point": ([
        track("fold", glass(), [(0, 70, E6, 100), (75, 70, CS6, 92), (150, 140, A5, 88)],
              amp=envelope("elvol", decay=0.22, release=0.12), effects=plate(0.2, tail=0.45)),
        track("thump", kicker(170, 45, 260, dist=0.1), [(0, 200, A2, 100)], volume=95),
    ], -2.0, 1.2),
    # Someone won: a bright climb up the scale that rings out.
    "win": ([
        track("climb", glass(), [(i * 85, 90, key, 92 + i) for i, key in enumerate([A4, CS5, E5, A5, CS6, E6])]
              + [(520, 700, A6, 90)],
              amp=envelope("elvol", decay=0.5, sustain=0.0, release=0.4), effects=plate(0.3, tail=0.55)),
        track("chord", triple([(TRIANGLE, 0, 100, 0), (TRIANGLE, 0, 70, 8), (SINE, 12, 40, 0)]),
              [(520, 650, A4, 70), (520, 650, CS5, 62), (520, 650, E5, 62)],
              amp=envelope("elvol", attack=0.02, decay=0.7, release=0.5), cutoff=(3200, 0.3, 0.6), effects=plate(0.3, tail=0.55)),
    ], -2.0, 2.6),
    # Mute on/off: a tiny click.
    "ui": ([
        track("click", kicker(3000, 1400, 30, click=0.6), [(0, 30, A5, 100)]),
    ], -8.0, 0.12),
    # Moving the highlight between menu buttons: a soft high blip.
    "nav": ([
        track("blip", triple([(SINE, 0, 100, 0), (TRIANGLE, 12, 25, 0)]), [(0, 30, E6, 100)],
              amp=envelope("elvol", decay=0.06, release=0.03)),
    ], -8.0, 0.15),
    # Pressing a menu button: two notes up.
    "confirm": ([
        track("up", glass(), [(0, 45, A5, 90), (55, 70, E6, 100)],
              amp=envelope("elvol", decay=0.12, release=0.06), effects=plate(0.1, tail=0.3)),
    ], -5.0, 0.45),
    # Going back: the same two notes, down and softer.
    "back": ([
        track("down", glass(), [(0, 45, E6, 85), (55, 70, A5, 80)],
              amp=envelope("elvol", decay=0.12, release=0.06), cutoff=(4200, 0.2, 0.2), effects=plate(0.08, tail=0.3)),
    ], -7.0, 0.45),
    # A swing in the 1v1 final: a short rising zip with a breath of noise.
    "swing": ([
        track("zip", kicker(320, 1500, 140, noise=0.3, slope=0.3, env=0.3), [(0, 90, A4, 100)]),
    ], -6.0, 0.25),
    # A swing that missed: a dull low "thup".
    "whiff": ([
        track("thup", kicker(260, 110, 110, noise=0.2), [(0, 80, A3, 100)]),
    ], -8.0, 0.25),
    # A match starts as the court spins in: a quick shimmering run up.
    "start": ([
        track("run", glass(), [(i * 42, 70, key, 80 + i * 2) for i, key in enumerate([A4, B4, CS5, E5, FS5, A5, B5, CS6, E6])]
              + [(400, 380, A6, 92)],
              amp=envelope("elvol", decay=0.18, release=0.12), effects=plate(0.25, tail=0.5)),
        track("swell", triple([(TRIANGLE, 0, 100, 0), (TRIANGLE, 0, 80, 10), (TRIANGLE, 7, 50, 0)]),
              [(0, 450, A3, 70)], amp=envelope("elvol", attack=0.35, decay=0.3, sustain=0.6, release=0.3),
              cutoff=(900, 0.3, 0.4), effects=plate(0.25, tail=0.5)),
    ], -3.0, 1.6),
    # Big screen changes (the triangle shatter): glass falling apart.
    "shatter": ([
        track("shards", glass(), [(i * 28, 60, key, 95 - i * 5) for i, key in enumerate([E7, CS7, A6, FS6, E6, CS6, B5, A5])],
              amp=envelope("elvol", decay=0.11, release=0.08), effects=plate(0.22, tail=0.45)),
        track("air", triple([(NOISE, 0, 100, 0)]), [(0, 260, A4, 70)],
              amp=envelope("elvol", attack=0.01, decay=0.3, release=0.1), cutoff=(7000, 0.4, 0.3), volume=35),
    ], -5.0, 1.1),
    # Someone joined the room: a round little pop.
    "join": ([
        track("pop", kicker(900, 380, 45, click=0.2), [(0, 45, A5, 100)], volume=80),
        track("ring", glass(), [(20, 60, CS6, 90)], amp=envelope("elvol", decay=0.14, release=0.06), effects=plate(0.1, tail=0.3)),
    ], -6.0, 0.45),
}


# --- rendering ----------------------------------------------------------------------

def read_wav(path):
    with wave.open(path, "rb") as source:
        channels, width, rate = source.getnchannels(), source.getsampwidth(), source.getframerate()
        frames = source.readframes(source.getnframes())
    if width != 2:
        raise SystemExit(f"expected 16-bit audio from LMMS, got {width * 8}-bit")
    samples = array.array("h", frames)
    return samples, channels, rate


def finish(samples, channels, rate, peak_db, longest):
    """Trims silence before and after, fades the end out, sets the peak level.

    The sound ends where it has died away to -55 dB, or at `longest`, and
    the last part (a third of it, at least 60 ms) fades smoothly to nothing
    on a cosine curve, so no sound stops with a click or a cut-off ring.
    """
    frames = len(samples) // channels
    loudest = max(abs(s) for s in samples) or 1

    def level(i):
        return max(abs(samples[i * channels + c]) for c in range(channels))

    loud = [i for i in range(frames) if level(i) > loudest * 0.0018]  # -55 dB
    if not loud:
        raise SystemExit("LMMS rendered silence")
    start = max(loud[0] - int(rate * 0.002), 0)
    end = min(loud[-1] + int(rate * 0.03), frames, start + int(rate * longest))
    peak = max(abs(s) for s in samples[start * channels:end * channels]) or 1
    gain = (10 ** (peak_db / 20.0)) * 32767 / peak
    fade = max(int(rate * 0.06), (end - start) // 3)
    out = []
    for i in range(start, end):
        left = (end - i) / fade
        tail = 1.0 if left >= 1.0 else 0.5 - 0.5 * math.cos(math.pi * left)
        for c in range(channels):
            out.append(int(max(-32767, min(32767, samples[i * channels + c] * gain * tail))))
    return array.array("h", out)


def write_wav(path, samples, channels, rate):
    with wave.open(path, "wb") as target:
        target.setnchannels(channels)
        target.setsampwidth(2)
        target.setframerate(rate)
        target.writeframes(samples.tobytes())


def make(name):
    tracks, peak_db, longest = SOUNDS[name]
    os.makedirs(PROJECTS, exist_ok=True)
    project_path = os.path.join(PROJECTS, name + ".mmp")
    with open(project_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(project(tracks))
    with tempfile.TemporaryDirectory() as scratch:
        raw = os.path.join(scratch, "raw.wav")
        subprocess.run([LMMS, "render", project_path, "-f", "wav", "-o", raw, "-s", "44100", "-i", "sincbest"],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        samples, channels, rate = read_wav(raw)
        clean = os.path.join(scratch, "clean.wav")
        write_wav(clean, finish(samples, channels, rate, peak_db, longest), channels, rate)
        target = os.path.abspath(os.path.join(AUDIO, name + ".ogg"))
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", clean, "-c:a", "libvorbis", "-q:a", "6", target], check=True)
    print(f"{name}: {os.path.getsize(target)} bytes")


if __name__ == "__main__":
    for sound_name in sys.argv[1:] or SOUNDS:
        make(sound_name)
