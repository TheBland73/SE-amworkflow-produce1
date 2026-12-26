# Run and Gun · 单关节奏横版射击（Godot 4.7）

在已验证的 T1.1 启动层上补全的可玩单关卡：标题 → 横版平台射击 → 结果面板 → 重试 / 返回标题。
全部视觉用 `_draw()` 与基础 Control/Node2D 程序化绘制，无第三方素材；数值统一从 `config/tuning.json` 经 `Tuning` 读取。

## 操作

| 场景 | 输入 | 行为 |
|---|---|---|
| 标题 | 点击「开始游戏」/ 聚焦后 Enter 或 Space | 进入第一关（`Playing`） |
| 战斗 | A / D | 左右移动（速度取 Tuning `player_speed=180`，世界左右边界夹紧） |
| 战斗 | Space | 跳跃（地面/土狼时间内可跳，带输入缓冲；重力下落并落在单向平台顶部） |
| 战斗 | J | 普通射击：每次按下生成 1 发；2 伤害、760 px/s、不穿透、350ms 冷却 |
| 战斗 | K | 技能：4 伤害、520 px/s 穿透弹、3000ms 冷却；冷却中按键被拒绝并记录 `E_SKILL_ON_COOLDOWN` |
| 结算 | 点击「重试」/ R | 清空统计并重开第一关（4 个敌人、满血、解除输入锁） |
| 结算 | 点击「返回标题」/ Esc | 回到标题，可再次开始新一局 |

## 玩法规则

- 场地：3360×540 左右的横向平台地形（多段地面、台阶、高台、浮空平台、终点台地），带程序化视差天空/远景与受击震屏。
- 玩家：5 HP；受击后 1s 无敌帧并闪白，期间不掉血；击退 + 170ms 硬直。生命归零立即进入失败结算。
- 敌人共 4 个（`total_enemy_count = 4`）：
  - **MeleeCharger ×2**（近战冲锋，8 HP）：发现玩家后蓄力 → 高速冲锋 → 硬直恢复；冲锋命中玩家造成伤害（`melee_damage`）后转入恢复；可被击杀。
  - **RangedShooter ×2**（远程瞄准，6 HP）：站桩瞄准玩家当前位置，蓄力后发射敌方子弹（`ranged_damage`、`projectile_speed`）；可被击杀，子弹命中玩家后消失。
- 玩家子弹命中敌人：扣血、白色闪白、hitstop 3 帧（`hitstop_frames`）、震屏 4px/120ms（`shake_amplitude` / `shake_duration_ms`）、播放 `hit.wav`；敌人受击扣血、被击杀有击杀计数与飘字。
- 玩家受击：同样触发 hitstop、闪白、震屏，并播放 `hurt.wav`；`pickup`、技能音效等由 `AudioBank` 按 Tuning 增益播放。
- 场地中放置 **2 个一次性治疗道具**（初始位于 x≈1250 与 x≈1900 的平台附近）：玩家靠近自动拾取一次，回复 2 点（`pickup_heal_amount`）且不超过上限；拾取后节点被延迟移除，重复触发被忽略（`E_PICKUP_ALREADY_CONSUMED`），带闪光、飘字与 `pickup.wav` 反馈，无 hitstop。
- 终点：场地右端的发光传送门。**只要还有敌人存活，站在门内也不会通关**，HUD 提示「清空敌人后通关」并记录 `E_GOAL_BLOCKED`。全部 4 个敌人被击杀后，玩家处于/进入终点才进入通关结算；未在终点则继续自由行动。
- 结算：
  - 通关：标题「突围成功!」，展示击杀数 `4 / 4`、用时、剩余生命、受击次数、提示；`btn_retry` / `btn_back_title` 可用；输入锁生效（`E_RESULT_INPUT_LOCKED`）。
  - 失败：标题「突围失败」，击杀 `0 / 4`（按实际），HP `0 / 5`，副标题「生命耗尽 · 倒在了突围途中」；同样可重试或返回标题。
