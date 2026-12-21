# Builds the release binaries and packages them for distribution on Windows (macOS and Linux:
# Scripts/package-release.sh). Untested since the editor became its own package.
#
#   Scripts\package-release.ps1 [-OutDir Build\release] [-Msi] [-ScratchPath <folder>]
#
# -ScratchPath builds in that folder instead of .build (swift build --scratch-path): the release
# workflow keeps it between runs, so a build only recompiles what changed.
#
# Needs VULKAN_SDK, GLFW_DIR and ZLIB_DIR set as for any Windows build (see README), and the engine
# checked out beside this package (..\engine) or at $env:ACRO_ENGINE: on Windows the engine's
# per-module DLL packages are path dependencies, so it can't come from its URL. Writes
# <OutDir>\Acro-<version>-windows-x64.zip containing Editor.exe, Engine.dll and the engine module
# DLLs, their import libraries Engine.lib, EngineCore.lib ... (game modules link against them), the
# engine's and the editor's resource folders, EngineModules (the engine's compiled modules, which
# game code can be compiled against without an engine checkout: Editor --export-engine-modules,
# with EngineSource, their source, beside it; Windows doesn't rebuild them for another toolchain),
# and the Swift runtime DLLs and
# zlib DLL (zlib1.dll, z.dll or libz.dll) it needs next to it. vulkan-1.dll comes with the GPU driver; GLFW is linked statically.
# -Msi also writes <OutDir>\Acro-<version>-windows-x64.msi, an installer of the same files with
# Start Menu and desktop shortcuts (Windows\Installer\Acro.wxs; needs the WiX v5 `wix` tool:
# `dotnet tool install --global wix --version 5.0.2`).
param([string]$OutDir = "Build\release", [switch]$Msi, [string]$ScratchPath)
$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
Set-Location $Root
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$OutDir = (Resolve-Path $OutDir).Path

$Engine = if ($env:ACRO_ENGINE) { $env:ACRO_ENGINE } else { Join-Path (Split-Path -Parent $Root) 'engine' }
if (-not (Test-Path (Join-Path $Engine 'Package.swift'))) { throw "No engine package at $Engine (check it out beside the editor or set ACRO_ENGINE)" }
$VersionFile = Get-Content (Join-Path $Engine 'Sources\EngineCore\Core\EngineVersion.swift') -Raw
if ($VersionFile -notmatch 'static let current = "(\d+\.\d+\.\d+)"') { throw "No engine version in EngineVersion.swift" }
$Version = $Matches[1]
$Name = "Acro-$Version-windows-x64"
$Stage = Join-Path $OutDir $Name
$Products = @('Editor')

$Scratch = if ($ScratchPath) { @('--scratch-path', $ScratchPath) } else { @() }
foreach ($product in $Products) {
    swift build -c release @Scratch --product $product
    if ($LASTEXITCODE -ne 0) { throw "swift build failed for $product" }
}
$Bin = (swift build -c release @Scratch --show-bin-path).Trim()

if (Test-Path $Stage) { Remove-Item -Recurse -Force $Stage }
New-Item -ItemType Directory -Path $Stage | Out-Null
foreach ($product in $Products) {
    Copy-Item (Join-Path $Bin "$product.exe") $Stage
}
# The engine's DLLs, which the editor loads, and their import libraries, which game modules link
# against (the engine's Package.swift, "Engine DLLs on Windows"): Engine.dll (the editor links the
# engine's .dynamic Engine product; Editor.exe sets ACRO_HOST_IMPORT_LIBRARY to the Engine.lib
# beside it) and one per module.
$EngineModules = @('Engine', 'EngineCore', 'EngineScene', 'EngineGameplay', 'EngineGraphics', 'EngineBackends', 'EngineText', 'EnginePhysics',
                   'EngineAudio', 'EngineAssets', 'EngineMeshBuild', 'EngineNet', 'EngineUI', 'EngineRendering', 'EngineViewport',
                   'EngineKit', 'EngineGameUI', 'EngineSteam')
