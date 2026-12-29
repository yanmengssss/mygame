# 工程与导出

## 运行环境

开发使用 Godot 4.8 标准版、GDScript 和 GL Compatibility 渲染器。工程不依赖插件、后端或资源下载。地图底图、图标、启动画面和字形文件随源码提供。直接在 Godot 中导入 `project.godot` 即可运行。

为便于复现，仓库中保留了以下脚本。

| 文件 | 职责 |
| --- | --- |
| `game.tscn`、`src/game.gd` | 主场景、镜头、菜单、用户设置及本地存档 |
| `src/island.gd` | 路网、地形高度、河湖边界、邻近查询、A* 导航图及碰撞区域 |
| `src/landscape.gd`、`streets.gd`、`city.gd`、`nature.gd` | 按地块生成陆地、道路、桥梁、城区和自然景物 |
| `src/scenery.gd`、`mesh_builder.gd`、`frontage.gd`、`props.gd` | 地块合批、纹理坐标、楼房立面、GLB 资源和实例化布景 |
| `src/*.gdshader` | 车漆、地面接触阴影、植被、岩壁、远山、水面、瀑布和昼昏切换 |
| `artwork/`、`assets/` | 可编辑模型和生成提示词、运行时 GLB、纹理、字体、图标和地图。详见[美术资源](art.md) |
| `src/drive.gd`、`coupe.gd`、`trails.gd`、`sound.gd` | 车辆控制、车身和车轮、扬尘、刹车印及合成音效 |
| `src/events.gd` | 车流、计时挑战、参考车和闪电徽章 |
| `src/atlas.gd`、`navigator.gd`、`hud.gd` | 地图、路径重算、导航箭头、触摸手势和菜单 |
| `tests/` | 路网、通行、驾驶和交互测试，导出时排除 |
| `dev/` | 生成地图、启动画面、字体子集和录屏的开发脚本，导出时排除 |

车辆在 XZ 平面上行驶，北向是负 Z。物理按每秒 60 步计算。场景按固定随机种子生成，主路、城镇和关键地标使用固定位置。碰撞使用车辆的三个圆形接触点与附近的建筑矩形、树木和护栏相交检测。参考车按沿线距离行进，在弯道减速，不会挡住玩家的比赛路线。

## 修改地图

- 在 `src/island.gd` 的 `_expand()` 中增删道路。坐标以米为单位，宽度参数为半幅。需要接通的支路应与干道在同一点相交。
- 改动城镇街道时一并检查 `src/city.gd` 的街区边界与路口设施。改动地标时保留已发布的 `BEACON_ORDER` 存档位序。
- 在项目根目录运行下列命令，重新生成底图并进行导入。图形脚本需要可用的图形环境。

```powershell
godot --path . --script dev/cartography.gd
godot --headless --path . --editor --import
godot --path . --resolution 1280x720 --script dev/splash.gd
godot --headless --path . --editor --import
```

新增文字后，可使用带有 `fonttools` 的 Python 环境运行 `python dev/font.py 路径/NotoSansSC-VF.ttf`。脚本会提取源码和启动图使用的字符，以 800 字重重建 `assets/Hud.ttf`。打包时保留字体许可。

## 测试

将 `godot` 替换为本地 Godot 可执行文件即可。在 Windows 上建议使用文件名以 `_console.exe` 结尾的入口。

```powershell
godot --headless --path . --editor --import
godot --headless --path . --script tests/network.gd
godot --headless --path . --script tests/roads.gd
godot --headless --path . --script tests/gameplay.gd
godot --headless --path . --script tests/art.gd
godot --headless --path . --script tests/touch.gd
godot --path . --resolution 1280x720 --script tests/touch.gd
```

驾驶和触控测试使用独立临时存档。`tests/touch.gd` 在无窗口模式下验证转向、踏板组合、触控中断和新旧存档，`-RunTests` 默认运行这一组。在有图形渲染的环境中，去掉 `--headless` 可运行整套界面流程并将截图写到 `build/`。录屏和定点截图也需要图形环境。

默认布局把左转与刹车放在左手一侧，油门与右转放在右手一侧。`src/hud.gd` 中的 `control_rects()` 同时定义按钮外观和触摸区域。`_drag_hold()` 按触点编号保留踏板，并在手指滑向同侧方向键时附加转向。两键交界各留 8 个逻辑像素的缓冲。移出整组热区、取消触摸、暂停或切到后台会清除相应输入。原来的左侧双键布局可从暂停菜单切换，偏好保存在 `options/split_steering`，旧存档缺少该项时默认分开。

`dev/reel.gd` 使用测试存档逐段驾驶。开头 8 秒将按下、滑动及抬手事件送入游戏触控处理，画面上的圆点标出触点，物理运动以半速展示。后续片段按路线驾驶并同步记录合成音效。录制 1080p 视频时使用工程副本，将其中 `project.godot` 的视口和窗口覆盖分辨率均设为 1920 × 1080。脚本会保留 1280 × 720 的触控布局。

```powershell
godot --path . --write-movie build/reel.avi --fixed-fps 30 --disable-vsync --script dev/reel.gd
```

## 导出 Android

本次构建使用匹配 Godot 4.8 stable 的 Android Release 模板、Android SDK Platform 36、Build Tools 36.1.0、Platform Tools、Command-line Tools 和 JDK。先在 Godot 编辑器中配置安卓 SDK 和 JDK。标准模板直接打包，未启用自定义 Gradle 构建。

在 PowerShell 中使用下面的命令进行本机测试签名打包。参数 `-Godot` 也可传入当前机器上的绝对路径。

```powershell
./dev/build.ps1 -Godot godot -TestSigning -RunTests
```

在原工作区可省略 `-Godot`，脚本会优先找本地工具目录中的 Godot。输出位置为 `build/CoastRush.apk`。脚本中的 `-TestSigning` 使用本机已有的 Android 调试密钥签署 Release 模板构建。不同机器上的签名可能不同。更新已安装版本需要与原包相同的签名。

打算使用自己的密钥时，在本机安全配置 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`、`GODOT_ANDROID_KEYSTORE_RELEASE_USER`、`GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`，省去 `-TestSigning`。源码包不含密钥、导出缓存、Godot 编辑器或 Android SDK。

```powershell
apksigner verify --verbose build/CoastRush.apk
zipalign -c -P 16 -v 4 build/CoastRush.apk
aapt dump badging build/CoastRush.apk
```

`user://coast.cfg` 是可重建的本地进度文件。没有服务端同步、支付或外部账号。
