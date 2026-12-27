#!/usr/bin/env pwsh
# install.ps1 — Winwave installer for Windows
#
# 用法（PowerShell）:
#   powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 [options]
#
# 为什么是 PowerShell 而不是 bash：install 是**引导层**——跑它的时候自带的
# MSYS2 bash / Python 都还不存在，所以必须由系统自带的东西启动；而且它做的事
# 全是 Windows 原生语义（UAC 提权、注册表 PATH、ACL、.NET 验签）。
# 安装之后的安装核心（depsmanager.sh / unarchive.sh）才复用自带 bash。
#
# 旗标与上游 lib/install.sh 对齐（接受 --ci / -ci 两种写法）：
#   --ci  --dry-run  --raw  --verbose  --skip-probe
#   --zh  --en  -h/--help  --print-usage
#
# 当前状态：早期骨架。参数解析、平台守卫、prefix、提权、协议、试运行已实现；
# 真正的下载/校验/落盘（需要 windows-amd64 运行时产物与 manifest）是 TODO。

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# 安装根：写死，不读环境变量、不提供 --dir-option（与上游一致）。
$script:Prefix = 'C:\ProgramData\Winwave'

$script:IsRaw = $false
$script:IsVerbose = $false
$script:Language = ''   # '' = 自动；'zh' / 'en'

# 选项（在 $args 上手动解析，好兼容上游的 --xxx 写法）
$Ci = $false
$DryRun = $false
$SkipProbe = $false
$ShowHelp = $false
$PrintUsage = $false
$ParseError = ''

foreach ($argument in $args) {
    $name = ([string]$argument).TrimStart('-').ToLowerInvariant()
    switch ($name) {
        'ci'            { $Ci = $true }
        'dry-run'       { $DryRun = $true }
        'raw'           { $script:IsRaw = $true }
        'verbose'       { $script:IsVerbose = $true }
        'skip-probe'    { $SkipProbe = $true }
        'zh'            { $script:Language = 'zh' }
        'en'            { $script:Language = 'en' }
        'h'             { $ShowHelp = $true }
        'help'          { $ShowHelp = $true }
        'print-usage'   { $PrintUsage = $true }
        default         { if (-not $ParseError) { $ParseError = [string]$argument } }
    }
}

# 语言：显式 --zh/--en 优先；否则跟随系统 UI 语言。
if (-not $script:Language) {
    $culture = [System.Globalization.CultureInfo]::CurrentUICulture.Name
    if ($culture -like 'zh*') { $script:Language = 'zh' } else { $script:Language = 'en' }
}

function Write-Msg {
    # 双语输出：-English / -Chinese 各给一段，按当前语言选一段打印。
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$English,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Chinese
    )
    $text = if ($script:Language -eq 'zh') { $Chinese } else { $English }
    [Console]::Out.WriteLine($text)
}

function Write-ErrMsg {
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$English,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Chinese
    )
    $text = if ($script:Language -eq 'zh') { $Chinese } else { $English }
    [Console]::Error.WriteLine($text)
}

function Test-IsWindows {
    return ($env:OS -eq 'Windows_NT')
}

