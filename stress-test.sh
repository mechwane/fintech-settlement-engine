#!/usr/bin/env bash
set -euo pipefail

SECRET="${WEBHOOK_SECRET:-nibss-super-secret-key-2026}"
BATCH_ID="$(date +%H%M%S)"
BASE_URL="http://localhost:8080"

VAS=("0123456789" "9876543210" "5544332211")
MCHS=("MCH-8821" "MCH-9901" "MCH-7700")

echo "=== LAUNCHING 25 CONCURRENT SIGNED WEBHOOKS (20 UNIQUE + 5 RACE DUPLICATES) ==="

for idx in $(seq 1 25); do
  if [ "$idx" -le 20 ]; then
    ref_num="$idx"
  else
    ref_num=$((idx - 20))
  fi

  acct_idx=$((ref_num % 3))
  va="${VAS[$acct_idx]}"
  mch="${MCHS[$acct_idx]}"
  ref="TXN-LOAD-${BATCH_ID}-${ref_num}"
  body="{\"transactionReference\": \"${ref}\", \"virtualAccountNumber\": \"${va}\", \"amountKobo\": 1000000, \"merchantId\": \"${mch}\"}"

  (
    sig="$(printf '%s' "$body" | openssl dgst -sha256 -hmac "$SECRET" | awk '{print $NF}')"
    resp="$(curl -sS -w "\n%{http_code}" -X POST "${BASE_URL}/api/v1/settlements/webhook" \
      -H "Content-Type: application/json" \
      -H "X-Webhook-Signature: ${sig}" \
      --data-binary "$body")"
    code="$(printf '%s\n' "$resp" | tail -n1)"
    payload="$(printf '%s\n' "$resp" | sed '$d')"
    echo "[$code] $ref ($mch) -> $payload"
  ) &
done

wait

echo ""
echo "Waiting 2.5 seconds for Outbox Relay & Kafka Consumers to drain..."
sleep 2.5

echo ""
echo "=== T+0 RECONCILIATION AUDIT AFTER CONCURRENT BURST ==="
curl -sS "${BASE_URL}/api/v1/settlements/reconcile" | python3 -m json.tool
