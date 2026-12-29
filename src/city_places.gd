extends RefCounted
## 每个地点有两种可重复选择的对话，明信片独立收藏。
const POS = [Vector2(-187.45, -79.1), Vector2(-105, 66), Vector2(-345, 112)]
const FRONT = [Vector2.LEFT, Vector2.UP, Vector2.RIGHT]
const PARK = [Vector2(-190.35, -73), Vector2(-112, 60.5), Vector2(-334.2, 118)]
const DIRECTION = [Vector2.UP, Vector2.RIGHT, Vector2.UP]
const NAMES = ["星港老街", "中央广场", "珊瑚湾"]
const HOSTS = ["阿棠", "林默", "小满"]
const ROLES = ["咖啡师", "摄影师", "冲浪教练"]
const INVITE = ["去喝一杯", "去看照片", "去海边"]
const COLOR = [Color("ff906e"), Color("ffc957"), Color("43e4d1")]
const QUESTIONS = ["我正试两种夏天的味道。你想先尝哪一杯？", "这卷胶片还剩一张。你说，拍拍什么好？", "今天海上风不大。第一次上板，你想学哪一招？"]
const CHOICES = [["橙香冷萃", "椰乳拿铁"], ["拍喷泉的彩虹", "拍长椅上的人"], ["试着站起来", "坐着等一朵浪"]]
const REPLIES = [
	"尝到那点酸了吗？以前我爸就在这个街角卖橙子。",
	"我多留了一点奶泡。看，像不像海湾那片云？",
	"快看水柱左边！刚才一阵风，把彩虹吹到你肩上了。",
	"拍到了。那对老夫妻每天下午都来，一人看半张报纸。",
	"膝盖放松，看远处的灯塔。对，就是这样！",
	"我也喜欢坐着。有次等了半天，等来了一头小海豚。"
]
const TITLES = ["橙子街角", "椰云午后", "风里的彩虹", "两个人的长椅", "灯塔教室", "海豚来信"]
const WALK_AREA = Rect2(-349, -241, 470, 505)


# 在同一地点用相邻两位区分两张可收藏的明信片。
static func card(place: int, option: int) -> int:
	return place * 2 + option


# 返回与当前角色最近的三个休闲地点之一。
static func nearest(p: Vector2) -> int:
	var best = 0
	for i in range(1, POS.size()):
		if p.distance_squared_to(POS[i]) < p.distance_squared_to(POS[best]):
			best = i
	return best
