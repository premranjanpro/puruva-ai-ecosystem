@echo off
echo ========================================================
echo   Stopping ALL Services (API, LiveKit, AI, Admin, Web)
echo ========================================================

:: 1. Stop Docker containers (Postgres, Redis)
echo [1/6] Stopping Docker containers...
docker-compose down 2>nul

:: 2. Stop .NET Backend processes
echo [2/6] Stopping .NET Backend API...
taskkill /F /IM "PruvaVoice.Api.exe" /T 2>nul
taskkill /F /IM "dotnet.exe" /T 2>nul
taskkill /F /FI "WINDOWTITLE eq Hello24 API*" /T 2>nul
taskkill /F /FI "WINDOWTITLE eq hello_api Backend*" /T 2>nul

:: 3. Stop Python AI Voice Agent
echo [3/6] Stopping Python AI Voice Agent...
taskkill /F /FI "WINDOWTITLE eq AI Voice Agent*" /T 2>nul
powershell -Command "Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -like '*agent.py*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }" 2>nul

:: 4. Stop LiveKit WebRTC Server
echo [4/6] Stopping LiveKit Server...
taskkill /F /IM "livekit-server.exe" /T 2>nul
taskkill /F /FI "WINDOWTITLE eq LiveKit Server*" /T 2>nul

:: 5. Stop Node.js Web & Admin Servers (hello_admin / hello_website)
echo [5/6] Stopping Admin Panel & Web Servers...
taskkill /F /IM "node.exe" /T 2>nul
taskkill /F /FI "WINDOWTITLE eq Hello24 Admin*" /T 2>nul
taskkill /F /FI "WINDOWTITLE eq Hello24 Website*" /T 2>nul

:: 6. Clean and release all ports (5063, 7880, 7881, 7882, 3000, 3001)
echo [6/6] Ensuring ports 5063, 7880, 3000, 3001 are completely freed...
powershell -Command "Get-NetTCPConnection -LocalPort 5063,7880,7881,7882,3000,3001 -ErrorAction SilentlyContinue | Select-Object -ExpandProperty OwningProcess -Unique | Where-Object { $_ -gt 4 } | ForEach-Object { Stop-Process -Id $_ -Force -ErrorAction SilentlyContinue }" 2>nul

echo.
echo ========================================================
echo   All Services Stopped & Ports Cleaned Successfully!
echo ========================================================
pause
