# AGENTS.md

本文件为本仓库的全局约定，所有 agent 在参与本仓库任何工作前必须先阅读并遵守。

## 术语约定

- **蓝光播放机模式**：指 UI 中显示 **BD-J** 和 **HDMV** 的模式。
- **标志**：一台 **UHD 蓝光机**。

> 即在代码、文档、UI 文案及交流中，凡涉及"显示 BD-J 和 HDMV 的模式"，一律统一称为「蓝光播放机模式」，其标志为一台 UHD 蓝光机。

## 蓝光播放机模式研发协作入口

本仓库关于"蓝光播放机模式"（HDMV + BD-J）的研发，采用主 Agent（Chief Architect）+ 多子 Agent + 多 Worktree 的协作模式。**任何 Agent 在动手实现前，必须先阅读本节并遵守其中的边界约束。**

### 角色与职责边界

- **主 Agent（Chief Architect / Lead Agent）**：负责制定技术规范、拆解任务、划定 Worktree 边界、协调子 Agent 进度、审核产出是否符合接口契约。**不直接编写或修改实现代码**，只审核。
- **子 Agent**：在被分配的 Worktree 范围内独立实现，不得跨越边界修改其他 Worktree 归属的模块；接口契约变更必须先由主 Agent 批准。

### 权威文档索引

| 类型 | 路径 | 内容 |
|---|---|---|
| 技术决策记录 | [decisions/0001-bluray-engine-architecture-split.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0001-bluray-engine-architecture-split.md) | Blu-ray Core / Playback Engine 解耦架构决策 |
| 技术决策记录 | [decisions/0002-bluray-scope-and-rollout-baseline.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0002-bluray-scope-and-rollout-baseline.md) | 首发范围、平台铺开顺序、内容合规边界 |
| 技术规范 | [docs/bluray-mode/architecture.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/architecture.md) | 双引擎架构、Navigation API、Overlay 数据格式、事件总线 |
| 技术规范 | [docs/bluray-mode/worktree-boundaries.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/worktree-boundaries.md) | 各 Worktree 职责边界、接口契约归属、跨 Worktree 依赖规则 |
| 任务看板 | [tasks/bluray-mode/milestones.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/tasks/bluray-mode/milestones.md) | 阶段划分、里程碑验收标准 |
| 任务看板 | [tasks/bluray-mode/worktree-board.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/tasks/bluray-mode/worktree-board.md) | 各 Worktree 当前任务状态 |
| 执行日志 | [agent-logs/README.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/agent-logs/README.md) | 子 Agent 执行记录规范 |

### 既有 Worktree 现状（研发开始前已存在，须在其基础上规划，不得推倒重建）

| Worktree 路径 | 分支 | 当前用途 |
|---|---|---|
| `UHD-Player` | `main` | 主干 |
| `UHD-Player.hdmv.navigator` | `hdmv.navigator` | HDMV/BD-J 技术验证（JDK11 aarch64 + Lucida 字体 + bluray-enabled VLCKit 构建），对应 S0 验证原型阶段 |
| `UHD-Player.bd-navigation` | `feat/bd-navigation` | 蓝光导航功能开发总线 |
| `UHD-Player.debug` | `debug` | 调试专用 |

六个子模块 Worktree（`wt-bd-parser` / `wt-hdmv` / `wt-bdj-runtime` / `wt-overlay` / `wt-playback` / `wt-qa`，定义见 [worktree-boundaries.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/worktree-boundaries.md)）在 S0 验证原型通过后按需从 `feat/bd-navigation` 切出，避免在可行性未验证前过早并行铺开。