function Test-IsAdministrator {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = [Security.Principal.WindowsPrincipal]::new($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Write-Usage {
    Write-Msg -English 'Winwave installer' -Chinese 'Winwave 安装程序'
    Write-Msg -English '' -Chinese ''
    Write-Msg -English 'Usage:' -Chinese '用法：'
    Write-Msg -English '  install.ps1 [options]' -Chinese '  install.ps1 [选项]'
    Write-Msg -English '' -Chinese ''
    Write-Msg -English 'Options:' -Chinese '选项：'
    Write-Msg -English '      --ci                No interaction at all: no confirmation, no questions.' `
        -Chinese '      --ci                完全不交互：不确认、不提问。'
    Write-Msg -English '      --dry-run           Print what the installer would do and change nothing.' `
        -Chinese '      --dry-run           只打印安装器会做什么，不做任何改动。'
    Write-Msg -English '      --raw               Plain output for logs and scripts.' `
        -Chinese '      --raw               给日志和脚本用的纯输出。'
    Write-Msg -English '      --verbose           Add per-step detail.' `
        -Chinese '      --verbose           补上每一步的细节。'
    Write-Msg -English '      --skip-probe        Do not create the temporary probe file.' `
        -Chinese '      --skip-probe        不创建临时探针文件。'
    Write-Msg -English '      --zh                Print in Chinese.' `
        -Chinese '      --zh                用中文输出。'
    Write-Msg -English '      --en                Print in English.' `
        -Chinese '      --en                用英文输出。'
    Write-Msg -English '  -h, --help              Show this help and stop.' `
        -Chinese '  -h, --help              显示本帮助后停止。'
    Write-Msg -English '      --print-usage       Show this help, then continue.' `
        -Chinese '      --print-usage       显示本帮助后继续。'
    Write-Msg -English '' -Chinese ''
    Write-Msg -English "Install target: fixed at $($script:Prefix)." `
        -Chinese "安装位置：写死为 $($script:Prefix)。"
}

# -------------------- 报告参数解析错误 --------------------
if ($ParseError) {
    Write-ErrMsg -English "Error: unknown option: $ParseError" `
        -Chinese "错误：未知选项：$ParseError"
    Write-ErrMsg -English 'Run install.ps1 --help for usage.' `
        -Chinese '运行 install.ps1 --help 查看用法。'
    exit 2
}

if ($ShowHelp) {
    Write-Usage
    if (-not $DryRun) {
        exit 0
    }
} elseif ($PrintUsage) {
    Write-Usage
}

# -------------------- 平台守卫：只装 Windows --------------------
if (-not (Test-IsWindows)) {
    Write-ErrMsg -English 'Error: Winwave runs on Windows; this platform was not recognised.' `
        -Chinese '错误：Winwave 只支持 Windows —— 认不出这个平台。'
    exit 2
}

# -------------------- 安装位置不可配置 --------------------
if ($env:WINWAVE_INSTALL_DIR) {
    Write-ErrMsg -English "Error: WINWAVE_INSTALL_DIR is not supported: the install directory is fixed at $($script:Prefix)." `
        -Chinese "错误：不支持 WINWAVE_INSTALL_DIR —— 安装位置写死为 $($script:Prefix)。"
    exit 2
}

function Write-PlanStep {
    param([Parameter(Mandatory = $true)][string]$English,
          [Parameter(Mandatory = $true)][string]$Chinese)
    if ($DryRun) {
        Write-Msg -English "[dry-run] $English" -Chinese "[试运行] $Chinese"
    } elseif ($script:IsVerbose) {
        Write-Msg -English $English -Chinese $Chinese
    }
}

# -------------------- 试运行：完整列出计划 --------------------
if ($DryRun) {
    Write-Msg -English 'Dry run: nothing will be downloaded, no directory created, no file written.' `
        -Chinese '试运行：不下载、不建目录、不写文件。'
    Write-PlanStep -English "Install root: $($script:Prefix)" `
        -Chinese "安装根：$($script:Prefix)"
    Write-PlanStep -English 'Check for administrator privileges (UAC).' `
        -Chinese '检查管理员权限（UAC）。'
    Write-PlanStep -English 'Download and verify the bundled Python interpreter.' `
        -Chinese '下载并校验自带 Python 解释器。'
    Write-PlanStep -English 'Download and verify the bundled runtimes (curl, openssl, bash).' `
        -Chinese '下载并校验自带运行时（curl、openssl、bash）。'
    Write-PlanStep -English 'Create the install tree under the install root.' `
        -Chinese '在安装根下创建安装目录树。'
    Write-PlanStep -English 'Write var\config.sh (installed version / channel).' `
        -Chinese '写入 var\config.sh（已安装版本/渠道）。'
    Write-PlanStep -English 'Create the winwave.cmd launcher and register the install root on PATH.' `
        -Chinese '创建 winwave.cmd 启动器并注册 PATH。'
    exit 0
}

# -------------------- 提权检查 --------------------
if (-not (Test-IsAdministrator)) {
    Write-ErrMsg -English 'Error: the installer must run as administrator (it writes under ProgramData).' `
        -Chinese '错误：安装器必须以管理员身份运行（它会写入 ProgramData）。'
    Write-ErrMsg -English 'Open an elevated PowerShell and run it again:' `
        -Chinese '请打开管理员 PowerShell 后重跑：'
    Write-ErrMsg -English '  powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1' `
        -Chinese '  powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1'
    exit 2
}

# -------------------- 用户协议：动手前问一次 --------------------
if (-not $Ci) {
    Write-Msg -English "Winwave will be installed to: $($script:Prefix)" `
        -Chinese "Winwave 将安装到：$($script:Prefix)"
    Write-Msg -English 'Do you agree to the user agreement and want to continue? [Y/n]' `
        -Chinese '是否同意用户协议并继续？[Y/n]'
    $answer = [Console]::In.ReadLine()
    if ($null -ne $answer) { $answer = $answer.Trim().ToLowerInvariant() }
    if ($answer -eq 'n' -or $answer -eq 'no') {
        Write-Msg -English 'Cancelled; nothing was changed.' `
            -Chinese '已取消，磁盘上什么都没改。'
        exit 0
    }
}

# -------------------- 实际安装（TODO）-----------------------
# 需要先发布 windows-amd64 的运行时产物（portable Python、curl、openssl、bash）
# 并把这些值写进 config/runtime.toml / config/portable_python.toml，然后才能
# 在这里实现下载、sha256 校验、解包与落盘。
Write-ErrMsg -English 'Error: the Windows install steps are not implemented yet (runtime artifacts and manifest entries are still TODO).' `
    -Chinese '错误：Windows 安装步骤尚未实现（运行时产物与 manifest 条目仍是 TODO）。'
Write-ErrMsg -English 'Nothing was changed.' -Chinese '未做任何改动。'
exit 1
