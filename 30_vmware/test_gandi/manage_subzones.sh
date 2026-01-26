#!/usr/bin/env bash
set -euo pipefail

# If invoked under zsh, re-exec under bash to avoid zsh-specific expansions
if [ -n "${ZSH_VERSION-}" ]; then
  if command -v bash >/dev/null 2>&1; then
    exec bash "$0" "$@"
  fi
fi

# Manage Gandi LiveDNS sub-zones (check/create/delete)
# Uses Gandi LiveDNS API. Requires `jq` for pretty output (optional).

GANDI_TOKEN=${GANDI_TOKEN:-${TF_VAR_gandi_personal_access_token:-}}
API_BASE="https://api.gandi.net/v5/livedns/domains"

usage(){
  cat <<EOF
Usage: $0 <check|create|delete> domain [domain...]

Examples:
  GANDI_TOKEN=... $0 check host.centraleparissaclay.fr tech.centraleparissaclay.fr
  GANDI_TOKEN=... $0 create host.centraleparissaclay.fr
  GANDI_TOKEN=... $0 delete host.centraleparissaclay.fr

The script will call the Gandi LiveDNS API and print HTTP responses.
EOF
  exit 1
}

if [ "$#" -lt 2 ]; then
  usage
fi

ACTION=$1; shift

if [ -z "$GANDI_TOKEN" ]; then
  echo "ERROR: GANDI_TOKEN or TF_VAR_gandi_personal_access_token must be set in environment" >&2
  exit 2
fi

curl_auth(){
  # $1: method, $2: url, $3: data (optional)
  local method=$1 url=$2 data=${3-}
  if [ -n "$data" ]; then
    curl -s -w "\n%{http_code}" -X "$method" \
      -H "Authorization: Bearer $GANDI_TOKEN" \
      -H "Content-Type: application/json" \
      -d "$data" \
      "$url"
  else
    curl -s -w "\n%{http_code}" -X "$method" \
      -H "Authorization: Bearer $GANDI_TOKEN" \
      "$url"
  fi
}

for domain in "$@"; do
  url="$API_BASE/$domain"
  case "$ACTION" in
    check)
      # If domain looks like an apex (two labels) query domain; otherwise query record on apex
      label_count=$(awk -F. '{print NF}' <<<"$domain")
      if [ "$label_count" -le 2 ]; then
        resp=$(curl_auth GET "$url")
      else
        apex=$(echo "$domain" | awk -F. '{print $(NF-1)"."$NF}')
        name=${domain%.$apex}
        resp=$(curl_auth GET "$API_BASE/$apex/records/$name/TXT")
      fi
      body=$(printf "%s" "$resp" | sed '$d')
      code=$(printf "%s" "$resp" | tail -n1)
      if [ "$code" = "200" ]; then
        echo "EXISTS: $domain"
        if command -v jq >/dev/null 2>&1; then
          printf '%s\n' "$body" | jq .
        else
          printf '%s\n' "$body"
        fi
      elif [ "$code" = "404" ]; then
        echo "MISSING: $domain (HTTP 404)"
      else
        echo "HTTP $code for $domain"
        printf '%s' "$body"\n
      fi
      ;;

    create)
      echo "Creating: $domain"
      label_count=$(awk -F. '{print NF}' <<<"$domain")
      if [ "$label_count" -le 2 ]; then
        # Creating an apex zone (if allowed)
        data='{"fqdn":"'"$domain"'"}'
        resp=$(curl_auth PUT "$url" "$data")
        body=$(printf "%s" "$resp" | sed '$d')
        code=$(printf "%s" "$resp" | tail -n1)
        if [ "$code" = "201" ] || [ "$code" = "200" ]; then
          echo "CREATED zone: $domain"
          if command -v jq >/dev/null 2>&1; then
            printf '%s\n' "$body" | jq .
          else
            printf '%s\n' "$body"
          fi
        else
          echo "Failed to create zone $domain: HTTP $code"
          printf '%s\n' "$body"
          exit 3
        fi
      else
        # Create a TXT record under the apex zone instead (subdomain)
        apex=$(echo "$domain" | awk -F. '{print $(NF-1)"."$NF}')
        name=${domain%.$apex}
        echo "Creating TXT record $name in zone $apex"
        data='{"rrset_values":["managed-by-script"],"rrset_ttl":300}'
        resp=$(curl_auth PUT "$API_BASE/$apex/records/$name/TXT" "$data")
        body=$(printf "%s" "$resp" | sed '$d')
        code=$(printf "%s" "$resp" | tail -n1)
        if [ "$code" = "201" ] || [ "$code" = "200" ]; then
          echo "CREATED record: $name.$apex"
          if command -v jq >/dev/null 2>&1; then
            printf '%s\n' "$body" | jq .
          else
            printf '%s\n' "$body"
          fi
        else
          echo "Failed to create record $name in $apex: HTTP $code"
          printf '%s\n' "$body"
          exit 3
        fi
      fi
      ;;

    delete)
      echo "Deleting: $domain"
      label_count=$(awk -F. '{print NF}' <<<"$domain")
      if [ "$label_count" -le 2 ]; then
        resp=$(curl_auth DELETE "$url")
        body=$(printf "%s" "$resp" | sed '$d')
        code=$(printf "%s" "$resp" | tail -n1)
        if [ "$code" = "204" ] || [ "$code" = "200" ]; then
          echo "DELETED zone: $domain"
        else
          echo "Failed to delete zone $domain: HTTP $code"
          printf '%s\n' "$body"
          exit 4
        fi
      else
        apex=$(echo "$domain" | awk -F. '{print $(NF-1)"."$NF}')
        name=${domain%.$apex}
        resp=$(curl_auth DELETE "$API_BASE/$apex/records/$name/TXT")
        body=$(printf "%s" "$resp" | sed '$d')
        code=$(printf "%s" "$resp" | tail -n1)
        if [ "$code" = "204" ] || [ "$code" = "200" ]; then
          echo "DELETED record: $name.$apex"
        else
          echo "Failed to delete record $name in $apex: HTTP $code"
          printf '%s' "$body"\n
          exit 4
        fi
      fi
      ;;

    *)
      usage
      ;;
  esac
done

exit 0
