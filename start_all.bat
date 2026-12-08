@echo off
echo ========================================================
echo   Starting All Hello24 / Pruva Voice Services
echo ========================================================

:: 1. Start Local LiveKit WebRTC Server (Port 7880)
echo [1/4] Starting LiveKit Server (Port 7880)...
start "LiveKit Server" cmd /k "cd /d "%~dp0livekit-server" && livekit-server.exe --config config.yaml"

:: 2. Start Primary .NET Backend (api_puruva on Port 5063)
echo [2/4] Starting Primary api_puruva (.NET Backend on http://0.0.0.0:5063)...
start "Puruva API" cmd /k "cd /d "%~dp0api_puruva" && dotnet run --urls http://0.0.0.0:5063"

:: 3. Start Python AI Voice Agent (LiveKit Worker)
echo [3/4] Starting Python AI Voice Agent Worker...
start "AI Voice Agent" cmd /k "cd /d "%~dp0ai-agent" && run_agent.bat"

:: 4. Start Admin Dashboard (Port 3000)
echo [4/4] Starting Admin Dashboard (Port 3000)...
start "Puruva Admin" cmd /k "cd /d "%~dp0admin_puruva" && npm run dev -- --port 3000"

echo.
echo ========================================================
echo All Services launched successfully!
echo - LiveKit WebRTC  : ws://localhost:7880
echo - API Backend     : http://localhost:5063 (Swagger at /swagger)
echo - AI Voice Agent  : Listening for LiveKit dispatch calls
echo - Admin Dashboard : http://localhost:3000
echo ========================================================

