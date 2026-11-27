# Agent 执行日志规范

本目录用于子 Agent 记录蓝光播放机模式研发过程中的执行日志，供主 Agent（Chief Architect）审核与追溯。

## 命名规范

`agent-logs/<worktree>/<YYYYMMDD>-<简短主题>.md`

例如：`agent-logs/wt-hdmv/20261201-movieobject-parser.md`

## 单条日志应包含

- **Worktree / 子 Agent**
- **对应里程碑**（见 [milestones.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/tasks/bluray-mode/milestones.md)）
- **本次改动范围**（文件/模块列表）
- **是否触碰接口契约**（Navigation API / Event Bus / Overlay 格式）——若涉及，必须注明是否已获主 Agent 批准
- **验证方式与结果**
- **遗留问题 / 待办**

## 审核流程

1. 子 Agent 完成任务后在本目录写入日志。
2. 主 Agent 依据日志 + 代码变更核对是否符合 [worktree-boundaries.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/worktree-boundaries.md) 边界与接口契约。
3. 审核通过后更新 [worktree-board.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/tasks/bluray-mode/worktree-board.md) 状态为"已合并"；不通过则驳回并记录原因。
