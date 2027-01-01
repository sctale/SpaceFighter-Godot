# SPEC：REVIEW 缺陷修复与体验优化（v1.15.1）

> 2027-01-01。**状态：已完成（全部批次 A-D）。** 来源：对 v1.15.0 的代码 REVIEW（Boss 光幕、超频、僚机槽位、震动权限、
> 等离子弹、状态残留、存档污染、纪录串用、返回键等）。纪律：只修缺陷、对齐原版、补测试与文档；
> 不新增玩法/内购；核心数值不变（除 A2 超频封顶与 A3 僚机槽位修复）。玩法与数值以
> `reference/web/www/js`（原 Canvas 版）为准。

## 基线

- 完成结果：`VERIFY_OK checks=250`、`SELFTEST_OK n=28`（退出无泄漏警告）、
  APK `SpaceFighter-Godot-v1.15.1.apk` 五项校验全绿（含 `android.permission.VIBRATE`）；
  真实 `user://save.cfg` 在 selftest / `-shot` 前后未被修改

- 版本 v1.15.0 / versionCode 34 / HEAD `0251737` / tag `v1.15.0`
- 门禁 `VERIFY_OK checks=226`；自检 `SELFTEST_OK n=17`（退出时有 8 个音频对象泄漏警告）
- APK `SpaceFighter-Godot-v1.15.0.apk`：arm64-v8a、v2+v3 签名、包名/版本一致；
  **无任何 uses-permission（缺 VIBRATE，见 A4）**
- 本轮目标版本：**v1.15.1 / versionCode 35**（纯修复 + 内部优化 → 修订号 +1）

## 目标

1. 修复影响公平性与真机功能的缺陷（A 批：5 项）
2. 修复状态残留、测试/截图污染存档、纪录串用等稳定性问题（B 批：6 项）
3. 对齐移动端交互、UI 图标与文档（C 批：6 项）
4. 可选：清理绘制热路径与未使用代码（D 批：4 项，不改视觉/数值）
5. 门禁 / selftest / 截图 / APK 验签全绿；运行 selftest、`-shot` 不修改真实玩家存档

## 范围

**做**：下面 A/B/C/D 全部条目；版本号三处同步；CHANGELOG；截图；APK 导出与验签。
**不做**：完整中英双语（C6 只把假开关改为“暂不可用”）；新玩法、新 Boss、新武器；核心数值
重平衡（除列明条目）；Windows EXE 构建；git push / tag / GitHub Release（需要时另行授权）。

## 验证命令（项目根目录）

```powershell
godot --headless --path . --script res://tools/verify_numbers.gd
godot --headless --path . -- -selftest
godot --path . --resolution 540x960 -- -shot settings
godot --path . --resolution 540x960 -- -shot drones
godot --path . --resolution 540x960 -- -shot zone_banner
& .\.trae\skills\godot-build\export-android.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\.trae\skills\godot-build\verify-apk.ps1 SpaceFighter-Godot-v1.15.1.apk
```

---

## 批次 A — 玩法与真机功能修复

### A1 Boss「裂隙光幕」(move 13) 对齐原版
- 文件：`scripts/boss.gd:592-623`；基准 `reference/web/www/js/entities.js:2219-2249`
- [x] **改**：`fire13` 的列坐标去掉 Boss 偏移：
  `var fx := clampf((c + 0.5) * step13, 10.0, CFG.VIEW.x - 10.0)`（不再加 `pos.x - VIEW.x*0.5`）。
- [x] **改**：把列坐标抽成纯函数 `GameConfig.wall_col_x(col, cols, w) -> float`
  （`clampf((col + 0.5) * w / cols, 10.0, w - 10.0)`），`plan13` 的 `gx` 与 `fire13` 的 `fx`
  共用同一坐标系（`gx = wall_col_x(gap_idx, cols, w) + gap_w*0.5` 或按同公式推导），
  保证青环提示中心 == 缺口中心。
- [x] **改**：补上原版缺失的节拍 `_at(1.92, fire13)`（`entities.js:2246`）；
  顺序：0.10 plan → 0.62 fire+fan → 1.40 plan → **1.92 fire** → (p≥2) 2.30 plan → 2.70 fire+ring。
- [x] **测（verify）**：新增 `wall_col_x` 断言：第 0 列/最后一列夹在 `[10, w-10]`；
  缺口中心与 `plan13` 的 `gx` 公式一致（3 条）。
