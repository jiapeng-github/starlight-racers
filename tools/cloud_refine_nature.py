"""Original nature kit for Cloud Carnival's second art pass.

Called by build_cloud_refined.py inside Blender. Coordinates passed to ``h``
use Godot axes (+Y up). This module only builds geometry; the caller owns
materials, atlas UV generation, file saving, and the reset after each export.
No external assets, texture dependencies, or non-deterministic simulation.
"""
import math
import random

import bpy
from mathutils import Matrix, Vector


def build_nature(h, M, export):
    """Export the eight drop-in nature assets, retaining editable named parts."""
    tau = math.tau

    def union_lobes(name, lobes, material, voxel, triangle_budget):
        """A continuous silhouette: no overlapping sphere intersections/shadows."""
        parts = [h.ellipsoid(name + "_SculptLobe", at, size, material, 20, 12)
                 for at, size in lobes]
        obj = h.join(parts, name)
        mod = obj.modifiers.new("Fuse organic crown", 'REMESH')
        mod.mode = 'VOXEL'
        mod.voxel_size = voxel
        mod.use_smooth_shade = True
        h.apply(obj)
        mod = obj.modifiers.new("Soften lobe junctions", 'SMOOTH')
        mod.factor = .65
        mod.iterations = 2
        h.apply(obj)
        obj.data.calc_loop_triangles()
        if len(obj.data.loop_triangles) > triangle_budget:
            mod = obj.modifiers.new("Mobile sculpt budget", 'DECIMATE')
            mod.ratio = (triangle_budget - 48) / len(obj.data.loop_triangles)
            h.apply(obj)
        obj.data.materials.clear()
        obj.data.materials.append(material)
        for poly in obj.data.polygons:
            poly.material_index = 0
            poly.use_smooth = True
        obj["construction"] = "Voxel-fused sculpt lobes, continuous smooth normals"
        obj["sculpt_voxel_metres"] = voxel
        return obj

    def tapered_branch(name, points, radii, material, sides=9):
        """Curved tapered tubes with stable frames and closed end caps."""
        vertices, faces = [], []
        for index, p in enumerate(points):
            p = Vector(p)
            previous = Vector(points[max(index - 1, 0)])
            following = Vector(points[min(index + 1, len(points) - 1)])
            tangent = (following - previous).normalized()
            helper = Vector((0, 0, 1))
            if abs(tangent.dot(helper)) > .92:
                helper = Vector((1, 0, 0))
            u = tangent.cross(helper).normalized()
            v = tangent.cross(u).normalized()
            for j in range(sides):
                a = tau * j / sides
                vertices.append(tuple(p + radii[index] * (u * math.cos(a) + v * math.sin(a))))
        for k in range(len(points) - 1):
            for j in range(sides):
                a = k * sides + j
                b = k * sides + (j + 1) % sides
                faces.append((a, b, b + sides, a + sides))
        faces += [tuple(range(sides - 1, -1, -1)),
                  tuple((len(points) - 1) * sides + j for j in range(sides))]
        return h.mesh(name, vertices, faces, material)

    def leaf(name, at, length, width, yaw, pitch, material, round_tip=False):
        """Opaque convex leaf/petal with a raised midrib and a real silhouette."""
        center = Vector(at)
        direction = Vector((math.sin(yaw) * math.cos(pitch), math.sin(pitch),
                            math.cos(yaw) * math.cos(pitch)))
        side = Vector((math.cos(yaw), 0, -math.sin(yaw)))
        normal = side.cross(direction).normalized()
        if normal.y < 0:
            normal = -normal
        vertices = []
        # Ten rim points and a shallow top/bottom ridge; closed, no alpha cards.
        for j in range(10):
            a = tau * j / 10
            taper = 1.0 if round_tip else (.78 + .22 * abs(math.sin(a)))
            vertices.append(tuple(center + direction * (math.cos(a) * length * .5)
                                  + side * (math.sin(a) * width * .5 * taper)))
        vertices.extend([tuple(center + normal * width * .13),
                         tuple(center - normal * width * .035)])
        faces = []
        for j in range(10):
            faces += [(10, j, (j + 1) % 10), (11, (j + 1) % 10, j)]
        return h.mesh(name, vertices, faces, material)

    def flower(name, at, radius, yaw, color_index, petals=5, tilt=0.0):
        before = set(bpy.context.scene.objects)
        x, y, z = at
        for k in range(petals):
            a = yaw + tau * k / petals
            leaf(name + "_Petal", (x + math.sin(a) * radius * .45,
                                  y + .025, z + math.cos(a) * radius * .45),
                 radius * 1.12, radius * .70, a, .14, M[color_index], True)
        h.ellipsoid(name + "_Pollen", (x, y + radius * .10, z),
                    (radius * .42, radius * .22, radius * .42), M[3], 10, 6)
        if tilt:
            # Tilt the complete flower head, not individual petals. An outward
            # facing corolla stays visible from the low chase-camera view.
            pivot = Vector(h.xyz(at))
            axis = Vector(h.xyz((math.cos(yaw), 0, -math.sin(yaw))))
            transform = (Matrix.Translation(pivot)
                         @ Matrix.Rotation(tilt, 4, axis)
                         @ Matrix.Translation(-pivot))
            for obj in set(bpy.context.scene.objects) - before:
                obj.matrix_world = transform @ obj.matrix_world

    # Clouds have different silhouette rhythms: a high billow, low rolling bank,
    # and a crooked tower. Small lobes remain visible after the single union.
    for variant in range(3):
        h.reset()
        rng = random.Random(61420 + variant)
        lobes = []
        base = [(-9, 0, 1, 15, 8, 15), (-1, 1, -2, 18, 11, 17),
                (8, .4, 1, 16, 9, 15), (1, -.9, 5, 19, 7, 13)]
        for x, y, z, sx, sy, sz in base:
            lobes.append(((x, y, z), (sx, sy, sz)))
        for j in range(12):
            a = j * 2.399963
            x = math.sin(a) * (5 + j % 3 * 2.3)
            z = math.cos(a) * (3.5 + j % 2 * 2)
            y = 3.1 + rng.uniform(0, 2.8)
            size = rng.uniform(5.2, 8.4)
            lobes.append(((x, y, z), (size, size * rng.uniform(.8, 1.08), size * .9)))
        if variant == 0:
            lobes += [((1.5, 8, -1.5), (10, 10, 10)),
                      ((-4, 6.5, 1), (8, 8.5, 9))]
        elif variant == 1:
            # A shallow bank still has lobe variation instead of a flattened cap.
            lobes = [((x * 1.12, y * .73, z), (sx, sy * .83, sz))
                     for (x, y, z), (sx, sy, sz) in lobes]
            lobes += [((-13.5, 2, 2), (8, 7, 8))]
        else:
            lobes += [((5, 8, -1), (10, 11, 11)),
                      ((3, 12, -.7), (7, 7, 8)),
                      ((10, 5, 0), (8, 9, 9))]
        obj = union_lobes("CloudBillows_%d" % variant, lobes, M[14], .38, 4700)
        obj["design"] = "Asymmetric opaque cloud, large/medium/small billow hierarchy"
        export("cloud_%d" % variant)

    h.reset()
    rng = random.Random(141031)
    n = 64

    def shore_radius(a):
        return 16.65 + .62 * math.sin(a * 3 + .3) + .42 * math.sin(a * 7 + 1.1) + .18 * math.sin(a * 11)

    def rim_point(a, radius_scale, y):
        r = min(18.2, shore_radius(a) * radius_scale)
        return (r * math.cos(a), y, r * math.sin(a) * .89)

    # An uneven plan outline with a mostly level interior for the existing
    # palace/pavilions. Soil and turf follow exactly the same shoreline.
    vertices = [(0, .48, 0)]
    faces = []
    for ring in range(1, 5):
        s = ring / 4
        for j in range(n):
            a = tau * j / n
            y = .48 + .07 * math.sin(a * 3) * s * s
            vertices.append(rim_point(a, s, y))
    for j in range(n):
        faces.append((0, 1 + j, 1 + (j + 1) % n))
    for ring in range(3):
        for j in range(n):
            a = 1 + ring * n + j
            b = 1 + ring * n + (j + 1) % n
            faces.append((a, a + n, b + n, b))
    lawn = h.mesh("IrregularGardenLawn", vertices, faces, M[5])
    lawn["clear_interior"] = "Central terrain level 0.48 m for existing landmark placements"

    levels = [(.45, 1.00), (-.25, 1.012), (-1.1, .99), (-2.5, 1.025),
              (-3.8, .965), (-6.3, .91), (-7.4, .925), (-10.0, .78),
              (-11.2, .805), (-14.5, .60), (-17.7, .44), (-21.8, .16), (-23.0, .018)]
    vertices, faces = [], []
    for k, (height, scale) in enumerate(levels):
        for j in range(n):
            a = tau * j / n
            uneven_y = 0 if k == 0 else (.28 + k * .045) * math.sin(a * 5 + k * .33)
            uneven_scale = 1 + (0 if k < 2 else .025 * math.sin(a * 9 + k * 1.4))
            vertices.append(rim_point(a, scale * uneven_scale, height + uneven_y))
    for k in range(len(levels) - 1):
        for j in range(n):
            faces.append((k * n + j, k * n + (j + 1) % n,
                          (k + 1) * n + (j + 1) % n, (k + 1) * n + j))
    faces.append(tuple((len(levels) - 1) * n + j for j in range(n)))
    rock = h.mesh("WeatheredIslandStrata", vertices, faces, M[8], smooth=False)
    for idx in [9, 10, 11, 12]:
        rock.data.materials.append(M[idx])
    for poly in rock.data.polygons:
        level = poly.index // n
        poly.material_index = 0 if level == 0 else (1 if level == 1 else (3 if level in [2, 5, 7] else (2 if level < 9 else 4)))
    rock["maximum_horizontal_radius_metres"] = 18.5

    # Uneven rock shelves rather than a regular ring of boulders. They sit below
    # the lawn rim and remain inside the placement clearance radius.
    for index in range(11):
        a = index * 2.399963 + .4
        r = shore_radius(a) * .89
        center = Vector((math.cos(a) * r, -2.1 - index % 3 * 1.7,
                         math.sin(a) * r * .89))
        width = 1.3 + rng.random() * 1.0
        vertices, faces = [], []
        for level, (s, height) in enumerate([(1, .65), (.9, -.5), (.35, -1.6)]):
            for j in range(7):
                b = tau * j / 7
                local = Vector((math.sin(b) * width * s, height + .2 * math.sin(j * 2), math.cos(b) * width * s))
                p = center + local
                horizontal = math.hypot(p.x, p.z)
                if horizontal > 18.25:
                    p.x *= 18.25 / horizontal
                    p.z *= 18.25 / horizontal
                vertices.append(tuple(p))
        faces += [tuple(range(6, -1, -1)), tuple(14 + j for j in range(7))]
        for k in range(2):
            for j in range(7):
                faces.append((k * 7 + j, k * 7 + (j + 1) % 7,
                              (k + 1) * 7 + (j + 1) % 7, (k + 1) * 7 + j))
        h.mesh("BrokenCliffShelf_%02d" % index, vertices, faces, M[11 if index % 3 == 0 else 10], smooth=False)

    # Ivy strands attach below the lawn, so pavilions retain a clear base.
    for index in range(15):
        a = index * 2.399963 + .6
        r = shore_radius(a) * .965
        steps = 7 + index % 6
        points = []
        for j in range(steps):
            d = j / (steps - 1)
            rr = r - .32 * d
            aa = a + math.sin(d * 4 + index) * .025
            points.append((math.cos(aa) * rr, -.15 - d * (3.0 + index % 4),
                           math.sin(aa) * rr * .89))
        h.tube("IvyStem_%02d" % index, points, .055, M[8], sides=6)
        for j, point in enumerate(points):
            for side in [-1, 1]:
                yaw = a + side * .8 + .3 * math.sin(j)
                leaf("TrailingIvyLeaf", (point[0] + math.sin(yaw) * .18,
                                         point[1], point[2] + math.cos(yaw) * .18),
                     .65 - j / steps * .23, .42, yaw, -.50, M[4 if j % 3 else 8])
        # Small pairs of grass leaves break the top outline without making a
        # tall decorative rim that would hide trees and architecture.
        for j in range(3):
            aa = a + (j - 1) * .035
            rr = shore_radius(aa) * .94
            leaf("RimMossLeaf", (math.cos(aa) * rr, .49, math.sin(aa) * rr * .89),
                 .95, .42, aa + .6, .22, M[4])
    export("garden_island")

    # Broad upright crowns; branch splits are visible through the lower canopy.
    # The whole crown is a single watertight sculpt rather than intersecting discs.
    for variant in range(2):
        h.reset()
        rng = random.Random(42790 + variant)
        tapered_branch("CurvedTreeTrunk", [(0, 0, 0), (.12, 1.1, .02),
                                            (-.1, 2.35, -.05), (.18, 3.5, -.12),
                                            (.08, 4.65, -.07)],
                       [.34, .27, .23, .15, .045], M[9], 10)
        for j in range(5):
            a = j * 2.399963
            x, z = math.sin(a) * 1.35, math.cos(a) * 1.2
            tapered_branch("ForkedBough_%02d" % j,
                           [(0, 1.8 + j * .19, 0), (x * .45, 3.1 + j * .13, z * .45),
                            (x, 4.05 + j * .12, z), (x * 1.1, 4.6 + j * .10, z * 1.1)],
                           [.16, .12, .07, .018], M[9], 7)
        lobes = [((0, 4.8, 0), (3.8, 3.7, 3.6)),
                 ((-.35, 5.9, -.2), (2.8, 2.35, 2.8)),
                 ((.75, 4.65, .25), (3.4, 2.9, 3.5))]
        for j in range(13):
            a = j * 2.399963
            y = 4.1 + (j % 4) * .50 + rng.uniform(-.12, .12)
            radial = 1.13 if j % 4 < 2 else .88
            size = 1.5 + rng.random() * .55
            lobes.append(((math.sin(a) * radial, y, math.cos(a) * radial),
                          (size * 1.06, size, size)))
        crown = union_lobes("BlossomCrown" if variant else "SageCrown", lobes,
                            M[6 if variant else 4], .105, 6200)
        crown["design"] = "Asymmetric fused foliage with visible curved branching"
        # Leaf-tip/bloom silhouettes supply the last detail level without alpha.
        for j in range(24):
            a = j * 2.399963
            y = 4.25 + (j % 5) * .43
            radial = 1.78 if j % 5 < 3 else 1.4
            x, z = math.sin(a) * radial, math.cos(a) * radial
            if variant and j % 2 == 0:
                flower("CrownBlossom", (x, y + .18, z), .19, a, 7)
            else:
                leaf("CanopyLeaf", (x, y, z), .45, .24, a + .45, .4,
                     M[6 if variant else (5 if j % 4 == 0 else 4)])
        export("tree_blossom" if variant else "tree_sage")

    # Roadside shrubs: compact continuous foliage + distinct five-petal blooms.
    for variant in range(2):
        h.reset()
        lobes = [((0, .52, 0), (1.9, 1.05, 1.9)),
                 ((-.55, .61, -.15), (1.25, .94, 1.30)),
                 ((.52, .70, .12), (1.25, 1.1, 1.15)),
                 ((.03, .82, -.48), (1.3, .91, 1.1)),
                 ((-.12, .59, .58), (1.4, .80, 1.0))]
        union_lobes("FlowerShrubFoliage" if variant else "GardenShrubFoliage",
                    lobes, M[4], .065, 2400)
        for j in range(28):
            a = j * 2.399963
            radius = .65 + .20 * (j % 3) / 2
            y = .56 + .19 * (j % 4)
            leaf("ShrubLeaf", (math.sin(a) * radius, y, math.cos(a) * radius),
                 .59, .30, a + .35, .22, M[5 if j % 4 == 0 else 4])
        if variant:
            for j in range(13):
                a = j * 2.399963
                radius = .40 + .40 * (j % 3) / 2
                x, z = math.sin(a) * radius, math.cos(a) * radius
                y = 1.42 + .085 * math.sin(j * 1.9)
                flower("GardenBloom_%02d" % j, (x, y, z), .32 + .035 * (j % 3),
                       a, 13 if j % 5 == 0 else (6 if j % 2 else 7),
                       tilt=math.radians(34 + j % 3 * 4))
        export("shrub_flower" if variant else "shrub_green")


