# 工程与导出

## 运行环境

开发使用 Godot 4.8 标准版、GDScript 和 GL Compatibility 渲染器。工程不依赖插件、后端或资源下载。地图底图、图标、启动画面和字形文件随源码提供。直接在 Godot 中导入 `project.godot` 即可运行。

为便于复现，仓库中保留了以下脚本。

| 文件 | 职责 |
| --- | --- |
| `game.tscn`、`src/game.gd`、`game_commands.gd`、`camera_rig.gd`、`profile.gd` | 主场景、操作分发、驾驶及车库镜头、本地进度 |
| `src/island.gd` | 路网、地形高度、河湖边界、邻近查询、A* 导航图及碰撞区域 |
| `src/landscape.gd`、`streets.gd`、`city.gd`、`nature.gd` | 按地块生成陆地、道路、桥梁、城区和自然景物 |
| `src/scenery.gd`、`mesh_builder.gd`、`frontage.gd`、`props.gd` | 地块合批、纹理坐标、楼房立面、GLB 资源和实例化布景 |
| `src/*.gdshader` | 车漆、地面接触阴影、植被、岩壁、远山、水面、瀑布和昼昏切换 |
| `artwork/`、`assets/` | 可编辑模型和生成提示词、运行时 GLB、纹理、字体、图标和地图。详见[美术资源](art.md) |
| `src/steering.gd`、`tilt_steering.gd`、`control_layout.gd` | 转向来源、重力采样、回正校准和踏板触摸区域 |
| `src/drive.gd`、`coupe.gd`、`trails.gd`、`sound.gd` | 车辆控制、车身和车轮、扬尘、刹车印及合成音效 |
| `src/events.gd`、`traffic.gd`、`traffic_reaction.gd`、`driving_skills.gd` | 计时挑战、参考车、闪电徽章、车流礼让和技巧连击 |
| `src/arena.gd`、`arena_pack.gd`、`arena_racer.gd` | 八车竞速、攻防窗口、对手跟车与换线、名次结算 |
| `src/arena_hud.gd`、`arena_pulse.gd`、`checkpoint_gate.gd` | 车手标记、冲撞光弧和比赛拱门 |
| `src/city_life.gd`、`city_walk.gd`、`city_places.gd` | 进出车辆、步行碰撞与镜头、居民对话和收藏进度 |
| `src/city_hud.gd`、`postcards.gd`、`city_stalls*.gd` | 漫游界面、明信片绘制、摊位模型和占地 |
| `src/pedestrians.gd`、`person*.gd` | 行人路线、附近人物调度、角色造型和动画 |
| `src/signal_cycle.gd`、`traffic.gd`、`road_patrol.gd` | 信号时序、排队净距、车头过线判断和礼让奖励 |
| `src/signal_scene.gd`、`signal_lens.gdshader`、`crosswalk.gd`、`traffic_officer.gd`、`officer_uniform.gd` | 路口标线、灯杆灯色、行人过街和交警动作 |
| `src/road_contact.gd`、`vehicle_contact.gd`、`impact_fx.gd`、`impact_sound.gd` | 场景和车辆碰撞、受力、粒子、镜头与分材质撞击声 |
| `src/atlas.gd`、`navigator.gd`、`hud.gd`、`dashboard.gd`、`free_drive_hud.gd`、`garage.gd`、`menus.gd` | 地图、导航、触摸手势、驾驶仪表、车库和菜单 |
| `tests/` | 路网、通行、驾驶和交互测试，导出时排除 |
| `dev/` | 生成地图、启动画面、字体子集和录屏的开发脚本，导出时排除 |

