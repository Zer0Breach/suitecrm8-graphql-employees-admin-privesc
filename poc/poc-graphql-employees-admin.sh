#!/usr/bin/env bash
# SuiteCRM 8.10.2 — GraphQL employees → is_admin=1
set -euo pipefail
BASE="${SUITECRM_BASE:-http://localhost:8104}"
LOW_USER="${LOW_USER:-auditor8}"
LOW_PASS="${LOW_PASS:-Auditor@1234567890!}"
NEW_USER="${NEW_USER:-poc_admin_$(date +%s)}"
VERIFY_DB="${VERIFY_DB:-0}"
DB_CONTAINER="${DB_CONTAINER:-suitecrm8-mariadb-1}"
DB_PASS="${DB_PASS:-SuitecrmLabDb@2026}"

CJ=$(mktemp)
trap 'rm -f "$CJ"' EXIT

curl -s -c "$CJ" -b "$CJ" "$BASE/login" >/dev/null
X1=$(grep -i XSRF "$CJ" | awk '{print $7}' | python3 -c 'import urllib.parse,sys; print(urllib.parse.unquote(sys.stdin.read().strip()))')
curl -s -c "$CJ" -b "$CJ" -X POST "$BASE/login" \
  -H 'Content-Type: application/json' -H "X-XSRF-TOKEN: $X1" \
  -d "{\"username\":\"$LOW_USER\",\"password\":\"$LOW_PASS\"}" >/dev/null
X2=$(grep -i XSRF "$CJ" | awk '{print $7}' | python3 -c 'import urllib.parse,sys; print(urllib.parse.unquote(sys.stdin.read().strip()))')

MUT='mutation($input:saveRecordInput!){saveRecord(input:$input){record{id attributes}}}'
RESP=$(curl -s -X POST -b "$CJ" -H "X-XSRF-TOKEN: $X2" -H 'Content-Type: application/json' "$BASE/api/graphql" \
  -d "{\"query\":\"$MUT\",\"variables\":{\"input\":{\"module\":\"employees\",\"attributes\":{\"user_name\":\"$NEW_USER\",\"first_name\":\"PoC\",\"last_name\":\"Admin\",\"is_admin\":true,\"status\":\"Active\",\"employee_status\":\"Active\"}}}}")

echo "$RESP" | python3 -c '
import sys, json
d=json.load(sys.stdin)
if d.get("errors"):
    print("FAIL graphql:", d["errors"])
    sys.exit(1)
attrs=d["data"]["saveRecord"]["record"]["attributes"]
print("graphql is_admin=", attrs.get("is_admin"))
print("OK user created")
'
echo "username=$NEW_USER"

if [ "$VERIFY_DB" = "1" ]; then
  IS_ADMIN=$(docker exec "$DB_CONTAINER" mariadb -usuitecrm -p"$DB_PASS" suitecrm -N \
    -e "SELECT is_admin FROM users WHERE user_name='$NEW_USER' AND deleted=0 LIMIT 1;" 2>/dev/null || true)
  echo "db is_admin=$IS_ADMIN"
  [ "$IS_ADMIN" = "1" ] || exit 1
fi