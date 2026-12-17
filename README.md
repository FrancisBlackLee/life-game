中文 | [English](README.en.md)

# 生命游戏 · Life（Godot 版）

基于康威生命游戏（B3/S23）的 Godot 4 项目。当前版本聚焦基础玩法，并支持自由调整网格大小。

![游戏截图](docs/screenshot.png)

## 运行

需要 Godot 4（开发时使用 4.7.2，项目特性标记为 4.7，渲染器为 GL Compatibility）。

- 用 Godot 编辑器打开本目录，按 F5 运行；
- 或在命令行运行：

```bash
Godot_v4.7.2-stable_win64_console.exe --path .
```

## 玩法与操作

| 操作 | 说明 |
| --- | --- |
| 左键点击 / 拖动 | 绘制活细胞（从活细胞开始拖动则擦除） |
| 右键点击 / 拖动 | 擦除细胞 |
| 开始 / 暂停、空格 | 播放或暂停演化 |
| 单步、N | 暂停并前进一代 |
| 随机、R | 暂停并随机生成一副棋盘 |
| 清空、C | 暂停并清空棋盘 |
| 列数 / 行数 | 调整网格大小，范围 5–200；调整时保留重叠区域 |
| 速度 | 1–60 代/秒 |
| 边界环绕 | 开启后棋盘上下、左右边界相连（环形拓扑） |

规则：每个活细胞在活邻居为 2 或 3 时存活，每个死细胞在活邻居恰好为 3 时出生，其余细胞死亡或保持死亡。关闭「边界环绕」时，棋盘外视为死细胞。

开局默认演示滑翔机、R-pentomino 和脉冲星三种经典图案，共 58 个活细胞。

## 项目结构

```
project.godot        项目配置（入口场景 scenes/main.tscn）
scenes/main.tscn     主场景，仅含挂载 main.gd 的 Control 根节点
scripts/life_grid.gd 生命游戏逻辑：网格尺寸、演化、环绕、图案放置
scripts/board_view.gd 棋盘绘制与鼠标交互
scripts/main.gd      界面构建、统计、速度控制与快捷键
tests/               GDScript 测试（网格逻辑 + UI 集成）
docs/screenshot.png  截图
```

## 测试

测试基于 `SceneTree` 脚本，可无界面运行：

```bash
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_life_grid.gd
Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tests/test_ui.gd
```

首次运行前如缺少 `.godot` 缓存，可先执行一次 `--import`。

## 旧版网页 Demo

仓库里最初的 `index.html`、`game.js`、`style.css` 网页版仍保留在根目录，可直接用浏览器打开 `index.html` 游玩；规则测试通过 `npm test` 运行（Node.js）。
