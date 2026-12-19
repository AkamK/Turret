@echo off
REM Creates vision\.venv and installs requirements.txt.
REM Usage (Windows): double-click, or run  vision\setup.bat
cd /d "%~dp0"

where python >nul 2>&1
if errorlevel 1 (
    echo Python not found. Install it and check "Add to PATH".
    pause
    exit /b 1
)
python --version

if not exist .venv (
    python -m venv .venv
    echo Created .venv
)

.venv\Scripts\python.exe -m pip install --upgrade pip
.venv\Scripts\python.exe -m pip install -r requirements.txt
if errorlevel 1 (
    echo Install failed. See errors above.
    pause
    exit /b 1
)

echo.
echo Done. To activate:  vision\.venv\Scripts\activate
pause
