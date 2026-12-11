#!/usr/bin/env bash
# Cloudflare DNS record management (multi-domain)
# Usage:
#   ./scripts/cloudflare-dns.sh add <subdomain> [ip]
#   ./scripts/cloudflare-dns.sh -d <domain> add <subdomain> [ip]
#   ./scripts/cloudflare-dns.sh delete <subdomain>
#   ./scripts/cloudflare-dns.sh list
#
# Examples:
#   ./scripts/cloudflare-dns.sh add auth                          # auth.example.com → Tailscale IP
#   ./scripts/cloudflare-dns.sh add myapp 1.2.3.4                 # myapp.example.com → 1.2.3.4
#   ./scripts/cloudflare-dns.sh -d example.org add www   # example.org → Tailscale IP
#   ./scripts/cloudflare-dns.sh -d example.net add app 5.6.7.8    # app.example.net → 5.6.7.8
#   ./scripts/cloudflare-dns.sh -d example.org list      # records of example.org
#   ./scripts/cloudflare-dns.sh delete auth
#   ./scripts/cloudflare-dns.sh list                              # records of the default domain

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"

DOMAIN="example.com"
DEFAULT_IP="100.64.0.1"
CF_TOKEN_FILE="${REPO_ROOT}/secrets/cloudflaresecret"

if [[ ! -f "$CF_TOKEN_FILE" ]]; then
  echo "ERROR: Cloudflare token not found: $CF_TOKEN_FILE"
  exit 1
fi

CF_TOKEN=$(tr -d '\n' < "$CF_TOKEN_FILE")

# override the domain with -d
while [[ "${1:-}" == -* ]]; do
  case "$1" in
    -d|--domain)
      DOMAIN="$2"
      shift 2
      ;;
    *)
      echo "Bilinmeyen flag: $1"
      exit 1
      ;;
  esac
done

cf_api() {
  local method="$1" endpoint="$2"
  shift 2
  curl -s -X "$method" \
    "https://api.cloudflare.com/client/v4${endpoint}" \
    -H "Authorization: Bearer $CF_TOKEN" \
    -H "Content-Type: application/json" \
    "$@"
}

get_zone_id() {
  local result
  result=$(cf_api GET "/zones?name=${DOMAIN}")
  echo "$result" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if not data['success'] or not data['result']:
    print('ERROR: zone not found: ${DOMAIN}', file=sys.stderr)
    sys.exit(1)
print(data['result'][0]['id'])
"
}

cmd_add() {
  local subdomain="$1"
  local ip="${2:-$DEFAULT_IP}"
  local fqdn
  if [[ "$subdomain" == "@" ]]; then
    fqdn="${DOMAIN}"
  else
    fqdn="${subdomain}.${DOMAIN}"
  fi
  local zone_id
  zone_id=$(get_zone_id)

  echo "Ekleniyor: ${fqdn} → ${ip} (DNS Only)"

  local result
  result=$(cf_api POST "/zones/${zone_id}/dns_records" \
    --data "{\"type\":\"A\",\"name\":\"${fqdn}\",\"content\":\"${ip}\",\"ttl\":1,\"proxied\":false}")

  local success
  success=$(echo "$result" | python3 -c "import sys,json; print(json.load(sys.stdin)['success'])")

  if [[ "$success" == "True" ]]; then
    local record_id
    record_id=$(echo "$result" | python3 -c "import sys,json; print(json.load(sys.stdin)['result']['id'])")
    echo "OK: ${fqdn} eklendi (ID: ${record_id})"
  else
    local errors
    errors=$(echo "$result" | python3 -c "import sys,json; errs=json.load(sys.stdin).get('errors',[]); print('; '.join(e.get('message','?') for e in errs))")
    echo "HATA: ${errors}"
    exit 1
  fi
}

cmd_delete() {
  local subdomain="$1"
  local fqdn
  if [[ "$subdomain" == "@" ]]; then
    fqdn="${DOMAIN}"
  else
    fqdn="${subdomain}.${DOMAIN}"
  fi
  local zone_id
  zone_id=$(get_zone_id)

  local record_id
  record_id=$(cf_api GET "/zones/${zone_id}/dns_records?name=${fqdn}&type=A" | python3 -c "
import sys, json
data = json.load(sys.stdin)
if not data['result']:
    print('NOT_FOUND')
else:
    print(data['result'][0]['id'])
")

  if [[ "$record_id" == "NOT_FOUND" ]]; then
    echo "ERROR: no record for ${fqdn}"
    exit 1
  fi

  echo "Siliniyor: ${fqdn} (ID: ${record_id})"
  local result
  result=$(cf_api DELETE "/zones/${zone_id}/dns_records/${record_id}")

  local success
  success=$(echo "$result" | python3 -c "import sys,json; print(json.load(sys.stdin)['success'])")

  if [[ "$success" == "True" ]]; then
    echo "OK: ${fqdn} silindi"
  else
    echo "HATA: Silinemedi"
    exit 1
  fi
}

cmd_list() {
  local zone_id
  zone_id=$(get_zone_id)

  echo "DNS records (${DOMAIN}):"
  echo "---"

  cf_api GET "/zones/${zone_id}/dns_records?type=A&per_page=100" | python3 -c "
import sys, json
data = json.load(sys.stdin)
for r in sorted(data['result'], key=lambda x: x['name']):
    proxy = 'Proxied' if r['proxied'] else 'DNS Only'
    print(f\"  {r['name']:40s} -> {r['content']:20s} {proxy}\")
"
}

case "${1:-}" in
  add)
    [[ -z "${2:-}" ]] && { echo "Usage: $0 [-d domain] add <subdomain|@> [ip]"; exit 1; }
    cmd_add "$2" "${3:-}"
    ;;
  delete)
    [[ -z "${2:-}" ]] && { echo "Usage: $0 [-d domain] delete <subdomain|@>"; exit 1; }
    cmd_delete "$2"
    ;;
  list)
    cmd_list
    ;;
  *)
    echo "Usage: $0 [-d domain] {add|delete|list} [args...]"
    echo ""
    echo "Options:"
    echo "  -d, --domain DOMAIN   Target domain (default: ${DOMAIN})"
    echo ""
    echo "Komutlar:"
    echo "  add <subdomain|@> [ip]   Add an A record (default IP: ${DEFAULT_IP})"
    echo "  delete <subdomain|@>     Delete an A record"
    echo "  list                     List all A records"
    echo ""
    echo "Examples:"
    echo "  $0 add auth                            # auth.example.com"
    echo "  $0 -d example.org add www      # example.org"
    echo "  $0 -d example.net add @ 5.6.7.8          # example.net (root)"
    echo "  $0 -d example.org list          # list all records"
    exit 1
    ;;
esac
