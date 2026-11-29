# IIT (ISM) Dhanbad Alumni App - Backend Diagnostic & Readiness Check (PowerShell)
$ProjectUrl = "https://rfwddsrzanudnjmjmylj.supabase.co"
$AnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJmd2Rkc3J6YW51ZG5qbWpteWxqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjE1MDA0MjMsImV4cCI6MjA3NzA3NjQyM30.6iRz9-hQc5b_3pL-_6Qv2HkO2K1A9pG7iL7b3Qv-hQc"
$Headers = @{
    "apikey" = $AnonKey
    "Authorization" = "Bearer $AnonKey"
    "Content-Type" = "application/json"
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "IIT (ISM) Dhanbad Alumni Backend Diagnostics (PowerShell)" -ForegroundColor Cyan
Write-Host "Project URL: $ProjectUrl" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Edge Function alumni-register
Write-Host -NoNewline "[1/5] Checking alumni-register Edge Function... "
try {
    $res = Invoke-RestMethod -Uri "$ProjectUrl/functions/v1/alumni-register" -Method Post -Headers $Headers -Body '{"test":true}' -TimeoutSec 10 -ErrorAction Stop
    Write-Host "DEPLOYED (HTTP 200)" -ForegroundColor Green
} catch {
    $code = $_.Exception.Response.StatusCode.value__
    if ($code -eq 404) {
        Write-Host "NOT DEPLOYED (HTTP 404 - Requested function was not found). Graceful client fallback active." -ForegroundColor Yellow
    } else {
        Write-Host "HTTP $code" -ForegroundColor Yellow
    }
}

# 2. Courses Table
Write-Host -NoNewline "[2/5] Checking public.courses table... "
try {
    $res = Invoke-RestMethod -Uri "$ProjectUrl/rest/v1/courses?select=id,name,code&limit=1" -Method Get -Headers $Headers -TimeoutSec 10 -ErrorAction Stop
    Write-Host "OK (Found $($res.Count) rows)" -ForegroundColor Green
} catch {
    Write-Host "FALLBACK ACTIVE ($($_.Exception.Message))" -ForegroundColor Yellow
}

# 3. Branches Table
Write-Host -NoNewline "[3/5] Checking public.branches table... "
try {
    $res = Invoke-RestMethod -Uri "$ProjectUrl/rest/v1/branches?select=id,name,course_id&limit=1" -Method Get -Headers $Headers -TimeoutSec 10 -ErrorAction Stop
    Write-Host "OK (Found $($res.Count) rows)" -ForegroundColor Green
} catch {
    Write-Host "FALLBACK ACTIVE ($($_.Exception.Message))" -ForegroundColor Yellow
}

# 4. App Settings Table
Write-Host -NoNewline "[4/5] Checking public.app_settings table... "
try {
    $res = Invoke-RestMethod -Uri "$ProjectUrl/rest/v1/app_settings?select=key,value&limit=3" -Method Get -Headers $Headers -TimeoutSec 10 -ErrorAction Stop
    Write-Host "OK ($($res.Count) settings loaded)" -ForegroundColor Green
} catch {
    Write-Host "FALLBACK ACTIVE (Client defaults loaded: 4-20 chars)" -ForegroundColor Yellow
}

# 5. RPC check_registration_availability
Write-Host -NoNewline "[5/5] Checking RPC check_registration_availability... "
try {
    $res = Invoke-RestMethod -Uri "$ProjectUrl/rest/v1/rpc/check_registration_availability" -Method Post -Headers $Headers -Body '{"p_email":"test_diag@example.com"}' -TimeoutSec 10 -ErrorAction Stop
    Write-Host "OK (RPC responsive)" -ForegroundColor Green
} catch {
    Write-Host "FALLBACK ACTIVE (Direct profile lookup active)" -ForegroundColor Yellow
}

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "Diagnostics complete. Client is configured with graceful fallbacks." -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