- [x] **测（selftest）**：`_reset_game(); _start_boss(); boss.entered=true;` 设
  `boss.move_index=13; boss.phase=0; boss._begin_move();` 推进 2.0s（`_tick_pending` +
  `_tick_move`），断言 1.92s 节拍确实发射过（按时间点统计墙弹数量 ≥ 两轮）。
- [x] **验收**：Boss 战中光幕青环与弹墙缺口重合；截图/录像人工复核（移动端或桌面）。

### A2 超频上限修复（击杀延长不得缩短超频）
- 文件：`scripts/main.gd:1227`、`scripts/collision_system.gd:119-121`、
  `scripts/game_config.gd`（新增常量/纯函数）、`scripts/upgrade_system.gd:16-38`
- [x] **改**：`GameConfig` 新增：
  `const UPGRADE_OVERDRIVE_MAX_STACKS := 3`（+4.5s）；
  `static func overdrive_cap(bonus: float) -> float: return maxf(OVERDRIVE_MAX, OVERDRIVE_TIME + bonus)`。
- [x] **改**：`kill_enemy` 超频延长改为
  `m.overdrive = minf(CFG.overdrive_cap(float(m.upgrades.get("overdrive_bonus", 0.0))), m.overdrive + ext)`；
  `_trigger_nova` 仍为 `OVERDRIVE_TIME + bonus`（两者共用 cap）。
- [x] **改**：`UpgradeSystem.available("overdrive")` 增加上限
  `float(m.upgrades["overdrive_bonus"]) < CFG.UPGRADE_OVERDRIVE_MAX_STACKS * CFG.UPGRADE_OVERDRIVE_STEP`；
  `stacks("overdrive")` 语义不变。
- [x] **测（verify）**：`overdrive_cap(0.0) == 9.5`、`overdrive_cap(3.0) == 10.0`、
  `overdrive_cap(4.5) == 11.5`；`UPGRADE_OVERDRIVE_MAX_STACKS == 3`。
- [x] **测（selftest）**：`_reset_game(); upgrades["overdrive_bonus"]=3.0; nova=100; _trigger_nova();`
  断言 `overdrive == 10.0`；调用一次击杀延长后 `overdrive >= 10.0`（不会被砍回 9.5）。
- [x] **验收**：超频升级 3 层后超频 11.5s，击杀只延不缩；第 4 张超频卡不再进卡池。

### A3 三僚机槽位满足硬规则 y ≤ 9、|x| ≥ 42
- 文件：`scripts/game_config.gd:476-486`、`tools/verify_numbers.gd:210-226`
- [x] **改**：`DRONE_SLOTS_3` 改为四机编队的前三槽 `[(-104,0), (104,0), (-52,6)]`
  （3→4 架时已有机体不重排，新僚机落在 `(52,6)`；y 均 ≤ 9、|x| 均 ≥ 42）。
  同步更新注释（删除旧的 y=62 说明）。
- [x] **改**：`verify_numbers.gd` 对 `DRONE_SLOTS_1/2/3/4` 每个槽统一断言：
  `y ≤ 9`、`|x| ≥ 42`、`BOUND_BOTTOM_INSET - (y + 9.0) >= 86.0`（不压 HUD）；
  删除旧的宽松 `onScreen` 断言；断言 `DRONE_SLOTS_3` 是 `DRONE_SLOTS_4` 的前 3 项；
  断言 `DRONE_SLOTS_1/2` 的对称/居中等既有性质。
- [x] **测（selftest）**：`_reset_game(); _add_drone(); _add_drone(); _add_drone();`
  断言 3 架僚机位置均满足上述规则（或不新增，靠 verify 覆盖；二选一，优先 verify）。
- [x] **验收**：`-shot drones`（4 机）人工复核；3 机实战截图人工复核，僚机不压右下 HUD。

### A4 Android 开启 VIBRATE 权限，真机震动生效
- 文件：`export_presets.cfg`（Android preset.options，约 109-110 行）；
  `.trae/skills/godot-build/verify-apk.ps1`
- [x] **改**：Android 预设新增 `permissions/vibrate=true`（Godot 4.7 的准确键名以导出器实际写出为准）；
  其余权限保持 false；`permissions/custom_permissions` 保持空。
- [x] **改**：`verify-apk.ps1` 增加第 5 项「权限校验」：用 `aapt2 dump permissions <apk>`
  或 badging 检查必须包含 `android.permission.VIBRATE`（缺少则 fail++）。