- 流程状态机：`Boot → Title → Playing → Result → Playing | Title`；非法跳转被拒绝并记录 `E_ILLEGAL_TRANSITION`（如 `Boot→Playing`、`Title→Result`）。`Feedback` 自动挂在 `Flow` 的 autoload 中，监听状态切换并复位命中反馈。

## 文件清单（均在 `monitor/game-delivery/`）

### 既有启动层（本单修改）
- `project.godot` — 主场景、autoload、输入映射、960×540 视口；本单把配置版本更新为 Godot **4.7** 并新增 `Feedback` autoload。
- `config/tuning.json` — 全部数值单一来源（玩家/敌人/技能/道具/反馈）。
- `scripts/autoload/{log,tuning,audio_bank,flow}.gd` — 日志、Tuning 校验、音效池、流程状态机。`flow.gd` 仅增强了 `Boot→Title` 场景切换：非标题入口场景（如测试场景）会正确加载标题；另新增 `Feedback` 自动加载入口指向 `scripts/autoload/feedback.gd`。
- `scripts/flow.gd`、`scenes/title.tscn`、`audio/{hit,hurt,pickup,skill}.wav` — 标题页与音频素材（保持原样，标题通过 `Flow.request(Playing)` 进入第一关）。

### 本单新增 / 完成
| 文件 | 作用 |
|---|---|
| `scripts/autoload/feedback.gd` | 命中反馈单点：hitstop 帧暂停/恢复、闪白 `flash_amount`、震屏 `Camera2D.offset`、`AudioBank` 播放、`Feedback.last_payload` / `history` / `counts` 供测试断言 |
| `scripts/backdrop.gd` | 程序化视差背景（天空渐变、太阳/星点、远山、近景剪影） |
| `scripts/level_01.gd` | 第一关：地形碰撞、子弹/敌人/道具管理、玩家/敌人命中判定、治疗与击杀事件、计时、终点解锁、胜负结算与 `run_stats` 快照、飘字与 HUD 提示 |
| `scripts/result.gd` | 结算面板：标题/副标题、击杀/用时/生命/受击统计、重试/返回标题按钮与 R/Esc 快捷键、输入锁、`_draw` 渐变背景 |
| `scripts/ui/hud.gd` | HUD：血条、击杀 x/4、技能冷却条与可用提示、计时、受伤红闪、提示 toast；`_draw` 自绘 |
| `scripts/entities/player.gd` | 玩家物理、输入、普通射击、技能与冷却、血量/无敌帧/受击/治疗 |
| `scripts/entities/projectile.gd` | 玩家子弹（普通/穿透技能）与敌方瞄准弹的移动、寿命、碰撞矩形 |
| `scripts/entities/melee_charger.gd` | 近战冲锋怪：待机/蓄力/冲锋/恢复状态机，命中后撤离与撞击冷却 |
| `scripts/entities/ranged_shooter.gd` | 远程瞄准怪：瞄准/蓄力/开火/冷却状态机，朝向玩家发射子弹 |
| `scripts/entities/heal_pickup.gd` | 一次性治疗道具：浮动动画、靠近拾取、回血、反馈、延迟自毁 |
| `scenes/level_01.tscn` | 第一关场景（Node2D + Entities/Camera2D/BackdropLayer/HUDLayer，脚本挂载） |
| `scenes/result.tscn` | 结算场景（Control 面板、按钮、统计标签） |
| `tests/verify.tscn`、`tests/verify.gd`、`tests/runner.gd` | 自动化验收：bootstrap 常驻 Node 到根节点以跨场景切换存活；runner 驱动真实输入映射（`Input.action_press/release`）与按钮信号，逐帧断言并输出 `[PASS]/[FAIL]` |
| `tests/last_run.log`、`tests/smoke_title.log`、`tests/smoke_level.log` | 最近一次真实 Godot 4.7.2 原始输出留档 |
| `README.md` | 本说明 |

## 自动化验收（`tests/runner.gd`）

