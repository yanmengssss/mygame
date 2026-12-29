"""Subset the OFL-licensed Noto Sans SC for the offline HUD. Requires fonttools."""
import sys
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

root = Path(__file__).resolve().parent.parent
font = TTFont(sys.argv[1] if len(sys.argv)>1 else "C:/Windows/Fonts/NotoSansSC-VF.ttf")
chars = set(range(32,127))
for file in [*(root / "src").glob("*.gd"), root / "dev" / "splash.gd"]:
    chars.update(map(ord,file.read_text(encoding="utf-8")))
chars.update(map(ord,"逐风海岸自由驾驶极限环岛海湾山谷冲刺计时开始继续暂停地图挑战返回音效关闭开启最佳车身颜色成功赛道发现已解锁标记点重置下一距离驾驶保持当前道路方向油门刹车倒车按住漂移氮气冲过终点收集完成全部记录新纪录用时去探索成绩珊瑚湾白帆港青岚山风车岭金砂海滩松林谷"))
sub = subset.Subsetter()
sub.populate(unicodes=chars)
sub.subset(font)
instantiateVariableFont(font, {"wght":800}, inplace=True)
font.save(root / "assets/Hud.ttf")
