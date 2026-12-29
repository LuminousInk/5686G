"""Pack original maps in BC3 layers. Repeated UVs never bleed onto another map."""
from hashlib import sha256
from io import BytesIO

from PIL import Image


class Sheets:
    def __init__(self, cache=None):
        self.raw, self.numbers, self.pairs = [], {}, {}
        self.cache = cache

    def add(self, data):
        key = sha256(data).digest()
        if key not in self.numbers:
            self.numbers[key] = len(self.raw)
            self.raw.append(data.tobytes())
        return self.numbers[key]

    def pair(self, normal, pbr):
        key = sha256(normal).digest(), sha256(pbr).digest()
        if key not in self.pairs:
            self.pairs[key] = len(self.raw)
            self.raw.extend((normal.tobytes(), pbr.tobytes()))
        return self.pairs[key]

    def layers(self):
        for data in self.raw:
            key = sha256(data).hexdigest()
            path = self.cache / (key + ".bc3") if self.cache else None
            if path and path.exists():
                yield path.read_bytes()
                continue
            src = Image.open(BytesIO(data)).convert("RGBA")
            payload = bytearray()
            for i in range(10):
                side = 512 >> i
                out = BytesIO()
                img = src.resize((side, side), Image.Resampling.LANCZOS)
                img.save(out, format="DDS", pixel_format="DXT5")
                payload.extend(out.getvalue()[128:])
            assert len(payload) == 349552
            if path:
                path.write_bytes(payload)
            yield bytes(payload)
