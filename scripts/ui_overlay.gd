class_name UIOverlay
extends Node2D

## 立即模式 UI 总控：菜单 / HUD / 暂停 / 结算 与点击热区共用同一份布局。
## 放在 CanvasLayer 里，不受画面震动影响；坐标全部跟随实际视口。颜色走 UISkin Token。

const CFG := preload("res://scripts/game_config.gd")

var main: Node
var skin: UISkin
var font: Font

var pressed := ""
var pressed_t := 0.0
var menu_buttons := {}
var settings_buttons := {}
var game_buttons := {}
var pause_buttons := {}
var over_buttons := {}
var upgrade_buttons := {}

var _t := 0.0
var _banner_t := 0.0
var _banner_zone := 1
var _warning_t := 0.0
var _last_zone := 1
var _fade := 1.0
var _last_state := ""
var _modal_t := 0.0
var _boss_bar_k := 0.0
var _boss_was := false
var _lv_pulse := 0.0
var _last_lv := 0


func _ready() -> void:
	skin = UISkin.new(font)


func _process(delta: float) -> void:
	_t += delta
	pressed_t = maxf(0.0, pressed_t - delta)
	if main == null:
		return
	var state := _state()
	if state != _last_state:
		if _last_state != "" and (state == "menu" or _last_state == "menu"):
			_fade = 1.0
		_modal_t = 0.0
		# C3：从菜单/设置进入游戏（含首局）时强制弹出当前星区入场横幅
		if (state == "game" or state == "paused" or state == "upgrade" or state == "over") \
				and (_last_state == "menu" or _last_state == "settings" or _last_state == ""):
			_banner_zone = int(main.zone)
			_banner_t = 2.4
		_last_state = state
	_fade = maxf(0.0, _fade - delta * 3.4)
	if state == "paused" or state == "over" or state == "upgrade" or state == "settings":
		_modal_t += delta
	# B2 解耦后：display_score/display_boss_hp/hurt_flash/shield_flash 由 main._process 驱动，这里只读。
	if not bool(main.in_menu):
		if int(main.zone) != _last_zone:
			_last_zone = int(main.zone)
			_banner_zone = _last_zone
			_banner_t = 2.4
		# WARNING 覆盖 3s 清场预警 + Boss 入场（Unity Announce WARNING 2.7s）
		if float(main.boss_warn) > 0.0 or (main.boss != null and bool(main.boss_pending)):
			_warning_t = maxf(_warning_t, 0.55)
	_banner_t = maxf(0.0, _banner_t - delta)
	_warning_t = maxf(0.0, _warning_t - delta)
	# Phase 3 纯视觉时钟：Boss 血条展开 / 武器升级脉冲（边缘闪衰减已归 main）
	var has_boss := main.boss != null
	if has_boss and not _boss_was:
		_boss_bar_k = 0.0
	_boss_was = has_boss
	if has_boss:
		_boss_bar_k = minf(1.0, _boss_bar_k + delta * 2.2)
	var lv_now := int(main.weapons.active().level)
	if _last_lv > 0 and lv_now > _last_lv:
		_lv_pulse = 0.7
	_last_lv = lv_now
	_lv_pulse = maxf(0.0, _lv_pulse - delta)
	queue_redraw()


func _state() -> String:
	if bool(main.in_menu):
		return "settings" if bool(main.settings_open) else "menu"
	if bool(main.game_over):
		return "over"
	if bool(main.upgrade_pending):
		return "upgrade"
	if bool(main.paused):
		return "paused"
	return "game"


func _ease_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _draw_fade(vw: float, vh: float) -> void:
	if _fade > 0.0:
		draw_rect(Rect2(0, 0, vw, vh), Color(skin.BG_PRIMARY.r, skin.BG_PRIMARY.g, skin.BG_PRIMARY.b, _fade * 0.82))


