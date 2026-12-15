"""Build the Frostlake watchtower's keeper in metres (High-Density Smooth Armor v2).
Forward is +Z. Preserves all 19 joint names for FrostWarden.gd IK & animations.
"""
from math import cos, sin, tau
from pathlib import Path
from faceted_glb import Joint, add, lerp, write_glb

VOID, MAIL, DEEP, STEEL, SILVER, EDGE, GLASS, LIT, CLOAK, LINING, GILT, IRIS = range(12)
palette = [
    '050a1e', '18233a', '273d5e', '4e6a92', 'a4c4da', 'e4f6fa',
    '5ec9eb', 'c2ffff', '281e52', '5f4694', 'dfb674', 'bad0ff',
]
parts = []


def limb(name, pivot=(0, 0, 0), parent=None):
    return Joint(palette, parts, name, pivot, parent)


def shard(piece, a, b, size, tint=GLASS):
    piece.tube([a, lerp(a, b, 0.28), lerp(a, b, 0.61), b],
               [size * 0.82, size * 1.02, size * 0.60, 0.004], [STEEL, tint, tint], 8)
    piece.plate(add(a, (0, 0, size * 0.88)), b, size * 0.34, size * 0.36, LIT)


def seal(piece, at, r, count):
    for k in range(count):
        angle = tau * k / count
        p = lambda v: add(at, (cos(angle) * v, sin(angle) * v, 0.005))
        piece.tube([p(r * 0.74), p(r * 1.09)], [0.010, 0.009], GILT, 6, subdiv=1)
    for rad, tone in [(r, SILVER), (r * 0.71, GILT)]:
        piece.tube([add(at, (cos(j * tau / 32) * rad, sin(j * tau / 32) * rad, 0))
                    for j in range(33)], [0.013] * 33, tone, 6, (0, 0, 1), subdiv=1)
    piece.stone(at, (r * 0.50, r * 0.65, r * 0.40), LIT, 10)


hips = limb("Foundation")
hips.tube([(0, 0.73, 0), (0, 0.86, 0), (0, 1.04, 0)], [(0.228, 0.154), (0.289, 0.182), (0.262, 0.158)], MAIL, 14)
for y, m in [(0.878, DEEP), (0.92, GILT), (0.946, STEEL)]:
    hips.tube([(0, y, 0), (0, y + 0.036, 0)], [(0.299, 0.194), (0.301, 0.200)], m, 16)
hips.plate((0, 0.94, 0.205), (0, 0.35, 0.244), 0.136, 0.042, CLOAK, trim=GILT)
hips.plate((0, 0.84, 0.248), (0, 0.47, 0.274), 0.074, 0.028, LINING)
seal(hips, (0, 0.92, 0.212), 0.078, 8)

bust = limb("Cuirass", (0, 0.956, 0), hips)
bust.tube([(0, 0.955, 0), (0, 1.10, 0), (0, 1.33, 0), (0, 1.51, 0), (0, 1.576, 0)],
          [(0.235, 0.149), (0.255, 0.168), (0.394, 0.214), (0.414, 0.229), (0.215, 0.167)],
          [MAIL, DEEP, STEEL, MAIL], 16)
for i in range(3):
    y = 1.035 + i * 0.092
    r = 0.258 + i * 0.029
    bust.tube([(0, y - 0.043, 0), (0, y + 0.032, 0), (0, y + 0.067, 0)],
              [(r, 0.182 + i * 0.01), (r + 0.032, 0.212 + i * 0.01), (r - 0.008, 0.186 + i * 0.01)],
              [DEEP, STEEL], 16)
bust.plate((0, 1.59, 0.205), (0, 1.09, 0.223), 0.308, 0.108, SILVER, trim=EDGE)
bust.plate((0, 1.56, 0.298), (0, 1.166, 0.302), 0.138, 0.044, DEEP, trim=GILT)
seal(bust, (0, 1.387, 0.352), 0.115, 12)
for i in range(3):
    h = 1.53 + i * 0.04
    bust.tube([(0, h, 0), (0, h + 0.078, 0)], [(0.382 - i * 0.035, 0.248), (0.312 - i * 0.028, 0.244)],
              CLOAK if i != 1 else LINING, 16)

head = limb("Visor", (0, 1.605, 0.021), bust)
head.tube([(0, 1.61, 0.038), (0, 1.72, 0.042), (0, 1.965, 0.023), (0, 2.061, 0), (0, 2.136, 0)],
          [(0.128, 0.145), (0.190, 0.187), (0.226, 0.216), (0.196, 0.183), (0.086, 0.098)],
          [MAIL, VOID, STEEL, SILVER], 16)
