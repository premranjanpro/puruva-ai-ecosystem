@echo off
cd /d "%~dp0"

echo ============================================
echo   Running RAG Example (Standalone)
echo ============================================
echo.

python -c "import openai, numpy" 2>nul
if errorlevel 1 (
    echo Required packages install kar rahe hain...
    pip install openai numpy
    echo.
)

python rag_example.py

echo.
pause