车辆在 XZ 平面上行驶，北向是负 Z。物理按每秒 60 步计算。场景按固定随机种子生成，主路、城镇和关键地标使用固定位置。玩家车身按半径 1.09 米、中轴长 2.6 米的胶囊近似。固定障碍按最多 0.52 米的移动步长求解，护栏以完整线段注册。对车流检查两车的相对运动路径，并按法向接近速度计算冲击。每步最强的接触触发声画反馈，强度随时间衰减。参考车按沿线距离行进，在弯道减速，不会挡住玩家的比赛路线。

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
godot --headless --path . --script tests/tilt.gd
godot --headless --path . --script tests/tilt_controls.gd
godot --headless --path . --script tests/arena_pack.gd
godot --headless --path . --script tests/arena.gd
godot --headless --path . --script tests/combat.gd
godot --path . --resolution 1600x720 --script tests/arena_ui.gd
godot --headless --path . --script tests/pedestrians.gd
godot --headless --path . --script tests/city_life.gd
godot --path . --resolution 1600x720 --script tests/city_ui.gd
godot --headless --path . --script tests/signal_traffic.gd
godot --headless --path . --script tests/patrol.gd
godot --path . --resolution 1600x720 --script tests/patrol_ui.gd
godot --headless --path . --script tests/skills.gd
godot --headless --path . --script tests/horn.gd
godot --headless --path . --script tests/free_drive.gd
godot --headless --path . --script tests/collision.gd
godot --headless --path . --script tests/traffic_collision.gd
godot --headless --path . --script tests/impact_sound.gd
godot --headless --path . --script tests/impact.gd
godot --path . --resolution 1280x720 --script tests/touch.gd
godot --path . --resolution 1920x1080 --script tests/interaction.gd
godot --path . --resolution 1600x720 --script tests/tilt_ui.gd
godot --path . --resolution 1280x720 --write-movie build/contacts.avi --fixed-fps 30 --disable-vsync --script tests/impact.gd
```

驾驶和触控测试使用独立临时存档。`tests/touch.gd` 在无窗口模式下验证转向、踏板组合、触控中断和新旧存档，`-RunTests` 默认运行这一组。在有图形渲染的环境中，去掉 `--headless` 可运行整套界面流程并将截图写到 `build/`。录屏和定点截图也需要图形环境。

手机默认读取 [Godot 加速度计](https://docs.godotengine.org/en/stable/classes/class_input.html#class-input-method-get-accelerometer)，工程已启用 `input_devices/sensors/enable_accelerometer`。物理帧取屏幕横轴分量与向量长度的比值计算倾角。左右 2.5° 以内保持直行，25° 满舵。暂停时继续采样，握稳约 0.2 秒可校准，手动中位只在本次运行中生效。信号持续无效时临时回退按键，恢复时清除旧触点并收起方向键。

`src/control_layout.gd` 同时定义踏板和触摸区域。体感时滑动踏板不会附加转向。桌面默认使用左右分开布局，触点可从踏板向同侧方向键滑动，交界各留 8 个逻辑像素的缓冲。移出热区、取消触摸、暂停或切到后台会清除相应输入。手机转向偏好保存为 `options/tilt_steering`，缺少该项的旧档首次启用体感。两套按键布局仍使用 `options/split_steering`。

`dev/reel.gd` 使用测试存档逐段驾驶。开头 8 秒将按下、滑动及抬手事件送入游戏触控处理，画面上的圆点标出触点，物理运动以半速展示。后续片段按路线驾驶并同步记录合成音效。录制 1080p 视频时使用工程副本，将其中 `project.godot` 的视口和窗口覆盖分辨率均设为 1920 × 1080。脚本会保留 1280 × 720 的触控布局。

```powershell
godot --path . --write-movie build/reel.avi --fixed-fps 30 --disable-vsync --script dev/reel.gd
```

`dev/arena_reel.gd` 用独立存档从海湾短途赛的正常发车阵列起步，按 60 Hz 物理步模拟手机倾角和触控。画面包含反击、氮气和主动冲撞。用下列命令录制 30 帧视频。

```powershell
godot --path . --resolution 1280x720 --write-movie build/arena-run.avi --fixed-fps 30 --disable-vsync --script dev/arena_reel.gd
```

`dev/city_reel.gd` 通过游戏内的控制区依次拜访三个地点，展示下车、移动、与居民对话、收集明信片和回车鸣笛。录制使用独立存档。

```powershell
godot --path . --resolution 1280x720 --write-movie build/city-run.avi --fixed-fps 30 --disable-vsync --script dev/city_reel.gd
```

`dev/patrol_reel.gd` 从城市漫游进入交警岗，录下让行、敬礼和绿灯通行的完整周期。

```powershell
godot --path . --resolution 1280x720 --write-movie build/patrol-run.avi --fixed-fps 30 --disable-vsync --script dev/patrol_reel.gd
```

## 导出 Android

安卓桌面使用独立的前景、背景、主题单色层和旧版圆角图标。修改原画或 `dev/launcher/` 的 SVG 后，运行 `godot --headless --path . --script dev/launcher_icons.gd` 再重新导入。发布包使用 `export_presets.cfg` 中的四个 `launcher_icons` 路径。具体外轮廓由[安卓桌面的自适应图标遮罩](https://developer.android.com/develop/ui/compose/system/icon_design_adaptive)决定。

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

`user://coast.cfg` 是本地进度文件。开发版追加 `progress/skill_best` 和 `options/haptics`，旧档缺省值分别为 0 和开启。仅保存已结算的技巧最佳成绩。原有车漆序号不变，薄荷绿追加为第 6 种。没有服务端同步、支付或外部账号。