在真实 `D:\GoDot\Godot_v4.7.2-stable_win64.exe`（`godot` on PATH 解析到同一版本 `4.7.2.stable.official.ed1daf0bf`）以 `--headless --fixed-fps 60` 运行，**107 PASS / 0 FAIL**，覆盖分组：

- **T0 引擎/配置**：版本 4.7.x；`project.godot` 输入动作存在；Tuning 校验与关键参数。
- **T1 流程状态机**：`Boot→Playing`、`Boot→Result`、`Title→Result`、`Title→Boot` 非法跳转被拒绝；`Boot→Title` 加载标题。
- **T2 标题**：标题根名 `Title`、`btn_start` / `label_title` 存在；点击开始后 Flow=`Playing` 并加载 `Level01`；`Flow` 输入锁解除。
- **T3 关卡生成**：玩家 5 HP、敌人 4（近战 2、远程 2）、治疗道具 2、HUD 初始 `5 / 5` 与 `0 / 4`。
- **T4 移动与平台**：按 D 右移、A 左移；受重力下落并落到地面/平台（`on_floor`）；Space 跳跃上升后回落；撞左右世界边界被夹紧；不同高度平台可站上去。
- **T5 敌人行为差异**：近战怪进入蓄力/冲锋并实际位移、撞到玩家扣血；远程怪蓄力、发射子弹且子弹朝玩家方向飞行、命中扣血并消失；无敌帧阻止连续掉血。
- **T6 受击反馈**：`Feedback.hitstop_frames=3` 暂停、闪白定时、震屏参数、`hit` / `hurt` / `pickup` 音效经 `AudioBank` 请求播放（`sfx_played: true`）；道具回血 2、上限截断、重复拾取忽略、HUD toast、节点延迟释放。
- **T7 普通射击 / 技能**：J 生成 1 发非穿透弹（伤害 2、速度 760、朝面向），冷却中不重复生成；K 生成 1 发穿透高伤弹（伤害 4、速度 520），冷却从 Tuning 取值、冷却中拒绝；近战冲锋怪初始 8 HP：普通弹命中 `8→6`（+1 命中事件）、穿透技能弹命中 `6→2`（再 +1），冷却恢复后 K 可再次使用，第二发技能击杀该怪（击杀计数 3、存活 1）。
- **T8 未清怪锁终点**：仅剩 1 个敌人时站入终点区域：仍为 `Playing`、不结算；HUD 提示「清空敌人后通关」；`elapsed_ms` 递增。
- **T9 清怪+终点→通关结算**：击杀最后敌人后存活 0、击杀 4/4；等待 `Result` 场景；`Flow.state == Result`；`Flow.run_stats` 快照 `victory=true, kill_count=4, total_enemy_count=4, elapsed_ms>0, player_hp=5, hurt_count=1, hint_text=""`；结算标题「突围成功!」、击杀 `4 / 4`、用时、HP 标签正确；「重试」「返回标题」按钮可见。
- **T10 结算输入锁 + 重试**：`Flow.input_locked == true`，`Flow.block_locked_input("attack_normal") == true` 并记录 `E_RESULT_INPUT_LOCKED`；触发 `btn_retry.pressed` 后 Flow=`Playing` 并重载 `Level01`，关卡状态重置（存活 4、击杀 0、满血、统计清空、未暂停、解锁）。
- **T11 死亡→失败结算**：玩家受到致命伤害后 `hp=0 alive=false`；Flow=`Result`；`run_stats`：`victory=false, kill_count=0, player_hp=0, hint_text="生命耗尽，突围失败"`；面板「突围失败」、`0 / 4`、`0 / 5`、副标题、输入锁。
- **T12 返回标题再开**：触发 `btn_back_title.pressed` → `Title` 场景恢复；再次点击开始 → `Playing`、关卡重新初始化（4 敌人、满血、击杀 0）；`Feedback.history` 有记录。

## 确切命令与原始关键结果

在 PowerShell 中（先进入本仓库根目录）：

