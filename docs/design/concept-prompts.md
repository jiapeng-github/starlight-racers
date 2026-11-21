# 效果图生成记录

日期：2026-10-07。方式：内置 image_gen；未使用 CLI/API fallback。

效果图是美术和交互方向参考，不是当前 Godot 实机截图。既有概念图保留，不覆盖。新增图只作为设计资料，不作为运行时贴图或现成车模。

## 比赛效果图

文件：`art/reference/cloud-carnival-gameplay-v2.png`。

```text
Use case: stylized-concept
Asset type: production art target for an original mobile/tablet 3D racing game named 星途赛车, landscape 16:9 high resolution.
Primary request: A gorgeous but readable premium stylized 3D actual-gameplay concept, appropriate for an 8 year old, substantial refinement and coherent art direction, not a poster. Camera follows behind a toy-scale but sophisticated cobalt-blue and turquoise sports car with orange trim, rounded body panels, thick rubber tires, beautiful distinct lacquer/glass/rubber materials; car fully visible bottom center taking about 23 percent of image width. Visible wheels correctly grounded on the road, four wheels total, no weapons. Ahead are exactly two distinct friendly racers (orange buggy and cream red retro coupe); player's HUD position is 3/3.
Scene: Cloud Carnival, a broad continuous cream paved raceway sweeping right toward an elegant ivory and coral sky-city observatory. Turquoise route markers and robust rounded guardrails on both sides. Sunlit floating gardens, layered cloud sea, distant waterfall and one whimsical airship create depth. Distinct foreground road, middle architecture and softly simplified distant scenery. Architectural detail rich but clean and repeatable like modular game assets. No dangerous gap in the racing line, no impossible disconnected road, no clutter on playable road. Soft warm late-afternoon sun; elegant stylized game-quality shading with baked-looking indirect light and restrained shadows. No photorealism, no flat primitive low poly look, no excessive bloom, no strong motion blur.
UI: minimal polished mobile HUD, translucent dark navy pill panels with crisp white text and warm yellow accents. Upper left reads "3/3" and smaller "名次"; top center small pill reads "云端嘉年华" then "第 1/2 圈"; upper right round pause icon. Bottom left TWO large separated rounded-square touch buttons containing left and right arrow icons, bottom right ONE large round boost button with lightning icon and text "加速", a small cooldown rim. Small "96 km/h" above boost. Keep all HUD inset from edges, clear track view and car unobstructed. Leave small corner safety margins. Controls sized visibly for young child's thumbs. No minimap or keyboard shortcuts.
Text: render only the specified short HUD strings, no extra decorative words, no brands or logos, no watermarks. This is a full bleed screen concept, not a device photograph or a collage.
```

## 车库／选图效果图

文件：`art/reference/garage-world-select-v2.png`。先生成菜单初稿，再以比赛图为风格参考修正车身比例、材质和背景文字。初稿不作为最终目标。

初始提示词：

```text
Use case: ui-mockup
Asset type: polished high-fidelity 4:3 landscape tablet game garage and world-selection screen, original Chinese family racing game.
Primary request: Beautiful premium stylized 3D racing game menu for age 8+, tactile automotive materials and a calm readable tablet interface, full screen design without a physical device frame. Show exactly 3 clearly different selectable vehicles and exactly 2 available world cards. This is a proposed end-product art direction, no technical annotations.
Composition: top slim navigation bar says "星途赛车" left, small gear icon far right. Left 60% has a spacious elegant sunlit hangar garage with curved ivory roof and turquoise metal details, distant sky beyond the window. Main selected cobalt blue/turquoise sports car with orange stripe on a circular matte turntable, front three-quarter view, beautifully modeled rounded body, actual wheels and rubber tires, playful proportions but not babyish. To its left or below a clean small title "蓝色彗星" and subtitle "轻巧 · 均衡". Beneath the main car is a row of exactly three car selection thumbnail cards: selected blue coupe labeled "蓝色彗星", large-wheel orange buggy labeled "橙色探险家", and cream/red retro coupe labeled "奶油闪电"; these have genuinely different silhouettes. Selection is indicated by turquoise border and checkmark, no prices or currencies.
Right 36% panel: heading "选择世界"; two generously sized illustrated landscape cards stacked. First card selected, labeled "云端嘉年华", showing ivory observatory towers and a broad bridge among clouds in warm sunshine. Second card labeled "极光雪境", showing a looping icy blue mountain road through pine trees and warm cabins under turquoise aurora, with clear guardrails, strongly visually distinct. Below cards, small quiet text "更多世界，陆续启程". Bottom of right panel a clear wide yellow-orange primary button labeled "开始试驾". Above it a small pill "辅助驾驶  开" with a simple selected toggle.
Visual style: restrained navy translucent cards, large crisp white Chinese typography, ivory surface, turquoise accents, restrained orange action color. Clean professional spacing, rounded corners, elegant light and material quality. No tiny stat spreadsheet, no shop, no unlock currency, no ads, no popups, no battle pass, no exaggerated rainbow UI, no irrelevant text. All labels must match the specified strings exactly. Maintain generous margins for tablet safe area. Polished game UI rather than a marketing poster.
```

最终修改提示词：

```text
Use case: precise-object-edit
Image 1 is the garage/menu EDIT TARGET. Image 2 is ONLY the style and original blue car reference from gameplay.
Keep Image 1's overall 4:3 composition, all main Chinese interface labels, two world cards, three vehicle selection slots and their order, selected indicators, primary button, and toggle. Make one coherent art-direction correction: replace the main blue showroom car and its blue thumbnail with the SAME original chunky rounded toy-sports-car design language as Image 2. Show it front-three-quarter, cobalt blue/turquoise body, thick orange center stripe and accents, short wide wheelbase, thick stylized tires, rounded simple headlamps, no badge or manufacturer logo, no recognizable real-world production-car body shape. The entire image's car and hangar rendering should match the refined stylized game materials of Image 2 rather than glossy automotive photography. Keep high craftsmanship, soft baked-looking lighting, simplified clean material detail, and clean readable UI. Match the orange buggy and cream/red coupe thumbnails to this stylized toy-like rendering while preserving distinctive silhouettes. Remove ALL decorative English and Chinese slogans from walls, pillars, banners and map art; leave those background surfaces unlettered with simple abstract star emblems. Preserve only UI text exactly: 星途赛车; 蓝色彗星; 轻巧 · 均衡; 橙色探险家; 奶油闪电; 选择世界; 云端嘉年华; 极光雪境; 更多世界，陆续启程; 辅助驾驶  开; 开始试驾. No extra text, logos or watermarks.
```

## 人工检查和落地限制

- 比赛图中的 3/3 与前方两辆对手车一致；左右和加速按钮可辨认，主车与道路未被 HUD 遮挡。
- 菜单图有三种车型、两张地图、辅助驾驶和明确开始按钮，主要中文标签可读。
- 概念图不定义精确车身几何；正式车模制作前补齐前/侧/后视图，统一比赛和车库模型。
- 图中的道路发光符号只作为材质参考；实际弯道箭头必须与路线采样结果一致，两侧不能互相指反。
- 材质反射、远景建筑密度、天空体积感按真机预算还原，不逐像素复刻。手机布局采用分步选车/选图，不能缩小平板双栏界面。

