@echo off
cd /d "%~dp0"

echo ============================================
echo   Running MCP Server + Client Example
echo ============================================
echo.

python -c "import openai, mcp" 2>nul
if errorlevel 1 (
    echo Required packages install kar rahe hain...
    pip install openai mcp
    echo.
)

python mcp_client_example.py

echo.
pause
