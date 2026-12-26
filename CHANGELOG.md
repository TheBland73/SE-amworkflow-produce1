# Changelog

本项目遵循语义化版本，标签格式为 `vMAJOR.MINOR.PATCH`。本文件由发布流程随包附带。

## [0.2.0] - 2026-12-26

### 新增
- **《孤胆突围 RUN AND GUN》首个 Windows x64 独立发行包** `EMBERLINE-v0.2.0-win64.zip`。`EMBERLINE` 是沿用的内部发行代号与可执行文件名；进入游戏后标题为《孤胆突围 RUN AND GUN》。包内含内嵌 PCK 的 `EMBERLINE.exe`、可选的 `EMBERLINE.console.exe`、使用说明、版本文件与变更记录，无需安装 Godot。
- **单关横向平台射击玩法**：玩家 5 HP；`A` / `D` 移动、`Space` 跳跃、`J` 普通攻击（2 点伤害、350 ms 冷却、不穿透）、`K` 穿透技能（4 点伤害、3 秒冷却）。单关有 2 名近战冲锋怪和 2 名远程瞄准怪，共 4 名敌人；2 个一次性治疗道具各回复 2 HP（上限 5）。击败全部敌人并到达右端终点传送门即可通关；结算支持重试或返回标题。
- **程序化表现与即时反馈**：程序化矢量风格画面由 Godot `_draw()` 与基础图形实时绘制；`hit.wav`、`hurt.wav`、`pickup.wav`、`skill.wav` 四个 WAV 提供命中、受击、拾取与技能反馈，并搭配顿帧、闪白、震屏、飘字和 HUD 提示。
- **应用图标与独立发行资源**：overlay 提供 `icon.png` 与多尺寸 `icon.ico`，用于工程图标与 Windows 可执行文件资源。
- **可复现发布链路**：`scripts/build-windows.ps1` 在隔离暂存目录中用 Godot 4.7.2 导出、校验、快速启动测试并打包；`scripts/publish-release.ps1` 负责 tag、Release 与资产上传，带指数退避和上传后大小 / SHA-256 对账；`scripts/prepare-godot-templates.py` 按分片与 CRC32 获取官方 Windows 导出模板。
- **GitHub Actions 工作流** `.github/workflows/release-windows.yml`：使用官方 Godot 4.7.2 编辑器与 Windows 导出模板，支持手动触发或推送 `v*` 标签触发。

### 变更
- 源码归档演进为完整的最终游戏交付：`project.godot`、`scenes/`、`scripts/`、`audio/`、`config/tuning.json` 与自动验收测试。相比仅含早期原型 / 启动层的 `v0.1.0` 源码归档，`v0.2.0` 提供可直接运行的成品二进制。
- 发布 preset 固定为 `Windows Desktop` / `x86_64`、单文件嵌入 PCK（`binary_format/embed_pck=true`），并启用发行 overlay 图标；可执行文件名保留为 `EMBERLINE.exe`。
- 正式二进制版本使用独立版本号 `0.2.0`、标签 `v0.2.0`，不覆盖已有的 `v0.1.0` 标签与源码归档 Release。

### 说明
- 实际游戏范围严格限定为单关、4 名敌人（2 近战 + 2 远程）、2 个治疗道具；**没有** Boss、两幕流程、冲刺、`P` 暂停、背景音乐、商店、多人或存档系统。
- 本版已通过 Godot 4.7.2 的 107 项自动化验收（0 失败）、原始源码无头冒烟及导出包启动检查；不包含手工手感或扬声器听感验收。
- 尚未配置代码签名，请使用 `SHA256SUMS.txt` 校验下载的 ZIP 后再解压运行。发布状态与对应提交以 GitHub Releases 页面为准。

## [0.1.0] - 2026-12-26

### 新增
- 初始源码归档 `EMBERLINE-v0.1.0.zip`：早期原型源码、资源与测试，供使用 Godot 4.7.2 打开与运行。该归档不包含 Windows 可执行文件或 PCK，已被 `v0.2.0` 的最终游戏交付取代，但标签与 Release 原样保留。
