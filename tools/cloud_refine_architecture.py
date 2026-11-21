"""Original architectural kit for the second Cloud Carnival art pass.

Call ``build_architecture(h, M, export)`` from the shared Blender asset builder.
All dimensions and helper inputs use Godot axes (+Y up).  ``M`` is the existing
16-colour atlas palette; ``export`` writes one asset and clears the scene.
No external assets, booleans, modifiers left unapplied, or runtime materials.
The observatory fits a 19.6 m footprint radius and stays below 25 m high.
"""

import math


def build_architecture(h, M, export):
    """Build four editable, atlas-ready meshes with the existing asset IDs."""
    tau = math.tau

    def local(center, angle, u, v, depth=0.0):
        """Tangent/up/outward basis; prevents windows rotating through walls."""
        c, s = math.cos(angle), math.sin(angle)
        return (center[0] + c * u + s * depth,
                center[1] + v,
                center[2] - s * u + c * depth)

    def oriented_box(name, center, size, mat, angle=0.0, bevel=0.0):
        obj = h.box(name, center, size, M[mat])
        if bevel:
            # Architecture is viewed farther away than the hero vehicles. One
            # chamfer segment gives a readable lit edge without their 3-segment
            # manufacturing bevel cost on every window jamb and stone course.
            modifier = obj.modifiers.new('Architectural chamfer', 'BEVEL')
            modifier.width = bevel
            modifier.segments = 1
            modifier = obj.modifiers.new('Stone corner normals', 'WEIGHTED_NORMAL')
            modifier.keep_sharp = True
            h.apply(obj)
        # h.xyz maps game -Z to Blender +Y: the tangent needs +angle here.
        obj.rotation_euler.z = angle
        return obj

    def arch(name, center, angle, radius, thickness, depth, spring=0.0,
             mat=0, steps=12):
        """A real, open masonry arch with inner reveal and front/back faces."""
        verts, faces = [], []
        for i in range(steps + 1):
            a = math.pi * i / steps
            for d in (-depth / 2, depth / 2):
                for r in (radius, radius + thickness):
                    verts.append(local(center, angle, math.cos(a) * r,
                                       spring + math.sin(a) * r, d))
        for i in range(steps):
            k, n = i * 4, (i + 1) * 4
            faces += [(k, n, n + 1, k + 1),
                      (k + 2, k + 3, n + 3, n + 2),
                      (k, k + 2, n + 2, n),
                      (k + 1, n + 1, n + 3, k + 3)]
        faces += [(0, 1, 3, 2),
                  (steps * 4, steps * 4 + 2, steps * 4 + 3, steps * 4 + 1)]
        return h.mesh(name, verts, faces, M[mat], smooth=False)

    def arch_panel(name, center, angle, width, height, mat, depth=0.05):
        """Solid arched backing in the tangent plane; raised trim provides depth."""
        r, spring = width * 0.5, height - width * 0.5
        outline = [(-r, 0), (r, 0)]
        outline += [(r * math.cos(i * math.pi / 8),
                     spring + r * math.sin(i * math.pi / 8)) for i in range(9)]
        n = len(outline)
        verts = [local(center, angle, u, v, d)
                 for d in (-depth / 2, depth / 2) for u, v in outline]
        faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
        faces += [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        return h.mesh(name, verts, faces, M[mat], smooth=False)

    def window(name, center, angle, width=1.3, height=3.6, frame=0.14):
        # The outer dark recess is larger than the inset glass. Both sit just
        # outside the backing wall, while the masonry projects into the arcade.
        arch_panel(name + 'Reveal', center, angle, width, height, 8, 0.12)
        inner = local(center, angle, 0, 0.14, 0.075)
        arch_panel(name + 'Glass', inner, angle, width - 0.20, height - 0.28, 12)
        spring, r = height - width / 2, width / 2
        arch(name + 'ArchTrim', local(center, angle, 0, 0, 0.13),
             angle, r, frame, 0.22, spring, 1, steps=8)
        for u in (-r - frame / 2, r + frame / 2):
            oriented_box(name + 'Jamb', local(center, angle, u, spring / 2, 0.13),
                         (frame, spring, 0.24), 0, angle)
        oriented_box(name + 'Sill', local(center, angle, 0, 0, 0.16),
                     (width + frame * 3, 0.16, 0.36), 1, angle)
        # Two gold mullions keep small windows legible at racing-camera distance.
        oriented_box(name + 'Mullion', local(center, angle, 0, spring / 2, 0.12),
                     (0.055, spring, 0.06), 3, angle)
        oriented_box(name + 'Transom', local(center, angle, 0, spring * 0.62, 0.12),
                     (width - 0.2, 0.055, 0.06), 3, angle)

    def column(name, x, z, bottom, height, radius=0.3):
        h.cylinder(name + 'Plinth', (x, bottom + 0.15, z), radius * 1.65,
                   0.30, M[1], vertices=8)
        h.cylinder(name + 'Foot', (x, bottom + 0.35, z), radius * 1.25,
                   0.16, M[0], vertices=8)
        h.cylinder(name + 'Shaft', (x, bottom + height / 2, z), radius,
                   height - 0.6, M[0], top=radius * 0.84, vertices=8)
        h.cylinder(name + 'Neck', (x, bottom + height - 0.25, z), radius * 1.1,
                   0.16, M[3], vertices=8)
        h.cylinder(name + 'Capital', (x, bottom + height - 0.10, z), radius * 1.65,
                   0.22, M[0], vertices=8)

    def dome(name, x, z, base, radius, height, ribs=8, rings=10, sides=40):
        # Upper half only. The old pavilion's complete ellipsoid protruded down
        # into the open colonnade and read as a floating ball inside the roof.
        verts, faces = [], []
        for k in range(rings + 1):
            b = k * math.pi / (rings * 2)
            for j in range(sides):
                a = j * tau / sides
                verts.append((x + math.sin(a) * radius * math.cos(b),
                              base + height * math.sin(b),
                              z + math.cos(a) * radius * math.cos(b)))
        for k in range(rings):
            for j in range(sides):
                q = k * sides + j
                nxt = k * sides + (j + 1) % sides
                faces.append((q, nxt, nxt + sides, q + sides))
        h.mesh(name, verts, faces, M[2])
        rib_steps = 16 if radius > 4 else 10
        for j in range(ribs):
            a = j * tau / ribs
            h.tube(name + 'GoldRib',
                   [(x + math.sin(a) * (radius + 0.035) * math.cos(k * math.pi / (2 * rib_steps)),
                     base + (height + 0.035) * math.sin(k * math.pi / (2 * rib_steps)),
                     z + math.cos(a) * (radius + 0.035) * math.cos(k * math.pi / (2 * rib_steps)))
                    for k in range(rib_steps + 1)], 0.055 if radius < 4 else 0.085, M[3], sides=6)
        h.cylinder(name + 'Eave', (x, base, z), radius + 0.08, 0.18, M[3], vertices=sides)

    def finial(name, x, z, bottom, scale=1.0):
        h.cylinder(name + 'Stem', (x, bottom + scale * 0.35, z), 0.09 * scale,
                   0.7 * scale, M[3], vertices=8)
        h.ellipsoid(name + 'Orb', (x, bottom + scale * 0.62, z),
                    (0.42 * scale, 0.48 * scale, 0.42 * scale), M[3], 12, 6)
        h.cylinder(name + 'Tip', (x, bottom + scale * 0.99, z), 0.18 * scale,
                   0.70 * scale, M[3], top=0.0, vertices=8)

    def star(name, center, angle, radius, mat=3):
        # Low-cost compass ornament with four long and four shorter points.
        verts = [local(center, angle, 0, 0, 0.045)]
        for i in range(16):
            a = i * tau / 16
            r = radius * (1.0 if i % 4 == 0 else 0.64 if i % 2 == 0 else 0.25)
            verts.append(local(center, angle, math.sin(a) * r, math.cos(a) * r))
        h.mesh(name, verts, [(0, (i + 1) % 16 + 1, i + 1) for i in range(16)], M[mat], smooth=False)

    def banner(name, center, angle, width=1.15, height=3.9):
        outline = [(-width / 2, 0), (width / 2, 0), (width / 2, -height),
                   (0, -height + 0.34), (-width / 2, -height)]
        verts = [local(center, angle, u, v, d) for d in (-0.035, 0.0) for u, v in outline]
        faces = [(0, 1, 2, 3, 4), (9, 8, 7, 6, 5)]
        faces += [(i, i + 5, (i + 1) % 5 + 5, (i + 1) % 5) for i in range(5)]
        h.mesh(name, verts, faces, M[2], smooth=False)
        for i in range(1, 5):
            a, b = outline[i - 1], outline[i]
            h.tube(name + 'GoldHem', [local(center, angle, a[0], a[1], 0.035),
                                     local(center, angle, b[0], b[1], 0.035)],
                   0.035, M[3], sides=4)
        star(name + 'Compass', local(center, angle, 0, -height * 0.43, 0.045), angle, width * 0.40)

    def pavilion(x=0, z=0, base=0, radius=3.1, height=5.0, name='Pavilion'):
        h.cylinder(name + 'LowerStep', (x, base + 0.12, z), radius + 0.55,
                   0.24, M[1], vertices=40)
        h.cylinder(name + 'UpperStep', (x, base + 0.35, z), radius + 0.35,
                   0.23, M[0], vertices=40)
        for j in range(8):
            a = j * tau / 8
            px, pz = x + math.sin(a) * radius * 0.88, z + math.cos(a) * radius * 0.88
            column(name + 'Column', px, pz, base + 0.47, height - 0.5, radius * 0.065)
            amid = a + math.pi / 8
            center = (x + math.sin(amid) * radius * 0.815, base + height - 1.16,
                      z + math.cos(amid) * radius * 0.815)
            arch(name + 'OpenArch', center, amid, radius * 0.29, 0.16, 0.28,
                 mat=0, steps=8)
        for dy, r, thick, mat in [(0, radius + 0.10, 0.26, 1),
                                 (0.24, radius + 0.24, 0.23, 0),
                                 (0.41, radius + 0.29, 0.10, 3)]:
            h.cylinder(name + 'Entablature', (x, base + height + dy, z), r,
                       thick, M[mat], vertices=40)
        dome(name + 'BlueDome', x, z, base + height + 0.47, radius + 0.08,
             radius * 0.69, ribs=8, rings=8, sides=32)
        finial(name + 'Crown', x, z, base + height + 0.47 + radius * 0.69, 0.72)

    h.reset()
    pavilion()
    export('pavilion')

    # Broad, stepped public observatory: readable as a palace instead of a drum.
    for y, radius, depth, mat in [(0.15, 19.45, 0.30, 1), (0.41, 19.15, 0.24, 0),
                                  (0.59, 18.95, 0.13, 3), (0.73, 18.70, 0.16, 0)]:
        h.cylinder('PalaceTerrace', (0, y, 0), radius, depth, M[mat], vertices=64)
    # Main gallery's solid inner wall is behind the freestanding arch arcade.
    h.cylinder('InnerRotunda', (0, 6.0, 0), 6.92, 10.4, M[0], vertices=64)
    for y, radius, depth, mat in [(1.02, 7.20, 0.34, 1), (1.31, 7.05, 0.21, 0),
                                  (10.73, 8.65, 0.28, 0), (11.02, 8.85, 0.28, 1),
                                  (11.31, 8.95, 0.28, 0), (11.56, 9.10, 0.16, 3),
                                  (11.83, 9.02, 0.35, 0), (12.09, 9.20, 0.18, 1)]:
        h.cylinder('RotundaLayeredCornice', (0, y, 0), radius, depth, M[mat], vertices=48)
    for j in range(12):
        # Align an arch opening, not a column, with the +Z entrance stair.
        a, amid = (j - 0.5) * tau / 12, j * tau / 12
        px, pz = math.sin(a) * 8.30, math.cos(a) * 8.30
        column('GrandArcade', px, pz, 1.20, 7.45, 0.46)
        center = (math.sin(amid) * 8.02, 8.52, math.cos(amid) * 8.02)
        arch('GrandOpenArch', center, amid, 1.73, 0.39, 0.58, mat=0, steps=14)
        line_verts = []
        for k in range(15):
            aa = k * math.pi / 14
            line_verts += [local(center, amid, math.cos(aa) * r,
                                 math.sin(aa) * r, 0.305) for r in (2.09, 2.16)]
        h.mesh('GrandArchGoldLine', line_verts,
               [(k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2) for k in range(14)],
               M[1], smooth=False)
        window('RotundaRecess', (math.sin(amid) * 6.94, 1.40 if j == 0 else 2.10,
                                math.cos(amid) * 6.94),
               amid, 2.70 if j == 0 else 2.05, 6.70 if j == 0 else 6.00, 0.19)
        if j % 2 == 0:
            banner('CeremonialBanner', (math.sin(a) * 8.79, 9.0, math.cos(a) * 8.79),
                   a, 1.24, 4.7)
        # Short balusters atop the cornice help its silhouette read at distance.
        for k in (-0.12, 0.12):
            aa = a + k
            h.cylinder('RoofBaluster', (math.sin(aa) * 8.91, 12.40, math.cos(aa) * 8.91),
                       0.095, 0.55, M[0], vertices=8)
    h.cylinder('RoofBalustradeRail', (0, 12.70, 0), 9.10, 0.12, M[1], vertices=64)
    dome('ObservatoryGreatDome', 0, 0, 12.72, 8.65, 6.90, ribs=12, rings=14, sides=48)
    h.cylinder('LanternBase', (0, 19.65, 0), 1.32, 0.38, M[1], vertices=24)
    h.cylinder('LanternDrum', (0, 20.55, 0), 1.02, 1.55, M[0], vertices=24)
    for j in range(6):
        a = j * tau / 6
        window('LanternWindow', (math.sin(a) * 1.04, 19.96, math.cos(a) * 1.04),
               a, 0.57, 1.12, 0.075)
    h.cylinder('LanternEave', (0, 21.43, 0), 1.43, 0.20, M[0], vertices=24)
    dome('LanternDome', 0, 0, 21.56, 1.35, 1.05, ribs=6, rings=6, sides=24)
    finial('ObservatorySpire', 0, 0, 22.61, 1.45)
    # Two low arcaded wings with properly oriented deep door/window insets.
    for side in (-1, 1):
        wing_x = side * 11.65
        oriented_box('GalleryWing', (wing_x, 3.50, 0), (6.5, 5.4, 6.4), 0, bevel=0.12)
        for y, sx, sz, mat in [(1.0, 7.0, 7.0, 1), (6.12, 7.0, 7.0, 1),
                                (6.40, 7.25, 7.2, 0), (6.63, 7.30, 7.3, 3)]:
            oriented_box('GalleryCornice', (wing_x, y, 0), (sx, 0.23, sz), mat, bevel=0.045)
        for front in (-1, 1):
            a = 0 if front == 1 else math.pi
            for k in range(3):
                x = wing_x + (k - 1) * 2.0
                window('GalleryDoor', (x, 1.25, front * 3.24), a, 1.35, 3.85, 0.13)
                arch('GalleryPorchArch', (x, 4.67, front * 4.0), a, 0.79,
                     0.25, 0.38, mat=0, steps=10)
            for k in range(4):
                x = wing_x + (k - 1.5) * 2.0
                column('GalleryPorchPillar', x, front * 4.0, 0.86, 3.90, 0.23)
            oriented_box('GalleryPorchRoof', (wing_x, 5.88, front * 3.65),
                         (7.2, 0.24, 1.5), 0, bevel=0.05)
        pavilion(side * 15.4, 0, base=0.8, radius=2.35, height=6.0,
                 name='WestWatchtower' if side < 0 else 'EastWatchtower')
    # Wide entrance stair with continuous treads and two low ceremonial piers.
    for step in range(5):
        y = 0.86 + step * 0.12
        z = 11.95 - step * 0.55
        oriented_box('GrandEntranceStep', (0, y, z), (7.8 - step * 0.22, 0.20, 1.05),
                     0, bevel=0.035)
    for side in (-1, 1):
        x = side * 4.65
        oriented_box('EntrancePier', (x, 1.65, 9.8), (1.16, 1.7, 1.16), 0, bevel=0.055)
        oriented_box('EntrancePierCap', (x, 2.57, 9.8), (1.38, 0.20, 1.38), 1, bevel=0.04)
        finial('EntranceLamp', x, 9.8, 2.7, 0.85)
    # Gold celestial instrument centered over the principal (+Z) approach.
    for axis in ('x', 'y', 'z'):
        points = []
        for i in range(24):
            a = i * tau / 24
            u, v = math.cos(a) * 2.40, math.sin(a) * 2.40
            p = (0, u, v) if axis == 'x' else (u, 0, v) if axis == 'y' else (u, v, 0)
            points.append((p[0], 15.7 + p[1], 10.6 + p[2]))
        h.tube('ArmillaryOrbit', points, 0.075, M[3], closed=True, sides=6)
    h.ellipsoid('ArmillarySun', (0, 15.7, 10.6), (0.66, 0.66, 0.66), M[3], 12, 8)
    h.tube('ArmillaryMount', [(0, 12.78, 8.95), (0, 13.00, 10.6), (0, 13.32, 10.6)],
           0.13, M[3], sides=6)
    star('EntranceCompass', (0, 10.9, 8.97), 0, 0.58)
    export('observatory_palace')

    # A windmill with solid limestone base, a gallery, doorway and teal cap.
    for y, r, depth, mat in [(0.17, 3.0, 0.34, 1), (0.45, 2.85, 0.23, 0),
                              (0.64, 2.65, 0.14, 3)]:
        h.cylinder('MillFoundation', (0, y, 0), r, depth, M[mat], vertices=32)
    h.cylinder('MillStoneTower', (0, 5.05, 0), 2.46, 8.85, M[0], top=1.60, vertices=40)
    for y, radius, depth, mat in [(2.0, 2.38, 0.13, 1), (5.1, 2.10, 0.16, 1),
                                  (7.6, 2.27, 0.28, 0), (7.86, 2.42, 0.18, 1),
                                  (9.48, 1.9, 0.25, 0), (9.65, 2.16, 0.19, 3)]:
        h.cylinder('MillCornice', (0, y, 0), radius, depth, M[mat], vertices=32)
    for j in range(4):
        a = j * tau / 4
        # Rotating sails mount at runtime z=-2 and y=8.8; door is on the same facade.
        if j != 2:
            window('MillLowerWindow', (math.sin(a) * 2.36, 2.30, math.cos(a) * 2.36), a, 0.85, 1.75, 0.12)
        window('MillUpperWindow', (math.sin(a) * 2.00, 6.05, math.cos(a) * 2.00), a, 0.67, 1.35, 0.10)
    window('MillDoor', (0, 0.77, -2.44), math.pi, 1.30, 2.50, 0.16)
    for j in range(16):
        a = j * tau / 16
        h.cylinder('MillGalleryBaluster', (math.sin(a) * 2.22, 8.35, math.cos(a) * 2.22),
                   0.065, 0.72, M[1], vertices=8)
    h.ring('MillGalleryRail', (0, 8.72, 0), 2.23, 0.065, M[3], 'y', 32)
    dome('MillCap', 0, 0, 9.80, 2.14, 1.76, ribs=8, rings=8, sides=32)
    finial('MillWeatherFinial', 0, 0, 11.56, 0.60)
    export('windmill_tower')

    # Four clear, slightly cambered canvas sails rotate around local Z at origin.
    # Unlike the former lattice-only rotor, the silhouette remains readable far away.
    for j in range(4):
        a = j * math.pi / 2 + math.pi / 12

        def sail_point(u, v, depth=0.0):
            return (u * math.cos(a) - v * math.sin(a),
                    u * math.sin(a) + v * math.cos(a), depth)

        h.tube('MillSailSpar', [sail_point(0, 0.30), sail_point(0, 6.1)], 0.085, M[1], sides=6)
        verts, faces = [], []
        rows, cols = 5, 3
        for row in range(rows + 1):
            t = row / rows
            v = 1.68 + t * 4.24
            for col in range(cols + 1):
                s = col / cols
                u = -0.05 + s * (0.76 + t * 0.47)
                depth = -0.03 - math.sin(s * math.pi) * 0.14
                verts.append(sail_point(u, v, depth))
        for row in range(rows):
            for col in range(cols):
                k = row * (cols + 1) + col
                faces.append((k, k + 1, k + cols + 2, k + cols + 1))
        canvas = h.mesh('CreamCanvasSail', verts, faces, M[13], smooth=False)
        modifier = canvas.modifiers.new('Canvas thickness', 'SOLIDIFY')
        modifier.thickness = 0.025
        h.apply(canvas)
        h.tube('SailLeadingEdge', [sail_point(-0.05, 1.68), sail_point(-0.05, 5.92)],
               0.043, M[3], sides=4)
        h.tube('SailTrailingEdge', [sail_point(0.71, 1.68), sail_point(1.18, 5.92)],
               0.043, M[3], sides=4)
        for row in range(rows + 1):
            t = row / rows
            v = 1.68 + t * 4.24
            h.tube('CanvasBatten', [sail_point(-0.06, v, -0.055),
                                  sail_point(0.71 + t * 0.47, v, -0.055)],
                   0.033, M[1], sides=4)
        # A blue outer stripe ties the sails to the observatory's palette.
        h.mesh('SailTipBand', [sail_point(-0.05, 5.52, -0.08),
                              sail_point(1.135, 5.52, -0.08),
                              sail_point(1.18, 5.92, -0.08),
                              sail_point(-0.05, 5.92, -0.08)], [(3, 2, 1, 0)], M[2], smooth=False)
    h.cylinder('RotorHubBack', (0, 0, 0.05), 0.54, 0.50, M[1], axis=(0, 0, 1), vertices=24)
    h.cylinder('RotorHubGold', (0, 0, -0.24), 0.41, 0.20, M[3], axis=(0, 0, 1), vertices=24)
    h.ellipsoid('RotorHubCap', (0, 0, -0.42), (0.57, 0.57, 0.36), M[2], 16, 8)
    export('windmill_rotor')
