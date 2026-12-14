# TerminalKeys · 终端快捷键

一个常驻 macOS 菜单栏的半透明浮窗。点一下看光标怎么走，按一遍练习快捷键。内置 24 个示例，覆盖 Bash、Zsh、Vim 和 less。

<p align="center">
  <img src="TerminalKeys-Preview.png" width="370" alt="展开的终端快捷键浮窗展示 Bash 向左查找空格，底部小窗提示按 Ctrl 和 E 到行尾">
</p>

## 先试试「上一空格前」

在「光标」页选 Bash，点「向左到词首」，再点「上一空格前」。同一条命令，光标会落在不同位置。下表中的竖线表示光标。

| 从 `tail -f /var/log/app.log` 行尾开始 | 按键 | 结果 |
| --- | --- | --- |
| 向左到词首 | `Esc` → `b` | `tail -f /var/log/app.\|log` |
| 向左找到空格 | `Esc` → `Ctrl + ]` → `空格` | `tail -f\| /var/log/app.log` |
| 回到行首 | `Ctrl + A` | `\|tail -f /var/log/app.log` |

点「按键练习」后，按对会播放示例并自动换题，按错可以重试。`Tab` 跳到下一题。练习时浮窗接收按键，不向终端发送命令。

## 安装

支持 macOS 13 及以上版本，兼容 Apple 芯片和 Intel 处理器。界面为简体中文。

[下载 TerminalKeys v1.0.0（macOS 通用版）](https://github.com/erueruru/TerminalKeys/releases/download/v1.0.0/TerminalKeys-macOS.zip) · [版本说明](https://github.com/erueruru/TerminalKeys/releases/tag/v1.0.0) · [SHA256SUMS.txt](SHA256SUMS.txt)

解压 `TerminalKeys-macOS.zip`，将 `TerminalKeys.app` 拖入「应用程序」。压缩包内附使用说明和源码。应用采用本地临时签名，未经 Apple 公证。也可以在本机从源码构建。

如需校验，将 [SHA256SUMS.txt](https://raw.githubusercontent.com/erueruru/TerminalKeys/main/SHA256SUMS.txt) 和压缩包保存在同一目录，然后在该目录运行 `shasum -a 256 -c SHA256SUMS.txt`。

### 从源码构建

需要 Xcode Command Line Tools。项目使用 Objective-C 和 AppKit，无第三方依赖。

```sh
git clone https://github.com/erueruru/TerminalKeys.git
cd TerminalKeys
sh build.sh
open Output/TerminalKeys.app
```

## 日常使用

- 用 `Control + Option + J` 显示或隐藏浮窗，也可以点击菜单栏图标。右键图标打开设置和退出菜单。
- 拖动标题调整位置，点向上箭头收成一条。可以选择每 30 秒换一条提示，或仅在终端位于前台时显示。
- 点击标题栏的 Bash 或 Zsh 切换键位。SSH 会话按远端 Shell 选择。示例采用默认 Emacs 键位和美式键盘布局，Vim 示例采用普通模式。
- 更多操作见[使用说明](使用说明.txt)。要调整示例，编辑 [Lessons.h](Lessons.h) 后重新构建。

## 终端跟随与隐私

**跟随默认关闭。** 查看演示、轮换提示和练习都不需要输入监控权限。手动开启后，macOS 会请求「输入监控」权限。

当支持的终端应用位于前台、浮窗可见且没有进入练习模式时，应用才会在本机匹配按键。快速连续按同一方向键或退格键 5 次，会出现相应的跳词、行尾或剪切建议。应用不保存键入内容，不读取终端画面和剪贴板，也不联网。实现见 [Keys.h](Keys.h)。

跟随功能只识别按键，无法判断当前是否处于远端 Shell、编辑器或其他输入框中。内置示例展示预期效果，无法确认远端执行结果。终端的安全键盘输入可能阻止跟随。

## License

[MIT](LICENSE)
