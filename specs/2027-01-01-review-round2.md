# SPEC：REVIEW 第二轮修复与优化（v1.15.2）

> 2027-01-01。**状态：已完成（全部批次 A-D，已发布 v1.15.2 / 工坊 tag `v2027.01.01-3`）。** 来源：对 v1.15.1 的代码 REVIEW（星区结算/擦弹相位计分对齐原版、
> 新纪录平局误判、`_save_opts` 存档路径污染、补给满级反馈与命箱条件、FX 残留/绘制热路径）。
> 纪律：只修缺陷、对齐原版、补测试与文档；不新增玩法；核心数值以 `reference/web/www/js` 为准。

## 基线

- 版本 v1.15.1 / versionCode 35 / HEAD `8242cf7` / tag `v1.15.1`
- 门禁 `VERIFY_OK checks=250`；自检 `SELFTEST_OK n=28`
- 本轮目标版本：**v1.15.2 / versionCode 36**（修复 + 内部性能优化 → 修订号 +1）
- 发布授权：用户明确要求“全部做并发布”（push、tag、GitHub Release、同步 SCTale 工坊）

## 目标

1. 星区通关结算、擦弹/相位计分与星区统计对齐原版（A 批）
2. 修复新纪录平局误判、`_save_opts` 写错存档、补给满级反馈/命箱条件（A 批）
3. 表现层与设置隔离：FX 清理/暂停冻结、清空列表（B 批）
4. 绘制热路径去分配/缓存（C 批）
5. 门禁 / selftest / 截图 / APK 验签全绿；不修改真实玩家存档

## 范围

**做**：下面 A/B/C 全部条目；版本号同步；CHANGELOG；截图验收；APK 导出与验签；本地提交与发布。
**不做**：新玩法、新 Boss、新武器；完整中英双语；核心数值重平衡（除对齐原版条目）；Windows EXE 构建。

## 验证命令（项目根目录）

```powershell
godot --headless --path . --script res://tools/verify_numbers.gd
godot --headless --path . -- -selftest
godot --path . --resolution 540x960 -- -shot gameover
godot --path . --resolution 540x960 -- -shot victory
godot --path . --resolution 540x960 -- -shot play
powershell -NoProfile -ExecutionPolicy Bypass -File .\.trae\skills\godot-build\verify-apk.ps1 SpaceFighter-Godot-v1.15.2.apk
```

---

## 批次 A — 玩法/结算对齐原版与缺陷修复

### A1 星区通关结算对齐原版
- 基准：`reference/web/www/js/game.js:1392-1449`；现 `scripts/main.gd::_update_boss`
- [x] **改**：`GameConfig` 新增 `sector_clear_bonus(zone, clear_time, sector_hits, sector_grazes, score_mul) -> Dictionary`，返回 `time / clean / graze / base / compensation / total`：
  - `time = max(0, round((CLEAR_TIME_BONUS_BASE - clear_time) * CLEAR_TIME_BONUS_PER_SECOND))`
  - `clean = (CLEAR_NO_HIT_BASE + CLEAR_NO_HIT_PER_SECTOR * zone) if sector_hits == 0 else 0`
  - `graze = sector_grazes * CLEAR_GRAZE_PER_HIT`
  - `base = round((CLEAR_BASE_SCORE + CLEAR_BASE_PER_SECTOR * zone + time + clean + graze) * score_mul)`
  - `compensation = SECTOR_COMPENSATION_PER_ZONE * zone`（保留 Unity 独有补偿，放在 scoreMul 之外）
- [x] **改**：Main 新增 `run_time / sector_start_time / sector_hits / sector_grazes`；`_reset_game` 清零；
  `_process` 非菜单/暂停/结算/选卡分支在 hitstop/slowmo 之前 `run_time += delta`；
  `UpgradeSystem.choose()` 换区后重置 `sector_start_time = run_time; sector_hits = 0; sector_grazes = 0`；
  `CollisionSystem.player_hit()` 船体受击分支 `sector_hits += 1`；
  `_update_boss` 结算用 `sector_clear_bonus(...)` 的 `total` 替换旧 bonus 计算。
- [x] **测（verify）**：`sector_clear_bonus` 三个用例（无伤+时间+擦弹、超时+受击+高区补偿、难度倍率）。

