# BD-J 能力差距分析与可达性评估

- **chinese_title**：PowerDVD 对照下的 BD-J 支持能力差距分析与可达性评估
- **english_title**：BD-J Capability Gap Analysis & Feasibility Assessment (vs PowerDVD)
- **文档类型**：技术可行性评估 / 立项依据
- **状态**：草稿，待评审
- **适用范围**：UHD-Player 桌面端（macOS arm64 优先）

---

## 0. 范围基线（已对齐）

| 维度 | 结论 |
|---|---|
| 内容来源 | **A+B**：自有/未加密内容 + 用户自备已解密备份；**排除商用加密原盘** |
| 播放载体 | **仅文件 / ISO（BDMV 文件夹）**，不做物理光驱 |
| BD-J 目标 | **L1 + L2**：菜单可导航 + 完整 Xlet 交互（弹窗 / 花絮）；**不做 BD-Live** |
| 合规红线 | **不实现任何 AACS / BD+ / AACS2 解密** |

> L1 = 菜单可显示且可导航（章节 / 音轨 / 字幕 / 分段）。
> L2 = 完整 Xlet 交互（弹窗菜单、Bonus View、花絮应用）。
> L3 = BD-Live 联网（本次不做）。

---

## 1. 背景与目的

项目当前基于 **Flutter + VLC（vlc_player → libvlc + libbluray）**，用"标题列表"替代原盘菜单——见 [disc_title.dart](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/lib/models/disc_title.dart#L1-L5) 的说明：播放引擎未暴露菜单交互接口，只能直读底层流。

本文回答一个问题：**我们能否接近 PowerDVD 的 BD-J 支持能力？** 并给出可达边界、结构性卡点与立项建议。

---

## 2. 现状（代码事实）

| 能力 | 当前实现 | 位置 |
|---|---|---|
| ISO 挂载 | `hdiutil attach/detach` | [iso_mount_service.dart](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/lib/services/iso_mount_service.dart) |
| 结构识别 | BDMV / VIDEO_TS 探测 | [disc_scanner.dart](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/lib/services/disc_scanner.dart) |
| 标题枚举 | 扫描 `.m2ts` / `VTS_xx_n.VOB`，按体积排序 | 同上 |
| 菜单交互 | **无**，用标题列表替代 | [title_select_screen.dart](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/lib/screens/title_select_screen.dart) |
| 解密 | **明确不做**（注释已声明） | [iso_mount_service.dart](file:///Users/jerry/Working/芮智联睿/Repositories/UHD-Player/lib/services/iso_mount_service.dart#L3-L6) |

**核心缺口**：libvlc 经 libbluray **具备**播放 BD-J 的能力，但 `vlc_player` 插件**未暴露菜单渲染与输入注入接口**，导致当前只能绕过菜单。

---

## 3. 参照物拆解：PowerDVD 的能力构成

PowerDVD 的"完整 BD-J 支持"由四层叠加，**只有前两层属于技术**：

1. **完整规范实现 + 参考行为**：BDA 授权，按 BD-ROM 规范实现全量 BD-J API，并与规范参考实现逐条对齐（时序、事件派发）。
2. **自带固定版本 JVM**：不依赖系统 JRE，锁死 JVM 行为，规避版本漂移。
3. **授权解密链**：AACS / BD+（UHD 再加 AACS 2.x）+ HDCP 输出保护 +（UHD）SGX 环境校验。**超出本项目范围。**
4. **长期商用碟兼容调优**：对抗厂商塞入的"Java 保护"（反模拟代码）。

---

## 4. 技术底座：libbluray 的 BD-J 实现

- **架构**：libbluray 负责导航（BDMV），启动**外部 JVM**，加载 `libbluray.jar`；jar 内实现 BD-J API（`org.bluray.*` / `org.havi.*` / `javax.tv.*` / `org.dvb.*` / 受限 `java.awt`），回调至 C 层。
- **图形**：BD-J 图形经 libbluray 合成进视频平面（overlay / OSD）。
- **版本敏感**：已知部分菜单在 **Java 18+ 上失效**，需锁 **JRE 11 / 17**；libbluray 对 profile 6 的 BD-J 菜单标注为 **experimental**。
- **平台敏感**：aarch64 是重灾区（arm64 进程 + JDK 架构必须一致；字体需手动注入）。

> 结论：地基无需自研，**我们是站在 libbluray 肩膀上做增强**。

---

## 5. 逐项能力差距矩阵

图例：✅ 满足 / ⚠️ 部分或需验证 / ❌ 缺失或不可达

| 能力项 | PowerDVD | libbluray 基线 | 我们现状 | 差距 | 可达性 |
|---|---|---|---|---|---|
| Xlet 生命周期管理 | ✅ | ✅ | ❌（未接入） | 需打通集成 | 高 |
| BD-J API 覆盖（`org.bluray.*` 等） | ✅ 全量 | ⚠️ 大部分 | ❌ | 取决于 libbluray 版本 | 中高 |
| 图形 / AWT 子集渲染 | ✅ | ⚠️ | ❌ | 需验证保真度 | 中 |
| 字体（Lucida 等） | ✅ 内置 | 依赖 JDK | ✅ 已知解法 | 已解决 | 高 |
| 输入事件 / 焦点导航 | ✅ | ⚠️ | ❌ | **需插件暴露或改集成** | 中（关键） |
| 弹窗菜单 / PiP（profile 1.1） | ✅ | ⚠️ | ❌ | 需验证 | 中 |
| 媒体控制（Player/Presentation） | ✅ | ✅ | ⚠️ | 经 libvlc | 中高 |
| 持久化存储（binding） | ✅ | ⚠️ | ❌ | 需验证 | 中 |
| BD-Live / 网络（profile 2.0） | ✅ | ⚠️ | — | **本次不做** | 不适用 |
| 时序 / 性能对等 | ✅ | ⚠️ | ❌ | 工程调优 | 中 |
| Java 保护对抗（商用碟） | ✅ | ❌ | ❌ | **长尾/不可控** | 低 |
| AACS / BD+ / AACS2 解密 | ✅ 授权 | ❌ | ❌ | **合规红线** | 不可达 |

---

## 6. 结构性卡点

按优先级排序：

1. **集成层（最关键）**：`vlc_player` 插件不暴露 BD-J 菜单渲染与输入注入。需要评估路线——
   - 自建 libvlc / libbluray 原生绑定，直接接管菜单渲染与输入；
   - 或改造插件 / 自写 macOS 侧桥接。
   > **注**：mpv 后端对 BD-J 菜单支持有限（社区反馈"BD-J menus not supported"），因此**保留 VLC/libvlc 作为底座更优**，工作重点在"暴露 + 启用"而非"换后端"。
2. **JVM 版本锁定**：必须锁 JRE 11 / 17，禁止跟随系统最新 Java。
3. **aarch64 特性**：macOS arm64 已验证（JDK11 aarch64 + Lucida 注入）；未来 TV（arm64）需重复验证。
4. **渲染 / 时序对等**：菜单缩放、叠加合成、事件延迟需与规范对齐。
5. **Java 保护长尾**：无法穷尽，只能靠测试碟样本库差分定位。
6. **合规红线**：解密不可做（法律风险高于技术收益）。

---

## 7. 结论与目标定位

| 目标 | 可达性 |
|---|---|
| 自有/未加密/已备份内容的 BD-J 菜单（L1+L2） | **可达 ~80%+**，且可持续逼近 |
| 开箱即播商用加密原盘 | **不可达**（法律 + 反模拟双重墙） |

**建议**：将目标定义为——
> "对**合法来源内容**，做到接近 PowerDVD 的 **BD-J 菜单交互保真度**（L1+L2）。"

我们**能追平 PowerDVD 的 BD-J 引擎能力，但追不平其解密授权与认证身份**。这一定位既合规又实事求是。

---

## 8. 待核实项（影响结论置信度）

- [ ] `vlc_player` 插件是否暴露任何 BD-J 菜单 / 输入注入接口（决定集成路线）。
- [ ] 当前 libvlc 编译是否启用 BD-J / JVM 支持（`--enable-bluray-j` 等）。
- [ ] libbluray 版本对 `org.bluray.*` 各包的覆盖度实测。
- [ ] macOS arm64 下弹窗菜单（profile 1.1）实测。

---

## 9. 下一步（待评审决策）

- **决策点 1**：播放后端集成路线——自建原生绑定 vs 改造插件。
- **建议动作**：先做一次**技术 Spike**，验证"能否从 libvlc 拿到 BD-J 菜单渲染画面并对其注入键盘/方向键输入"。
- 若 Spike 通过：进入 L1 实现；若不通：重新评估后端方案。

---

> 本文档仅作分析与立项依据，不含任何代码修改。
