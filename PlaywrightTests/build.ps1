# ==============================================
# build.ps1 — Build Script for PlaywrightTests
# KAN-1: AI-Driven SDLC Capstone Project
# Project: Playwright Capstone
# Owner: Charan Kumar
# ==============================================

param(
    [string]$Configuration = "Release",
    [string]$OutputPath    = "./artifacts"
)

Write-Host ""
Write-Host "==========================================" `
    -ForegroundColor Cyan
Write-Host "  PlaywrightTests — Build Script" `
    -ForegroundColor Cyan
Write-Host "  Project: Playwright Capstone (KAN)" `
    -ForegroundColor Cyan
Write-Host "  Owner:   Charan Kumar" `
    -ForegroundColor Cyan
Write-Host "  Date:    $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" `
    -ForegroundColor Gray
Write-Host "==========================================" `
    -ForegroundColor Cyan

# ──────────────────────────────────────────────
# Step 1: Clean previous build output
# ──────────────────────────────────────────────
Write-Host "`n[1/4] Cleaning previous build..." `
    -ForegroundColor Yellow

dotnet clean PlaywrightTests/PlaywrightTests.csproj `
    --configuration $Configuration `
    --verbosity minimal

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Clean FAILED!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Clean successful" -ForegroundColor Green

# ──────────────────────────────────────────────
# Step 2: Restore NuGet packages
# ──────────────────────────────────────────────
Write-Host "`n[2/4] Restoring NuGet packages..." `
    -ForegroundColor Yellow

dotnet restore PlaywrightTests/PlaywrightTests.csproj `
    --verbosity minimal

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Restore FAILED!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Restore successful" -ForegroundColor Green

# ──────────────────────────────────────────────
# Step 3: Build the project
# ──────────────────────────────────────────────
Write-Host "`n[3/4] Building project ($Configuration)..." `
    -ForegroundColor Yellow

dotnet build PlaywrightTests/PlaywrightTests.csproj `
    --configuration $Configuration `
    --no-restore `
    --verbosity minimal

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Build FAILED!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Build successful" -ForegroundColor Green

# ──────────────────────────────────────────────
# Step 4: Publish deployable artifact
# ──────────────────────────────────────────────
Write-Host "`n[4/4] Publishing artifact to $OutputPath..." `
    -ForegroundColor Yellow

$ArtifactPath = Join-Path $OutputPath "PlaywrightTests"

dotnet publish PlaywrightTests/PlaywrightTests.csproj `
    --configuration $Configuration `
    --output $ArtifactPath `
    --no-build `
    --verbosity minimal

if ($LASTEXITCODE -ne 0) {
    Write-Host "❌ Publish FAILED!" -ForegroundColor Red
    exit 1
}
Write-Host "✅ Artifact published" -ForegroundColor Green

# ──────────────────────────────────────────────
# Summary
# ──────────────────────────────────────────────
Write-Host ""
Write-Host "==========================================" `
    -ForegroundColor Cyan
Write-Host "  ✅ BUILD COMPLETE" -ForegroundColor Green
Write-Host "  Configuration : $Configuration" `
    -ForegroundColor White
Write-Host "  Artifact Path : $ArtifactPath" `
    -ForegroundColor White
Write-Host "  Project       : PlaywrightTests" `
    -ForegroundColor White
Write-Host "  JIRA Epic     : KAN-1" `
    -ForegroundColor White
Write-Host "==========================================" `
    -ForegroundColor Cyan
Write-Host ""

exit 0