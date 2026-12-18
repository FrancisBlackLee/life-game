中文 | [English](README.en.md)

# 生命游戏 · Proto-Life（Godot 版）

基于康威生命游戏的 Godot 4 项目。主版本 **Proto-Life v0.1** 把二元的活/死网格换成了一个连续 2D「培养皿」：单元有不同的形状、状态和能量，受光照、代谢与接触交换驱动，在作用力矩阵下运动、自组织。经典康威生命游戏仍保留为独立场景。

![Proto-Life 截图](docs/screenshot.png)

## 运行

需要 Godot 4（开发时使用 4.7.2，项目特性标记为 4.7，渲染器为 GL Compatibility）。

- 用 Godot 编辑器打开本目录，按 F5 运行默认入口场景 `scenes/proto.tscn`；
- 或在命令行运行：

```bash
Godot_v4.7.2-stable_win64_console.exe --path .
```

想玩经典康威版：在编辑器中打开 `scenes/main.tscn` 按 F5，或命令行运行 `Godot_v4.7.2-stable_win64_console.exe --path . res://scenes/main.tscn`。

## Proto-Life 玩法

### 三种形态

| 形态 | 外形 | 物理特点 |
| --- | --- | --- |
| 球粒 | 圆 | 半径 7、质量 1.0、容量 60（最小最轻） |
| 杆体 | 胶囊 | 半径 11、质量 1.8、容量 90；朝向跟随运动方向 |
| 片体 | 方形 | 半径 10、质量 3.0、容量 120（最重、容量最高） |

### 四种状态

形状代表种类，颜色代表状态，亮度与光晕强度代表能量占容量的比例。

| 状态 | 颜色 | 行为 |
| --- | --- | --- |
| 静息 REST | 灰蓝 `#7d93a6` | 从光照吸能；达到 60%×容量 → 活化 |
| 活化 ACTIVE | 青绿 `#5fe0b0` | 持续代谢耗能；≥80%×容量 → 储能；≤15%×容量 → 衰退 |
| 储能 CHARGED | 金黄 `#ffd166` | 储存能量并向周围低能单元供能；≤50%×容量 → 活化 |
| 衰退 SPENT | 暗红 `#c0605a` | 不吸能、不参与能量交换；2.5 秒后 → 静息 |

### 能量规则

速率以「占自身容量/秒」计，受「代谢倍率」滑块统一缩放：

- **静息**：从光照吸光 +8%×光照，自然泄漏 -1%（光照=1 时净 +7%）。
- **活化**：能量 ≥60% 时吸光 +16%×光照，<60% 时 +4%×光照；同时代谢 -10%（光照=1 时高段净 +6%、低段净 -6%）。
- **储能**：泄漏 -3%。
- **衰退**：不吸收、不泄漏。
- **接触交换**：接触中的两单元按能量占比之差交换能量，速率默认 6/s（可调），总能量守恒；衰退单元不参与交换。
- **接触点火**：静息单元若从相邻储能单元净得能量，当步立即转为活化。
- 单个单元在光照=1、无邻居时循环约 28–30 秒：静息 → 活化 → 储能 → 活化 → 衰退 → 静息。

### 运动与相互作用

- 单元在逻辑尺寸 1280×800 的连续空间中运动，最大速度 140，带阻尼；开启「边界环绕」后越界从对边绕回。
- 两单元接触时产生强排斥加速度与位置分离，避免叠成一团。
- 距离介于两半径之和与作用范围内时，受形态间作用力矩阵影响（正为吸引、负为排斥）：矩阵不对称，因此会涌现出追踪、回避等行为。

### 参数面板

点击工具栏右侧「参数面板」展开 5 个可实时调节的滑块：

| 参数 | 范围 | 默认值 |
| --- | --- | --- |
| 光照 | 0..3 | 1 |
| 作用力强度 | 0..120 | 45 |
| 作用范围 | 40..160 px | 90 px |
| 能量流动速率 | 0..12 /s | 6 /s |
| 代谢倍率 | 0.25..2.0 | 1 |

### 培养皿挑战