head.plate((0, 2.17, 0.13), (0, 1.875, 0.288), 0.178, 0.042, SILVER)
head.plate((0, 1.90, 0.278), (0, 1.591, 0.218), 0.042, 0.044, EDGE)
head.plate((0, 2.41, 0.102), (0, 1.962, 0.270), 0.050, 0.046, LIT, trim=EDGE)

for s, label in [(-1, "L"), (1, "R")]:
    def v(x, y, z):
        return s * x, y, z

    head.plate(v(0.009, 1.869, 0.273), v(0.194, 1.945, 0.169), 0.045, 0.018, VOID)
    head.plate(v(0.027, 1.875, 0.294), v(0.176, 1.938, 0.208), 0.024, 0.009, IRIS)
    head.plate(v(0.004, 1.926, 0.288), v(0.245, 2.042, 0.130), 0.064, 0.038, STEEL)
    head.tube([v(0.017, 1.908, 0.287), v(0.142, 1.955, 0.226), v(0.222, 2.026, 0.139)],
              [0.010, 0.016, 0.004], EDGE, 8)
    head.plate(v(0.207, 1.956, 0.139), v(0.062, 1.621, 0.216), 0.085, 0.036, STEEL)
    for j in range(4):
        head.tube([v(0.034 + j * 0.039, 1.848 + j * 0.017, 0.26 - j * 0.021),
                   v(0.03 + j * 0.041, 1.624 + j * 0.025, 0.208 - j * 0.014)],
                  [0.015, 0.011], SILVER if j != 3 else EDGE, 8)
    for i in range(2):
        head.tube([v(0.144, 1.974, 0.085 - i * 0.15), v(0.198 + i * 0.027, 2.088, 0.072 - i * 0.172),
                   v(0.170 + i * 0.12, 2.198, 0.048 - i * 0.184), v(0.205 + i * 0.145, 2.295 - i * 0.026, -0.01 - i * 0.19)],
                  [0.088, 0.069, 0.038, 0.004], [DEEP, SILVER, EDGE], 10)
    head.plate(v(0.21, 2.045, 0.085), v(0.201, 1.707, 0.099), 0.071, 0.054, SILVER, (s * 0.77, 0, 0.49))
    head.stone(v(0.219, 1.924, 0.061), (0.045, 0.088, 0.048), GLASS, 10)

    bust.plate(v(0.416, 1.539, 0.043), v(0.059, 1.192, 0.249), 0.145, 0.070, STEEL, trim=SILVER)
    bust.plate(v(0.40, 1.532, 0.154), v(0.146, 1.327, 0.266), 0.064, 0.022, SILVER)
    for j in range(3):
        bust.tube([v(0.168 + j * 0.033, 1.364 + j * 0.023, 0.288), v(0.291 + j * 0.021, 1.477 + j * 0.018, 0.228)],
                  [0.010, 0.007], GILT if j == 1 else DEEP, 8)

    shoulder = limb("Shoulder" + label, v(0.376, 1.458, 0), bust)
    elbow = v(0.525, 1.083, 0.025)
    wrist = v(0.548, 0.855, 0.312)
    shoulder.tube([v(0.399, 1.464, 0), elbow], [0.135, 0.113], MAIL, 12)
    shoulder.stone(v(0.458, 1.481, 0.012), (0.234, 0.192, 0.244), STEEL, 14)
    for i in range(3):
        y = 1.344 + i * 0.103
        x = 0.491 - i * 0.015
        shoulder.tube([v(x, y, 0), v(x, y + 0.047, 0), v(x - 0.046, y + 0.146, 0)],
                      [(0.238, 0.198), (0.234, 0.214), (0.172, 0.151)],
                      [SILVER if i != 2 else EDGE, DEEP if i == 0 else STEEL], 14)
    shoulder.plate(v(0.432, 1.697, 0.135), v(0.537, 1.296, 0.204), 0.168, 0.102, SILVER, trim=EDGE)
    shoulder.plate(v(0.465, 1.598, 0.247), v(0.517, 1.393, 0.274), 0.070, 0.039, GLASS)
    shoulder.plate(v(0.457, 1.636, 0.231), v(0.524, 1.348, 0.251), 0.096, 0.043, DEEP)
    shoulder.plate(v(0.463, 1.613, 0.266), v(0.522, 1.38, 0.28), 0.052, 0.036, GLASS)
    for y in [1.418, 1.47, 1.522]:
        shoulder.stone(v(0.592, y, 0.226), (0.017, 0.018, 0.014), GILT, 8)
    for k in range(3):
        shard(shoulder, v(0.408 + k * 0.095, 1.59 - k * 0.057, -0.129 + k * 0.069),
              v(0.542 + k * 0.172, 2.00 - k * 0.102, -0.242 + k * 0.059), 0.112 - k * 0.013)

    arm = limb("Gauntlet" + label, elbow, shoulder)
    arm.stone(elbow, (0.134, 0.134, 0.140), MAIL, 12)
    arm.tube([elbow, lerp(elbow, wrist, 0.19), lerp(elbow, wrist, 0.84), wrist],
             [0.153, 0.178, 0.107, 0.110], [SILVER, DEEP, SILVER], 14)
    arm.plate(v(0.579, 1.219, 0.112), v(0.566, 0.876, 0.384), 0.138, 0.088, STEEL, trim=EDGE)
    shard(arm, v(0.611, 1.03, 0.223), v(0.835, 1.312, 0.020), 0.070)

    palm = limb("Hand" + label, wrist, arm)
    palm.stone(v(0.547, 0.779, 0.378), (0.103, 0.107, 0.115), MAIL, 10)
    for j in range(4):
        x = 0.481 + j * 0.043
        palm.tube([v(x, 0.802, 0.41), v(x, 0.744, 0.469), v(x, 0.684, 0.46), v(x, 0.671, 0.406)],
                  [0.033, 0.033, 0.030, 0.021], [SILVER, STEEL, DEEP], 8)
    palm.tube([v(0.475, 0.811, 0.369), v(0.416, 0.743, 0.421), v(0.434, 0.699, 0.457)], [0.042, 0.041, 0.015], STEEL, 8)

    h = v(0.162, 0.842, 0)
    k = v(0.274, 0.461, 0.139)
    a = v(0.32, 0.133, 0.02)
    thigh = limb("Thigh" + label, h, hips)
    shin = limb("Greave" + label, k, thigh)
    foot = limb("Foot" + label, a, shin)
    thigh.tube([h, k], [0.164, 0.116], MAIL, 12)
    thigh.plate(v(0.231, 0.849, 0.161), v(0.265, 0.469, 0.24), 0.125, 0.038, STEEL)
    for i in range(3):
        thigh.plate(v(0.201, 0.982 - i * 0.102, 0.101), v(0.449 + i * 0.023, 0.746 - i * 0.104, 0.146),
                    0.110, 0.064, STEEL if i != 1 else DEEP, trim=SILVER)
    shin.tube([k, lerp(k, a, 0.23), a], [0.107, 0.136, 0.083], [DEEP, STEEL], 12)
    shin.stone(k, (0.134, 0.116, 0.122), DEEP, 12)
    shin.plate(v(0.272, 0.596, 0.194), v(0.277, 0.337, 0.219), 0.125, 0.084, SILVER, trim=EDGE)
    shin.plate(v(0.298, 0.404, 0.201), v(0.329, 0.083, 0.126), 0.100, 0.070, STEEL, trim=SILVER)
    shin.plate(v(0.272, 0.547, 0.261), v(0.277, 0.368, 0.266), 0.056, 0.044, STEEL)
    foot.stone(v(0.338, 0.094, 0.129), (0.134, 0.099, 0.212), [DEEP, MAIL, STEEL, DEEP], 12)
    for i in range(3):
        foot.plate(v(0.341, 0.195 - i * 0.021, 0.059 + i * 0.064), v(0.347, 0.104 - i * 0.011, 0.247 + i * 0.054),
                   0.116, 0.040, STEEL, trim=SILVER)

    # High-density smoothly pleated split cloak (28 x 16 grid, smooth group 0)
    cape = limb("Mantle" + label, v(0.25, 1.535, -0.161), bust)

    def cloth(u, t):
        return v(
            0.029 + u * 0.357 + t * (0.071 + 0.451 * u),
            1.552 - t * (1.375 - 0.17 * u + 0.136 * cos(5.5 * u)),
            -0.134 - 0.49 * t - 0.108 * sin(u * 12.5) * (0.27 + 0.71 * t),
        )

    cu, cv = 28, 16
    for i in range(cu):
        for j in range(cv):
            u0, u1 = i / float(cu), (i + 1) / float(cu)
            t0, t1 = j / float(cv), (j + 1) / float(cv)
            p0, q0, r0, f0 = cloth(u0, t0), cloth(u1, t0), cloth(u0, t1), cloth(u1, t1)
            tone = LINING if i in (0, cu - 2, cu - 1) or j == cv - 1 else CLOAK
            cape.tri(p0, q0, r0, tone, (t0, t0, t1), smooth_group=0)
            cape.tri(q0, f0, r0, tone, (t0, t1, t1), smooth_group=0)


if __name__ == '__main__':
    write_glb(Path(__file__).resolve().parents[1] / 'splatblade_godot/assets/props/frost_warden.glb',
              parts, 'SplatBlade Frost Warden v2')