- [x] **验**：重新导出 APK（A4 完成后即可本地导出一次验证权限，最终版在合并后导出），
  `aapt2 dump permissions` 输出包含 `android.permission.VIBRATE` 且无多余敏感权限。
- [x] **验（真机）**：设置页「震动 开」时受击/星爆/爆炸震动；关闭后不震动；桌面端调用不报错。

### A5 等离子弹参数对齐原版
- 文件：`scripts/enemy.gd:247-249, 269-273`、`scripts/boss.gd:524-525`、
  `scripts/main.gd:1261-1280`、`reference/web/www/js/entities.js:1419, 2145-2146`
- [x] **改**：`Enemy._do_fire` 的 `add` lambda 增加可选参数 `life := 9.0, extra := {}`，
  精英 heavy 等离子弹改为
  `add.call(aim ∓ deg_to_rad(12.6), sp * 0.42, "plasma", 13.0, 3.2, {"split": 6})`
  （原版 `{ life: 3.2, split: 6 }`）。
- [x] **改**：`main._enemy_spawn_bullet`：在 mine 分支之外，只要 `extra.has("split")`
  就写入 `b.split_on_expire = int(extra["split"])`；`extra.has("fuse")` 仍控制 `fuse`
  与默认 split。这样 Boss move 7 的 `{"split":7}` 不再被丢弃。
- [x] **测（selftest）**：
  - 构造一个精英 `bulwark` 触发 `_do_fire`（放进 `enemies` 或直接调用），
    断言本次新增的 plasma 弹 `life ≈ 3.2` 且 `split_on_expire == 6`；
  - 构造 Boss `move_index=7` 节拍并推进到 0.2s，断言新生成的 plasma 弹
    `life ≈ 3.4` 且 `split_on_expire == 7`。
- [x] **验收**：精英重弹 3.2s 后在屏幕中部炸 6 颗；Boss 重弹等离子炸 7 颗。

---

## 批次 B — 状态、存档与结算稳定性

### B1 重开/回菜单清空表现状态
- 文件：`scripts/main.gd:2145-2202`（`_reset_game`）、`2114-2142`（`_to_menu`）
- [x] **改**：`_reset_game()` 清零：`hitstop = 0.0`、`slowmo_t = 0.0`、`slowmo_scale = 1.0`、
  `shake = 0.0`、`shake_t = 0.0`、`hurt_flash = 0.0`、`shield_flash = 0.0`、
  `confirm_action = ""`、`confirm_t = 0.0`。
- [x] **改**：`_to_menu()` 同样清上述表现状态，并 `beams.clear()`（现在会残留到下次开局）。
- [x] **测（selftest）**：设 `slowmo_t=1.0; slowmo_scale=0.28; hitstop=0.1; shake=5; shake_t=0.3;
  confirm_action="restart"; confirm_t=2.0;` → `_reset_game()` → 全部复位；
  另设 `beams.append(Beam.new())` → `_to_menu()` → `beams.is_empty()`。
- [x] **验收**：Boss 击破慢镜中暂停→重新出击，新局开场无慢镜/冻结/震屏残留。

### B2 测试/截图模式与真实存档隔离
- 文件：`scripts/main.gd:225-282`（`_ready` / `_shot_mode`）、`466-568`（存档函数）、
  `605-870`（`_run_selftest`）、`scripts/sfx.gd`
- [x] **改**：`Main` 增加 `var save_path := "user://save.cfg"`；`_load_best/_save_opts/
  _save_best/_bump_runs/_save_stats` 全部改用 `save_path`。
- [x] **改**：`_ready` 先读取 `OS.get_cmdline_user_args()`：
  含 `-selftest` → `save_path = "user://selftest.cfg"`（测试结束删除）；
  含 `-shot` / `-play` / `-boss` 调试模式 → 使用 `user://debug_mode.cfg`（不碰真实存档）；
  再 `_load_best()`。
- [x] **改**：`-shot victory`（267-281 行）不再调 `_save_best()`，只设内存值供截图
  （`best_campaign = maxi(best_campaign, score)` 等），不得写盘。`-shot gameover` 已只设内存，保持。
- [x] **改**：`_run_selftest()` 末尾先 `music.stop()` 并停止 sfx 所有播放器
  （`Sfx` 新增 `stop_all()`），再 `call_deferred("quit")` 或停止后 `get_tree().quit(...)`；
  测试开始保存 `stat_best_zone/stat_kills/stat_boss_mask/stat_new_boss/runs/best_*`，
  结束恢复（即使已用独立存档也不污染同进程状态）。
