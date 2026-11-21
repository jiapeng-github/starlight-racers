#!/usr/bin/env python3
"""Reproduce Aurora's authored geometry with Python's standard library.

The curve math matches Vector3.cubic_interpolate / CloudRoute.sample.  The
256-point road is the playable mesh; the 16,384-point audit also reports the
underlying interpolation curve separately.  No gameplay or AI is simulated.

Run from any directory.  Reports are refreshed by default; --write-map also
updates content/maps/aurora_run.tres (and deliberately keeps revision 2).
"""
from __future__ import annotations

import argparse
import bisect
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/previews/aurora-build"
ROAD_SAMPLES = 256
DENSE_SAMPLES = 16384
ROAD_WIDTH = 14.0


def smoothstep(value):
    value = max(0.0, min(1.0, value))
    return value * value * (3.0 - 2.0 * value)


def distance(a, b):
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def cumulative(points):
    result = [0.0]
    for index, point in enumerate(points):
        result.append(result[-1] + distance(point, points[(index + 1) % len(points)]))
    return result


def resample(points, count):
    distances = cumulative(points)
    result = []
    for index in range(count):
        target = distances[-1] * index / count
        segment = min(len(points) - 1, bisect.bisect_right(distances, target) - 1)
        fraction = (target - distances[segment]) / (distances[segment + 1] - distances[segment])
        result.append(tuple(a + (b - a) * fraction for a, b in zip(points[segment], points[(segment + 1) % len(points)])))
    return result


def sample(anchors, count):
    """Same 64 subdivisions per anchor and uniform arc-length sampling as Godot."""
    dense = []
    for index, p1 in enumerate(anchors):
        p0, p2, p3 = anchors[index - 1], anchors[(index + 1) % len(anchors)], anchors[(index + 2) % len(anchors)]
        for step in range(64):
            t = step / 64.0
            dense.append(tuple(0.5 * (2*b + (-a+c)*t + (2*a-5*b+4*c-d)*t*t + (-a+3*b-3*c+d)*t*t*t) for a, b, c, d in zip(p0, p1, p2, p3)))
    return resample(dense, count)


def curve_values(points):
    radii, turns, grades = [], [], []
    for index, current in enumerate(points):
        before, after = points[index - 1], points[(index + 1) % len(points)]
        u = (current[0] - before[0], current[2] - before[2])
        v = (after[0] - current[0], after[2] - current[2])
        turn = math.atan2(u[0] * v[1] - u[1] * v[0], u[0] * v[0] + u[1] * v[1])
        radii.append((math.hypot(*u) + math.hypot(*v)) * 0.5 / max(abs(turn), 1e-12))
        turns.append(turn)
        grades.append(abs(after[1] - current[1]) / math.hypot(*v))
    return radii, turns, grades


def horizontal_anchors():
    """One noncrossing loop: clear start straight and repeated broad reversals."""
    raw = []
    for index in range(4096):
        theta = math.tau * index / 4096 - 0.32
        signed = (theta + math.pi) % math.tau - math.pi
        envelope = smoothstep((abs(signed) - 0.4) / 0.5)
        radius = 1 + 0.1325 * envelope * math.cos(7 * theta + math.pi / 2)
        x, z = math.sin(theta) * radius, math.cos(theta) * radius
        flatten = smoothstep((abs(signed) - 0.27) / 0.32)
        z = 1 * (1 - flatten) + z * flatten
        raw.append((x, 0.0, z))
    raw = resample(raw, 128)
    smoothing = 0.4
    anchors = [tuple(value[axis] * (1 - 2*smoothing) + (raw[index-1][axis] + raw[(index+1) % len(raw)][axis]) * smoothing for axis in range(3)) for index, value in enumerate(raw)]
    scale = 1836.0 / cumulative(sample(anchors, 4096))[-1]
    return [tuple(coordinate * scale for coordinate in point) for point in anchors]