foreach ($module in $EngineModules) {
    foreach ($ext in 'dll', 'lib') {
        $file = Join-Path $Bin "$module.$ext"
        if (-not (Test-Path $file)) { throw "$module.$ext is missing from $Bin" }
        Copy-Item $file $Stage
    }
}
# Resource bundles, named <Package>_<Target>.bundle (or .resources): AcroEditor_ for this
# package's targets (instruments), Acro_ for the engine package's, EngineCore_EngineCore for the
# engine's shaders and fonts (EngineCore is a package of its own on Windows). Bundle.module looks
# for them next to the exe and traps if EngineCore's is missing, so the editor would exit at once.
Get-ChildItem $Bin -Directory | Where-Object { $_.Name -match '^(AcroEditor|Acro|Engine\w*)_(\w+)\.(bundle|resources)$' -and $Matches[2] -ne 'Demo' } |
    ForEach-Object { Copy-Item $_.FullName $Stage -Recurse }
if (-not (Get-ChildItem $Stage -Directory | Where-Object Name -match '^EngineCore_EngineCore\.(bundle|resources)$')) {
    throw "The engine's resource bundle (EngineCore_EngineCore.bundle) is missing from $Bin"
}
# The engine's compiled modules (Engine.swiftmodule, what it imports, the C modules' maps and
# headers; GameModuleHost.swift in the engine), and EngineSource beside them. Not fatal: on Windows
# game modules are still built with swift build (the direct swiftc path is macOS and Linux only, and
# so is rebuilding the modules for another toolchain), so the release works without.
& (Join-Path $Bin 'Editor.exe') --export-engine-modules (Join-Path $Stage 'EngineModules') --from $Bin
if ($LASTEXITCODE -ne 0) { Write-Warning "Couldn't copy the engine's compiled modules into the release (Editor.exe --export-engine-modules)" }
Copy-Item README.md, LICENSE, CHANGELOG.md $Stage
# Which archive this is, so the editor can update itself from the next release (docs/Updating.md).
# The zip says "zip" (the update swaps the folder); the MSI's copy is rewritten to "msi" below
# (the update runs the next MSI).
function Write-InstallMarker([string]$Format) {
    Set-Content -LiteralPath (Join-Path $Stage 'acro-install.json') -Encoding ascii `
        -Value "{`"package`": `"windows-x64`", `"format`": `"$Format`", `"version`": `"$Version`"}"
}
Write-InstallMarker 'zip'

# The Swift runtime: every DLL in the folder that holds swiftCore.dll (on PATH after installing Swift).
$swiftCore = Get-Command swiftCore.dll -ErrorAction SilentlyContinue
if (-not $swiftCore) { throw "swiftCore.dll is not on PATH; can't bundle the Swift runtime" }
Get-ChildItem (Split-Path $swiftCore.Source) -Filter *.dll | ForEach-Object { Copy-Item $_.FullName $Stage }

if ($env:ZLIB_DIR) {
    # vcpkg's zlib DLL is zlib1.dll or z.dll (1.3.x) or libz.dll (1.4 and later): the one zlib.lib imports.
    Get-ChildItem (Join-Path $env:ZLIB_DIR 'bin') -Filter *.dll | Where-Object Name -match '^(lib)?z' | ForEach-Object { Copy-Item $_.FullName $Stage }
}

$Zip = Join-Path $OutDir "$Name.zip"
if (Test-Path $Zip) { Remove-Item $Zip }
Compress-Archive -Path $Stage -DestinationPath $Zip
Write-Output $Zip

if ($Msi) {
    Write-InstallMarker 'msi'
    $Installer = Join-Path $OutDir "$Name.msi"
    if (Test-Path $Installer) { Remove-Item $Installer }
    wix build (Join-Path $Root 'Windows\Installer\Acro.wxs') -arch x64 -d "Version=$Version" -d "StageDir=$Stage" -o $Installer
    if ($LASTEXITCODE -ne 0) { throw "wix build failed" }
    Write-Output $Installer
}
