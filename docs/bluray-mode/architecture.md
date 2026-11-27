# 蓝光播放机模式技术架构规范

- **对应决策**：[ADR-0001](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0001-bluray-engine-architecture-split.md)、[ADR-0002](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/decisions/0002-bluray-scope-and-rollout-baseline.md)
- **状态**：草案 v1（S0 验证原型通过后按实测结果修订）

## 1. 总体架构

```
┌─────────────────────────────────────────────────────────┐
│                     FlipRay UI (Flutter)                  │
│         菜单换肤 · 自定义转场 · 遥控器映射 · 进度条章节标记   │
└─────────────────────────────────────────────────────────┘
                              ↕  (C ABI + Dart FFI)
┌─────────────────────────────────────────────────────────┐
│                  Unified Navigation API                   │
│     会话管理 · 播放控制 · 事件总线 · Overlay 数据契约        │
└───────────────────────────┬───────────────────────────────┘
              ↕                                 ↕
┌───────────────────────────┐   ┌───────────────────────────┐
│   FlipRay Blu-ray Core      │   │   FlipRay Playback Engine   │
│   （自研，基于 libbluray）    │   │   （复用 VLCKit/libvlc）     │
│ ─────────────────────────   │   │ ─────────────────────────   │
│ Disc Parser (BDMV/ISO/UDF)  │   │ Demux / Decode              │
│ HDMV VM                     │   │ Audio Render                │
│ BD-J Runtime (JVM 桥接)      │   │ Subtitle Render              │
│ Navigation / Playlist       │   │ 硬件解码适配 (DXVA/VT/MediaCodec)│
│ Overlay Generator (IG/PG/BD-J)│   │                            │
└───────────────────────────┘   └───────────────────────────┘
              ↕
      libbluray (直接调用，不经过 libvlc 的蓝光导航路径)
```

**核心原则**（不可违反）：
1. Blu-ray Core 不直接控制视频解码器；播放请求经 Navigation API 转交 Playback Engine。
2. Playback Engine 不感知蓝光导航语义，只负责"播放给定的 clip/playlist"。
3. UI 不直接依赖 libbluray 或 libvlc 的原生数据结构，只通过 Navigation API 交互。
4. Overlay（菜单图层）由 Blu-ray Core 独立产出，与视频帧分离传递，在 UI 侧单独合成。

## 2. Navigation API（C ABI 草案，供子 Agent 实现时细化）

```c
typedef struct FRBluRaySession FRBluRaySession;

FRBluRaySession* fr_bluray_create(void);
int  fr_bluray_open(FRBluRaySession*, const char* path);      // BDMV 目录或 ISO
int  fr_bluray_start(FRBluRaySession*);                        // 启动 First Play
int  fr_bluray_input(FRBluRaySession*, int key_code);           // 方向键/确认/返回/彩色键
int  fr_bluray_play(FRBluRaySession*);
int  fr_bluray_pause(FRBluRaySession*);
int  fr_bluray_seek_chapter(FRBluRaySession*, int chapter);
int  fr_bluray_select_audio(FRBluRaySession*, int stream_id);
int  fr_bluray_select_subtitle(FRBluRaySession*, int stream_id);
void fr_bluray_close(FRBluRaySession*);
```

Dart 侧通过 FFI 调用，不直接暴露 libbluray/libvlc 的结构体。

## 3. 事件总线（Blu-ray Core → Navigation API → Flutter）

```
MENU_OPENED / MENU_CLOSED
BUTTON_SELECTED / BUTTON_ACTIVATED
TITLE_CHANGED / PLAYLIST_CHANGED / CHAPTER_CHANGED
AUDIO_CHANGED / SUBTITLE_CHANGED
OVERLAY_UPDATED            // 携带 ARGB 图层数据 + 坐标/尺寸/图层优先级
PLAYBACK_STARTED / PLAYBACK_ENDED
NAVIGATION_ERROR
NAVIGATION_STATE_SNAPSHOT  // 用于后台恢复/窗口切换/休眠恢复
```

## 4. Overlay 数据格式（菜单图层契约）

Blu-ray Core 通过 libbluray 的 `overlay_proc` / `argb_overlay_proc` 回调获取 IG/PG/BD-J 图层后，统一转换为：

- 图层 ID、所属平面（IG / PG / BD-J）
- ARGB 像素缓冲 + 坐标（x, y, w, h）
- 时间戳 / 有效期（用于动画与时间轴同步）
- 交互语义：按钮 ID、焦点状态（normal/selected/activated）

该格式是 `wt-overlay` 与 `wt-playback`（视频帧）、Flutter UI（合成渲染）三方共享的唯一契约，变更需主 Agent 批准。

## 5. BD-J Runtime 要点（子 Agent 实现约束）

- JVM 版本**锁定**为 JRE 11 或 17，不随系统最新 Java 漂移。
- 字体问题参照已验证方案：手动注入 Lucida 字体到 JDK `lib/fonts`。
- 架构一致性：macOS 下必须 aarch64 JDK 配 aarch64 进程（已在 `hdmv.navigator` worktree 验证）。
- 安全：不得仅依赖旧版 `SecurityManager`，需设计进程隔离、文件访问限制、网络限制、资源配额（光盘 Java 程序视为不可信输入）。

## 6. 测试体系（跨 Worktree 共用，`wt-qa` 主责）

- **标准测试集**：Xlet 启动/退出、菜单绘制、按键交互、播放列表切换、音轨字幕切换、持久化存储。
- **合规测试集**：仅使用自有/未加密/已解密备份素材，覆盖静态菜单、动态菜单、复杂动画、多语言菜单、影片播放期间弹出菜单。
- **稳定性测试集**：异常退出、内存不足、长时间运行、连续切换。
- 建立 **BD-J/HDMV Compatibility Matrix**：按 Disc ID 记录 Profile、Xlet 数量、菜单启动结果、图形渲染结果、按键交互结果、已知缺陷，供每次 Runtime 升级自动回归。