- [x] **测（脚本/手动）**：
  - 记录真实 `user://save.cfg` 的 SHA256 与 mtime → 运行 selftest 与 `-shot settings`
    → 再次比对必须完全一致；`user://selftest.cfg` 不残留；
  - `-shot victory` 前后 `[score]` 字段不变；
  - selftest 输出无 `leaked` / `still in use` 警告，`SELFTEST_OK n=…`，退出码 0。
- [x] **说明**：开发机现存 `user://save.cfg` 的 `best=126800`（`-shot victory` 写入）与
  `best_zone=11`（selftest 写入）属于历史污染，本次修复后由用户决定是否删除该存档重来。

### B3 巡航/无尽最高分分离
- 文件：`scripts/main.gd`（`best_score/best_endless`、`_load_best`、`_save_best`、`_save_opts`）、
  `scripts/ui_menu.gd:64-78`、`scripts/ui_overlay.gd:380-392`、`scripts/ui_hud.gd:28`
- [x] **改**：新增 `best_campaign_score`、`best_endless_score`；`best_endless` 仍表示无尽最远区数。
  存档键：`[score] best_campaign`、`best_endless_score`（保留 `best`、`best_endless` 迁移读取）。
- [x] **改**：`_load_best`：若存在 `best_campaign` 用它；否则旧 `best` → `best_campaign`
  （旧值可能被无尽污染，CHANGELOG 注明）；`best_endless_score` 缺省 0。
- [x] **改**：`_save_best`：按当前 `mode` 只更新对应分数字段（campaign→best_campaign，
  endless→best_endless_score + best_endless 区数）；不再交叉写入；early-return 按对应字段判断。
- [x] **改**：`_save_opts` 合并写回时写两个新字段，保留迁移键或删除旧 `best`（推荐写新字段并擦除旧 `best`）。
- [x] **改**：显示与判定：
  - `ui_menu.gd` 的最高分：`mode=="endless"` 显示 `best_endless_score`（并保留「无尽最远 XX 区」），
    campaign 显示 `best_campaign_score`；
  - `ui_hud.gd` 的「最高 X」按当前 `mode` 取对应字段；
  - `ui_overlay.gd` 结算「新纪录」判定用当前模式最高分（在 `_save_best` 写盘前判断或保旧值）；
    结算行：campaign→最高分，endless→「无尽纪录 XX 区 · YY 分」。
- [x] **改**：`_shot gameover/victory` 设置对应字段；`-shot menu_stats` 不变。
- [x] **测（selftest）**：纯逻辑断言：
  `mode="campaign"` 下 `_save_best` 不改 `best_endless_score/best_endless`；
  `mode="endless"` 下不改 `best_campaign_score`；新纪录判定按模式取字段。
- [x] **验收（手动）**：旧格式 `save.cfg`（只有 `best=12345`）启动后 campaign 最高分为 12345；
  campaign 打 5000 后再 endless 打 8000，回菜单两模式各自显示，互不覆盖。

### B4 自动换线同步清零 `swap_idle`
- 文件：`scripts/weapon_system.gd:222-236`、`scripts/main.gd:1084, 1095, 1703-1765`
- [x] **改**：`WeaponSystem` 增加 `signal line_changed(id: String)`；`select_weapon` 成功切换后 emit。
- [x] **改**：`main._ready` 与 `_reset_game` 重建 `weapons` 后连接
  `weapons.line_changed.connect(_on_weapon_line_changed)`；回调内 `swap_idle = 0.0`。
  保留 `_handle_ui_action("weapon")` / `_apply_crate("swap")` 的手动清零或统一由回调处理。
- [x] **测（selftest）**：`swap_idle = 5.0; weapons.grant_line("prism")`（未解锁→解锁并切换）
  → 断言 `swap_idle == 0.0`；`weapons.swap_to_best(30.0)` 切换后同样为 0。
- [x] **验收**：拾取棱镜/蜂群/换线箱后，10s 内不会再立刻刷换线箱；驻留共鸣计时重新开始。

### B5 Boss 崩解窗口清弹并保护结算
- 文件：`scripts/boss.gd:741-765`、`scripts/collision_system.gd:20-66`、
  `scripts/main.gd:1365-1416`
