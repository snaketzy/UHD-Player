# ADR-0001：Blu-ray Core 与 Playback Engine 解耦架构

- **状态**：已批准
- **决策人**：Jerry（产品/架构最终拍板）
- **提出人**：主 Agent（Chief Architect）
- **日期**：2026-11-27

## 背景

项目规划实现"蓝光播放机模式"（HDMV + BD-J 导航，标志为一台 UHD 蓝光机），长期目标覆盖 Windows / macOS / Linux / Android / iOS / tvOS / 鸿蒙，且要求菜单交互高度可自定义（换肤、自定义转场、自定义遥控器映射）。

四份参考材料（`实现BDJ高级蓝光导航.pdf`、`播放器支持HDMV导航0/1/2.pdf`）建议自研 `flipray_core`（C++ 直接对接 libbluray + FFmpeg，绕开 libvlc）。但仓库当前技术栈已是 **Flutter + vlc_player(libvlc+libbluray)**，且另有并行任务正在构建 **bluray-enabled VLCKit**。两条路线存在冲突：

- 完全复用/扩展 VLCKit：libbluray 的 IG/PG/BD-J Overlay 在 libvlc 内部由 `modules/access/bluray.c` 直接合成进解码后的视频帧，菜单图层不可单独获取，无法满足"高度可自定义"要求，除非 fork libvlc。
- 完全自研（含音视频解码）：重复造轮子，废弃当前 VLCKit 并行工作成果，工作量数倍于现实需要。

## 决策

采用**双引擎解耦架构**：

1. **FlipRay Blu-ray Core**（自研，轻量）
   - 直接基于 **libbluray**（不经过 libvlc 的蓝光导航路径），自行注册 `overlay_proc` / `argb_overlay_proc` 回调，独立获取 IG/PG/BD-J 菜单图层。
   - 职责：Disc Parser（BDMV/ISO/UDF/MPLS/CLPI）、HDMV VM、BD-J Runtime（JVM 桥接）、Navigation、Overlay 生成。
   - 因不含重型 AV 管线，libbluray 本身可移植到全部 7 个目标平台，HDMV 部分天然具备全平台铺开能力；BD-J 受 JVM 可用性限制（见 ADR-0002）。

2. **FlipRay Playback Engine**（复用）
   - 复用现有 **VLCKit/libvlc**（即当前并行任务构建的 bluray-enabled VLCKit）做实际的解复用、解码、音频渲染、字幕渲染。
   - 只负责"播放指定的 clip/playlist"，**不承担蓝光导航职责**，不依赖其内部的蓝光菜单合成路径。

3. 菜单 Overlay 图层由 Blu-ray Core 独立产出，经由 Navigation API 事件总线传递给 Flutter 侧，在视频画面之上以**独立图层**合成渲染（Flutter Texture / 自定义 Compositor），从而获得完全的自定义能力。

## 理由

- **不浪费现有工作**：VLCKit 并行任务继续只做"播放器"，无需推倒重来，也无需为其扩展蓝光菜单接口。
- **满足长期全平台目标**：libbluray 的 HDMV/Navigation/Overlay 代码量小、无平台强绑定，是全平台铺开的最优载体；BD-J 的平台限制（JVM 依赖）是物理限制，任何架构都无法绕过。
- **满足高度可自定义目标**：菜单图层完全由 Blu-ray Core 掌控，不受 libvlc 内部合成逻辑限制。

## 后果

- Blu-ray Core 与 Playback Engine 之间需要一份稳定的 **Navigation API + Event Bus + Overlay 数据格式**契约（见 [architecture.md](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/docs/bluray-mode/architecture.md)），一旦确定不应频繁变更。
- 子 Agent 不得为了实现效果擅自把蓝光导航逻辑写回 VLCKit/libvlc 侧，也不得让 Flutter UI 直接依赖 libbluray 的原生数据结构。
- 本决策仅覆盖架构切分，具体平台铺开顺序与内容合规边界见 ADR-0002。
