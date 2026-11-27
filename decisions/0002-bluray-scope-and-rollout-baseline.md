# ADR-0002：蓝光播放机模式 — 首发范围与平台铺开顺序基线

- **状态**：已批准
- **决策人**：Jerry
- **提出人**：主 Agent（Chief Architect）
- **日期**：2026-11-27
- **取代**：参考材料 `播放器支持HDMV导航0.pdf` 中的早期草案（导航=完整级、来源=BDMV+ISO、首发=5 平台含 Android/iOS 同步）

## 背景

四份参考材料本身存在一次内部收敛：草案（文件0：5 平台同步、导航完整级）→ 收敛方案（文件1/2：桌面三平台优先、HDMV 完整级 + BD-J 预留、Android/iOS 列为阶段4）→ BD-J 专项深化（文件：桌面三平台 BD-J 高级兼容）。该收敛过程与本仓库此前产出的 [bd-j-capability-assessment.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bd-j-capability-assessment.md) 结论方向一致（BD-J 硬依赖桌面级 JVM+PBP-AWT 核心子集+HAVi/Java TV，移动端/鸿蒙不可达或需独立重投）。

## 决策

### 1. 内容来源合规边界

维持既有判断：**A+B**（自有/未加密内容 + 用户自备已解密备份），**排除加密商用原盘**，不实现任何 AACS / BD+ / AACS2 解密。测试碟样本库仅可使用合规范围内的素材。

### 2. 能力目标

| 维度 | 目标 |
|---|---|
| HDMV | 完整级（MovieObject 导航指令、First Play/Top Menu、动态菜单、Pop-up Menu、多角度、分支播放） |
| BD-J | 高级兼容（Xlet 生命周期、常用 BD-J/Java TV/HAVi API、图形菜单、播放控制、持久化存储）；**不含 BD-Live 网络生态**，仅预留接口 |
| 蓝光来源 | BDMV 文件夹 + ISO 镜像 |

### 3. 平台铺开顺序

| 梯队 | 平台 | 范围 |
|---|---|---|
| 第一梯队（首发） | Windows / macOS / Linux | HDMV 完整级 + BD-J 高级兼容 |
| 第二梯队 | Android | 仅 HDMV 优先；BD-J 需独立 JVM 移植方案，列为独立研发项 |
| 第三梯队 | iOS / tvOS | HDMV 为主；BD-J 受 JIT/动态执行限制与 App Store 审核政策限制，先期不承诺，列为预研项 |
| 第三梯队 | 鸿蒙 | 先实现 HDMV；BD-J 待原生运行环境（JVM/AWT 子集）确认后再议 |

> 此顺序为**分阶段铺开**，不是永久限制。ADR-0001 的双引擎架构使得 HDMV（Blu-ray Core）具备逐平台扩展的能力，不需要推倒重做；BD-J 的梯队差异源于 JVM 可用性这一物理限制，与架构选型无关。

### 4. 验收边界（不过度承诺）

- 常见 BD-J 菜单能够正常启动、交互、显示图形动画。
- 菜单与影片章节、音轨、字幕控制正常联动。
- 不支持的 API 能被识别并记录，不兼容光盘可降级为直接播放主影片。
- **不承诺所有商业蓝光原盘都能完美运行**（Java 保护对抗属长尾问题，持续通过测试碟矩阵收敛，见 [milestones.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/tasks/bluray-mode/milestones.md)）。

## 理由

桌面三平台是风险最低、验证成本最低的起点：JVM、字体注入、aarch64 架构问题已在 `hdmv.navigator` worktree 验证过一部分；移动端/鸿蒙的 BD-J 需要额外的 JVM 移植或解释执行方案，投入产出比在当前阶段不明确，不应与桌面首发绑定。

## 后果

- 里程碑计划（见 [milestones.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/tasks/bluray-mode/milestones.md)）以此为唯一范围基线。
- 任何子 Agent 不得擅自扩大首发范围（例如提前投入 Android/iOS BD-J 实现）或擅自碰触加密解密相关代码路径。