func _draw() -> void:
	if main == null:
		return
	var vs := get_viewport_rect().size
	var vw := vs.x
	var vh := vs.y
	var st: float = CFG.SAFE_TOP
	var sb: float = CFG.SAFE_BOTTOM
	var sl: float = CFG.SAFE_LEFT
	var sr: float = CFG.SAFE_RIGHT
	var flash := pressed if pressed_t > 0.0 else ""
	if bool(main.in_menu):
		if bool(main.settings_open):
			settings_buttons = UISettings.draw(self, skin, main, vw, vh, st, sb, _t, flash,
				_ease_out(_modal_t / 0.32))
		else:
			menu_buttons = UIMenu.draw(self, skin, main, vw, vh, st, sb, _t, flash)
		_draw_fade(vw, vh)
		return
	game_buttons = UIHud.draw(self, skin, main, vw, vh, st, sb, sl, sr, _t, flash,
		_boss_bar_k, _lv_pulse)
	if float(main.hurt_flash) > 0.0:
		skin.edge_flash(self, vw, vh, skin.RED, float(main.hurt_flash) / 0.7)
	if float(main.shield_flash) > 0.0:
		skin.edge_flash(self, vw, vh, skin.ACCENT_CYAN, float(main.shield_flash) / 0.6)
	if bool(main.upgrade_pending):
		_draw_upgrade(vw, vh, st, sb, flash)
	elif bool(main.paused):
		_draw_pause(vw, vh, st, sb, flash)
	elif bool(main.game_over):
		_draw_results(vw, vh, st, sb, flash)
	else:
		_draw_banners(vw, vh, st)
		_draw_tutorial(vw, vh, sb)
	_draw_fade(vw, vh)


func press(p: Vector2) -> String:
	if main == null:
		return ""
	if bool(main.upgrade_pending):
		for k in upgrade_buttons:
			if Rect2(upgrade_buttons[k]).has_point(p):
				return _flash_action("upgrade_" + String(k))
		return ""
	if bool(main.in_menu):
		if bool(main.settings_open):
			for k in settings_buttons:
				if Rect2(settings_buttons[k]).has_point(p):
					return _flash_action(String(k))
			return ""
		for k in menu_buttons:
			if Rect2(menu_buttons[k]).has_point(p):
				var key := String(k)
				if key == "start" or key == "settings" \
						or key == "mode_campaign" or key == "mode_endless":
					return _flash_action(key)
				return _flash_action("diff_" + key)
		return ""
	if bool(main.game_over):
		for k in over_buttons:
			if Rect2(over_buttons[k]).has_point(p):
				return _flash_action(String(k))
		# C2：去掉 0.6s 后全屏点按=重开的兜底，避免看结算数据时误触重开；
		# 重开只走显式按钮（键盘 R / Enter 仍可用）。
		return ""
	if bool(main.paused):
		for k in pause_buttons:
			if Rect2(pause_buttons[k]).has_point(p):
				return _flash_action(String(k))
		return ""
	for k in game_buttons:
		if Rect2(game_buttons[k]).has_point(p):
			return _flash_action(String(k))
	return ""


func _flash_action(action: String) -> String:
	pressed = action.trim_prefix("diff_") if action.begins_with("diff_") else action
	if action.begins_with("diff_"):
		pressed = action.substr(5)
	pressed_t = 0.20
	# C3：UI 按钮点击音。nova 与三选一自带音效（play_nova / play_pick），不叠音。
	if main != null and main.sfx != null and action != "nova" \
			and not action.begins_with("upgrade_"):
		main.sfx.play_click()
	return action


