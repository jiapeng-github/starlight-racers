"""Code-native layout specifications; not game screenshots or final artwork."""
from pathlib import Path
from html import escape
import json
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'docs/previews/garage-v2/p0'
OUT.mkdir(parents=True, exist_ok=True)
spec = {'units': 'Godot meters, Y up, car forward -Z', 'position': [4, 2.9, -7],
        'look_at': [0, .30, 0], 'vertical_fov_degrees': 43,
        'horizontal_offset': '2 * 8.36 * tan(radians(43)/2) * aspect * 0.145',
        'car_scale': 1.16, 'car_y': .06, 'platform_top_y': -.36,
        'fixed_stage_radius': 2.85, 'background_reframe': 'render each aspect with matching camera, never stretch',
        'blender_axis_mapping': 'Godot (x,y,z) = Blender (x,z,-y); verify with axis marker on first export',
        'status': 'P0 camera baseline; P1 geometry must be reframed if silhouette exceeds protected area'}
(ROOT / 'art/source/garage_v2/camera-p0.json').write_text(json.dumps(spec, ensure_ascii=False, indent=2)+'\n')
for w,h in [(1600,1200),(1280,720),(1600,720)]:
    items = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
             '<style>text{font-family:Arial,"PingFang SC",sans-serif;fill:#173d54} .small{font-size:19px}</style>',
             f'<rect width="{w}" height="{h}" fill="#eee7d9"/>']
    def rect(x,y,rw,rh,fill,label):
        x,y,rw,rh=x*w,y*h,rw*w,rh*h
        items.append(f'<rect x="{x}" y="{y}" width="{rw}" height="{rh}" rx="18" fill="{fill}" stroke="#789ba5" stroke-width="2"/>')
        items.append(f'<text x="{x+16}" y="{y+30}" class="small">{escape(label)}</text>')
    rect(.025,.025,.60,.10,'#d1e6e4','星途车库 · P0 构图规格（非美术效果图）')
    rect(.04,.18,.61,.59,'#c6dfe8','真实 3D 车辆与展台 · 四周保留旋转余量')
    items.append(f'<ellipse cx="{w*.355}" cy="{h*.66}" rx="{w*.265}" ry="{h*.115}" fill="none" stroke="#638e97" stroke-dasharray="10 8"/>')
    rect(.08,.79,.53,.06,'#f5efdf','车型名与拖动提示')
    rect(.025,.88,.295,.095,'#bbe6e9','蓝色彗星 · 选择卡')
    rect(.335,.88,.295,.095,'#f6efdf','橙色探险家 · 选择卡')
    rect(.68,.14,.295,.835,'#fff6e6','准备出发')
    rect(.70,.23,.255,.24,'#c9e4ea','地图预览')
    rect(.70,.50,.255,.13,'#ddebe7','玩法与辅助驾驶')
    rect(.70,.80,.255,.13,'#ffd267','出发 →')
    rect(.81,.025,.165,.08,'#f6efdf','声音 / 设置')
    items.append(f'<rect x="{w*.02}" y="{h*.02}" width="{w*.96}" height="{h*.96}" fill="none" stroke="#c58344" stroke-dasharray="7 7"/>')
    items.append('</svg>')
    (OUT / f'layout-{w}x{h}.svg').write_text('\n'.join(items))
print('P0 camera specification and 3 layout boards written')