def build_anchors():
    # More anchors preserve vertical slope transitions without changing the
    # established horizontal shape or raising the 256-road-segment budget.
    anchors = resample(sample(horizontal_anchors(), 4096), 256)
    points = sample(anchors, DENSE_SAMPLES)
    distances = cumulative(points)
    radii, _, _ = curve_values(points)
    count = len(points)
    spread = int(5.0 / (distances[-1] / count))
    capacity = [0.0]
    for index, along in enumerate(distances[:-1]):
        minimum_radius = min(radii[(index + offset) % count] for offset in range(-spread, spread + 1))
        # Tight bends are deliberately close to level.  On gentler road the
        # extra grade capacity is used for the four connected uphill stretches.
        budget = 0.028 + (0.095 - 0.028) * smoothstep((minimum_radius - 42.0) / 18.0)
        budget *= smoothstep((along - 45.0) / 30.0) * smoothstep((distances[-1] - along - 15.0) / 30.0)
        capacity.append(capacity[-1] + budget * (distances[index + 1] - along))
    heights = [0.0, 10.4, 4.0, 20.4, 14.0, 34.4, 26.0, 42.2, 0.0]
    masses = [0.0]
    for index in range(1, len(heights)):
        masses.append(masses[-1] + abs(heights[index] - heights[index - 1]))
    nodes = [value / masses[-1] * capacity[-1] for value in masses]
    profile = []
    for coordinate in capacity[:-1]:
        segment = min(len(heights) - 2, bisect.bisect_right(nodes, coordinate) - 1)
        fraction = (coordinate - nodes[segment]) / (nodes[segment + 1] - nodes[segment])
        profile.append(heights[segment] + (heights[segment + 1] - heights[segment]) * fraction)
    weights = [math.exp(-0.5 * (offset / 16.0) ** 2) for offset in range(-40, 41)]
    total = sum(weights)
    profile = [sum(profile[(index + offset) % count] * weight for offset, weight in zip(range(-40, 41), weights)) / total for index in range(count)]
    floor = min(profile)
    scale = 42.5 / (max(profile) - floor)
    profile = [max(0.0, (value - floor) * scale) for value in profile]
    authored = []
    for x, _, z in anchors:
        best, height = math.inf, 0.0
        for index, start in enumerate(points):
            end = points[(index + 1) % count]
            vx, vz = end[0] - start[0], end[2] - start[2]
            fraction = max(0.0, min(1.0, ((x-start[0])*vx + (z-start[2])*vz) / (vx*vx + vz*vz)))
            error = (start[0] + fraction*vx - x)**2 + (start[2] + fraction*vz - z)**2
            if error < best:
                best = error
                height = profile[index] + (profile[(index + 1) % count] - profile[index]) * fraction
        authored.append((x, height, z))
    final = []
    for index, point in enumerate(authored):
        height = point[1] * 0.76 + (authored[index-1][1] + authored[(index+1) % len(authored)][1]) * 0.12
        if abs(height) < 0.001:
            height = 0.0
        final.append((point[0] * 1.012, height, point[2] * 1.012))
    # Export precision is part of the reproducible authored asset.
    return [tuple(round(value, 6) for value in point) for point in final]


