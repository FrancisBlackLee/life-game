# 仓库规则 / Repository Rules

[中文](#中文) | [English](#english)

## 中文

### Git 提交与推送

- 每次完成新的代码更改（功能、修复、重构、测试等）后，如果认为这次更改值得保留为一个提交，就主动生成 Git 提交并推送到远端。
- 提交前先运行相关测试并确认通过：

  ```bash
  "D:/library/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_life_grid.gd
  "D:/library/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_ui.gd
  ```

- 提交信息简洁明了，说明这次改动做了什么；推送目标为当前分支对应的远端（`git push origin <当前分支>`）。
- 只暂存与本次更改相关的文件，不要直接把整个工作区全部加入提交。
- 如果用户当次明确要求不要提交或推送，则以用户当次要求为准；推送失败时如实告知原因。

### 文档语言

- 面向用户的文档（README、计划与设计文档等）保持中英双语：中文为主版本，英文版使用同名 `.en.md` 后缀放在同一目录（如 `README.md` ↔ `README.en.md`、`docs/plans/minimal-playable.md` ↔ `docs/plans/minimal-playable.en.md`）。
- 每份文档顶部提供语言切换链接（中文版 ↔ English）。
- 修改文档时同步更新中英两个版本，保证内容一致；提交时一起提交。
- 英文版应是完整对等的翻译（包括表格、参数数值、代码路径和链接），不是摘要；专有名词、代码标识符与数值保持一致。
- 新增文档默认同样提供双语版本，除非用户当次明确只要一种语言。

### 项目约定

- 主版本是 Godot 4 项目（入口场景 `scenes/main.tscn`）：网格逻辑在 `scripts/life_grid.gd`，棋盘绘制与交互在 `scripts/board_view.gd`，界面与流程在 `scripts/main.gd`，测试在 `tests/`。新系统 Proto-Life 的计划见 `docs/plans/minimal-playable.md` 与 `docs/plans/minimal-playable.en.md`。
- 根目录的旧网页 demo（`index.html`、`game.js`、`style.css`、`game.test.js`、`package.json`）保留供参考；除非任务明确涉及，否则不要改动它们。
- 这些旧文件在 Windows 工作区可能因行尾转换（LF→CRLF）显示为 modified，内容其实没有变化。提交时不要把它们混入，以免产生无意义的行尾差异。
- 新增功能时同步更新 `README.md`（及 `README.en.md`）和 `tests/` 中的测试。

## English

### Git Commits and Pushes

- After completing new code changes (features, fixes, refactors, tests, etc.), if you consider the change worth preserving as a commit, proactively create a Git commit and push it to the remote.
- Run the relevant tests before committing and make sure they pass:

  ```bash
  "D:/library/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_life_grid.gd
  "D:/library/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --script res://tests/test_ui.gd
  ```

- Use concise, clear commit messages that describe what changed; push to the remote for the current branch (`git push origin <current-branch>`).
- Stage only files related to the current change; do not add the whole working tree to a commit.
- If the user explicitly asks not to commit or push for that change, follow the user's request; if pushing fails, report the reason truthfully.

### Documentation Language

- User-facing documentation (README, plans/design documents, etc.) is bilingual Chinese–English: Chinese is the primary version; the English version uses the same filename with an `.en.md` suffix in the same directory (e.g. `README.md` ↔ `README.en.md`, `docs/plans/minimal-playable.md` ↔ `docs/plans/minimal-playable.en.md`).
- Put a language-switch link at the top of every document (中文 ↔ English).
- When updating documentation, update both language versions so their content stays in sync, and commit them together.
- The English version must be a complete, faithful translation (including tables, parameter values, code paths, and links), not a summary; keep proper nouns, code identifiers, and numbers consistent.
- New documents are also bilingual by default, unless the user explicitly asks for a single language for that task.

### Project Conventions

- The main project is a Godot 4 game (main scene `scenes/main.tscn`): grid logic lives in `scripts/life_grid.gd`, board rendering and interaction in `scripts/board_view.gd`, UI and flow in `scripts/main.gd`, and tests in `tests/`. Plans for the new Proto-Life system are in `docs/plans/minimal-playable.md` and `docs/plans/minimal-playable.en.md`.
- The original web demo in the repository root (`index.html`, `game.js`, `style.css`, `game.test.js`, `package.json`) is kept for reference; do not modify those files unless a task explicitly involves them.
- These old files may show as modified in a Windows working tree due to line-ending conversion (LF→CRLF) even though their content is unchanged. Do not include them in commits, to avoid meaningless line-ending differences.
- When adding features, update `README.md` (and `README.en.md`) and the tests in `tests/` together.
