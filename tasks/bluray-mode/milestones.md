# 蓝光播放机模式 — 里程碑计划

- **范围基线**：[ADR-0002](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0002-bluray-scope-and-rollout-baseline.md)
- **架构基线**：[ADR-0001](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0001-bluray-engine-architecture-split.md)
- 各阶段工期为参考材料给出的**规划估算**，非承诺工期；阶段间存在并行关系，不可线性相加。

## S0：技术验证原型（最高优先级，当前阶段）

**所在 Worktree**：`hdmv.navigator`（既有）

**验收清单（7 项全部通过方可进入 S1）：**
1. 能够从 BDMV 文件夹启动导航。
2. 能够从 ISO 启动导航。
3. 能够找到并加载 BD-J Xlet。
4. 能够启动 Java 菜单。
5. 能够正确接收键盘输入并驱动菜单。
6. 能够显示透明图形菜单（Overlay 独立于视频帧获取）。
7. 能够通过 BD-J/HDMV 控制底层播放列表切换。

**交付物**：可运行的蓝光导航技术 Demo + 验证结论（是否需要调整 ADR-0001 架构假设）。

## S1：蓝光基础引擎

**主责 Worktree**：`wt-bd-parser`
- Disc Parser、ISO/UDF Reader、MPLS/CLPI 解析、Chapter Manager、多音轨/多字幕/多角度基础支持。
- **交付**：完整识别蓝光原盘结构。

## S2：HDMV 完整导航

**主责 Worktree**：`wt-hdmv`
- HDMV 指令执行、MovieObject、导航状态管理、菜单按钮交互、菜单跳转、分支播放、Pop-up Menu、First Play/Top Menu。
- **交付**：可交互的蓝光原盘菜单（HDMV 完整级达标）。

## S3：BD-J Runtime 集成

**主责 Worktree**：`wt-bdj-runtime`
- Xlet 加载器、生命周期管理、AMT/BDJO 解析、JVM 版本锁定（11/17）、BD-J API 兼容补齐、安全沙箱。
- **交付**：BD-J 菜单可启动并响应基础交互（BD-J 高级兼容的运行时基座）。

## S4：图形合成与 Overlay 桥接

**主责 Worktree**：`wt-overlay`（与 `wt-bdj-runtime` 联合推进）
- IG/PG/BD-J Overlay 生成、ARGB 图层转换、与 Flutter 侧合成渲染对接、动画与时间轴同步。
- **交付**：菜单图层可在 Flutter 侧独立合成、换肤、自定义转场。

## S5：播放控制与系统集成

**主责 Worktree**：`wt-playback`
- 封装 VLCKit/libvlc 调用、Navigation API 对接、Title/Chapter/音轨/字幕切换事件打通。
- **交付**：Blu-ray Core 与 Playback Engine 端到端联调通过。

## S6：兼容性测试与修复

**主责 Worktree**：`wt-qa`
- 建立合规范围内（禁止加密商用原盘）的测试碟样本库、BD-J/HDMV Compatibility Matrix、Navigation Debugger 工具、自动化回归。
- **交付**：首批兼容性矩阵报告，明确已知缺陷清单。

## S7：三平台打包与发布

**全 Worktree 协同**
- Windows / macOS / Linux 打包、发布前合规审查（libbluray LGPL 许可证义务、商标/专利边界）。
- **交付**：桌面三平台正式版本。

## 后续阶段（独立立项，不在本次范围内）

- **Android**：独立 JVM 移植方案预研，验证 BD-J API/图形/性能，不依赖 Android 自带 Java 环境。
- **iOS / tvOS**：HDMV 优先；BD-J 解释执行/AOT 方案预研，需先评估 App Store 审核政策风险。
- **鸿蒙**：先实现 HDMV；BD-J 待原生 JVM/AWT 子集运行环境确认后再议。
