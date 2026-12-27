"""Compile Stormbloom outdoor audio from the read-only local sound catalogue."""
from contextlib import ExitStack, closing
import hashlib
import json
from pathlib import Path
import re
import sqlite3
import struct
import zipfile

import numpy as np

from storm_foley import LIBRARY, RATE, decode, prepare

OUT = Path(__file__).resolve().parents[1] / "native/godot/storm_ambience.bin"
MEDIEVAL = "medievalfantasyrpgsoundeffectslibrary"
SFX = "gamesfxultimatebundlevol1_part1"


def lowpass(x, hz):
    k = np.arange(-80, 81)
    window = np.sinc(k * (2 * hz / RATE)) * np.blackman(len(k))
    return np.convolve(x, window / window.sum(), "same")


def loop(x, seconds=1.2):
    # Splice across the wrap rather than fading to silence once per cycle.
    n = int(seconds * RATE)
    t = np.linspace(0., np.pi / 2., n)
    return np.concatenate((x[n:-n], x[-n:] * np.cos(t) + x[:n] * np.sin(t)))


def main():
    data = bytearray()
    meta = dict(rate=RATE, clips={}, sources={})
    archives = {}
    with ExitStack() as stack:
        db = stack.enter_context(closing(sqlite3.connect((LIBRARY/"Catalog/library.sqlite3").as_uri()+"?mode=ro", uri=True)))

        def read(pack, pattern, seconds, trim=False):
            row = db.execute("SELECT archive,member FROM assets WHERE pack=? AND ext='.wav' AND name LIKE ? "
                             "ORDER BY size DESC,member LIMIT 1", (pack, pattern)).fetchone()
            if row is None:
                raise ValueError(pattern)
            path = LIBRARY/"Archives"/Path(row[0]).name
            if path not in archives:
                archives[path] = stack.enter_context(zipfile.ZipFile(path))
            raw = archives[path].read(row[1])
            meta["sources"][row[1]] = [path.name, hashlib.sha256(raw).hexdigest()]
            return prepare(*decode(raw), seconds, trim)

        def emit(name, x, looping=False):
            if looping:
                x = loop(x)
                x = x * min(.105 / np.std(x), .74 / abs(x).max())
            if not np.isfinite(x).all() or abs(x).max() > 1 or abs(x).max() < .04:
                raise ValueError(name)
            pcm = np.rint(x*32767).astype("<i2").tobytes()
            meta["clips"][name] = [len(data), len(pcm), looping]
            data.extend(pcm)

        # The quiet portions contain groups talking and handling goods.
        # Leave out the heavy crashes and layer different sections asynchronously.
        work = read(MEDIEVAL, "%[007193]", 48)
        murmur = np.zeros(37*RATE)
        for i, (start, end) in enumerate([(26,34),(41,47),(13,18),(27,32),(42,47),(14,19),(25,34),(41,47),(12,18),(26,34),(43,47)]):
            s = work[start*RATE:end*RATE].copy()
            s *= np.minimum(1.,np.hanning(len(s))*3.)
            offset = i*3*RATE
            murmur[offset:offset+len(s)] += s
        emit("market", lowpass(np.tanh(murmur*4.), 2100), True)
        emit("birds", read(SFX, "Ambience_Forest_Wind_Birds_Dry01", 31), True)
        emit("crickets", read(MEDIEVAL, "%[007206]", 32), True)
        emit("water", lowpass(read(SFX, "Ambience_Nautical_Beach_Seashore_Wet01", 32), 3100), True)
        emit("wings", read("empiregame", "%Flock_Of_Birds_Wings_Fly_Away", 3))
        emit("coins", read("empiregame", "%Coin_Bag_Loot_1", 2.3))
        for i in range(3):
            emit("hammer%d"%i, read(MEDIEVAL, f"%[01635{i+5}]", 1.5))
        hooves = read("empiregame", "%Single_Horse_Hooves_Movement%", 3)
        # Each hoof plant fires its own transient. The wheel bed can stop independently.
        for i, (a, b) in enumerate([(.205,.386),(.635,.815),(1.085,1.268),(1.51,1.697)]):
            strike = hooves[int(a*RATE):int(b*RATE)].copy()
            strike[:100] *= np.linspace(0,1,100)
            strike[-600:] *= np.linspace(1,0,600)
            emit(f"hoof{i}", strike)
        for i in (1,3):
            cart = read("ancientgame", f"Ancient_Game_Wood_Wheel_Wagon_Mechanism_{i}", 10)
            emit("cart%d"%i, cart, True)
        for voice in ["Alex","Olivia","Ruby","Arthur","Erik","Ryan","Justin","Chloe"]:
            for j, phrase in enumerate(["Welcome_Friend","Lets_Trade","Would_You_Like_To_Trade","What_Are_You_Looking_For","Want_To_Trade"]):
                prefix = f"Hero_{voice}_{phrase}"
                names = db.execute("SELECT name FROM assets WHERE pack='herocharactersbundle' AND ext='.wav' "
                                   "AND name LIKE ? ORDER BY name", (prefix+"%",))
                name = next(n for n, in names if re.fullmatch(prefix+r"(_\d+)?(_\(Q\))?", n))
                emit(voice+str(j), read("herocharactersbundle", name, 5., True))
    tail = json.dumps(meta,separators=(",",":")).encode()
    OUT.write_bytes(data + tail + struct.pack("<I",len(tail)))
    print(len(meta["clips"]), "ambient clips,",len(meta["sources"]),"sources,",len(data),"PCM bytes")


if __name__ == "__main__":
    main()