### A2 擦弹 / 相位计分与星区统计对齐原版
- 基准：`game.js:880-885, 905-907`；现 `scripts/collision_system.gd::resolve_player_hazards`
- [x] **改**：`GameConfig` 新增 `GRAZE_SCORE := 4`；普通擦弹 `graze += 1; sector_grazes += 1; score += round(GRAZE_SCORE * multiplier)`；
  相位穿弹 `graze += 1; sector_grazes += 1; score += round(PHASE_SCORE_PER_BULLET * multiplier)`。
- [x] **测（verify + selftest）**：常量断言；selftest 断言倍率下擦弹 +8 / 相位 +18 及星区统计累加。

### A3 新纪录判定严格大于旧纪录
- 基准：`game.js:410` `newRecord = score > runStartBest`；现 `scripts/ui_overlay.gd:_draw_results`
- [x] **改**：Main 新增 `new_record := false` 与 `_mark_new_record()`（`score > best_for_mode()`）；
  结算保存最高分前调用（`CollisionSystem.player_hit` 死亡分支、`_update_boss` 终局胜利分支）；
  `_reset_game` / `_to_menu` / `_continue_endless` 清零；截图模式显式置位；
  `ui_overlay._draw_results` 改用 `bool(main.new_record)`。
- [x] **测（selftest）**：平纪录 `new_record=false`、超出 `true`。

### A4 `_save_opts` 使用 `save_path`
- [x] **改**：`main._save_opts()` 的 `cfg.save("user://save.cfg")` 改为 `cfg.save(save_path)`，调试/截图/自检不再污染真实存档。
- [x] **测（selftest）**：`opt_shake` 切换后 `user://selftest.cfg` 中 `[opt] shake` 同步更新；真实存档前后不变。

### A5 补给箱满级反馈与命箱条件
- [x] **改**：`_apply_crate`：武器满级显示 `+800`（不再显示未变化的 LV.x）；棱镜/蜂群满级显示 `+1200`；
  单线换线箱回充显示「武器回充」。
- [x] **改**：`_collect_supply` 与 `_deploy_sector_salvage` 的命箱判定改为
  `player_lives < int(upgrades.get("max_hull", CFG.START_LIVES))`。
- [x] **测（selftest）**：三线满级武器箱 +800 且等级不变；单线换线箱 10→55 且标签为「武器回充」；
  船体上限 4、当前 3 时通关打捞包含命箱。

## 批次 B — 表现层清理

### B1 FXLayer 清理与冻结
- [x] **改**：`fx_layer.gd` 新增 `var main: Node`（`_spawn_visuals` 连接）、`clear()`；
  `_process` 在 `main.in_menu or main.paused or main.upgrade_pending` 时直接返回；
  `_reset_game` / `_to_menu` 调 `fx.clear()`。
- [x] **测（selftest）**：生成粒子/文字后暂停不衰减；`_reset_game` 后 `parts/texts` 为空。

## 批次 C — 绘制热路径优化

### C1 FXLayer shard 模板
- [x] **改**：`fx_layer.gd` 用 `shard_tpl` + `draw_set_transform(pos, rot, Vector2(s, s))` 替代每帧每粒子新建 PackedVector2Array。

### C2 其它绘制缓存
- [x] **改**：`main._draw_engine_flame` 复用 outer/inner 顶点模板 + 缩放变换；
  `crate.gd` 缓存 `art = "crate_" + kind`，`_draw_crates` 直接用缓存键；
  `_update_drones` 与 `ui_hud.gd:120` 改用 `main._html_color` 缓存。

## 批次 D — 版本、文档、构建与发布

- [x] `project.godot` `config/version="1.15.2"`；`export_presets.cfg` Windows 版本 `1.15.2.0`、
  Android `version/code=36` / `version/name="1.15.2"`；`CHANGELOG.md` 新增 1.15.2 条目。
- [x] 门禁、selftest、截图（gameover/victory/play）全绿；真实 `save.cfg` 前后不变。
- [x] 导出 `SpaceFighter-Godot-v1.15.2.apk` 且 `verify-apk.ps1` 五项全绿。
- [x] SPEC 与代码一起本地提交（sctale 身份，只 add 本任务文件）。
- [x] 发布：push main、tag `v1.15.2`、GitHub Release 只上传 APK；同步 SCTale 工坊站点并验证 VERIFY_OK。
