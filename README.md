# Space Fighter · 裂隙巡航

竖屏单指弹幕射击 · Godot 4.7 · Android 免费游戏，无内购。

Free portrait bullet-hell shooter for Android, built with Godot 4.7 — no in-app purchases.

<p>
<img src="docs/shots/v1151_menu.png" width="270" alt="主菜单">
<img src="docs/shots/v1151_play.png" width="270" alt="战斗画面">
</p>

## 玩法

- **单指驾驶**：拖动屏幕移动、自动开火；右下角 星爆 / 冲刺 / 换线，右上角暂停。
- **三条武器线**：脉冲 / 棱镜 / 蜂群，蓄能射击与换线共鸣；补给箱掉落强化部件。
- **10 个星区 · 10 台专属 Boss**：每台三阶段、具名弹幕招式与起手预警。
- **局内成长**：僚机编队（最多 4 架）、星区突破三选一、护盾 / 船体强化。
- **无尽模式**：十关通关后可继续挑战，深度递增；三星评级与动态天气。
- **设置**：音乐 / 音效 / 震屏 / 震动 / 灵敏度（语言切换暂未开放，设置页置灰占位），进度仅本机保存。

## 下载

最新 APK 见 [Releases](https://github.com/sctale/SpaceFighter-Godot/releases) 页面（arm64-v8a，覆盖安装沿用同一签名）。

## 操作

- 触屏：拖动移动；右下 星爆 / 冲刺 / 换线；右上暂停。
- 键盘：WASD / 方向键移动，Space 冲刺，X 星爆，Tab 换线，P / Esc 暂停，R 重开；难度只在主菜单选择。
- 模式：主菜单选择「巡航（10 星区通关）」或「无尽（星区不封顶）」，最高分分别记录。
- Android 返回键：游戏中暂停 / 暂停中恢复 / 结算回主菜单 / 设置页返回。

## 开发

```bash
# 运行（需要 Godot 4.7）
godot --path .

# 数值门禁 / 行为自检
godot --headless --path . --script res://tools/verify_numbers.gd
godot --headless --path . -- -selftest

# 导出 Android 正式包（需要 Android SDK + JDK；keystore 只在本机，不入库）
# 签名密码不入库，导出前设置环境变量 GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
godot --headless --path . --export-release "Android" build/android/SpaceFighter.apk
```

- `scripts/` 玩法与 UI；`tools/` 校验与生成脚本；`assets/` 美术 / 音频 / 字体。
- `reference/` 为只读参考（原网页版与画风参考），不参与打包，不得复制参考作品资产。
- 逐版变更历史见 [CHANGELOG.md](CHANGELOG.md)。

## 素材说明

- 内置中文像素字体 Fusion Pixel（SIL OFL，许可文件在 `assets/fonts/`）。
- 美术、音频与图标均为项目自制或程序化生成。
- 《像素飞机大战》(Sky Wings) 仅作画风与节奏分析参考，未复制其任何资产。
