"""Sculpted high-density companions to silver-white Valhara (EmberHound & StarOwl).
Metres, +Z forward. Preserves all joint names for RiftSentinel.gd & regenerates supersampled portraits.
"""
from math import cos, sin, tau
from pathlib import Path
from PIL import Image, ImageDraw
from faceted_glb import Joint, add, sub, lerp, dot, norm, write_glb

ROOT = Path(__file__).resolve().parents[1] / 'splatblade_godot/assets'
VOID, MAIL, SHADE, PLATE, SCALE, GOLD, CRYSTAL, LIGHT = range(8)


def create(bird):
    # Harmonized astral-silver / deep-obsidian / molten-gilt palettes matching Valhara's high-grade finish
    palette = [
        '070c1e', '18203c', '383268', '6662a6', 'dce8ff', 'ebd08c', '9586ff', 'd2f4ff'
    ] if bird else [
        '100a18', '261b30', '6c242d', 'a83c32', 'dfb084', 'f5cf7e', 'ff7238', 'ffe89c'
    ]
    joints = []

    def piece(title, pivot, parent=None):
        return Joint(palette, joints, title, pivot, parent)

    body = piece("Heart", (0, 0.90, 0) if bird else (0, 0.56, 0))
    if bird:
        # Sleek sculpted owl torso + layered frost-silver breast cuirass
        body.tube(
            [(0, 0.36, -0.16), (0, 0.62, -0.06), (0, 0.86, 0.01), (0, 1.09, 0.02), (0, 1.22, 0.01)],
            [0.036, (0.20, 0.17), (0.28, 0.24), (0.29, 0.27), 0.18],
            [SHADE, MAIL, PLATE, SCALE], 14,
        )
        for j in range(4):
            body.plate(
                (0, 1.11 - j * 0.088, 0.242 - j * 0.012),
                (0, 0.64 - j * 0.086, 0.135 - j * 0.018),
                0.238 - j * 0.022, 0.086,
                [SCALE, PLATE, SHADE, PLATE][j], trim=GOLD,
            )
        # Astral chest core gem + ring collar
        body.stone((0, 0.95, 0.322), (0.075, 0.148, 0.056), LIGHT, 10)
        body.tube(
            [(cos(i * tau / 18) * 0.115, 0.95 + sin(i * tau / 18) * 0.155, 0.305) for i in range(19)],
            [0.015] * 19, GOLD, 6, guide=(0, 0, 1), subdiv=1,
        )
        # Layered 7-feather tail fan
        for k in range(-3, 4):
            body.plate(
                (k * 0.044, 0.77, -0.09),
                (k * 0.145, 0.13 + 0.048 * abs(k), -0.49 - 0.02 * (3 - abs(k))),
                0.078, 0.042, CRYSTAL if k % 2 == 0 else PLATE, trim=SCALE,
            )
        head = piece("Mask", (0, 1.12, 0.06), body)
        head.stone((0, 1.31, 0.116), (0.286, 0.268, 0.238), [SHADE, MAIL, PLATE, SCALE], 14)
        # Curved gilded beak + tall crystal forehead diadem
        head.plate((0, 1.372, 0.345), (0, 1.065, 0.442), 0.078, 0.078, GOLD)
        head.plate((0, 1.79, 0.042), (0, 1.292, 0.365), 0.092, 0.058, CRYSTAL, trim=SCALE)
        head.stone((0, 1.485, 0.312), (0.042, 0.074, 0.036), LIGHT, 8)
    else:
        # Muscular sculpted hound torso with smooth spine curvature
        body.tube(
            [(0, 0.46, -0.50), (0, 0.54, -0.34), (0, 0.55, -0.12), (0, 0.66, 0.24), (0, 0.72, 0.42)],
            [(0.13, 0.17), (0.272, 0.248), (0.198, 0.214), (0.324, 0.332), (0.168, 0.204)],
            [PLATE, SHADE, MAIL, PLATE], 14,
        )
        # Seven overlapping gilded dorsal plates along the spine
        for j in range(7):
            body.plate(
                (0, 0.89 - j * 0.038, 0.37 - j * 0.102),
                (0, 1.12 - j * 0.056, 0.04 - j * 0.106),
                0.165 - j * 0.008, 0.088,
                PLATE if j % 2 == 0 else SHADE, face=(0, 1, 0), trim=GOLD,
            )
        # Glowing molten chest core
        body.stone((0, 0.63, 0.46), (0.11, 0.13, 0.07), LIGHT, 10)
        tail = piece("Tail", (0, 0.59, -0.396), body)
        tail.tube(
            [(0, 0.59, -0.396), (0, 0.47, -0.69), (0.07, 0.46, -0.90), (0.21, 0.63, -1.02), (0.28, 0.90, -1.16)],
            [0.108, 0.104, 0.084, 0.054, 0.006],
            [SHADE, PLATE, GOLD, CRYSTAL], 10,
        )
        tail.plate((0.18, 0.59, -0.99), (0.34, 1.02, -1.24), 0.092, 0.055, CRYSTAL, trim=GOLD)

        head = piece("Mask", (0, 0.803, 0.291), body)
        head.stone((0, 0.925, 0.452), (0.270, 0.268, 0.302), [VOID, MAIL, SHADE, PLATE], 14)
        head.tube(
            [(0, 0.922, 0.505), (0, 0.850, 0.725), (0, 0.854, 0.855)],
            [0.192, (0.146, 0.118), (0.100, 0.064)],
            [SHADE, VOID], 12,
        )
        head.stone((0, 0.856, 0.858), (0.096, 0.062, 0.056), VOID, 10)
        head.plate((0, 0.915, 0.765), (0, 0.848, 0.905), 0.048, 0.026, GOLD, face=(0, 0.65, 0.76))
        head.plate((0, 1.225, 0.338), (0, 0.942, 0.835), 0.106, 0.080, PLATE, trim=GOLD)
        jaw = piece("Jaw", (0, 0.758, 0.496), head)
        jaw.tube(
            [(0, 0.758, 0.496), (0, 0.715, 0.746), (0, 0.744, 0.832)],
            [0.138, (0.142, 0.064), (0.082, 0.034)],
            [MAIL, PLATE], 10,
        )

    for label, sign in [('L', 1), ('R', -1)]:
        def p(x, y, z):
            return (x * sign, y, z)

        if bird:
            head.stone(p(0.121, 1.307, 0.310), (0.120, 0.118, 0.068), VOID, 10)
            head.stone(p(0.127, 1.313, 0.369), (0.070, 0.049, 0.036), LIGHT, 10)
            head.stone(p(0.126, 1.316, 0.398), (0.019, 0.050, 0.014), VOID, 8)
            head.plate(p(0.034, 1.321, 0.391), p(0.262, 1.422, 0.364), 0.040, 0.035, GOLD)
            head.plate(p(0.035, 1.297, 0.370), p(0.252, 1.212, 0.308), 0.045, 0.026, SCALE)
            # Swept twin ear-tuft crests
            head.plate(p(0.070, 1.435, 0.320), p(0.395, 1.795, -0.075), 0.064, 0.046, PLATE, trim=SCALE)
            head.plate(p(0.014, 1.350, 0.395), p(0.455, 1.705, -0.022), 0.088, 0.056, SCALE, trim=GOLD)
            head.plate(p(0.086, 1.313, 0.311), p(0.315, 0.995, 0.105), 0.092, 0.050, PLATE, trim=GOLD)

            wing = piece("Wing" + label, p(0.216, 1.016, 0.01), body)
            wing.tube(
                [p(0.216, 1.016, 0.01), p(0.515, 1.315, 0.002), p(0.92, 1.39, -0.19)],
                [0.120, 0.088, 0.025], [PLATE, GOLD], 10,
            )
            # 9 layered primary + secondary starlight feathers
            for j in range(9):
                u = j / 8.0
                a = p(0.315 + 0.56 * u, 1.135 + 0.22 * u, -0.15 * u)
                b = p(0.395 + 0.88 * u, 0.52 + 0.72 * u, -0.44 - 0.04 * u)
                wing.plate(a, b, 0.088, 0.044, CRYSTAL if j % 2 == 1 else PLATE, trim=SCALE)
                wing.plate(add(a, (0, 0.058, 0.036)), add(lerp(a, b, 0.56), (0, 0, 0.078)), 0.072, 0.048, SCALE if j % 2 else SHADE)
                wing.plate(add(a, (0, 0.026, 0.068)), add(lerp(a, b, 0.86), (0, 0, 0.096)), 0.022, 0.018, GOLD if j % 2 == 0 else LIGHT)
            wing.plate(p(0.26, 1.04, 0.06), p(0.72, 1.56, -0.07), 0.108, 0.062, SCALE, trim=GOLD)
        else:
            # Glowing eyes & sculpted armored cheek plates
            head.stone(p(0.181, 0.952, 0.662), (0.062, 0.038, 0.062), LIGHT, 10)
            head.plate(p(0.070, 0.962, 0.758), p(0.266, 1.052, 0.609), 0.036, 0.044, VOID, face=p(0.55, 0.1, 0.98))
            head.plate(p(0.142, 0.887, 0.740), p(0.355, 0.818, 0.490), 0.046, 0.050, SCALE, face=p(0.53, 0.1, 0.98))
            head.plate(p(0.140, 0.912, 0.724), p(0.268, 0.970, 0.590), 0.026, 0.048, GOLD, face=p(0.71, 0.11, 0.69))
            head.plate(p(0.140, 0.892, 0.737), p(0.248, 1.036, 0.468), 0.054, 0.026, LIGHT, face=p(0.73, 0.11, 0.64))
            # Swept gilded horns & twin fangs
            head.plate(p(0.102, 1.018, 0.691), p(0.455, 1.285, 0.165), 0.100, 0.076, GOLD, face=p(0.66, 0.51, 0.57))
            head.tube(
                [p(0.162, 1.079, 0.435), p(0.258, 1.305, 0.205), p(0.382, 1.488, 0.045)],
                [0.108, 0.072, 0.006], [GOLD, CRYSTAL], 10,
            )
            head.tube([p(0.114, 0.828, 0.750), p(0.118, 0.652, 0.756)], [0.048, 0.004], GOLD, 8)
            # Layered blazing mane plates (5 rows on cheeks + 5 flank plates)
            for j in range(5):
                head.plate(
                    p(0.215, 1.035 - 0.062 * j, 0.55 - 0.015 * j),
                    p(0.435, 1.055 - 0.118 * j, 0.10 - 0.025 * j),
                    0.082, 0.048, CRYSTAL if j in (0, 2) else PLATE, face=p(0.91, 0.08, 0.38), trim=GOLD,
                )
            for j in range(5):
                body.plate(
                    p(0.215, 0.865 - j * 0.044, 0.30 - j * 0.135),
                    p(0.355, 0.60 - j * 0.046, -0.09 - j * 0.125),
                    0.138, 0.064, PLATE if j % 2 == 0 else SHADE, face=p(0.95, 0.28, 0.0), trim=GOLD,
                )
            for name, z in [('Fore', 0.274), ('Hind', -0.315)]:
                fore = z > 0
                leg = piece(name + label, p(0.22, 0.59, z), body)
                knee = p(0.257, 0.298, z + (-0.081 if fore else 0.083))
                leg.tube([p(0.219, 0.633, z), knee, p(0.265, 0.11, z + 0.01)], [0.132, 0.088, 0.074], [SHADE, MAIL], 10)
                leg.stone(p(0.256, 0.51, z), (0.156, 0.215, 0.158), [PLATE, SHADE, PLATE, GOLD], 10)
                leg.plate(p(0.265, 0.455, z + 0.125), p(0.269, 0.138, z + 0.135), 0.106, 0.050, PLATE, trim=GOLD)
                leg.stone(p(0.26, 0.082, z + 0.081), (0.118, 0.084, 0.150), MAIL, 10)
                for k in range(-1, 2):
                    leg.tube([p(0.26 + 0.062 * k, 0.107, z + 0.17), p(0.26 + 0.076 * k, 0.036, z + 0.295)], [0.042, 0.005], GOLD, 8)
    return joints


