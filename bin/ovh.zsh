#!/usr/bin/env zsh
# One signed OVH API call with mugen's key (/run/agenix/mugen-ovh), the key
# never printed and sent on stdin, not in the process list.
# usage: ovh.zsh METHOD /path [json-body]     ({project} is OVH_PROJECT)
emulate -L zsh
set -eu
f=/run/agenix/mugen-ovh
val() { grep -E "^$1=" $f | head -1 | cut -d= -f2- | sed -E 's/^"(.*)"$/\1/' }
case $(val OVH_ENDPOINT) in
  ovh-ca) base=https://ca.api.ovh.com/1.0 ;;
  ovh-eu) base=https://eu.api.ovh.com/1.0 ;;
  *) print -u2 "unknown endpoint"; exit 2 ;;
esac
# (not `path`: in zsh that is $PATH as an array)
method=$1 api=${2//\{project\}/$(val OVH_PROJECT)} body=${3:-}
ak=$(val OVH_APPLICATION_KEY); as=$(val OVH_APPLICATION_SECRET); ck=$(val OVH_CONSUMER_KEY)
url=$base$api
ts=$(curl -fsS $base/auth/time)
sig='$1$'$(print -rn -- "$as+$ck+$method+$url+$body+$ts" | sha1sum | cut -d' ' -f1)
print -r -- "X-Ovh-Application: $ak
X-Ovh-Consumer: $ck
X-Ovh-Timestamp: $ts
X-Ovh-Signature: $sig
Content-Type: application/json" |
  curl -sS -X $method -H @- ${body:+--data-raw} ${body:+$body} -w '\nHTTP %{http_code}\n' "$url"
