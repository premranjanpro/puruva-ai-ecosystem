@echo off
cd /d "%~dp0"

echo ============================================
echo   Running Tool Calling Example (Standalone)
echo ============================================
echo.

python -c "import openai" 2>nul
if errorlevel 1 (
    echo 'openai' package install nahi hai. Install kar rahe hain...
    pip install openai
    echo.
)

python tool_calling_example.py

echo.
pause
