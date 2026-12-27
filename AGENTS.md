# AGENTS.md

给在此仓库工作的编码代理（Codex、Claude Code、Copilot 等）的项目约定。

Winwave 是 [Summerwave](https://github.com/SummerwaveOrg/Summerwave) 的 **Windows 分叉**。
上游是 Apache-2.0，本仓库保留其许可证与版权声明。

## 原则

- 这是**分叉**，不是把 Windows 支持塞回主项目：不要向上游提「加个 if windows」的补丁。
- 平台判断**只允许集中在一处**（对应上游 `config/platforminfo.py`）；别处一律用能力探测
  （`shutil.which`）或文件格式判断，不要散落 `if sys.platform`。
- 冷启动安装脚本用 PowerShell（`lib/install.ps1`），`.bat` 只做薄入口；
  安装/解包/依赖核心尽量落在跨平台 Python，不再新写原生 shell 逻辑。
- 安装根（prefix）写死、每平台一处，没有 `--dir-option`。
- 保留上游版权声明；改动上游约定时先改文档再改代码。

## PowerShell

- 参数一律写**全称**，不要用短选项/前缀匹配：写 `-Resource`，不要写 `-Res`；
  写 `-Force`，不要写 `-Fo`。短名依赖 PowerShell 的参数前缀消歧规则，既难读，
  也会在参数集变化时变成歧义或误绑定。

## 状态

仓库处于早期脚手架阶段，Python 源码树已导入（见 [README.md](./README.md)）。
