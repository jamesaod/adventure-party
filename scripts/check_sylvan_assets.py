"""Read-only inventory of the Sylvan source assets. Run from any directory."""
from pathlib import Path
import json
import struct
import sys

ROOT = Path(__file__).resolve().parents[1] / 'native/godot/creator'


def inventory(root=ROOT):
    raw = (root / 'SylvanTunic.bin').read_bytes()
    magic, version, length, chunk, kind = struct.unpack_from('<4sIII4s', raw)
    if (magic, version, length, kind) != (b'glTF', 2, len(raw), b'JSON'):
        raise ValueError('Invalid SylvanTunic GLB header')
    doc = json.loads(raw[20:20 + chunk])
    meshes = {m['name']: m['primitives'] for m in doc['meshes']}
    result = {}
    for prefix in ('', 'Male'):
        for part in ('SylvanTunic', 'SylvanBoots'):
            name = prefix + part
            layers = meshes[name]
            triangles = 0
            mats = []
            for layer in layers:
                attr = layer['attributes']
                if not {'POSITION', 'JOINTS_0', 'WEIGHTS_0'} <= attr.keys():
                    raise ValueError(f'{name} lacks skinned geometry')
                count = doc['accessors'][layer.get('indices', attr['POSITION'])]['count']
                if layer.get('mode', 4) != 4 or count % 3 or count <= 0:
                    raise ValueError(f'{name} has invalid triangle data')
                triangles += count // 3
                mats.append(doc['materials'][layer['material']]['name'])
            if not triangles:
                raise ValueError(f'{name} empty')
            result[name] = {'triangles': triangles, 'materials': mats}
    files = ['SylvanTunic.bin','SylvanHead.bin','SylvanHair.json','SylvanWool.bin']
    files += [f'Sylvan{area}{channel}.bin' for area in ('Leather','Cuff')
              for channel in ('Fiber','Normal','Rough')]
    clips = [f'sylvan_{sex}_{action}.bin' for sex in range(2) for action in range(6)]
    sizes = {name: (root / name).stat().st_size for name in files + clips}
    empty = [name for name, size in sizes.items() if not size]
    if empty:
        raise ValueError(f'Empty assets {empty}')
    return {'equipment': result, 'asset_bytes': {k: sizes[k] for k in files},
            'clip_count': len(clips), 'clip_bytes': sum(sizes[k] for k in clips)}


if __name__ == '__main__':
    try:
        print(json.dumps(inventory(), indent=2))
    except (OSError, ValueError, KeyError, IndexError, struct.error) as error:
        sys.exit(f'Sylvan inventory failed: {error}')
