$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

$python = (Get-Command python -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source

& $python -c "import importlib.util, sys; sys.exit(any(importlib.util.find_spec(name) is None for name in ('PyInstaller', 'PIL')))"
if ($LASTEXITCODE -ne 0) {
    Write-Host "Installing build dependencies (PyInstaller, Pillow)..."
    & $python -m pip install --disable-pip-version-check PyInstaller Pillow
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to install build dependencies."
    }
}

& $python -c "import PyInstaller; from PIL import Image, PngImagePlugin, _imaging"
if ($LASTEXITCODE -ne 0) {
    throw "Pillow/PyInstaller import check failed."
}

Remove-Item -Recurse -Force ".\build", ".\dist\mabiDB", ".\dist\mabiDB.exe", ".\dist\mabiDB.zip", ".\mabiDB.spec" -ErrorAction SilentlyContinue

& $python -m PyInstaller `
    --noconfirm `
    --clean `
    --onefile `
    --name mabiDB `
    --hidden-import "PIL.Image" `
    --hidden-import "PIL.PngImagePlugin" `
    --icon "resources\mabidb.ico" `
    --add-data "resources\schema.sql;resources" `
    --add-data "data\mabidb.sqlite;data" `
    --add-data "data\db_version.txt;data" `
    --add-data "data\app_version.txt;data" `
    --add-data "config\remote_db.json;config" `
    ".\src\main.py"

if ($LASTEXITCODE -ne 0) {
    throw "PyInstaller build failed."
}

& $python -c "from PyInstaller.archive.readers import CArchiveReader; archive = CArchiveReader(r'dist\mabiDB.exe'); modules = archive.open_embedded_archive('PYZ.pyz').toc; assert {'PIL', 'PIL.Image', 'PIL.PngImagePlugin'}.issubset(modules), 'Missing Pillow modules in EXE'; assert any(name.replace(chr(92), '/').startswith('PIL/_imaging.') for name in archive.toc), 'Missing Pillow native library in EXE'"
if ($LASTEXITCODE -ne 0) {
    throw "Built EXE is missing Pillow image support."
}

Remove-Item -Recurse -Force ".\build", ".\mabiDB.spec" -ErrorAction SilentlyContinue

Write-Host "Build complete: $(Join-Path $root 'dist\mabiDB.exe')"