def build_cypress(h, M, export):
    """One narrow, layered Italian-cypress silhouette for landmark accents.

    Approximately 7.5 m tall by 2 m wide. The crown is fused foliage, not a
    cone: uneven upward shoots overlap in staggered whorls and taper into a
    rounded living leader. The trunk and branch structure remain editable.
    """
    h.reset()
    rng = random.Random(140427)
    h.cylinder("CypressTrunk", (0, 1.55, 0), .16, 3.10,
               M[9], vertices=10, top=.065)
    for j in range(8):
        a = j * 2.399963
        y = .7 + j * .28
        radial = .40 + .06 * (j % 3)
        x, z = math.sin(a) * radial, math.cos(a) * radial
        h.tube("CypressRisingBranch_%02d" % j,
               [(0, y, 0), (x * .65, y + .18, z * .65),
                (x, y + .65, z), (x * .86, y + 1.02, z * .86)],
               .036 if j < 4 else .025, M[9], sides=6)

    lobes = [((.015, 3.35, 0), (1.20, 4.65, 1.18)),
             ((-.06, 5.35, .015), (.86, 2.65, .84)),
             ((.04, 6.62, -.025), (.43, 1.48, .46)),
             ((.09, 7.15, -.02), (.24, .65, .26))]
    # Different heights and changing phase keep these whorls from reading as
    # stacked discs; the slender shoots lean outward then curl toward the tip.
    whorls = [(1.55, .43, .94, 1.44), (2.20, .48, .94, 1.55),
              (2.95, .43, .96, 1.53), (3.70, .39, .86, 1.48),
              (4.45, .32, .77, 1.38), (5.10, .25, .65, 1.22),
              (5.70, .20, .52, 1.12), (6.25, .13, .40, .91),
              (6.75, .075, .29, .77)]
    for level, (height, spread, width, shoot_height) in enumerate(whorls):
        for j in range(4):
            a = j * math.tau / 4 + level * 1.17
            r = spread * rng.uniform(.87, 1.02)
            lobes.append(((math.sin(a) * r, height + rng.uniform(-.11, .11),
                           math.cos(a) * r),
                          (width * rng.uniform(.91, 1.04),
                           shoot_height * rng.uniform(.92, 1.06),
                           width * rng.uniform(.88, 1.02))))
    parts = [h.ellipsoid("CypressSculptShoot", at, size, M[8], 16, 10)
             for at, size in lobes]
    crown = h.join(parts, "CypressFusedCrown")
    mod = crown.modifiers.new("Fuse cypress foliage", 'REMESH')
    mod.mode = 'VOXEL'
    mod.voxel_size = .048
    mod.use_smooth_shade = True
    h.apply(crown)
    mod = crown.modifiers.new("Soften shoot junctions", 'SMOOTH')
    mod.factor = .60
    mod.iterations = 2
    h.apply(crown)
    crown.data.calc_loop_triangles()
    if len(crown.data.loop_triangles) > 5300:
        mod = crown.modifiers.new("Cypress mobile budget", 'DECIMATE')
        mod.ratio = 5240 / len(crown.data.loop_triangles)
        h.apply(crown)
    # Mild continuous leaf-spray rippling; preserve a smooth readable crown
    # at racing distance instead of scattering hundreds of noisy leaf cards.
    for vertex in crown.data.vertices:
        x, depth, height = vertex.co.x, vertex.co.y, vertex.co.z
        radial = math.hypot(x, depth)
        if radial > .06:
            wave = .013 * (math.sin(x * 16 + height * 11)
                           + .45 * math.cos(depth * 17 - height * 8))
            attenuation = min(1, max(0, (7.5 - height) * 1.8))
            vertex.co.x += x / radial * wave * attenuation
            vertex.co.y += depth / radial * wave * attenuation
    crown.data.materials.clear()
    crown.data.materials.append(M[8])
    for polygon in crown.data.polygons:
        polygon.material_index = 0
        polygon.use_smooth = True
    crown["design"] = "Narrow cypress; staggered rising foliage shoots, continuous fused crown"
    crown["target_height_metres"] = 7.5
    crown["target_width_metres"] = 2.0
    crown["triangle_budget_including_branches"] = 6000
    export("tree_cypress")