- [x] **改**：Boss 进入 `dying` 的瞬间（在 `CollisionSystem.resolve` 命中 Boss 后检测
  `m.boss.dying`，或 `boss.take_damage` 置 dying 后由 Main 的新函数 `_on_boss_dying()` 处理）：
  `enemy_bullets.clear()`、`beams.clear()`、`player_invuln = maxf(player_invuln, 1.3)`；
  `_update_boss` 中 `boss.dying` 期间保持清弹（保险）。
- [x] **改**：`_update_boss` 的崩解结算（`die_t > 1.2`）不受本帧 `game_over` 影响
  （清弹 + 无敌后理论上不会再死；仍保留结算顺序）。
- [x] **测（selftest）**：`_reset_game(); _start_boss(); boss.entered=true; boss.hp=1;`
  在 Boss 身上放一颗必杀玩家弹 + 一颗玩家弹 → `collisions.resolve()` 击杀 Boss →
  断言 `boss.dying == true`、`enemy_bullets.is_empty()`、`player_invuln >= 1.3`、`not game_over`；
  推进 `_update_boss` 1.3s → `stat_new_boss == 0`（或按 `boss.index`）且 `boss_cleared/won` 正常。
- [x] **验收**：Boss 残弹中击破时不会在同帧/崩解期被反杀；首次击破徽章与图鉴记录正常。

### B6 敌弹生成统一走上限
- 文件：`scripts/main.gd:1848-1871`
- [x] **改**：`_burst_mine`/`_burst_plasma` 的破片改用 `_enemy_spawn_bullet(...)` 生成
  （或循环内判断 `enemy_bullets.size() >= CFG.MAX_ENEMY_BULLETS` 时停止），
  不再直接 `enemy_bullets.append`。
- [x] **测（selftest）**：把 `enemy_bullets` 填到 `MAX_ENEMY_BULLETS` 后调用 `_burst_mine`
  与 `_burst_plasma`，断言总数仍 ≤ 420。
- [x] **验收**：高密度水雷/等离子连锁爆炸时敌弹数不越过 420。

---

## 批次 C — 体验、移动端与文档

### C1 局内禁用 1/2/3 切难度
- 文件：`scripts/main.gd:1931-1936`、`README.md:28`
- [x] **改**：删除游戏进行中的 `KEY_1/KEY_2/KEY_3` 分支（菜单中的 1901-1906 保留；
  暂停中亦不切）。`difficulty` 仅能在主菜单选择（下一局生效）。
- [x] **改**：README 操作节去掉「游戏中 1/2/3 难度」，改为「主菜单可选难度」。
- [x] **测（selftest 或 -selftest 输入模拟）**：设置 `difficulty="standard"`，在非菜单态
  调用按键处理（或直接检查无对应分支逻辑）后仍为 standard；菜单态可改为 cruise/abyss。
- [x] **验收**：游戏中按 1/2/3 不再改变难度与分数倍率；菜单内快捷键正常。

### C2 Android 返回键接管
- 文件：`project.godot`（`[application]`）、`scripts/main.gd`
- [x] **改**：`project.godot` 增加 `config/quit_on_go_back=false`。
- [x] **改**：`main.gd` 新增 `_notification(what)`：收到 `NOTIFICATION_WM_GO_BACK_REQUEST`
  调用 `_on_back_request()`：
  - `in_menu && settings_open` → 关闭设置；
  - `in_menu` → 无操作（或再按一次退出，二选一；本轮选无操作）；
  - `upgrade_pending` → 无操作（必须选卡）；
  - `paused` → 恢复（同 resume，清 confirm）；
  - `game_over` → `_to_menu()`；
  - 游戏中 → `paused = true; music.set_paused(true)`（同暂停）。
- [x] **测（selftest）**：直接调用 `_on_back_request()` 验证各状态转移：
  游戏中→paused；paused→恢复；结算→in_menu；设置→settings_open=false；
  upgrade_pending→保持。
- [x] **验收（真机）**：Android 返回键不再直接退出应用；各界面行为符合上表。

### C3 第一星区入场横幅
- 文件：`scripts/ui_overlay.gd:26, 40-77`
- [x] **改**：在进入游戏状态的边沿（`_last_state` 为 `menu`/`settings` → `game`）时强制
  `_banner_zone = int(main.zone); _banner_t = 2.4`；保留原有 zone 变化触发。
