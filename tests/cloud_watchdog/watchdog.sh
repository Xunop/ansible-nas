#!/bin/sh
set -eu

NAS_HEALTH_URL="http://100.x.y.z:8088/healthz"
case "$NAS_HEALTH_URL" in
  http://*|https://*) ;;
  *) NAS_HEALTH_URL="http://$NAS_HEALTH_URL" ;;
esac

while true; do
  if curl -fsS "$NAS_HEALTH_URL" >/dev/null; then
    :
  else
    curl -fsS -X POST -d "NAS unreachable" "http://1.2.3.4:54769/nas-alerts" || true
  fi
  sleep "60"
done
