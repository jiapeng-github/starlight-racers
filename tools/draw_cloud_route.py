"""Draw a route/elevation review SVG from the Godot capture's actual road samples."""
import json
from pathlib import Path

root = Path(__file__).resolve().parent.parent
folder = root / 'docs/previews/cloud-expanded'
data = json.loads((folder / 'route.json').read_text())
points, length = data['points'], data['length']
sections = [
    (0, '启航广场', '平缓出发，预留熟悉方向的直道', '#25869b'),
    (.10, '彩虹 S 弯', '左右换向，越过第一组起伏', '#327bc4'),
    (.28, '云海回旋', '宽弯过渡，准备进入长上坡', '#7665b2'),
    (.42, '星穹爬坡', '天文台旁登顶，再向花园下坡', '#bb6c98'),
    (.60, '花园连弯', '下坡接反向弯，视野展开', '#39846a'),
    (.75, '风车高桥', '第三次爬升，风车浮岛作路标', '#b98726'),
    (.88, '归航滑坡', '顺坡回到起终点，开始下一圈', '#cb7646'),
]
svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="1000" viewBox="0 0 1280 1000">',
       '<rect width="1280" height="1000" fill="#f7f4ed"/>',
       '<g font-family="PingFang SC,Heiti SC,sans-serif" fill="#203e50">']
def text(x, y, value, size=18, fill='#203e50', weight='400'):
    svg.append(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}" font-weight="{weight}">{value}</text>')
def line(a, b, color, width):
    svg.append(f'<path d="M {a[0]:.2f} {a[1]:.2f} L {b[0]:.2f} {b[1]:.2f}" stroke="{color}" stroke-width="{width}" stroke-linecap="round"/>')
def circle(x, y, r, fill, stroke='none'):
    svg.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{fill}" stroke="{stroke}" stroke-width="2"/>')
def color(f):
    return [s[3] for s in sections if f >= s[0]][-1]
text(48, 64, '云端嘉年华 · 跑道扩建', 34, weight='650')
text(48, 100, '真实道路数据 / 路线俯视与高程剖面', 17, '#64808b')
ascent = sum(max(0, points[(i+1)%len(points)]['y']-p['y']) for i,p in enumerate(points))
grade = max(abs(points[(i+1)%len(points)]['y']-p['y'])/((points[(i+1)%len(points)]['x']-p['x'])**2+(points[(i+1)%len(points)]['z']-p['z'])**2)**.5 for i,p in enumerate(points))
for x, value in [(48,f'{length/1000:.2f} km / 圈'),(355,'3 组爬升与下坡'),(665,f'最高 {max(p["y"] for p in points):.1f} m'),(955,f'最大坡度 {grade*100:.1f}%')]:
    text(x,153,value,23,weight='600')
svg.append('<rect x="32" y="181" width="704" height="538" rx="24" fill="#fffdfa"/>')
minx,maxx = min(p['x'] for p in points), max(p['x'] for p in points)
minz,maxz = min(p['z'] for p in points), max(p['z'] for p in points)
scale = min(550/(maxx-minx),440/(maxz-minz))
def plan(p):
    return 110+(p['x']-minx)*scale,230+(p['z']-minz)*scale
for i,p in enumerate(points):
    a,b = plan(p),plan(points[(i+1)%len(points)])
    line(a,b,'#e6e5dd',20)
for i,p in enumerate(points):
    a,b = plan(p),plan(points[(i+1)%len(points)])
    line(a,b,color(p['distance']/length),12)
for i,(f,name,desc,c) in enumerate(sections):
    mid = (f+(sections[i+1][0] if i+1<len(sections) else 1))/2
    p = min(points,key=lambda p:abs(p['distance']/length-mid))
    x,y = plan(p)
    circle(x,y,15,c,'#fffdfa')
    text(x-5,y+6,str(i+1),17,'white','600')
    ylegend=230+i*66
    circle(776,ylegend-6,14,c)
    text(771,ylegend,str(i+1),16,'white','600')
    text(803,ylegend,name,23,weight='600')
    text(803,ylegend+28,desc,17,'#64808b')
x,y=plan(points[0])
line((x,y),(x+31,y),'#203e50',3)
line((x+31,y),(x+24,y-5),'#203e50',3)
line((x+31,y),(x+24,y+5),'#203e50',3)
text(x-29,y+35,'起终点 →',16)
text(56,211,'俯视图',16,'#64808b')
text(48,765,f'高程剖面   ·   单圈累计爬升 {ascent:.1f} m',23,weight='600')
text(895,765,'高程纵向放大，非真实坡度比例',15,'#64808b')
def profile(p):
    return 82+p['distance']/length*1140,927-p['y']*5.0
for elevation in [0,10,20]:
    y=927-elevation*5
    line((82,y),(1222,y),'#dce2df',1)
    text(35,y+5,f'{elevation} m',14,'#64808b')
for distance in [0,400,800,1200,length]:
    x=82+distance/length*1140
    line((x,802),(x,932),'#e5e8e3',1)
    text(x-18,955,f'{distance:.0f}',14,'#64808b')
closed=points+[dict(points[0],distance=length)]
for i in range(len(points)):
    line(profile(closed[i]),profile(closed[i+1]),color(closed[i]['distance']/length),5)
text(82,983,'距离 / 米 · 16 米宽路面 · 8 个顺序检查点 · 2 圈比赛',15,'#64808b')
svg.append('</g></svg>')
(folder/'route-plan.svg').write_text('\n'.join(svg))
print(folder/'route-plan.svg')
