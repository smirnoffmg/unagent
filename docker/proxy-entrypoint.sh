#!/bin/sh
set -eu

umask 077
mkdir -p /data /public-ca /logs

web_password="${MITMWEB_PASSWORD:-$(python -c 'import secrets; print(secrets.token_urlsafe(24))')}"
if [ -z "${MITMWEB_PASSWORD:-}" ]; then
  printf 'mitmweb UI password: %s\n' "$web_password"
fi

python /usr/local/lib/unagent/guarded_mitmweb.py --mode regular \
  --set confdir=/data \
  --set listen_host=0.0.0.0 \
  --set listen_port=8080 \
  --set web_host=0.0.0.0 \
  --set web_port=8081 \
  --set web_open_browser=false \
  --set save_stream_file='/logs/flows-%Y-%m-%d.mitm' \
  --set "web_password=$web_password" &
proxy_pid=$!

trap 'kill "$proxy_pid" 2>/dev/null || true; wait "$proxy_pid" 2>/dev/null || true' INT TERM

until test -s /data/mitmproxy-ca-cert.pem; do
  if ! kill -0 "$proxy_pid" 2>/dev/null; then
    wait "$proxy_pid"
    exit 1
  fi
  sleep 0.2
done

cp /data/mitmproxy-ca-cert.pem /public-ca/mitmproxy-ca-cert.pem.tmp
chmod 0444 /public-ca/mitmproxy-ca-cert.pem.tmp
mv -f /public-ca/mitmproxy-ca-cert.pem.tmp /public-ca/mitmproxy-ca-cert.pem

wait "$proxy_pid"