- [x] **改**：新增截图模式 `-shot zone_banner`（`in_menu=false; _reset_game()`，等待 ~0.6s 截图），
  用于验收第一星区横幅；`_process` 截图等待表增加该模式。
- [x] **测/验**：`-shot zone_banner` 截图显示「星区 01 · 裂隙入口」；正常开局首区出现横幅，
  切换星区仍出现对应横幅。

### C4 设置页图标去 emoji，改矢量图标
- 文件：`scripts/ui_settings.gd:25-28, 42-43, 62, 80`、`scripts/ui_skin.gd`
- [x] **改**：用 `UISkin` 矢量绘制替换 `♪ ♫ ≋ ✦ 🌐 ⚡`：新增 `icon_music`、`icon_sound`、
  `icon_shake`、`icon_vibrate`、`icon_globe`、`icon_bolt`（或复用 `icon_star/icon_ship/icon_shield/icon_burst`），
  在 `UISettings.draw` 中按开关状态着色；不再用 `skin.text_center` 画符号。
- [x] **验**：`-shot settings` 截图无彩色 emoji，风格与像素字体/矢量图标统一。

### C5 语言开关改为“暂不可用”占位（完整双语另立任务）
- 文件：`scripts/ui_settings.gd:52-68`、`scripts/main.gd:2070-2072`、`CHANGELOG.md`
- [x] **改**：设置页「语言」行保留但置灰，右侧显示「中文 · 即将支持」，不注册点击热区
  （`rects` 不加入 `opt_language`）；`_handle_ui_action("opt_language")` 保留但不再被 UI 触发
  （或直接移除分支，存档键保留读取）。
- [x] **改**：CHANGELOG 的已知限制沿用并说明已置灰占位。
- [x] **验**：`-shot settings` 中语言行不可点击、无状态变化；不影响其他设置。

### C6 文档与配置同步
- 文件：`project.yaml:32`、`README.md`、`export_presets.cfg:85-87`、`docs/shots/`
- [x] **改**：`project.yaml` 的 `commands.build` 改为 Android 导出命令（`--export-release "Android" build/android/SpaceFighter.apk`）。
- [x] **改**：`README.md` 开发节导出路径与 `export_presets.cfg` 的 `export_path` 统一
  （统一为 `build/android/SpaceFighter.apk`）；更新顶部截图为 v1.15.1（`docs/shots/v1151_menu.png` /
  `v1151_play.png`，桌面 `-shot menu` / `-shot play` 产出并人工复核）；`RELEASE`/操作节与 C1 一致；
  旧图用 `python tools/prune_shots.py --apply` 清理。
- [x] **改**：`export_presets.cfg` 中 `keystore/release_password` 清空为 `""`，改用环境变量
  `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` 供导出脚本读取（`export-android.ps1` 内读取环境变量；
  本机密钥密码由用户自行保存）。`git grep "spacefighter\""` 或 `git grep release_password` 不再出现明文密码。
- [x] **验**：用环境变量方式可重新导出并验签通过（沿用原 keystore，签名证书指纹不变，覆盖安装无冲突）。

---

## 批次 D — 质量与性能（可选，不改视觉/数值）

### D1 绘制热路径去分配
- 文件：`scripts/main.gd:2395-2423`（`_draw_bullets`）、`2450-2500`（`_draw_shield_orbit`）、
  `212-2600`（`_draw_ship`/`star_dot`）、`scripts/fx_layer.gd:26-29`
- [x] **改**：shard/needle 子弹、`_closed(pts)`、六边形护盾、`star_dot` 等改用预建
  `PackedVector2Array` 模板 + `draw_set_transform`，避免每帧每弹新建数组/复制；
  `_draw_ship` 用缓存键（如 `e.art_key`）或按 kind 缓存纹理，不再每帧拼接 `"enemy_"+kind` 查字典。
- [x] **改**：`FXLayer` 满 420 时用环形缓冲/覆写最旧，避免 `pop_front()` O(n)。
- [x] **验**：改前/改后同场景（`-shot action` 或 420 弹压测）桌面+真机帧耗时对比不回归；
  截图/录屏对比视觉一致；不改任何判定/数值。

### D2 背景 shader uniform 按需更新
- 文件：`scripts/backdrop.gd:288-313`
- [x] **改**：`_upload_colors` 仅在初始化/调色板过渡（颜色变化超过阈值）或 `cloud` 变化时更新 uniform；
  `scroll` 仍按需更新；菜单/战斗切换不重复 set 全部 21 个参数。