- **目标**：让至少 20 个单元同时处于活化或储能状态，并连续维持 5 秒；达成后显示「群落稳定 ✓ · 可继续自由观察」。
- **失败**：棋盘单元清空（灭绝），或连续 10 秒没有任何活化/储能单元（系统休眠）；失败后按「随机播种」重来。
- 随机播种会清空并均匀放入 80 个单元（三种形态混合，初始能量 0.2..0.45×容量），然后暂停。
- 默认参数下实测（20 个随机种子）达成目标需约 7.9–8.7 秒（中位数 8.3 秒）；60 秒后所有种子仍有活跃单元。把光照调到 0 后能量耗尽，系统会进入休眠并判定失败——这说明能量流动是系统持续活动的因果链一环。

### 操作

| 操作 | 说明 |
| --- | --- |
| 左键点击 / 拖动 | 播种当前形态（能量 0.35×容量；拖动时最小间距 18 px） |
| 右键点击 / 拖动 | 擦除光标半径 18 px 内的单元 |
| 开始 / 暂停、空格 | 播放或暂停仿真 |
| 单步、N | 暂停并推进一个仿真步 |
| 随机、R | 清空并随机播下 80 个单元，然后暂停 |
| 清空、C | 清空培养皿并暂停 |
| 形态按钮、1 / 2 / 3 | 选择球粒 / 杆体 / 片体（主键盘或小键盘均可） |
| 速度滑块 | 1–60 步/秒，默认 60 |
| 边界环绕 | 开启后左右、上下边界相连 |
| 参数面板 | 展开/收起 5 个作用力与能量参数 |

## 经典康威模式

入口为 `scenes/main.tscn`，保留原有功能：可调列数/行数的网格（5–200）、B3/S23 规则、滑翔机/R-pentomino/脉冲星初始图案、环绕边界、1–60 代/秒速度。操作：左键绘制（从活细胞拖动则擦除）、右键擦除、空格播放/暂停、N 单步、R 随机、C 清空。

## 项目结构

```
project.godot              项目配置（入口场景 scenes/proto.tscn）
scenes/proto.tscn          Proto-Life 主场景，仅含挂载 proto_main.gd 的 Control 根节点
scenes/main.tscn           经典康威模式场景
scripts/proto/proto_config.gd  常量：形态/状态/阈值/能量速率/力矩阵/配色/目标
scripts/proto/proto_world.gd   Proto-Life 模拟核心（无渲染依赖，可 headless 运行）
scripts/proto/proto_view.gd    培养皿绘制、画布交互、画笔预览
scripts/proto/proto_main.gd    界面构建、控件、快捷键、目标状态条
scripts/life_grid.gd       经典模式：网格尺寸、演化、环绕、图案放置
scripts/board_view.gd      经典模式：棋盘绘制与鼠标交互
scripts/main.gd            经典模式：界面、统计、速度与快捷键
tests/test_proto_world.gd  模拟核心测试（189 项断言）
tests/test_proto_ui.gd     Proto-Life 界面集成测试（170 项断言）
tests/test_life_grid.gd    经典模式网格逻辑测试（91 项断言）
tests/test_ui.gd           经典模式界面集成测试（63 项断言）
tests/bench_proto_world.gd 模拟核心性能基准
docs/screenshot.png        Proto-Life 截图
docs/plans/minimal-playable.md      Proto-Life v0.1 设计与里程碑（英文版 .en.md）
docs/plans/v0.2-ecology.md          Proto-Life v0.2 环境与生态计划（英文版 .en.md）
```

## 测试与基准

测试与基准基于 `SceneTree` 脚本，可无界面运行：

```bash
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_proto_world.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_proto_ui.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_life_grid.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/bench_proto_world.gd
```

在开发机上的基准结果（headless）：

| 场景 | 耗时/步 | 速度 | 相对实时（60 步/秒） |
| --- | --- | --- | --- |
| 80 单元 × 600 步（默认参数） | 0.662 ms | ~1510 步/秒 | 25.2× |
| 300 单元 × 300 步（默认参数） | 4.908 ms | ~204 步/秒 | 3.4× |
| 600 单元 × 120 步（默认参数） | 16.1 ms | ~62 步/秒 | 1.0× |
| 600 单元 × 120 步（全部极端参数） | 39.1 ms | ~26 步/秒 | 0.4× |

基准脚本会在 300 单元达不到 60 步/秒时以非零状态退出。首次运行前如缺少 `.godot` 缓存，可先执行一次 `--import`。

## 旧版网页 Demo

仓库里最初的 `index.html`、`game.js`、`style.css` 网页版仍保留在根目录，可直接用浏览器打开 `index.html` 游玩；规则测试通过 `npm test` 运行（Node.js）。
