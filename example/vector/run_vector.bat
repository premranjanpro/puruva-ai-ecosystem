@echo off
REM Is batch file ke folder mein switch karne ke liye
cd /d "%~dp0"

echo ============================================
echo   Running Vector Search Example
echo ============================================
echo.

REM Check karein ki 'openai' aur 'numpy' packages installed hain ya nahi
python -c "import openai, numpy" 2>nul
if errorlevel 1 (
    echo Required packages install nahi hain. Install kar rahe hain...
    pip install openai numpy
    echo.
)

REM Python script run karein
python vector_example.py

echo.
REM Window open rakhne ke liye taaki aap output padh sakein
pause
