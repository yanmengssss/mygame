# 逐风海岸美术资源

游戏直接加载 `assets/` 里的模型、图片和字体。Godot 导入后可在离线环境运行。Blender 文件、模型生成脚本和生成图提示词放在 `artwork/`，打包时由 `.gdignore` 排除。

## 车辆与环境模型

| 可编辑源文件 | 游戏资源 | 用途 |
| --- | --- | --- |
| [Mistral.blend](../artwork/Mistral.blend) | `assets/vehicles/Mistral.glb`、`MistralTraffic.glb` | 自制双门跑车。玩家和计时对手使用完整模型，车流使用简化版 |
| [Traffic.blend](../artwork/Traffic.blend) | `assets/vehicles/Volta.glb`、`Tide.glb` | 两厢车和 SUV，仅用于车流 |
| [Harbor.blend](../artwork/Harbor.blend) | `assets/world/` 中的 11 个 GLB | 山石、帆船、灯塔、街边桌椅、花箱、长椅、路灯、遮阳伞、闪电徽章 |

跑车的车壳、卡钳、四个轮子和氮气喷口共约 4.29 万个三角面。车壳与车轮独立，四轮有各自的旋转中心。交通版跑车约 6900 个三角面，两厢车与 SUV 各约 4200 个三角面。路面碰撞和车辆手感由驾驶逻辑控制。

在 Blender 里以米为单位，车头朝 +Y，+Z 朝上，导出 GLB 时使用 Y Up。保留 `Monocoque`、`Wheel_FL`、`Wheel_FR`、`Wheel_RL`、`Wheel_RR`、`Calipers`、`Afterburner` 以及材质槽名称。车辆阴影、玻璃反射、车漆、车灯和喷口的显示由 Godot 着色器完成。导出时确保氮气喷口也在选择集里。

下面的命令会从建模脚本重新生成对应的 Blender 文件和 GLB，覆盖同名文件。手工编辑过的模型应先另存。运行环境为 Blender 5.2.6 LTS。

```powershell
blender --background --factory-startup --python-exit-code 1 --python artwork/mistral.py
blender --background --factory-startup --python-exit-code 1 --python artwork/traffic.py
blender --background --factory-startup --python-exit-code 1 --python artwork/harbor.py
godot --headless --path . --editor --import
godot --headless --path . --script tests/art.gd
```

## 生成式美术

[提示词清单](../artwork/prompts.json)保存本版使用的文字描述。图标以[游戏内车辆截图](../artwork/car-reference.png)作为参考，启动图由游戏场景和标题合成。

| 文件 | 用途 |
| --- | --- |
| `assets/icon.png` | 工程图标与安卓黄车的原始画面 |
| `assets/launcher/` | 从黄车原画、车身遮罩、海岸背景和单色剪影生成的四个安卓启动器图层，生成方式见[导出说明](development.md#导出-android) |
| `assets/art/villas.png` | 老城立面、店铺、遮阳篷和窗户 |
| `assets/art/port.png` | 商务区幕墙与湖边民宅 |
| `assets/art/peaks.png` | 雪峰全景、车窗和水面反射 |
| `assets/art/trees.png` | 四种树木的透明图集，使用随镜头朝向的平面控制手机负载 |
| `assets/art/palms.png` | 贴在弯曲叶面的棕榈叶、夹竹桃和草丛 |
| `assets/art/cascade.png` | 沿岩壁下落的水流和水雾，水面另有动态泡沫 |

可驶入的近景山路与高低起伏来自地形网格，岩体使用立体模型。远处雪峰全景只作为背景。街道和建筑按地块合批，外墙贴图按楼层切分，阳台、屋顶和部分街边设施有实体几何。车不能进入楼内。

## 外部纹理与许可

下列 11 张纹理由 [Poly Haven](https://polyhaven.com/license) 以 CC0 公开。使用各自的 1K 漫反射贴图，保存在 `assets/materials/`，未将该站许可扩展到其他游戏资源。

| 纹理 | 作者 | 用途 |
| --- | --- | --- |
| [Aerial Grass Rock](https://polyhaven.com/a/aerial_grass_rock) | Rob Tuytel | 山地的大尺度颜色变化 |
| [Asphalt 04](https://polyhaven.com/a/asphalt_04) | Jenelle van Heerden、Sergej Majboroda | 沥青路面变化 |
| [Clay Roof Tiles](https://polyhaven.com/a/clay_roof_tiles) | Amal Kumar | 陶瓦 |
| [Clean Asphalt](https://polyhaven.com/a/clean_asphalt) | Dimitrios Savva | 公路近景的颗粒细节 |
| [Coast Sand 02](https://polyhaven.com/a/coast_sand_02) | Rob Tuytel | 沙岸与碎石地 |
| [Gravel Road](https://polyhaven.com/a/gravel_road) | Amal Kumar | 土路 |
| [Leafy Grass](https://polyhaven.com/a/leafy_grass) | Charlotte Baglioni | 草甸 |
| [Palm Bark](https://polyhaven.com/a/palm_bark) | Charlotte Baglioni | 棕榈树干 |
| [Rectangular Paving](https://polyhaven.com/a/rectangular_paving) | Dimitrios Savva | 人行道 |
| [Rock Face 03](https://polyhaven.com/a/rock_face_03) | Dario Barresi、Rico Cilliers | 岩壁和雪线 |
| [Stone Wall 02](https://polyhaven.com/a/stone_wall_02) | Dario Barresi、Charlotte Baglioni | 墙基和广场 |

游戏界面使用 Noto Sans SC 子集，许可见 [OFL.txt](../assets/OFL.txt)。Godot 引擎的许可见 [Godot.txt](../assets/Godot.txt)。
