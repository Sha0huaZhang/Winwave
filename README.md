# 🌊 Winwave

**Windows 版 [Summerwave](https://github.com/SummerwaveOrg/Summerwave) 包管理器（分叉）**

Winwave 是 Summerwave 的独立分叉，目标是在 Windows 上提供同一套包管理体验：
按版本隔离安装、依赖引用计数、校验后解包、自带解释器。

> 当前状态：**早期脚手架**。仓库尚未搬入实现代码，仅含许可证与项目约定。

## 与上游的关系

- 上游：`SummerwaveOrg/Summerwave`（Apache-2.0）
- 本仓库：`Sha0huaZhang/Winwave`，**分叉**而非向主项目合并平台判断
- 许可证：Apache License 2.0（见 [LICENSE](./LICENSE)），保留上游版权声明

## 计划

- 平台判断集中在单一模块（对应上游 `config/platforminfo.py`），其余走能力探测
- 冷启动安装脚本采用 PowerShell：`lib/install.ps1` + 薄 `.bat` 入口
- 安装根（prefix）计划为机器级共享目录 `C:\ProgramData\Summerwave`
- 安装/解包/依赖核心逻辑尽量迁入跨平台 Python
- 面向原生 Windows 运行的验证走 CI 的 `windows-latest`

## 许可证

[Apache License 2.0](./LICENSE)