```powershell
$root = (Resolve-Path '.').Path
$exe  = 'D:\GoDot\Godot_v4.7.2-stable_win64.exe'
$env:GODOT_SILENCE_ROOT_WARNING = '1'   # 仅抑制以管理员/root 身份启动时的 Godot 提示

# 0) 确认版本（PATH 中 godot 为 4.7.2.stable.official.ed1daf0bf）
& $exe --version

# 1) 真实入口（标题）无头冒烟：运行 180 帧后退出
& $exe --headless --path $root --fixed-fps 60 --quit-after 180

# 2) 直接以第一关场景启动（开发冒烟：Boot 时延后交还标题，不应产生引擎错误）
& $exe --headless --path $root --fixed-fps 60 res://scenes/level_01.tscn --quit-after 180

# 3) 全量自动验收（约数秒；日志同时留档 tests/last_run.log）
& $exe --headless --path $root --fixed-fps 60 res://tests/verify.tscn 2>&1 |
    Out-File "$root\tests\last_run.log" -Encoding utf8
```

**原始关键输出（2026-12-26，Godot 4.7.2 真实引擎）：**

```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
```

标题冒烟（`tests/smoke_title.log`，退出码 0）：

```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
[INFO] Flow=Boot
[INFO] Flow=Title
```

直接关卡冒烟（`tests/smoke_level.log`，退出码 0）：

```
Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org
[INFO] Flow=Boot
[INFO] Flow=Title
```

全量自动验收（`tests/last_run.log`，退出码 0，PASS_COUNT=107 FAIL_COUNT=0）：

```
[INFO] Flow=Boot
=== VERIFY START engine=4.7.2-stable (official) ===
[PASS] Engine is Godot 4.7.x | 4.7.2-stable (official)
[ERROR] E_ILLEGAL_TRANSITION Boot -> Playing
[PASS] Illegal Boot->Playing rejected (E_ILLEGAL_TRANSITION)
[INFO] Flow=Title
[INFO] Flow=Playing
[INFO] Level ready enemies=4 (melee=2 ranged=2) pickups=2 player_hp=5
[PASS] Hit SFX requested from AudioBank and played | sfx=hit played=true
[PASS] Hurt triggers hitstop pause + hurt SFX played | paused=true payload={ "kind": "hurt", "sound": "hurt", "hitstop_frames": 3, "flash_duration_ms": 100, "shake_amplitude": 4.0, "shake_duration_ms": 120, "sfx_played": true }
[PASS] Hitstop/flash/shake values match Tuning | { "kind": "hurt", "sound": "hurt", "hitstop_frames": 3, "flash_duration_ms": 100, "shake_amplitude": 4.0, "shake_duration_ms": 120, "sfx_played": true }
[PASS] Pickup feedback: flash + SFX, no hitstop | { "kind": "pickup", "sound": "pickup", "hitstop_frames": 0, "flash_duration_ms": 100, "shake_amplitude": 0.0, "shake_duration_ms": 0, "sfx_played": true }
[PASS] Normal shot hits MeleeCharger_2 for Tuning damage + Feedback hit | hp 8 -> 6 hit_events+1
[PASS] MeleeCharger_2 at 6/8 HP after normal shot | hp=6
[PASS] Skill shot pierced MeleeCharger_2 for Tuning skill damage | hp 8 -> 2 hit_events+2
[PASS] K is usable again after cooldown | cd=2950ms
[PASS] Second skill shot kills MeleeCharger_2: kill_count=3 alive=1 | kills=3 alive=1
[PASS] Standing in goal portal with 1 enemy alive does NOT win | state=Playing in_goal=true
[PASS] Goal-blocked hint shown in HUD while enemies live | hint='清空敌人后通关'
[PASS] All 4 enemies dead: alive=0 kill_count=4 (never negative) | alive=0 kills=4
[PASS] Cleared + in goal -> Flow Result screen | state=Result
[PASS] Victory run_stats snapshot correct | { "victory": true, "kill_count": 4, "total_enemy_count": 4, "elapsed_ms": 12899, "player_hp": 5, "player_max_hp": 5, "hurt_count": 1, "hint_text": "" }
[PASS] Victory title label | 突围成功!
[PASS] Result kills label shows 4 / 4 | 击杀数：4 / 4
[PASS] Result time label populated | 用时：12.9 秒
[PASS] Result HP label populated | 剩余生命：5 / 5
[PASS] Result panel shows 重试 and 返回标题 buttons
[PASS] Result holds input lock; attack blocked (E_RESULT_INPUT_LOCKED)
[PASS] Retry starts a clean run (4 enemies, hp full, stats cleared, unpaused) | alive=4 kills=0 hp=5
[PASS] Playing releases input lock
[PASS] Lethal damage drops player to 0 HP | hp=0 alive=false
[PASS] Player death -> Result screen | state=Result
[PASS] Defeat run_stats snapshot correct | { "victory": false, "kill_count": 0, "total_enemy_count": 4, "elapsed_ms": 100, "player_hp": 0, "player_max_hp": 5, "hurt_count": 1, "hint_text": "生命耗尽，突围失败" }
[PASS] Defeat panel shows 突围失败, 0 / 4 kills, 0 HP | 突围失败 | 击杀数：0 / 4 | 剩余生命：0 / 5
[PASS] Defeat subtitle + input lock active | 生命耗尽 · 倒在了突围途中
[PASS] btn_back_title requests Title | state=Title
[PASS] btn_back_title loads Title scene
[PASS] Title UI restored
[PASS] Title start works again after returning from Result
[PASS] Third run is fresh and playable (4 enemies, full HP)
[PASS] Feedback history recorded during session | events=9 counts={ "hit": 6, "hurt": 2, "pickup": 1 }
=== VERIFY SUMMARY passed=107 failed=0 ===
```

