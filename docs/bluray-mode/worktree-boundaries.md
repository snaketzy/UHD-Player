# Worktree 职责边界与接口契约归属

- **对应决策**：[ADR-0001](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0001-bluray-engine-architecture-split.md)
- **激活时机**：`feat/bd-navigation` 上的 S0 验证原型通过后，按需切出以下 Worktree；S0 阶段仅使用既有的 `hdmv.navigator` / `feat/bd-navigation` / `debug` 三个 Worktree，不提前铺开。

## 1. Worktree 总览

| Worktree | 归属引擎 | 职责 | 主要产出路径（建议） |
|---|---|---|---|
| `wt-bd-parser` | Blu-ray Core | BDMV/ISO/UDF 文件系统解析、Index/MPLS/CLPI 解析 | `native/flipray_core/blu_ray/disc_parser/` |
| `wt-hdmv` | Blu-ray Core | HDMV VM、MovieObject、导航指令解释、分支播放、Pop-up Menu | `native/flipray_core/blu_ray/hdmv_runtime/` |
| `wt-bdj-runtime` | Blu-ray Core | Xlet 生命周期、JVM 桥接、BD-J API 兼容层、安全沙箱 | `native/flipray_core/blu_ray/bdj_runtime/` |
| `wt-overlay` | Blu-ray Core | IG/PG/BD-J Overlay 图层生成与格式转换（合并原"Graphics Bridge"职责） | `native/flipray_core/blu_ray/overlay/` |
| `wt-playback` | Playback Engine | 封装 VLCKit/libvlc 调用，对接 Navigation API，承接 clip/playlist 播放请求 | `macos/`、`lib/services/` 播放相关 |
| `wt-qa` | 跨两引擎 | 合规测试碟样本库、BD-J/HDMV Compatibility Matrix、自动化回归、Navigation Debugger 工具 | `tests/` |

## 2. 边界规则

1. **接口契约（Navigation API / Event Bus / Overlay 数据格式）归主 Agent 所有**，任一 Worktree 需要变更契约字段，必须先提交变更说明给主 Agent 审核，不得私自改动后直接合并。
2. 子 Agent 只能修改自己 Worktree 归属路径下的代码；跨 Worktree 修改需先在该 Worktree 的协作文档中提出，由主 Agent 协调。
3. `wt-bdj-runtime` 与 `wt-overlay` 存在强依赖（BD-J 图形输出依赖 Overlay 格式），两者接口需在动工前**共同确认**，不得各自先行实现再对接。
4. `wt-playback` 不得为了方便而让 libvlc 重新接管蓝光导航逻辑（例如直接调用 libvlc 的 `bluray.c` 路径）——这是 ADR-0001 的核心约束。
5. `wt-qa` 产出的测试素材必须符合 [ADR-0002](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0002-bluray-scope-and-rollout-baseline.md) 的合规边界（禁止加密商用原盘）。
6. 任何 Worktree 不得实现 AACS / BD+ / AACS2 解密相关代码路径，发现需求必须上报主 Agent，不得自行实现。

## 3. 与既有 Worktree 的关系

- `hdmv.navigator`：S0 验证原型阶段的既有工作区（JDK/字体/VLCKit 构建验证），验证通过后，其成果分别拆分合入 `wt-bdj-runtime`（JVM/字体部分）与 `wt-playback`（VLCKit 构建部分）。
- `feat/bd-navigation`：作为蓝光导航功能的集成分支，六个子 Worktree 最终通过 PR 合并回此分支，再合并至 `main`。
- `debug`：不纳入模块边界，保留给探索性调试使用。