func _draw_upgrade(vw: float, vh: float, st: float, sb: float, flash: String) -> void:
	var k := _ease_out(_modal_t / 0.40)
	draw_rect(Rect2(0, 0, vw, vh), Color(skin.BG_PRIMARY.r, skin.BG_PRIMARY.g, skin.BG_PRIMARY.b, 0.62 * k))
	var w := minf(vw - 48.0, 470.0)
	var h := minf(vh - st - sb - 48.0, 500.0)
	var card := Rect2((vw - w) * 0.5, (vh - h) * 0.5 + (1.0 - k) * 38.0, w, h)
	skin.panel(self, card, skin.PAPER, 26.0, skin.BORDER, 4.0, true)
	skin.halftone(self, Rect2(card.position + Vector2(18, 16), Vector2(64, 44)),
		Color(skin.CYAN.r, skin.CYAN.g, skin.CYAN.b, 0.13), 12.0)
	skin.sparkle(self, card.position + Vector2(w - 46, 46), 12.0, skin.GOLD, _t)
	skin.text_spaced_center(self, vw * 0.5, card.position.y + 52.0, "星区突破", 32,
		skin.PINK_DEEP, 40.0, 0)
	skin.text_center(self, vw * 0.5, card.position.y + 76.0,
		"BOSS 已击破 · 选择一项巡航强化", 11, skin.INK_SOFT, 0)
	upgrade_buttons.clear()
	var opt_h := 108.0
	var gap := 10.0
	var start_y := card.position.y + 112.0
	var kind_of := {"damage": "攻击", "nova": "攻击", "overdrive": "攻击", "break": "攻击",
		"hull": "防御", "shield": "防御", "drone": "辅助", "crate": "辅助",
		"speed": "机动", "rift": "裂隙"}
	for i in range(main.upgrade_options.size()):
		var opt: Dictionary = main.upgrade_options[i]
		var r := Rect2(card.position.x + 22.0, start_y + i * (opt_h + gap),
			card.size.x - 44.0, opt_h)
		var pressed := flash == "upgrade_%d" % i
		if pressed:
			r.position.y += 2.0
		upgrade_buttons[str(i)] = r
		# v1.14.0：卡片错峰从右侧滑入
		var ck := _ease_out(clampf((_modal_t - 0.12 - i * 0.08) / 0.28, 0.0, 1.0))
		var rd := Rect2(r.position + Vector2((1.0 - ck) * 46.0, 0.0), r.size)
		var tint: Color = skin.ACCENT_BLUE
		if opt.has("tint"):
			tint = Color.html(String(opt["tint"]))
		skin.panel(self, rd, skin.CREAM, 18.0, tint, 2.5, not pressed)
		# 顶部类别色条 + 右上类别名
		self.draw_rect(Rect2(rd.position.x + 16.0, rd.position.y + 1.0, rd.size.x - 32.0, 4.0), tint)
		var kind_label := String(kind_of.get(String(opt.get("id", "")), "强化"))
		skin.text_right(self, rd.end.x - 50.0, rd.position.y + 27.0, kind_label, 11,
			Color(tint.r, tint.g, tint.b, 0.95))
		self.draw_circle(rd.position + Vector2(36, 54), 24.0,
			Color(tint.r, tint.g, tint.b, 0.18))
		self.draw_arc(rd.position + Vector2(36, 54), 24.0, 0, TAU, 32, tint, 2.0, true)
		var ic := rd.position + Vector2(36, 54)
		var ic_col := skin.INK
		match String(opt.get("icon", "burst")):
			"ship":
				skin.icon_ship(self, ic, 13.0, ic_col)
			"heart":
				skin.icon_heart(self, ic, 12.0, ic_col)
			"shield":
				skin.icon_shield(self, ic, 13.0, ic_col)
			"star":
				skin.icon_star(self, ic, 13.0, ic_col)
			"chevron":
				skin.icon_chevron(self, ic, 13.0, ic_col, 1.0)
			"burst4":
				skin.icon_burst(self, ic, 14.0, ic_col, 4)
			_:
				skin.icon_burst(self, ic, 14.0, ic_col, 8)
		if pressed:
			skin.glow(self, ic, 30.0, tint, 5, 0.25)
		var label := String(opt.get("name", "强化"))
		var stacks := int(opt.get("stacks", 0))
		skin.text(self, rd.position + Vector2(70, 40), label, skin.TEXT_LG, skin.INK)
		skin.text(self, rd.position + Vector2(70, 64), String(opt.get("desc", "")),
			skin.TEXT_SM, Color(skin.INK_SOFT.r, skin.INK_SOFT.g, skin.INK_SOFT.b, 0.9))
		# 当前→升级后层数（纯算术，卡池已滤满级）；免费游戏无货币消耗
		var prog := "当前 ×%d → 升级后 ×%d" % [stacks, stacks + 1] if stacks > 0 \
			else "本次强化 +1 · 无消耗"
		skin.text(self, rd.position + Vector2(70, 88), prog, skin.TEXT_XS,
			Color(tint.r, tint.g, tint.b, 0.95))
		skin.keycap(self, Rect2(rd.end.x - 40.0, rd.position.y + 12.0, 24.0, 22.0),
			str(i + 1), 10)
		skin.icon_chevron(self, rd.position + Vector2(rd.size.x - 30.0, 54.0),
			10.0, tint, 1.0)
	skin.text_center(self, vw * 0.5, card.end.y - 18.0,
		"选择后立即生效 · 进入下一星区", 11, skin.INK_SOFT, 0)


