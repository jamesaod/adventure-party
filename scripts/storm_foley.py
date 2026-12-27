"""Compile local pack WAVs for Stormbloom. No archive is modified or extracted to disk."""
from contextlib import ExitStack
from pathlib import Path
import hashlib
import os
import sqlite3
import struct
import zipfile

import numpy as np

RATE = 24000
LIBRARY = Path(os.environ.get("STORM_SOUND_LIBRARY", "H:/Sound Library"))


def decode(raw):
    """Downmix integer PCM, including the 24-bit chain-mail source."""
    if raw[:4] != b"RIFF" or raw[8:12] != b"WAVE":
        raise ValueError("Expected WAV")
    pos = 12
    while pos + 8 <= len(raw):
        key, n = struct.unpack_from("<4sI", raw, pos)
        pos += 8
        if pos + n > len(raw):
            raise ValueError("Truncated WAV")
        if key == b"fmt ":
            fmt, channels, hz, _, _, bits = struct.unpack_from("<HHIIHH", raw, pos)
            if fmt == 65534:
                fmt = struct.unpack_from("<H", raw, pos+24)[0]
        if key == b"data":
            if fmt != 1 or bits not in (16, 24, 32):
                raise ValueError(f"Unsupported WAV {fmt}/{bits}")
            if bits == 24:
                y = np.frombuffer(raw, np.uint8, n, pos).reshape(-1, 3).astype(np.int32)
                x = (y[:, 2] << 24) + (y[:, 1] << 16) + (y[:, 0] << 8)
            else:
                x = np.frombuffer(raw[pos:pos+n], "<i" + str(bits//8))
            return x.reshape(-1, channels).mean(axis=1), hz
        pos += n + n % 2
    raise ValueError("No audio data")


def prepare(x, hz, duration, trim=True):
    x = x - np.mean(x)
    if trim:
        # Retain a few milliseconds of attack before the first transient.
        onset = np.flatnonzero(abs(x) > abs(x).max() * .045)[0]
        x = x[max(0, onset - hz//200):]
    x = x[:round(hz * duration)]
    if hz > RATE:
        k = np.arange(-64, 65)
        kernel = np.sinc(k * (.88 * RATE/hz)) * np.blackman(len(k))
        x = np.convolve(x, kernel/kernel.sum(), "same")
    x = np.interp(np.arange(0, len(x), hz/RATE), np.arange(len(x)), x)
    fade = min(len(x)//3, int(RATE * (.12 if not trim else .035)))
    x[:24] *= np.linspace(0, 1, 24)
    x[-fade:] *= np.linspace(1, 0, fade)
    # Match short-term energy while retaining headroom for simultaneous steps.
    blocks = x[:len(x)//960*960].reshape(-1, 960)
    rms = np.sqrt(np.mean(blocks**2, axis=1)).max()
    return x * min(.17/rms, .78/abs(x).max())


def compile_sounds(write):
    sounds, sources = {}, {}
    cache = {}
    with ExitStack() as stack:
        db = sqlite3.connect((LIBRARY/"Catalog/library.sqlite3").as_uri()+"?mode=ro", uri=True)
        stack.callback(db.close)

        def take(group, pack, pattern, seconds, trim=True):
            rows = db.execute("SELECT archive,member FROM assets WHERE pack=? AND ext='.wav' "
                              "AND name LIKE ? ORDER BY size DESC", (pack, pattern)).fetchall()
            if not rows:
                raise ValueError(f"Missing {pack} / {pattern}")
            archive, member = rows[0]
            path = LIBRARY/"Archives"/Path(archive).name
            if path not in cache:
                cache[path] = stack.enter_context(zipfile.ZipFile(path))
            raw = cache[path].read(member)
            x = prepare(*decode(raw), seconds, trim)
            if not np.isfinite(x).all() or abs(x).max() < .05:
                raise ValueError(f"Invalid clip {member}")
            key = group + str(sum(k.startswith(group) for k in sounds))
            sounds[key] = write(np.rint(x*32767), "<i2")
            sources[key] = {"archive":path.name,"member":member,"sha256":hashlib.sha256(raw).hexdigest()}

        for i in range(1, 13):
            take("step", "actiongamesoundspack", f"Wood Walk 1-{i}", .39)
        for weight, letters in [("Light","ABCDEFGHIJ"), ("Medium","ABCDEFGJ"), ("Heavy","ABCDEFGHIJ")]:
            for letter in letters:
                take("stone_"+weight.lower(), "fantasygame", f"Fantasy_Game_Footstep_Stone_{weight}_{letter}", .38)
        take("mail", "empiregame", "%Movement_Plate_Chainmail_Knight_Foley", .54)
        for i in (1, 2):
            take("boots", "apocalypticgame", f"%Clothing_Leather_Drop_{i}", .53)
        for i in ("07", "10", "05"):
            take("creak", "rpgdungeonsoundspack", "Wood Creak "+i, .73)
        take("linen", "medievalfantasyrpgsoundeffectslibrary", "%004293%", 1.14)
        take("cup", "medievalfantasyrpgsoundeffectslibrary", "Beer Handling%005561%", .52)
        # One complete breath at a time, clipped in a quiet interval.
        take("breath_m", "humanvocalsvol1", "Hero_Erik_Breathing_Idle_Loop", 2.52, False)
        take("breath_f", "humanvocalsvol2", "NPC_Lily_Breathing_Idle_Loop", 4.32, False)
    return sounds, sources


def compile_voices(write):
    """Keep one natural delivery per phrase and voice. Trim only outer silence."""
    import re
    cast = ["Alex","Olivia","Ruby","Erik","Ryan","Arthur","Chloe","Justin"]
    phrases = ["Hi","Hey","Hello","Good_Day","Good_Morning","Good_Afternoon","Good_Evening",
               "Good_To_See_You","How_Are_You","Very_Well","Thanks","Well_Met","See_You_Soon","Goodbye"]
    result, sources = {}, {}
    with ExitStack() as stack:
        db = sqlite3.connect((LIBRARY/"Catalog/library.sqlite3").as_uri()+"?mode=ro", uri=True)
        stack.callback(db.close)
        records = db.execute("SELECT archive,member,name FROM assets WHERE pack='herocharactersbundle' "
                             "AND ext='.wav' ORDER BY name").fetchall()
        archive = LIBRARY/"Archives"/Path(records[0][0]).name
        bundle = stack.enter_context(zipfile.ZipFile(archive))
        for voice in cast:
            result[voice] = {}
            for phrase in phrases:
                key = f"Hero_{voice}_{phrase}"
                takes = []
                for _, member, name in records:
                    if not name.startswith(key) or not re.fullmatch(key+r"(_\d+)?"+(r"_\(Q\)" if phrase=="How_Are_You" else ""), name):
                        continue
                    raw = bundle.read(member)
                    samples, hz = decode(raw)
                    samples -= samples.mean()
                    voiced = np.flatnonzero(abs(samples) > abs(samples).max()*.009)
                    start = max(0, voiced[0]-hz//40)
                    end = min(len(samples), voiced[-1]+hz//10)
                    takes.append((samples[start:end], hz, member, hashlib.sha256(raw).hexdigest()))
                if not takes:
                    raise ValueError(f"Missing {key}")
                # Keep passing acknowledgments short enough for an answering gesture.
                x, hz, member, digest = min(takes, key=lambda t:len(t[0])/t[1])
                pcm = prepare(x, hz, len(x)/hz, trim=False)
                result[voice][phrase] = write(np.rint(pcm*32767), "<i2")
                sources[key] = {"archive":archive.name,"member":member,"sha256":digest}
    return result, sources