> 日志中的 `[ERROR] E_ILLEGAL_TRANSITION ...`、`[WARN] E_GOAL_BLOCKED ...`、`[ERROR] E_SKILL_ON_COOLDOWN ...`、`[ERROR] E_RESULT_INPUT_LOCKED ...` 是测试刻意触发并断言的预期拒绝分支，不是引擎错误。实际引擎 stderr 没有 `SCRIPT ERROR` / `Parse Error`。自动验收进程在最后一条断言后立刻 `quit()`，退出时 Godot 打印 `WARNING: 4 ObjectDB instances were leaked at exit`（不同次为 2–4 个，退出码仍为 0；标题/关卡冒烟无此警告），属于测试收尾时音效播放器尚未释放的清理告警，不影响游戏流程。

## 已知局限

1. **单关卡、无存档/设置/关卡选择/难度菜单**；没有独立音乐节拍判定或连击评分层。「节奏」由普攻短冷却（350ms）与技能长冷却（3000ms）形成输出节拍。
2. **视觉为纯程序化 `_draw()` 基础图形**，无逐帧角色动画（仅位移、受击闪白、挤压/飘字、视差滚动）；中文依赖 Godot 默认字体回退，外观以根代理早先在真实 Godot 窗口中的渲染确认为准。
3. **无头验收不能替代真人手感验收**：自动化通过 `Input.action_press/release`（真实 InputMap 动作）与按钮 `pressed.emit()` 驱动，未做 OS 级键鼠注入；音频在 headless dummy 驱动下只验证到 `AudioBank` 实际请求播放（`sfx_played: true`）与 WAV 加载，未经过物理扬声器听感确认。
4. **直接运行 `scenes/level_01.tscn` 只作为冒烟入口**：Boot 状态下会把控制权交还标题（不会产生 `remove_child` busy 引擎错误）；正常游玩请从主场景标题开始或直接跑自动验收。
5. **自动验收收尾的 ObjectDB 泄漏告警**（见上）仅出现在测试进程立即退出时，原因未进一步追查；标题/直接关卡两次冒烟日志未见该告警。
6. 允许玩家在地面/平台自由行走，未做跌落深渊死亡（世界左右有边界夹紧）；远程敌人不会追踪走位，近战敌人不会跳过平台缺口，寻路为横向直线型。
