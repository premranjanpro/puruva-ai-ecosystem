@echo off
echo Starting Puruva API on port 5063...
cd api_puruva
dotnet run --urls "http://0.0.0.0:5063"
