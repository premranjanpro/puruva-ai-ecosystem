@echo off
echo ========================================================
echo   Launching Unified Calling Backend (Host + AI Calling)
echo ========================================================

:: 1. Start Local LiveKit WebRTC Server (Port 7880)
echo [1/3] Starting LiveKit Server (Port 7880)...
start "LiveKit Server" cmd /k "cd livekit-server && livekit-server.exe --config config.yaml"

:: 2. Start Primary .NET Backend (api_puruva on Port 5063)
echo [2/3] Starting Primary api_puruva (.NET Backend on http://0.0.0.0:5063)...
start "Puruva API" cmd /k "cd api_puruva && dotnet run --urls http://0.0.0.0:5063"

:: 3. Start Python AI Voice Agent (Groq + Edge-TTS/Kokoro/Sarvam + Call Recording)
echo [3/4] Starting Python Voice Agent Worker...
start "AI Voice Agent" cmd /k "cd ai-agent && run_agent.bat"

:: 4. Start Admin Web Dashboard (Port 3000)
echo [4/4] Starting Web Admin Dashboard (Port 3000)...
start "Web Admin Dashboard" cmd /k "cd admin_puruva && npm run dev -- --port 3000"

echo.
echo ========================================================
echo All Services launched successfully!
echo - LiveKit WebRTC : ws://0.0.0.0:7880
echo - api_puruva     : http://0.0.0.0:5063
echo - AI Agent       : Listening for LiveKit room dispatches
echo - Web Dashboard  : http://localhost:3000
echo ========================================================
pause