def metrics(points):
    distances = cumulative(points)
    radii, turns, grades = curve_values(points)
    length = distances[-1]
    peaks = []
    for index, point in enumerate(points):
        if point[1] > 1.0 and point[1] > points[index - 1][1] and point[1] >= points[(index+1) % len(points)][1]:
            peaks.append({"sample": index, "distance_m": distances[index], "height_m": point[1]})
    meaningful_signs = []
    for turn in turns:
        if abs(turn) > math.radians(0.5):
            sign = 1 if turn > 0 else -1
            if not meaningful_signs or sign != meaningful_signs[-1]:
                meaningful_signs.append(sign)
    changes = len(meaningful_signs) - (1 if meaningful_signs and meaningful_signs[0] == meaningful_signs[-1] else 0)
    return {
        "samples": len(points), "length_m": length,
        "segment_length_min_m": min(distances[i+1]-distances[i] for i in range(len(points))),
        "segment_length_max_m": max(distances[i+1]-distances[i] for i in range(len(points))),
        "min_approx_radius_m": min(radii),
        "absolute_turn_deg": math.degrees(sum(map(abs, turns))),
        "turn_density_deg_per_100m": math.degrees(sum(map(abs, turns))) / length * 100,
        "direction_changes": changes, "direction_change_min_turn_deg": 0.5,
        "ascent_m": sum(max(0.0, points[(i+1) % len(points)][1]-point[1]) for i, point in enumerate(points)),
        "height_min_m": min(point[1] for point in points),
        "height_max_m": max(point[1] for point in points),
        "max_grade_percent": max(grades) * 100,
        "tight_bend_max_grade_percent_radius_below_45m": max((grades[i] for i, radius in enumerate(radii) if radius < 45.0), default=0.0) * 100,
        "peaks_above_1m": peaks,
    }


def separation_audit(points):
    # Compare nonlocal spans, excluding 80m of neighboring road by route distance.
    distances = cumulative(points)
    nearest, crossings = math.inf, 0
    def cross(a, b, c):
        return (b[0]-a[0])*(c[2]-a[2]) - (b[2]-a[2])*(c[0]-a[0])
    for i, a in enumerate(points):
        b = points[(i+1) % len(points)]
        for j in range(i+2, len(points)):
            gap = min(abs(distances[i]-distances[j]), distances[-1]-abs(distances[i]-distances[j]))
            if gap < 80:
                continue
            c, d = points[j], points[(j+1) % len(points)]
            if cross(a,b,c)*cross(a,b,d) < 0 and cross(c,d,a)*cross(c,d,b) < 0:
                crossings += 1
            vx, vz = d[0]-c[0], d[2]-c[2]
            fraction = max(0.0, min(1.0, ((a[0]-c[0])*vx+(a[2]-c[2])*vz)/(vx*vx+vz*vz)))
            nearest = min(nearest, math.hypot(a[0]-(c[0]+vx*fraction), a[2]-(c[2]+vz*fraction)))
    return {"planar_nonlocal_crossings": crossings, "min_nonlocal_centerline_distance_m": nearest, "local_exclusion_distance_m": 80}


def write_map(anchors):
    fields = '''[gd_resource type="Resource" script_class="MapDefinition" load_steps=2 format=3]
[ext_resource type="Script" path="res://src/content/map_definition.gd" id="1"]
[resource]
script = ExtResource("1")
id = "aurora_run"
display_name = "极光雪境"
description = "暖灯雪村 · 雪松连弯 · 水晶冰洞 · 极光山脊"
laps = 2
road_width = 14.0
follow_continuous_slopes = true
backdrop_view_distance = 1100.0
radius_x = 280.0
radius_z = 280.0
road_color = Color(0.61, 0.77, 0.83, 1)
accent_color = Color(0.22, 0.52, 0.60, 1)
sky_color = Color(0.10, 0.23, 0.36, 1)
world_scene_path = "res://scenes/worlds/aurora_run.tscn"
content_revision = 2
'''
    fields += "route_anchors = PackedVector3Array(" + ", ".join(f"{value:.6f}" for point in anchors for value in point) + ")\n"
    (ROOT / "content/maps/aurora_run.tres").write_text(fields)