def portrait(joints, bird, path):
    """Supersampled (1024->256) smooth-shaded bust portrait matching the upgraded 3D meshes."""
    theta = 0.21 if bird else 0.41
    scale = 980 if bird else 810
    center = (0, 1.29, 0.16) if bird else (0, 0.99, 0.435)
    key_dir = norm((-0.38, 0.72, 0.58))
    rim_dir = norm((0.68, 0.35, -0.64))
    faces = []
    for piece in joints:
        if piece.name not in ['Mask', 'Jaw']:
            continue
        for i in range(0, len(piece.indices), 3):
            tri = piece.indices[i:i + 3]
            projected = []
            for j in tri:
                x, y, z = sub(add(piece.pivot, piece.positions[j]), center)
                a = x * cos(theta) - z * sin(theta)
                b = z * cos(theta) + x * sin(theta)
                projected.append((512 + a * scale, 512 - (y - b * 0.159) * scale, b + y * 0.159))
            n_avg = norm(add(add(piece.normals[tri[0]], piece.normals[tri[1]]), piece.normals[tri[2]]))
            key = max(0.0, dot(n_avg, key_dir))
            rim = max(0.0, dot(n_avg, rim_dir))
            shade = 0.42 + 0.68 * key + 0.28 * (rim ** 1.6)
            base_c = piece.colors[tri[0]]
            rgb = tuple(min(255, int(255 * (c ** (1.0 / 2.2)) * shade)) for c in base_c)
            faces.append((sum(v[2] for v in projected), [v[:2] for v in projected], rgb))
    img = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for _, triangle, color in sorted(faces):
        draw.polygon(triangle, fill=color)
    img.resize((256, 256), Image.Resampling.LANCZOS).save(path)


if __name__ == '__main__':
    for bird, name in enumerate(['rift_hound', 'rift_owl']):
        pieces = create(bird)
        write_glb(ROOT / 'props' / (name + '.glb'), pieces, 'SplatBlade ' + name + ' v2')
        portrait(pieces, bird, ROOT / 'portraits' / ('portrait_' + name + '.png'))
