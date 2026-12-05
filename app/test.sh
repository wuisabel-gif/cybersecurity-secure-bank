#!/usr/bin/env bash
# Milestone 1 check: register, then login serves a cookie. Usage: ./test.sh http://localhost
set -u
BASE="${1:-http://localhost}"
JAR=$(mktemp); U="t$$"; P="pw"; fail=0
chk(){ echo "$2" | grep -q "$3" && echo "ok   - $1" || { echo "FAIL - $1 (got: $2)"; fail=1; }; }

chk "register"     "$(curl -s "$BASE/register.php?user=$U&pass=$P")"        "registered"
chk "dup register" "$(curl -s "$BASE/register.php?user=$U&pass=$P")"        "user_exists"
chk "bad login"    "$(curl -s "$BASE/login.php?user=$U&pass=wrong")"        "bad_credentials"
chk "login ok"     "$(curl -s -c "$JAR" "$BASE/login.php?user=$U&pass=$P")" "login=ok"
grep -q -i 'session\|PHPSESSID' "$JAR" && echo "ok   - cookie served" || { echo "FAIL - no cookie"; fail=1; }
chk "sqli safe"    "$(curl -s "$BASE/login.php?user=x%27+OR+%271%27%3D%271&pass=x")" "bad_credentials"

rm -f "$JAR"
[ $fail -eq 0 ] && echo "ALL PASS" || { echo "SOME FAILED"; exit 1; }