def write_svg(points, report):
    min_x, max_x = min(p[0] for p in points), max(p[0] for p in points)
    min_z, max_z = min(p[2] for p in points), max(p[2] for p in points)
    scale = min(720 / (max_x-min_x), 650 / (max_z-min_z))
    def screen(p): return (420+(p[0]-(min_x+max_x)/2)*scale, 430-(p[2]-(min_z+max_z)/2)*scale)
    colors = ["#e8bd71", "#72c6b0", "#8bcde7", "#9ea8dc", "#b09bce", "#cbacd6", "#efc58d", "#9dcdbd"]
    parts = ['<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="1000" viewBox="0 0 1200 1000"><rect width="1200" height="1000" fill="#102c40"/><g font-family="sans-serif" fill="#ecf7f3">', '<text x="36" y="48" font-size="30">极光雪境 · A1 实际路线几何</text>']
    for i, p in enumerate(points):
        a, b = screen(p), screen(points[(i+1) % len(points)])
        parts.append(f'<path d="M{a[0]:.2f},{a[1]:.2f} L{b[0]:.2f},{b[1]:.2f}" fill="none" stroke="{colors[min(7,int(i*8/len(points)))]}" stroke-width="{ROAD_WIDTH*scale:.2f}" stroke-linecap="round"/>')
    for i in range(0,len(points),32):
        x,z=screen(points[i]);parts.append(f'<circle cx="{x:.1f}" cy="{z:.1f}" r="16" fill="#0c263a"/><text x="{x-5:.1f}" y="{z+6:.1f}" font-size="17">{i//32+1}</text>')
    m=report["playable_road"]
    lines=[f"单圈 {m['length_m']:.1f} m",f"固定路宽 {ROAD_WIDTH:.0f} m",f"最小近似弯半径 {m['min_approx_radius_m']:.1f} m",f"转向密度 {m['turn_density_deg_per_100m']:.1f}° / 100 m",f"累计爬升 {m['ascent_m']:.1f} m",f"最高路面 {m['height_max_m']:.1f} m",f"最大纵坡 {m['max_grade_percent']:.2f}%",f"道路采样 {len(points)} 点","首版：稳定抓地、连续路面"]
    for i,line in enumerate(lines):parts.append(f'<text x="835" y="{155+i*48}" font-size="19">{line}</text>')
    d=cumulative(points);profile=' '.join(('M' if i==0 else 'L')+f'{50+1100*d[i]/d[-1]:.2f},{920-p[1]*3:.2f}' for i,p in enumerate(points))+' L1150,920'
    parts += ['<text x="36" y="787" font-size="22">高程 · 纵向放大</text>', '<path d="M50,920 H1150" stroke="#4e6e80"/>',f'<path d="{profile}" fill="none" stroke="#84d5c5" stroke-width="4"/>','<text x="36" y="972" font-size="17">几何由与 CloudRoute 相同的算法计算；驾驶、相机及性能验证记录另行保存。</text>','</g></svg>']
    (OUT / "route-built.svg").write_text("\n".join(parts))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write-map",action="store_true")
    args=parser.parse_args()
    anchors=build_anchors();points=sample(anchors,ROAD_SAMPLES);dense=sample(anchors,DENSE_SAMPLES)
    report={
        "scope":"Deterministic authored geometry, not driving or performance measurements. Godot runtime measurements supersede Python floating-point estimates.",
        "map_id":"aurora_run","content_revision":2,"road_width_m":ROAD_WIDTH,"anchor_count":len(anchors),
        "playable_road":metrics(points),"interpolation_curve_dense_audit":metrics(dense),"separation":separation_audit(points),
        "notes":["The playable road is the 256-point polygon, not the continuous interpolation curve.","At dense interpolation resolution a roughly 0.11m point near 1470m exceeds the 4% tight-bend grade goal (about 4.38%); the actual 256-point road stays below 3% at radius below 45m.","Four principal hill peaks; sub-millimetre start-height noise is removed from exported anchors."],
        "anchors":[{"x":p[0],"y":p[1],"z":p[2]} for p in anchors],
        "points":[{"distance":d,"x":p[0],"y":p[1],"z":p[2]} for d,p in zip(cumulative(points),points)],
    }
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT / "route-design.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n")
    write_svg(points,report)
    if args.write_map:write_map(anchors)
    print(json.dumps({key:report[key] for key in ["playable_road","interpolation_curve_dense_audit","separation"]},ensure_ascii=False,indent=2))


if __name__=="__main__":main()