- [x] **验**：截图对比调色板过渡一致；profiler 中 `_process` 耗时下降。

### D3 消除硬编码与未使用代码
- 文件：`scripts/main.gd:1709-1714`、`scripts/weapon_system.gd:71-80`、`scripts/enemy.gd:113-117`
- [x] **改**：`_apply_crate("gem")` 用 `float(CFG.CRATE_GEM_SCORE)` 替换硬编码 `25.0`
  （两处：加分与浮动文字）；`WeaponSystem.interval/charge_cost` 删除未使用 `def`；
  `Enemy.next_interval(diff)` 未用参数改 `_diff` 或删参并更新调用点。
- [x] **验**：`godot --headless --path . --check-only`（或 import/运行）无新增 warning；门禁全绿。

### D4 全局视图状态封装
- 文件：`scripts/game_config.gd:10-23`、`scripts/main.gd:400-424`
- [x] **改**（可延后）：在 GameConfig 注释标明 `VIEW/SAFE_*` 只允许 `Main._update_viewport_layout`
  修改；或移除 `main.view_size` 改读 `CFG.VIEW`（全项目统一单一来源）。
- [x] **验**：全项目 grep 无第二处直接写 `CFG.VIEW/CFG.SAFE`；截图分辨率 540x960 / 540x1200 / 720x960 布局正常。

---

## 验收判据（全部满足才可发版）

- [x] `VERIFY_OK checks=N`（N ≥ 226，新增 A1/A2/A3 断言全部通过，无回归）
- [x] `SELFTEST_OK n=M`（M > 17，新增 A1/A2/A5/B1/B3/B4/B5/B6/C1/C2 断言通过），退出码 0，
      且日志无 `ObjectDB instances were leaked` / `resources still in use`
- [x] 无 `SCRIPT ERROR`
- [x] 存档隔离：运行 selftest 与 `-shot settings`、`-shot victory` 前后，真实
      `user://save.cfg` 的 SHA256 与 mtime 不变；`user://selftest.cfg` 不残留
- [x] 截图人工复核：`-shot settings`（矢量图标、语言行置灰）、`-shot drones`（4 机）、
      `-shot zone_banner`（首区横幅）、`-shot play`、`-shot boss_phase`
- [x] APK：`SpaceFighter-Godot-v1.15.1.apk`，签名 v2+v3 true、包名
      `com.sctale.spacefightergodot`、versionName 1.15.1、versionCode 35、ABI `arm64-v8a`、
      **权限含 `android.permission.VIBRATE`**
- [x] 真机（arm64）：震动开关生效；返回键各界面行为符合 C2；Boss 光幕提示与弹幕缺口重合；
      精英重弹 3.2s 炸 6 颗、Boss 重弹炸 7 颗；超频叠 3 层不缩短；旧存档升级迁移正常
- [x] 版本号同步：`project.godot` `1.15.1`、`export_presets.cfg` `version/name="1.15.1"` /
      `version/code=35`、`README.md`/`CHANGELOG.md` 标题、APK 根目录名；git tag `v1.15.1`；
      只在用户明确授权后才 push / `gh release create`（Release 只上传 APK），并按需同步工坊站点

## 风险与回滚

- **B2/B3 触碰存档格式**：先写迁移读取（旧 `best` → `best_campaign`），写盘只写新字段；
  若迁移异常，保留旧键回退逻辑。发布前在测试机用旧存档副本验证。
- **C2 返回键**：只影响 Android；桌面行为不变；`_on_back_request` 用 selftest 覆状态机。
- **A4/C6 导出配置**：改动 `export_presets.cfg` 后必须重新导出并验签；keystore 密码改为环境变量
  前先确认本机导出脚本能读取；APK 不入 git。
- **A1/A5 改玩法时序/参数**：只对齐原版 `reference/web/www/js`；改前后 `VERIFY_OK`/`SELFTEST_OK`
  计数不回归；如真机体验与预期不符，先回滚该条再查原版。

## 提交与发布

- 每批完成跑对应门禁/selftest，完成一条勾一条本 SPEC；
- 提交身份：`git -c user.name=sctale -c user.email=18475722+sctale@users.noreply.github.com`；
- `git add` 只列本任务文件（SPEC 与代码一起提交，APK 不入 git）；
- 发版：待用户明确授权后执行 push / tag / GitHub Release / 工坊站点同步。
