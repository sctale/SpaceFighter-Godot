# SPEC：游戏审美与游戏性优化 3 轮（v1.13.0 → v1.15.0）

> 2026-12-29。用户要求：审美与游戏性 REVIEW + 改善 3 轮，每轮发布（GitHub Release）并同步工坊站点。
> 纪律：只做免费游戏内容，无内购；不破坏已对齐数值；每轮门禁+selftest+截图+APK 验签+Release+站点。

## 当前基线（v1.12.0 / code 31，commit a22c745）
- 门禁 `VERIFY_OK checks=225`、`SELFTEST_OK n=13`
- 10 星区 / 10 Boss / 22 招 / 三武器线 / 4 僚机 / 无尽模式 / 天气 / 三星评级

## REVIEW 发现（摘要）

### 游戏性
- G1 新手进战斗无任何引导（菜单有提示卡，但开局后没有「拖动移动/技能键」提示）。
- G2 星爆充满 100% 时只有按钮常亮，没有「刚就绪」的脉冲与提示音，新玩家不知道能放了。
- G3 只剩 1 格船体且无护盾时 HUD 无警示，容易误判濒死状态。
- G4 v1.11.0 加的「语言 中文/English」开关只改设置页标签与存档，UI 文案无任何英文分支（切了没效果）。
- G5 生涯记录只存最高分/最远无尽，没有累计出击、最远星区、Boss 首杀等长期目标。
- G6 普通击杀没有音效（只有精英击破 play_boom），连击/命中的声音反馈偏弱。

### 审美（视觉/反馈）
- A1 战斗背景只有 FBM 星云 + 慢速星点，纵深与速度感不足。
- A2 三选一卡片无入场错峰动画；卡面无类别色条。
- A3 结算分数直接跳出，无滚动数字；星级无弹入动画。
- A4 Boss WARNING 横幅静态无动效；阶段切换无横幅提示。
- A5 三选一/暂停/结算模态依次滑入已存在，但细节层次可加强（卡片滞入、按钮高亮）。

## Round 1 — v1.13.0 / code 32「新手引导 + 战斗反馈」
- [x] R1-1 新手战斗引导条（首次 3 局开局显示两段提示，底部半透明条，8.8s 后消失）
  - `runs` 计数存 `user://save.cfg [stats] runs`；`tutorial_enabled_for(runs)` 纯函数（`CFG.TUTORIAL_RUNS=3`）
- [x] R1-2 星爆就绪反馈：跨过 100% 时 `nova_ready_t=0.9` + `sfx.play_ready()` 双音；HUD 星爆键就绪 glow 脉动；新手局首次显示浮动文字「星爆充满 · 点击右下释放」
- [x] R1-3 低血警示：lives<=1 且 shields==0 时船体板边框红色脉动 + 「船 体」变红
- [x] R1-4 新截图模式 `tutorial` / `tutorial2` / `nova_ready` / `lowhp` 用于验收
- [x] R1-5 门禁新增 `TUTORIAL_RUNS` 断言（225→226）；selftest 新增：星爆就绪触发、引导局数判定（13→15）
- [x] R1-6 版本 1.13.0 / code 32；CHANGELOG；截图；APK 导出+验签；commit/tag/push/Release；工坊站点同步

## Round 2 — v1.14.0 / code 33「画面冲击力与可读性」
- [x] R2-1 战斗背景星尘速度线（纵深滑流，低 alpha，菜单不显示）
- [x] R2-2 三选一卡片错峰入场 + 顶部类别色条
- [x] R2-3 结算分数滚动 count-up + 星级弹入 + 新纪录弹入
- [x] R2-4 Boss WARNING 动效强化 + 阶段切换横幅「阶段 II/III」
- [x] R2-5 门禁/selftest 保持（新增若有必要）+ 截图验收 + 版本 1.14.0 / code 33 + 发布 + 站点

## Round 3 — v1.15.0 / code 34「生涯记录与成就感 + 音效」
- [x] R3-1 生涯统计：`[stats]` 累计出击 / 击坠 / 最远星区 / Boss 首杀记录（10 位）；`_save_stats` 合并写不覆盖其它段
- [x] R3-2 主菜单展示「出击 N 次 · 最远星区 XX · Boss 图鉴 X/10」
- [x] R3-3 结算页首次击败 Boss 显示「首次击破」徽章；胜负结算合并写档
- [x] R3-4 普通击杀音效 + 连击音高递增（sfx.play_pop(pitch)）；保留 8 路播放池不爆
- [~] R3-5 语言开关：**延期**。grep 实证 opt_language 仅改设置行标签与存档，UI 文案无英文分支（170+ 条，含布局宽度适配，另立任务）；本轮不改，CHANGELOG 记录为已知限制
- [x] R3-6 门禁/selftest + 截图 + 版本 1.15.0 / code 34 + 发布 + 站点

## 验收总则
- 每轮：`VERIFY_OK` / `SELFTEST_OK` 计数递增不回归；`-shot` 截图人工复核；APK v2+v3 签名、versionName/code、ABI arm64-v8a
- 每轮产物：`SpaceFighter-Godot-v<版本>.apk` 在仓库根目录（不入 git），Release 资产同名
- 每轮提交后 push、tag、Release，并用 sctale-workshop-publish 更新工坊站点
