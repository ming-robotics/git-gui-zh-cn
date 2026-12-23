# Git Gui 简体中文语言包

给 **Git for Windows 自带的 Git Gui** 添加简体中文界面。使用 Git 自带的 Tcl 加载翻译，安装后照常从开始菜单、资源管理器或终端打开 Git Gui。

**[下载最新版](https://github.com/ming-robotics/git-gui-zh-cn/releases/latest/download/git-gui-zh-cn-windows.zip)** · [查看版本记录](https://github.com/ming-robotics/git-gui-zh-cn/releases) · [反馈翻译问题](https://github.com/ming-robotics/git-gui-zh-cn/issues)

## 安装

1. 关闭 Git Gui。下载并完整解压 ZIP，保留 `locale` 和 `tests` 子目录。
2. 双击 **`git-gui-zh.cmd`**，核对窗口上方的 Git 安装路径。输入 **2** 并按回车。
3. 重新打开 Git Gui。启动页应显示「新建仓库」「克隆已有仓库」「打开已有仓库」。

需要已安装 Git Gui 的 Git for Windows，并能在终端运行 `git --exec-path`。无需另装 Python、Node.js 或 Tcl。工具仅在本机读写文件，运行时无需联网。

> 若在开始菜单中是中文、从终端启动却仍是英文，可以选择 **3**。兼容模式也会让 `C`、`C.UTF-8` 和使用通用 `zh` 回退的 Git Gui 显示简体中文。安装目录由多位用户共享时，同一套 Git 的其他用户也会受到影响。

## 翻译示例

| Git Gui 操作 | 简体中文 |
| --- | --- |
| Stage Changed | 批量暂存 |
| Staged Changes (Will Commit) | 已暂存的更改（待提交） |
| Use Remote Version | 使用对方版本（整个文件） |
| Include tags | 同时推送所有本地标签 |
| Initialize Remote Repository and Push | 初始化远程裸仓库并推送所有本地分支 |
| Force overwrite existing branch (may discard changes) | 强制推送（可能覆盖远程分支上他人的提交） |

在 **Git for Windows 2.56.1.windows.2** 上，扫描 41 个 Tcl 源文件，匹配 563 条界面原文和 41 个编码菜单名称。其中 134 条带格式参数，Git Bash、URL、Unicode 保留原名。菜单中直接写在程序里的部分英文、外部 Git 命令的输出以及独立的 Gitk、GitHub Desktop 都不在翻译范围内。

## 检查、更新和卸载

在解压目录打开 PowerShell，可直接执行下列命令。双击脚本时，按菜单中的数字选择。

| 菜单 | 命令 | 操作 |
| --- | --- | --- |
| 1 | `.\git-gui-zh.cmd check` | 只读检查当前安装，列出本机版本新增的未译词条 |
| 2 | `.\git-gui-zh.cmd install` | 安装或修复 `zh_cn.msg` 和 `zh-cn.msg` |
| 3 | `.\git-gui-zh.cmd install-all` | 安装或修复以上两份文件，另加 `zh.msg` 和 `c.msg` |
| 4 | `.\git-gui-zh.cmd uninstall` | 备份并移除本项目管理的语言文件 |
| — | `.\git-gui-zh.cmd test` | 在隔离的临时目录运行回归测试 |

- **升级 Git 后**，先运行检查。如果文件缺失，重新选择原来的安装模式。新版新增的词条在补译前会显示英文。
- **从兼容模式改回标准模式**，先选 4，再选 2。直接选 2 会保留兼容文件。
- **卸载后清理**，确认不需要历史备份后，可删除解压目录和 ZIP。只删除解压目录会保留已经安装的中文界面。
- **出现写入权限错误**，先确认安装路径。如果 Git 位于受保护的系统目录，请在有该目录写权限的终端运行脚本。
- **出现同名文件冲突**，脚本会停止写入。请先自行备份并移走有冲突的文件，保留其他语言包。
- **中断或写入失败**，重新运行检查。工具在替换或移除现有文件前会将它们复制到 `backups/<时间戳>/`，发生可捕获的写入错误时尝试自动回滚。若需手动恢复，关闭 Git Gui，再将相应备份中的文件复制回菜单显示的目录。

脚本通过 `git --exec-path` 定位 Git 的运行环境，自动适配 `ucrt64`、`mingw64` 等目录名。安装位置为 `<前缀>/share/git-gui/lib/msgs/`。工具不会修改 Git 的 Tcl 源码、系统语言、Git 配置或项目文件。若电脑上有多套 Git，请核对当前终端使用的 Git 与快捷方式指向同一套安装。

命令返回值为 `0`（成功）、`1`（执行或校验失败）、`2`（语言文件缺失或内容不一致）、`3`（已安装，但本机 Git Gui 有新词条未翻译）。

## 维护与反馈

译文保存在 [locale/zh_cn.msg](locale/zh_cn.msg)。修改后运行 `.\git-gui-zh.cmd test`。测试会在临时路径内验证语言加载、参数替换、重复安装、冲突保护、回滚和卸载，不会更改本机正在使用的语言文件。详细步骤见[维护说明](CONTRIBUTING.md)。

提交问题时请注明 `git --version`、启动方式、原文和建议译文。截图中请遮盖用户名、仓库地址和文件路径等私人信息。

## 来源与许可

界面原文来自 [Git Gui 源码](https://github.com/git-for-windows/git/tree/v2.56.1.windows.2/git-gui)，版权归 Shawn Pearce 及其他贡献者所有。多语言环境兼容和自动检查的设计参考了 [Kosto179cn/git-gui-zh-cn](https://github.com/Kosto179cn/git-gui-zh-cn) 的思路。此项目由社区独立维护。

本项目采用 [GNU GPL 第 2 版或任何更高版本](LICENSE)（`GPL-2.0-or-later`）。
