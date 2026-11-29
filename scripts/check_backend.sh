#!/usr/bin/env bash
# IIT (ISM) Dhanbad Alumni App - Backend Diagnostic & Readiness Check
# Validates live Supabase project tables, RLS policies, RPCs, and Edge Functions.

PROJECT_URL="https://rfwddsrzanudnjmjmylj.supabase.co"
ANON_KEY="eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJmd2Rkc3J6YW51ZG5qbWpteWxqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjE1MDA0MjMsImV4cCI6MjA3NzA3NjQyM30.6iRz9-hQc5b_3pL-_6Qv2HkO2K1A9pG7iL7b3Qv-hQc"

echo "=========================================================="
echo "IIT (ISM) Dhanbad Alumni Backend Diagnostics"
echo "Project URL: $PROJECT_URL"
echo "=========================================================="

# 1. Edge Function alumni-register
echo -n "[1/5] Checking alumni-register Edge Function... "
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$PROJECT_URL/functions/v1/alumni-register" \
  -H "apikey: $ANON_KEY" \
  -H "Authorization: Bearer $ANON_KEY" \
  -H "Content-Type: application/json" \
  -d '{"test":true}')

if [ "$HTTP_CODE" -eq 200 ] || [ "$HTTP_CODE" -eq 400 ]; then
  echo "DEPLOYED (HTTP $HTTP_CODE)"
elif [ "$HTTP_CODE" -eq 404 ]; then
  echo "NOT DEPLOYED (HTTP 404 - Requested function was not found). Client fallback active."
else
  echo "STATUS: HTTP $HTTP_CODE"
fi

# 2. Courses Table & RLS
echo -n "[2/5] Checking public.courses table & anon RLS... "
COURSES_RES=$(curl -s -w "\n%{http_code}" "$PROJECT_URL/rest/v1/courses?select=id,name,code&limit=1" \
  -H "apikey: $ANON_KEY" \
  -H "Authorization: Bearer $ANON_KEY")
HTTP_CODE=$(echo "$COURSES_RES" | tail -n1)
if [ "$HTTP_CODE" -eq 200 ]; then
  echo "OK (HTTP 200)"
else
  echo "ATTENTION: HTTP $HTTP_CODE (Fallback seed data active in app)"
fi

# 3. Branches Table & RLS
echo -n "[3/5] Checking public.branches table & anon RLS... "
BRANCHES_RES=$(curl -s -w "\n%{http_code}" "$PROJECT_URL/rest/v1/branches?select=id,name,course_id&limit=1" \
  -H "apikey: $ANON_KEY" \
  -H "Authorization: Bearer $ANON_KEY")
HTTP_CODE=$(echo "$BRANCHES_RES" | tail -n1)
if [ "$HTTP_CODE" -eq 200 ]; then
  echo "OK (HTTP 200)"
else
  echo "ATTENTION: HTTP $HTTP_CODE (Fallback official branches active in app)"
fi

# 4. App Settings Table
echo -n "[4/5] Checking public.app_settings table... "
SETTINGS_RES=$(curl -s -w "\n%{http_code}" "$PROJECT_URL/rest/v1/app_settings?select=key,value&limit=3" \
  -H "apikey: $ANON_KEY" \
  -H "Authorization: Bearer $ANON_KEY")
HTTP_CODE=$(echo "$SETTINGS_RES" | tail -n1)
if [ "$HTTP_CODE" -eq 200 ]; then
  echo "OK (HTTP 200)"
else
  echo "ATTENTION: HTTP $HTTP_CODE (Using client default regex: ^[A-Z0-9/-]+$)"
fi

# 5. Availability RPC check_registration_availability
echo -n "[5/5] Checking RPC check_registration_availability... "
RPC_RES=$(curl -s -w "\n%{http_code}" -X POST "$PROJECT_URL/rest/v1/rpc/check_registration_availability" \
  -H "apikey: $ANON_KEY" \
  -H "Authorization: Bearer $ANON_KEY" \
  -H "Content-Type: application/json" \
  -d '{"p_email":"test_diag_check@example.com"}')
HTTP_CODE=$(echo "$RPC_RES" | tail -n1)
if [ "$HTTP_CODE" -eq 200 ]; then
  echo "OK (HTTP 200)"
else
  echo "ATTENTION: HTTP $HTTP_CODE (Direct profile query fallback active)"
fi

echo "=========================================================="
echo "Diagnostics complete. Client is configured with graceful fallbacks."
echo "=========================================================="
