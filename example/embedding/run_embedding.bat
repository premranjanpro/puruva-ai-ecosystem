@echo off
REM Is batch file ke folder mein switch karne ke liye
cd /d "%~dp0"

echo ============================================
echo   Running OpenAI Embedding Example
echo ============================================
echo.

REM Check karein ki 'openai' library installed hai ya nahi
python -c "import openai" 2>nul
if errorlevel 1 (
    echo 'openai' package install nahi hai. Install kar rahe hain...
    pip install openai
    echo.
)

REM Python script run karein
python embedding_example.py

echo.
REM Window open rakhne ke liye taaki aap output padh sakein
pause
