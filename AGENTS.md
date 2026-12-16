# 仓库规则

## Git 提交与推送

- 每次完成新的代码更改（功能、修复、重构、测试等）后，如果认为这次更改值得保留为一个提交，就主动生成 Git 提交并推送到远端。
- 提交前先运行相关测试并确认通过：

  ```bash
  "D:/library/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_life_grid.gd
  "D:/library/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_ui.gd
  ```

- 提交信息简洁明了，说明这次改动做了什么；推送目标为当前分支对应的远端（`git push origin <当前分支>`）。
- 只暂存与本次更改相关的文件，不要直接把整个工作区全部加入提交。
- 如果用户当次明确要求不要提交或推送，则以用户当次要求为准；推送失败时如实告知原因。

## 项目约定

- 主版本是 Godot 4 项目（入口场景 `scenes/main.tscn`）：网格逻辑在 `scripts/life_grid.gd`，棋盘绘制与交互在 `scripts/board_view.gd`，界面与流程在 `scripts/main.gd`，测试在 `tests/`。
- 根目录的旧网页 demo（`index.html`、`game.js`、`style.css`、`game.test.js`、`package.json`）保留供参考；除非任务明确涉及，否则不要改动它们。
- 这些旧文件在 Windows 工作区可能因行尾转换（LF→CRLF）显示为 modified，内容其实没有变化。提交时不要把它们混入，以免产生无意义的行尾差异。
- 新增功能时同步更新 `README.md` 和 `tests/` 中的测试。
