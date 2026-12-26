# EMBERLINE · 原创像素横版跑轰

一个用 Godot 4 / GDScript 完成的单场景原创小游戏：提灯跑者深入「苔岸 Moss Shore」与「铸炉深井 Foundry Deep」，穿过巡逻队、炮台和俯冲哨兵的火线，在熔炉竞技场挑战三阶段镇炉守卫 Furnace Warden。

项目中的像素精灵、关卡贴图与短音效均由仓库内 `tools/generate_assets.py` 程序绘制/合成，不依赖外部美术包或现成游戏素材。

## 运行

已使用 Godot 4.7.2 导入和验证。首次拿到工程时先导入，再正常启动：

```powershell
$godot = 'D:\Godot\Godot_v4.7.2-stable_win64.exe'
$game  = 'D:\Project\SE\.se\capability\ct-2-runandgun\deliverable\game'
& $godot --headless --path $game --import
& $godot --path $game
```

也可以用编辑器打开 `project.godot`，按 F6/F5。主场景为 `res://scenes/main.tscn`；它实例化 `game.tscn`，运行期在同一个场景树中复位，不切换外部场景。视口为 1280×720、像素最近邻缩放。

## 操作

| 动作 | 按键 | 说明 |
| --- | --- | --- |
| 左右移动 | `A` / `D` 或 ← / → | 跑动、空中微调，带加速和摩擦 |
| 向上/向下瞄准 | `W` / `S` 或 ↑ / ↓ | 与水平输入组合为八向；地板下蹲时朝正前方低位射击 |
| 跳跃 | `Space` 或 `K` | 仅在地面可下蹲；空中松开可自然下落 |
| 射击 | `J` 或 `X` | 金黄色高速弹；按住按射速连发，有枪口火光和后坐反馈 |
| 下蹲 | 站在地面按 `S` 或 ↓ | 缩小碰撞/受击框、降低枪口；松开起身 |
| 暂停/继续 | `P` / `Esc` | 暂停时冻结玩法、粒子和弹幕；暂停面板也可用 `Enter` 继续 |
| 确认 | `Enter` | 标题开始、胜利后再战、失败后重新部署 |
| 重开 | `R` | 暂停时从头复位本局；失败/胜利界面同样可用 |

标题：`Enter` 开始。游戏结束或胜利后：`Enter`/`R` 立即再来一局；`Esc` 回标题。窗口关闭按钮正常退出。

## 玩法说明

- **命数、生命与得分**：每局 3 条命，HUD 显示护盾菱形、命数、当前得分、最高得分、击破进度。被弹丸或敌人触碰会损失 1 条命，短暂无敌后在检查点重生；命数归零进入 `EMBER FADED` 失败报告。关卡中途有多个检查点，掉出地形也会损失命数。击破普通敌人、Boss 阶段和 Boss 本体会加分；每局开始得分清零，历史最佳在当前运行中保留。
- **八向弹道与存续时间**：跑者弹速 800 px/s，受射速冷却约束；敌我弹丸都带显式生命周期，超时或越界自动销毁；命中或撞地形立即爆散，不持续穿透。金色长条是我方，洋红菱形是敌方，容易区分。
- **两幕横向卷轴**：第一幕苔岸是青绿遗迹、暖灯与苔石平台；越过约 x=2175 进入第二幕铸炉深井，转为靛紫钢铁、炉火与黄铜结构。两幕有连续地面、下层与多层单向高台、缺口；镜头平滑跟随并限制在世界边界内，背景有多层视差、炉堆、管线、灯带和粒子余烬。
- **三类常规敌人**：巡逻兵 CRIMSON SENTINEL 沿平台/地面往返，绯红重甲、尖角轮廓配琥珀眼，近距瞄准射击并造成接触伤害；炮台 PRISM TURRET 固定不动、炮管追踪玩家方向，紫铁基座、警戒琥珀领与洋红镜头，成对发射弹丸；俯冲兵 RAZOR WISP 悬停时以机身信号预警，再沿锁定路线俯冲后回巢，紫色机身、酸橙翼刃配青色尾焰。击破会爆散、更新分数与进度并触发音效。
- **多阶段 Boss**：走到铸炉竞技场入口会封锁回头路并出现 WARNING 横幅。Furnace Warden 共 3 阶段，每阶段 24 点独立血条（累计 72 点），阶段间装甲配色由紫蓝转玫紫再转红金；P1 瞄准扇射与炉火弹，P2 加速环射与交叉弹幕，P3 进入 OVERDRIVE，使用旋转弹臂、扇形弹与高速追击。阶段切换清场、奖励 500 分并有短暂无敌过渡；击破本体再奖励 5000 分，进入 `MISSION COMPLETE` 报告，展示得分、用时、击破数、受击数与评价。正常击败 Boss 后场景保持停止，不继续消耗生命。
- **界面状态机**：`title → playing ⇄ paused → game_over / victory → playing`，另有报告界面回标题。暂停卡与结束卡覆盖在冻结/保留的真实游戏画面上；按钮区与 HUD 文本由 `overlay.gd`、`hud.gd` 自绘。
- **音效**：`assets/audio/*.wav` 是程序合成的短占位波形（起步、射击、跳跃、受击、爆炸、阶段变化、暂停、胜利等），使用引擎播放器；退出前显式清理播放器，正常流程不遗留音频报错。没有背景音乐，也没有振动或外部音频依赖。

