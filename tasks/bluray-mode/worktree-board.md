# Worktree 任务看板

> 本看板由各 Worktree 的子 Agent 更新任务状态，主 Agent 审核产出是否符合 [architecture.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/architecture.md) 接口契约与 [worktree-boundaries.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/worktree-boundaries.md) 边界规则后再合并。状态：`未开始` / `进行中` / `待审核` / `已合并`。

| Worktree | 当前里程碑 | 任务 | 状态 | 负责子 Agent | 备注 |
|---|---|---|---|---|---|
| `hdmv.navigator`（既有） | S0 | BD-J 技术验证原型（7 项验收清单） | 进行中 | 并行任务（bluray-enabled VLCKit 构建） | S0 通过后拆分成果到 `wt-bdj-runtime` / `wt-playback` |
| `wt-bd-parser` | S1 | — | 未开始 | — | 待 S0 通过后切出 |
| `wt-hdmv` | S2 | — | 未开始 | — | 待 S0 通过后切出 |
| `wt-bdj-runtime` | S3 | — | 未开始 | — | 待 S0 通过后切出 |
| `wt-overlay` | S4 | — | 未开始 | — | 待 S0 通过后切出，需与 `wt-bdj-runtime` 先对齐 Overlay 格式 |
| `wt-playback` | S5 | — | 未开始 | — | 待 S0 通过后切出 |
| `wt-qa` | S6 | — | 未开始 | — | 可提前筹备合规测试素材清单 |