func _draw_pause(vw: float, vh: float, st: float, sb: float, flash: String) -> void:
	var k := _ease_out(_modal_t / 0.32)
	draw_rect(Rect2(0, 0, vw, vh), Color(skin.BG_PRIMARY.r, skin.BG_PRIMARY.g, skin.BG_PRIMARY.b, 0.55 * k))
	var w := minf(vw - 56.0, 440.0)
	var h := minf(vh - st - sb - 80.0, 520.0)
	var card := Rect2((vw - w) * 0.5, (vh - h) * 0.5 + (1.0 - k) * 30.0, w, h)
	skin.panel(self, card, skin.PAPER, 26.0, skin.BORDER, 4.0, true)
	skin.halftone(self, Rect2(card.position + Vector2(16, 16), Vector2(70, 46)),
		Color(skin.PINK.r, skin.PINK.g, skin.PINK.b, 0.15), 12.0)
	skin.sparkle(self, card.position + Vector2(w - 46, 48), 13.0, skin.GOLD, _t)
	skin.text_spaced_center(self, vw * 0.5, card.position.y + 70.0, "暂停", 42, skin.PINK_DEEP, 58.0, 0)
	skin.text_center(self, vw * 0.5, card.position.y + 96.0, "巡航已冻结", 13, skin.INK_SOFT, 0)
	var stats := [
		["分数", "%d" % int(main.score)], ["星区", "%02d" % int(main.zone)],
		["击坠", "%d" % int(main.total_kills)], ["擦弹", "%d" % int(main.graze)],
	]
	for i in range(4):
		var rr := Rect2(card.position.x + 24.0 + (i % 2) * (w - 48.0) * 0.5,
			card.position.y + 122.0 + (i / 2) * 52.0, (w - 60.0) * 0.5, 42.0)
		skin.panel(self, rr, skin.CREAM, 10.0, skin.BORDER, 2.0, false)
		skin.text(self, rr.position + Vector2(12, 17), stats[i][0], 11, skin.INK_SOFT)
		skin.text_right(self, rr.end.x - 12.0, rr.position.y + 28.0, stats[i][1], 18, skin.INK)
	var by := card.position.y + 238.0
	var bw := w - 56.0
	var bh := 56.0
	var gap := 12.0
	var ca: String = String(main.confirm_action)
	pause_buttons = {
		"resume": Rect2(card.position.x + 28.0, by, bw, bh),
		"restart": Rect2(card.position.x + 28.0, by + bh + gap, bw, bh),
		"menu": Rect2(card.position.x + 28.0, by + (bh + gap) * 2.0, bw, bh),
	}
	skin.button(self, pause_buttons["resume"], "继续巡航", skin.PINK, flash == "resume", 24, skin.WHITE)
	skin.button(self, pause_buttons["restart"],
		"确认重新出击？" if ca == "restart" else "重新出击",
		skin.GOLD if ca == "restart" else skin.CYAN, flash == "restart", 24, skin.BG_PRIMARY)
	skin.button(self, pause_buttons["menu"],
		"确认返回主菜单？" if ca == "menu" else "返回主菜单",
		skin.GOLD if ca == "menu" else skin.PAPER, flash == "menu", 22, skin.INK)
	# 设置开关：音乐 / 音效 / 震屏 / 震动（持久化）
	var sy := by + (bh + gap) * 2.0 + bh + 16.0
	var tw := (bw - 24.0) / 4.0
	var opts := [["opt_music", "音乐", bool(main.opt_music)],
		["opt_sfx", "音效", bool(main.opt_sfx)],
		["opt_shake", "震屏", bool(main.opt_shake)],
		["opt_vibration", "震动", bool(main.opt_vibration)]]
	for i in range(4):
		var r := Rect2(card.position.x + 28.0 + i * (tw + 8.0), sy, tw, 40.0)
		pause_buttons[String(opts[i][0])] = r
		var on: bool = opts[i][2]
		skin.panel(self, r, skin.CYAN if on else skin.CREAM, 10.0, skin.BORDER, 2.0, false)
		skin.text_center(self, r.position.x + r.size.x * 0.5, r.position.y + 26.0,
			"%s %s" % [opts[i][1], "开" if on else "关"], 12, skin.BG_PRIMARY if on else skin.INK, 0)
	skin.text_center(self, vw * 0.5, card.end.y - 16.0,
		"点按按钮继续" if bool(main.is_mobile) else "也可以按 P / Esc 继续", 11, skin.INK_SOFT, 0)