## 工程结构

```text
project.godot                 入口、显示配置、像素过滤
scenes/
  main.tscn                   入口根
  game.tscn                   世界、玩家、HUD、标题叠层
  player.tscn / projectile.tscn
  enemies/{patrol,turret,diver,boss}.tscn
  ui/{hud,overlay}.tscn
scripts/
  main.gd                     标题/游戏/暂停/报告状态机与输入分发
  input_setup.gd              运行时物理键位注册
  game.gd                     世界推进、检查点、碰撞、计分、镜头、音频
  player.gd                   移动、跳跃、下蹲、八向瞄准、射速冷却
  projectile.gd               弹丸存续期、越界回收与绘制
  level.gd                    两幕地面/高台碰撞与地形绘制
  backdrop.gd                 天空、视差、遗迹/铸炉布景、粒子
  fx_burst.gd                 爆散粒子
  enemies/{patrol,turret,diver,boss}.gd
  ui/{hud,overlay}.gd         HUD 与标题/暂停/结算自绘界面
assets/
  sprites/{player,enemies}/    程序生成像素帧
  tiles/                       程序生成地表、平台和炉区瓦片
  audio/                       程序合成音效
tests/
  test_game.gd                headless 集成验收，共 101 条断言
  capture_demo.gd             正常窗口实机渲染抓图 demo
tools/generate_assets.py      从零重绘精灵/瓦片、合成 WAV
```

`assets` 里的 `.import` 与根下 `.godot` 是 Godot 导入缓存，可由导入命令再生；不要手工修改生成图片。

## 验证与抓图

```powershell
$godot = 'D:\Godot\Godot_v4.7.2-stable_win64.exe'
$game  = 'D:\Project\SE\.se\capability\ct-2-runandgun\deliverable\game'
# 集成测试：注册键位、真实输入驱动左右/跳跃/下蹲/八向与存续期，敌人、Boss 三阶段、HUD、暂停/失败/胜利/重开
& $godot --headless --fixed-fps 60 --path $game -s res://tests/test_game.gd
# 实机抓图：用正常渲染窗口启动，脚本只发送按键和安排取景，PNG 来自真实 root viewport
& $godot --path $game -s res://tests/capture_demo.gd
```

`capture_demo.gd` 将 10 张 1280×720 PNG 写入本工程上两级的 `screenshots/`。其中 `02_act1_action.png` 来自新开局的真实右移+跳跃+射击；`03`、`04`、`06`–`08` 为展示构图，脚本把玩家传送到公开运行态的目标取景点并给予临时无敌，再用真实输入/公开运行时开火与弹幕驱动，不是离线合成图。`05` 是真实暂停冻结，`09` 是真实三阶段击破后的胜利报告，`10` 是真实三次受击后的失败报告。截图仅用于能力证据，不参与游戏加载。

重新生成素材（不需要执行，生成器为确定性程序）：

```powershell
python tools/generate_assets.py
```

## 设计边界

- 这是原创致敬横版跑轰玩法的独立小品，不包含任何受保护角色、商标、音乐或关卡数据。
- 当前只有一局两幕、一个 Boss 和三类常规敌人；没有道具商店、手柄重绑定菜单、多人模式、存档进度或音乐曲目，属于可完整通关的初期版本。
- 显示/音频依赖引擎默认兼容渲染与音频设备；无窗口环境下渲染抓图应使用 `--headless` 的测试脚本，抓 PNG 则需正常图形会话。
