extends RefCounted


# 按转向方式生成触摸区域，体感模式下两只拇指各控制一个踏板。
static func pads(g, margin: float, view: Vector2) -> Dictionary:
	if g.steering.active():
		var pedal = Vector2(180, 158)
		var edge = Vector2(margin + 12, view.y - pedal.y - 33)
		var throttle = Vector2(view.x - edge.x - pedal.x, edge.y)
		return {
			"brake": Rect2(edge, pedal),
			"gas": Rect2(throttle, pedal),
			"boost": Rect2(throttle + Vector2(31, -132), Vector2(118, 118))
		}
	if g.split_steering:
		var pad = Vector2(152, 152)
		var step = Vector2(pad.x, 0)
		var left = Vector2(margin, view.y - pad.y - 33)
		var right = Vector2(view.x - margin - pad.x, left.y)
		return {
			"left": Rect2(left, pad),
			"brake": Rect2(left + step, pad),
			"gas": Rect2(right - step, pad),
			"right": Rect2(right, pad),
			"boost": Rect2(right - step + Vector2(17, -132), Vector2(118, 118)),
		}
	var arrows = Vector2(margin + 8, view.y - 164)
	var gas = Vector2(view.x - margin - 132, view.y - 209)
	return {
		"left": Rect2(arrows, Vector2(123, 123)).grow(7),
		"right": Rect2(arrows + Vector2(140, 0), Vector2(123, 123)).grow(7),
		"gas": Rect2(gas, Vector2(124, 168)).grow(8),
		"brake": Rect2(gas + Vector2(-137, 43), Vector2(118, 125)).grow(8),
		"boost": Rect2(gas + Vector2(-132, -91), Vector2(118, 118)),
	}
