#!/system/bin/sh
# One-shot HTTP responder for /sdcard/iptv/<file> (busybox nc -l -l -e style).
read -r req
REQ=$(echo "$req" | awk '{print $2}')
BASE=$(basename "$REQ")
F=/sdcard/iptv/$BASE

if [ -f "$F" ]; then
  LEN=$(wc -c < "$F")
  printf 'HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: %s\r\nConnection: close\r\nCache-Control: no-cache\r\n\r\n' "$LEN"
  cat "$F"
else
  printf 'HTTP/1.1 404 Not Found\r\nConnection: close\r\nContent-Length: 0\r\n\r\n'
fi
sleep 1
exit 0