func _draw_results(vw: float, vh: float, st: float, sb: float, flash: String) -> void:
	var k := _ease_out(_modal_t / 0.40)
	draw_rect(Rect2(0, 0, vw, vh), Color(skin.BG_PRIMARY.r, skin.BG_PRIMARY.g, skin.BG_PRIMARY.b, 0.62 * k))
	var w := minf(vw - 48.0, 470.0)
	var h := minf(vh - st - sb - 48.0, 640.0)
	var card := Rect2((vw - w) * 0.5, (vh - h) * 0.5 + (1.0 - k) * 40.0, w, h)
	skin.panel(self, card, skin.PAPER, 26.0, skin.BORDER, 4.0, true)
	var grade: String = String(main._grade())
	var tint := skin.GOLD
	match grade:
		"A":
			tint = skin.PINK
		"B":
			tint = skin.CYAN
		"C":
			tint = skin.VIOLET
	var won: bool = bool(main.won)
	var endless: bool = String(main.mode) == "endless"
	skin.text_spaced_center(self, vw * 0.5, card.position.y + 52.0,
		"巡航完成" if won else ("无尽终止" if endless else "巡航终止"), 32,
		skin.GOLD_DEEP if won else skin.PINK_DEEP, 38.0, 0)
	skin.text_center(self, vw * 0.5, card.position.y + 74.0,
		"裂隙尽头 · 你带着信号回来了" if won else "信号消失在裂隙深处", 11, skin.INK_SOFT, 0)
	# v1.15.0：本局首次击破的 Boss 徽章（星图图鉴）
	if int(main.stat_new_boss) >= 0 and int(main.stat_new_boss) < Boss.NAMES.size():
		var bi := int(main.stat_new_boss)
		var bn := "首次击破 · %s %s" % [String(Boss.TITLES[bi]), String(Boss.NAMES[bi])]
		var bw := skin.font.get_string_size(bn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 28.0
		var br := Rect2(vw * 0.5 - bw * 0.5, card.position.y + 86.0, bw, 24.0)
		skin.panel(self, br, skin.GOLD, 9.0, skin.BORDER, 2.0, false)
		skin.text_center(self, vw * 0.5, br.position.y + 17.0, bn, 12, skin.BG_PRIMARY, 0)
	# 三星评级（参考《像素飞机大战》）：1=活下来；2=击杀/擦弹达标；3=满船体且分数达标
	# v1.14.0：星级逐颗弹入（0.35s 起每颗间隔 0.16s）
	var star_y := card.position.y + 150.0
	for i in range(3):
		var sp := Vector2(vw * 0.5 + (i - 1) * 62.0, star_y)
		if i < int(main.stars):
			var sk := _ease_out(clampf((_modal_t - 0.35 - i * 0.16) / 0.30, 0.0, 1.0))
			if sk > 0.0:
				skin.glow(self, sp, 30.0 * sk, skin.GOLD, 5, 0.20 * sk)
				skin.icon_star(self, sp, 21.0 * (0.55 + 0.45 * sk), skin.GOLD)
		else:
			skin.icon_star(self, sp, 21.0,
				Color(skin.INK_SOFT.r, skin.INK_SOFT.g, skin.INK_SOFT.b, 0.28))
	skin.text_center(self, vw * 0.5, star_y + 42.0, "评级 %s" % grade, 13, tint, 0)
	# 分数滚动 count-up（0.15s 起 0.85s 内滚完）
	var cnt := _ease_out(clampf((_modal_t - 0.15) / 0.85, 0.0, 1.0))
	var shown := int(roundf(float(main.score) * cnt))
	skin.text_center(self, vw * 0.5, card.position.y + 228.0, "%d" % shown, 44, skin.INK, 0)
	skin.text_center(self, vw * 0.5, card.position.y + 248.0, "得分", 10, skin.INK_SOFT, 0)
	# 新纪录徽章：分数滚动完后弹入（1.02s 之后）；按当前模式最高分判定
	if int(main.score) >= int(main.best_for_mode()) and int(main.score) > 0 \
			and _modal_t > 1.02:
		var nk := _ease_out(clampf((_modal_t - 1.02) / 0.22, 0.0, 1.0))
		var rr := Rect2(vw * 0.5 - 74.0, card.position.y + 258.0 + (1.0 - nk) * 6.0, 148.0, 24.0)
		skin.panel(self, rr, skin.GOLD, 8.0, skin.BORDER, 2.0, false)
		skin.text_center(self, vw * 0.5, rr.position.y + 17.0, "新纪录", 11, skin.BG_PRIMARY, 0)
	var zn: String = String(UIMenu.ZONE_NAMES[clampi((int(main.zone) - 1) % 10, 0, 9)])
	# B3：各模式只显示自己的纪录（无尽：最远区数 + 无尽最高分；巡航：巡航最高分）
	var record_text := ("%02d 区 · %d" % [int(main.best_endless), int(main.best_endless_score)]) if endless else "%d" % int(main.best_campaign_score)
	var rows := [
		["最远星区", "%02d  %s" % [int(main.zone), zn]],
		["击坠", "%d" % int(main.total_kills)],
		["擦弹 / 裂隙", "%d / %d" % [int(main.graze), int(main.rift)]],
		["无尽纪录" if endless else "最高分", record_text],
	]
	for i in range(4):
		var rr := Rect2(card.position.x + 26.0, card.position.y + 296.0 + i * 40.0, w - 52.0, 32.0)
		skin.panel(self, rr, skin.CREAM, 8.0, skin.BORDER, 1.5, false)
		skin.text(self, rr.position + Vector2(12, 21), rows[i][0], 12, skin.INK_SOFT)
		skin.text_right(self, rr.end.x - 12.0, rr.position.y + 22.0, rows[i][1], 15, skin.INK)
	var by := card.position.y + 296.0 + 4 * 40.0 + 14.0
	var bw := w - 56.0
	var campaign_win: bool = bool(main.won) and String(main.mode) == "campaign"
	over_buttons = {}
	if campaign_win:
		# v1.9.0：第 10 区通关分流——继续无尽（每 10 区 +20%）或结束
		over_buttons["endless_continue"] = Rect2(card.position.x + 28.0, by, bw, 62.0)
		over_buttons["menu"] = Rect2(card.position.x + 28.0, by + 74.0, bw, 48.0)
		skin.button(self, over_buttons["endless_continue"], "继续无尽", skin.GOLD,
			flash == "endless_continue", 26, skin.BG_PRIMARY)
		skin.button(self, over_buttons["menu"], "结束巡航 · 返回主菜单", skin.PAPER,
			flash == "menu", 19, skin.INK)
		skin.text_center(self, vw * 0.5, card.end.y - 16.0,
			"无尽每 10 区难度 +20%" if bool(main.is_mobile) else "Enter 继续无尽 · Esc 结束", 11,
			skin.INK_SOFT, 0)
	else:
		over_buttons["retry"] = Rect2(card.position.x + 28.0, by, bw, 58.0)
		over_buttons["menu"] = Rect2(card.position.x + 28.0, by + 70.0, bw, 48.0)
		skin.button(self, over_buttons["retry"], "再来一次", skin.PINK, flash == "retry", 26, skin.WHITE)
		skin.button(self, over_buttons["menu"], "返回主菜单", skin.PAPER, flash == "menu", 20, skin.INK)
		skin.text_center(self, vw * 0.5, card.end.y - 16.0,
			"点按按钮继续" if bool(main.is_mobile) else "R / Enter 快速重开", 11, skin.INK_SOFT, 0)


func _draw_tutorial(vw: float, vh: float, sb: float) -> void:
	# v1.13.0：新手前 TUTORIAL_RUNS 局，开局 9 秒内分两段提示操作（不挡战斗、可淡出）
	if not bool(main.tutorial_on) or bool(main.paused) or bool(main.game_over) or bool(main.upgrade_pending):
		return
	var tt: float = float(main.tutorial_t)
	var text := ""
	var a := 0.0
	if tt >= 0.5 and tt <= 4.5:
		text = "拖动屏幕移动 · 自动开火" if bool(main.is_mobile) \
			else "WASD / 方向键或鼠标拖动移动 · 自动开火"
		a = clampf(minf((tt - 0.5) / 0.35, (4.5 - tt) / 0.35), 0.0, 1.0)
	elif tt >= 4.9 and tt <= 8.9:
		text = "右下角：冲刺闪避 · 星爆 100% 释放 · 换线切换武器" if bool(main.is_mobile) \
			else "空格 冲刺 · X 星爆 · Tab 换线 · P 暂停"
		a = clampf(minf((tt - 4.9) / 0.35, (8.9 - tt) / 0.35), 0.0, 1.0)
	if text == "" or a <= 0.01:
		return
	var w := skin.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 44.0
	var y := vh - sb - 148.0
	var r := Rect2(vw * 0.5 - w * 0.5, y - 22.0, w, 36.0)
	skin.panel(self, r, Color(skin.BG_PANEL.r, skin.BG_PANEL.g, skin.BG_PANEL.b, 0.88 * a), 12.0,
		Color(skin.CYAN.r, skin.CYAN.g, skin.CYAN.b, 0.75 * a), 2.0, false)
	skin.text_center(self, vw * 0.5, y + 2.0, text, 13,
		Color(skin.INK.r, skin.INK.g, skin.INK.b, a), 0)


func _draw_banners(vw: float, vh: float, st: float) -> void:
	if _banner_t > 0.0:
		var a := clampf(_banner_t / 0.6, 0.0, 1.0) * clampf((2.4 - _banner_t) / 0.25, 0.0, 1.0)
		var y := st + vh * 0.30
		draw_rect(Rect2(0, y - 54.0, vw, 108.0), Color(skin.BG_PRIMARY.r, skin.BG_PRIMARY.g, skin.BG_PRIMARY.b, 0.55 * a))
		draw_rect(Rect2(0, y - 54.0, vw, 3), Color(skin.WHITE.r, skin.WHITE.g, skin.WHITE.b, 0.35 * a))
		draw_rect(Rect2(0, y + 51.0, vw, 3), Color(skin.WHITE.r, skin.WHITE.g, skin.WHITE.b, 0.35 * a))
		var zone_label := "星区 %02d" % _banner_zone
		var depth_pct := int(roundf((CFG.endless_scale(int(_banner_zone)) - 1.0) * 100.0))
		if depth_pct > 0:
			zone_label += "  ·  深度 +%d%%" % depth_pct
		skin.text_center(self, vw * 0.5, y - 8.0, zone_label, 12,
			Color(skin.WHITE.r, skin.WHITE.g, skin.WHITE.b, a), 0)
		skin.text_spaced_center(self, vw * 0.5, y + 32.0,
			String(UIMenu.ZONE_NAMES[clampi((_banner_zone - 1) % 10, 0, 9)]), 30,
			Color(skin.WHITE.r, skin.WHITE.g, skin.WHITE.b, a), 38.0, 3)
	if _warning_t > 0.0:
		var a := clampf(_warning_t / 0.5, 0.0, 1.0)
		var y := st + vh * 0.40
		draw_rect(Rect2(0, y - 40.0, vw, 80.0), Color(skin.WARNING_BG.r, skin.WARNING_BG.g, skin.WARNING_BG.b, 0.72 * a))
		# v1.14.0：横幅内扫光 + 箭头左右脉动 + 文字呼吸
		var sweep_x := fposmod(_t * 260.0, vw + 160.0) - 80.0
		draw_rect(Rect2(sweep_x, y - 40.0, 70.0, 80.0), Color(1.0, 0.5, 0.3, 0.10 * a))
		var cx := 150.0 + 8.0 * sin(_t * 10.0)
		skin.icon_chevron(self, Vector2(vw * 0.5 - cx, y + 8.0), 18.0,
			Color(skin.WARNING_TINT.r, skin.WARNING_TINT.g, skin.WARNING_TINT.b, a), -1.0)
		skin.icon_chevron(self, Vector2(vw * 0.5 + cx, y + 8.0), 18.0,
			Color(skin.WARNING_TINT.r, skin.WARNING_TINT.g, skin.WARNING_TINT.b, a), 1.0)
		skin.text_center(self, vw * 0.5, y + 18.0, "W A R N I N G", 30,
			Color(skin.WHITE.r, skin.WHITE.g, skin.WHITE.b, a * (0.72 + 0.28 * sin(_t * 14.0))), 3)
		skin.text_center(self, vw * 0.5, y + 36.0, "大型旗舰接近", 11,
			Color(skin.WARNING_TEXT.r, skin.WARNING_TEXT.g, skin.WARNING_TEXT.b, a), 0)
	# v1.14.0：Boss 阶段切换横幅（阶段 II / III）
	if float(main.phase_banner_t) > 0.0:
		var pt: float = float(main.phase_banner_t)
		var k_in := clampf((1.4 - pt) / 0.18, 0.0, 1.0)
		var pa := clampf(pt / 0.35, 0.0, 1.0) * k_in
		var py := st + vh * 0.50
		var half := 150.0 * _ease_out(k_in)
		draw_rect(Rect2(vw * 0.5 - half, py - 24.0, half * 2.0, 48.0),
			Color(skin.BG_PRIMARY.r, skin.BG_PRIMARY.g, skin.BG_PRIMARY.b, 0.72 * pa))
		draw_rect(Rect2(vw * 0.5 - half, py - 24.0, half * 2.0, 2.0),
			Color(skin.PINK.r, skin.PINK.g, skin.PINK.b, 0.85 * pa))
		draw_rect(Rect2(vw * 0.5 - half, py + 22.0, half * 2.0, 2.0),
			Color(skin.PINK.r, skin.PINK.g, skin.PINK.b, 0.85 * pa))
		skin.text_center(self, vw * 0.5, py + 9.0, String(main.phase_banner_text), 24,
			Color(skin.WHITE.r, skin.WHITE.g, skin.WHITE.b, pa), 2)
