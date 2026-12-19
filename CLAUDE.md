# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目状态

V1.0 MVP 已按 PRD 实现：工程由 XcodeGen 生成（`project.yml` → `VoiceLedger.xcodeproj`），包含首页语音记账、统计、明细列表/详情/编辑/删除、AI 配置与连通测试、数据导出与清空，以及单元测试。所有交付文档与 UI 文案均为中文。

- **不要手改 `VoiceLedger.xcodeproj`**：改 `project.yml` 后执行 `xcodegen generate`。
- 新增/删除源文件后同样需要重新执行 `xcodegen generate`。
- 数据模型类命名为 `LedgerTransaction`，避免与 `SwiftUI.Transaction` 冲突；UI 与 PRD 中仍称「账单」。
- AI 默认接入 DeepSeek（`https://api.deepseek.com` + `deepseek-chat`），见 `AIConfigDefaults`；仍兼容任意 OpenAI Chat Completions 接口。

## 构建与测试

```bash
# 生成工程（修改 project.yml 或增删文件后）
xcodegen generate

# 模拟器构建
xcodebuild -project VoiceLedger.xcodeproj -scheme VoiceLedger \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath .build build

# 运行全部单元测试（需先在 xcrun simctl list devices 找到可用 iPhone 模拟器）
xcodebuild -project VoiceLedger.xcodeproj -scheme VoiceLedger \
  -destination 'platform=iOS Simulator,name=iPhone 16' -derivedDataPath .build test

# 只跑某个测试类
xcodebuild -project VoiceLedger.xcodeproj -scheme VoiceLedger \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:VoiceLedgerTests/AIValidatorTests test
```

- 首次使用 Xcode 命令行前需同意许可：`sudo xcodebuild -license`。
- 真机安装：在 Xcode 中打开工程，为 `VoiceLedger` target 选择个人 Team 后运行；最低 iOS 26、仅 iPhone、竖屏；需 Xcode 26 及以上。
- 语音识别依赖真机/模拟器麦克风权限；AI 解析需先在设置页配置兼容 OpenAI Chat Completions 的地址、Key 与模型。
- 单元测试覆盖 AI JSON 解码、AI 结果校验、统计聚合、金额格式化与明细筛选等纯逻辑，不覆盖录音与网络。

## 文档地图（内容冲突时以此优先级为准）

| 文件 | 作用 |
|---|---|
| `prd.md` | **唯一权威 PRD（V1.0）**：功能范围、业务流程、数据模型、技术架构、验收标准 |
| `stitch_glassmorphic_ios_app_design/voice_ledger_design_system.md` | 视觉设计系统「Prism Glass」：颜色 token、字体、间距、圆角、动效、文案规范 |
| `stitch_glassmorphic_ios_app_design/voice_ledger_{1..4}/code.html` | 四个页面的静态 HTML 设计稿：首页、账单明细、账单详情、设置。仅作视觉参考，不要当作待移植的代码 |
| `stitch_glassmorphic_ios_app_design/prd_fcf15a.md` | 与 `prd.md` 内容相同的副本，修改需求时只改 `prd.md` |

## 目标架构（来自 PRD 第十章）

- Swift + SwiftUI，最低 iOS 26，仅 iPhone；本地优先，无自建后端、无云同步。
- 持久化使用 **SwiftData**；语音用 AVFoundation 录音 + Speech 框架的 **SpeechAnalyzer**（`SpeechTranscriber`，不支持时退回 `DictationTranscriber`，全程设备端识别，中文模型经 `AssetInventory` 按需下载）；AI 请求用 URLSession 直连兼容 OpenAI Chat Completions 格式的接口；API Key 存 iOS Keychain，不落库。
- 分层：MVVM + Service。UI 不直接请求 AI；录音、语音识别、AI 解析、账单写入各自独立封装；所有账单写入统一走 `TransactionService`。
- 计划目录：`App/ Models/ Views/{Home,Transactions,Settings}/ ViewModels/ Services/ Persistence/ Components/ Resources/`（详见 PRD 10.2）。

关键数据模型（PRD 第九章）：
- `Transaction`：id、type(income/expense)、amount(Decimal)、categoryId + categoryName 快照、transactionTime、paymentMethod、merchant、remark、inputType(voice/manual)、originalText、createdAt、updatedAt。
- `Category`：预置收入 6 类、支出 11 类（PRD 7.2 列出完整清单），带 icon/sort/isDefault。
- `AIConfig`：baseURL、modelName、temperature、timeout。
- **不建统计表**：首页与明细页的收支/结余均从 `Transaction` 实时聚合，增删改后自动刷新。

## 核心业务流程（改代码前必须理解）

语音记账主链路：按住录音 → 松开停止 → 语音转文字 → 文本交大模型 → 结构化解析 → 业务校验 → 写本地库 → 刷新统计 → 展示结果（可撤销）。

不可违背的规则：
- AI 只返回纯 JSON，无 Markdown；统一结构为 `{success, needConfirm, message, transactions[]}`，单条交易含 `type/amount/category/transactionTime/paymentMethod/merchant/remark/confidence`，无法识别的字段为 `null`。
- 一句话可产生多笔交易；非记账语句返回 `success:false`。
- 不确定或缺失关键字段时置 `needConfirm`，**不得直接保存**；AI 解析成功不等于记账成功，只有本地事务提交成功后才能提示成功。
- 金额用 Decimal，禁止浮点数；金额必须 > 0；未明确的时间不得编造小时/分钟；时间按设备时区。
- 网络/解析失败时不得产生脏账单；需防重复提交。
- 语音识别、AI 解析、账单写入三者解耦，ASR 服务后续可替换。

## 视觉实现约定

按 `voice_ledger_design_system.md` 实现，不要自行更换风格：
- 布局基准 390pt 宽，页面边距 20，卡片间距 12；玻璃卡片圆角 24–28，按钮/胶囊为全圆角。
- 语义色：结余/主操作 = 钴紫 `#1F31CE`；收入 = 翠绿 `#006C4A`；支出 = 朱红 `#961400`；底色 `#F8F9FC`。深色模式 token 见设计系统。
- 金额统一 `¥` 前缀、两位小数、等宽数字（tabular-nums）。
- 需要同时适配深色模式，动效遵循设计系统中的时长与缓动曲线（按压 scale 0.96、语音球呼吸动画等）。
- 渲染性能约定（iOS 26）：
  - 实时模糊只用于导航层和悬浮控件：底部导航用原生 `TabView`，悬浮按钮、提示条用 `floatingGlass(in:)`（Liquid Glass）。内容卡片一律用 `glassCard()`，只有半透明填充和描边，不做模糊、不加阴影。
  - 不在背景或大面积玻璃上使用 `repeatForever` 等常驻动画；需要呼吸感时用 SF Symbol 的 `.symbolEffect`。
  - 高频状态（如录音音量 `audio.levels`）只在用到它的子视图里读取，避免整页 body 重算。
  - 弹窗内容不要自带 `@Query` 全量查询，所需数据由调用方传入，或用 `fetchCount` 等按需查询。

## 开发范围红线

V1.0 仅两个 Tab（首页、明细）+ 首页角落的设置入口。PRD 第十三章「暂不开发」中的登录、云同步、多账本、预算、账单导入等一律不要实现。
