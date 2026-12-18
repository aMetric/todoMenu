<div align="center">

# TodoMenu

**极简的 macOS 菜单栏待办清单** · A minimal menu bar todo list for macOS

[![CI](https://github.com/aMetric/todoMenu/actions/workflows/ci.yml/badge.svg)](https://github.com/aMetric/todoMenu/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue.svg?logo=apple)](https://github.com/aMetric/todoMenu)
[![Swift 6.0](https://img.shields.io/badge/Swift-6.0-F05138.svg?logo=swift)](https://www.swift.org)
[![Apple Silicon & Intel](https://img.shields.io/badge/Universal%20Binary-black.svg?logo=apple)](https://github.com/aMetric/todoMenu)
[![Stars](https://img.shields.io/github/stars/aMetric/todoMenu?style=social)](https://github.com/aMetric/todoMenu)

</div>

常驻菜单栏的勾选图标，点击弹出极简待办面板。**数据只存在本机，无账号、无网络。** 原生 SwiftUI 实现。

A checkmark icon lives in your menu bar; click it to open a tiny todo panel. **Local-only. No account. No network.** Native SwiftUI.

## 预览 Preview

<p>
  <img src="docs/shots/panel.png" width="360" alt="TodoMenu 轻量清单浅色模式">
  <img src="docs/shots/panel-dark.png" width="360" alt="TodoMenu 轻量清单深色模式">
</p>

「今天」优先显示置顶事项，图钉紧跟标题。跟进和截止时间合并排序，逾期时间标红。「全部」列出所有未完成事项，包括未排期的待办，日期同时标注星期（如 `12-24 周四 09:00`）。「已完成」按完成日期归档。按 **⌘F** 跨三个视图搜索名称、明细或对接人。

## 快速添加

<p><img src="docs/shots/form.png" width="364" alt="快速添加时预览识别的时间和对接人"></p>

在面板内按 **⌘N**，或从任意应用按 **⌘⇧T**，在列表上方直接录入。直接输入一句话，检查预览后按 **Return** 保存，按 **Esc** 取消。取消勾选「自动识别」可按原文保存。「更多选项」可以手动修改已识别的标题、时间、对接人并填写多行明细。

| 输入示例 | 识别结果 |
| --- | --- |
| 明天下午3点 找@张三 确认接口文档 | 明天 15:00 截止，对接人为张三 |
| 下周一提交报销单 | 下周一 18:00 截止 |
| 周五下班前找@小王确认设计稿 | 周五 18:00 截止，对接人为小王 |
| 30分钟后提醒我看邮件 | 30 分钟后到期并提醒 |

识别在本机完成。时间写在开头，只写日期时默认 18:00。只写时刻且当天已过，默认安排到明天。用空格与正文分隔 @对接人 可减少误识别。「截止时间」菜单提供常用预设和自定义日期。

## 跟进与提醒

<p><img src="docs/shots/edit.png" width="364" alt="编辑截止时间、对接人与明细"></p>

- 点击标题直接编辑。悬停时，时间右侧会出现「…」。点它或右键打开操作菜单，可以置顶、安排提醒或删除。
- 选择「等待回复」，安排 2 小时后、明天 9:00 或自定义时间跟进。收到回复后可选「继续处理」。跟进和截止时间独立，按先到的时间决定紧急度。
- 「稍后提醒」额外安排一次提醒，新选择替换旧选择，不改变截止时间。系统通知支持完成或 10 分钟后再提醒，跟进通知还可直接选择继续处理。
- 请在 macOS 系统设置中允许 TodoMenu 发送通知。完成或删除事项会取消待发提醒。完成时自动取消置顶。

## 完成记录

<p><img src="docs/shots/history.png" width="364" alt="按日期查看已完成事项并复制本周工作记录"></p>

「已完成」底部可以复制本周一以来完成的事项，按日期输出 Markdown。旧版事项缺少完成时间，归入「更早完成」，不计入本周。

<p><img src="docs/shots/undo.png" width="364" alt="撤销单条操作"></p>

删除或切换完成状态后的 4 秒内，点击「撤销」或按 **⌘Z** 恢复刚才操作的那条事项。

## 菜单栏和设置

- 右下角齿轮菜单可以切换紧凑行距和图钉显示，也可以设置登录启动、全局快捷键、菜单栏显示或退出。
- 默认仅在有逾期或待跟进事项时显示数量。也可选择仅图标、今日数量、下一项标题或倒计时。标题模式会在菜单栏显示任务内容，屏幕共享时注意隐私。
- 全局快捷键可选 **⌘⇧T**、**⌥⌘T**、**⌃⌥空格** 或关闭。

## 安装 Installation

### 下载安装包（推荐，无需编译）

前往 [Releases](../../releases) 下载最新版：

- **`.dmg`**（推荐）：双击打开，把 TodoMenu 拖入 Applications 即可
- `.zip`：解压后把 TodoMenu.app 拖入 `/Applications`

两者都是开箱即用的 Universal 二进制（Apple Silicon + Intel），macOS 14+。

> 当前版本使用 ad-hoc 签名（无需 Apple 开发者账号）。首次打开若被拦截，**右键 → 打开**即可。

### 从源码构建

```bash
git clone git@github.com:aMetric/todoMenu.git
cd todoMenu
./scripts/bundle.sh          # 产出 Universal .app（arm64 + x86_64）
open build/TodoMenu.app
```

### Homebrew

`brew install --cask todo-menu` 计划在首个正式 Release 后提交至 homebrew-cask。欢迎通过 [Issue](../../issues) 催更或共建。

## 数据与隐私 Data & Privacy

- 事项保存在本机 `~/Library/Application Support/TodoMenu/todos.json`。首次写入新版格式前，旧版清单会保留一份同目录的 `todos.json.v1.bak`。升级前请退出旧版，避免两个实例同时写入。
- 菜单栏偏好、快捷键和提醒去重标记保存在本机 UserDefaults。
- 无任何网络请求、无埋点、无第三方 SDK
- 删除应用时同步删除该目录即可彻底清除数据

## 兼容性 Compatibility

| 环境 | 状态 |
| --- | --- |
| macOS 15 (Sequoia) | ✅ CI 持续验证 |
| **macOS 14 (Sonoma)** | ✅ **最低支持版本**（编译目标 14.0；GitHub 已下架 macos-14 runner，CI 在 macos-15 构建验证） |
| macOS 13 及更早 | ❌ 不支持 |
| Apple Silicon (M1+) | ✅ Universal 二进制 |
| Intel | ✅ Universal 二进制 |

部署目标固定为 macOS 14.0，所有 API 均受编译器可用性检查约束，保证不依赖更高版本系统能力。

## 开发 Development

环境要求：macOS 14+，Swift 6.0+（仅需 Xcode Command Line Tools，无需完整 Xcode）。

```bash
swift test --disable-xctest  # 本地规则、数据迁移和提醒测试
./scripts/bundle.sh          # 打包 Universal .app

# 自动化冒烟测试：模拟表单开合、增删改操作，验证无崩溃且弹层尺寸同步
./build/TodoMenu.app/Contents/MacOS/TodoMenu --selftest

# 生成文档截图（示例数据，不读真实数据）
./build/TodoMenu.app/Contents/MacOS/TodoMenu --shot panel=docs/shots/panel.png
./build/TodoMenu.app/Contents/MacOS/TodoMenu --shot panel=docs/shots/panel-dark.png --dark
./build/TodoMenu.app/Contents/MacOS/TodoMenu --shot all=docs/shots/all.png
./build/TodoMenu.app/Contents/MacOS/TodoMenu --shot form=docs/shots/form.png
# 场景：panel（含合成菜单栏）/ all / form / edit / undo / empty / history
```

架构说明见 [PLAN.md](PLAN.md)（方案、数据模型、兼容性策略、实现备注）。

## 项目结构 Structure

```text
Package.swift                 # SPM 工程定义（macOS 14+，零依赖）
Sources/TodoMenu/             # SwiftUI 源码（AppKit 外壳 + SwiftUI 视图）
Tests/TodoMenuTests/          # Swift Testing 用例
scripts/bundle.sh             # 一键打包 Universal .app
.github/workflows/ci.yml      # CI：macOS 15 构建 + 自测 + 产物
docs/                         # 截图等资源
PLAN.md                       # 方案与需求文档
CHANGELOG.md                  # 变更日志
```

## Roadmap

后续候选包括提前提醒、重复任务、数据导入导出与备份恢复。欢迎在 [Issues](../../issues) 反馈使用场景。

## 贡献 Contributing

欢迎任何形式的贡献：Bug 报告、功能建议、文档、代码。请先阅读 [CONTRIBUTING.md](CONTRIBUTING.md)。

- 行为准则：[CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)
- 安全漏洞报告：[SECURITY.md](SECURITY.md)
- 变更日志：[CHANGELOG.md](CHANGELOG.md)

## 开源协议 License

[MIT](LICENSE) © 2025 TodoMenu contributors
