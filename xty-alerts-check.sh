#!/usr/bin/env bash
# What checks.xty-alerts checks (xty-alerts-check.nix gives the files and
# the expected values in the environment: $good $bad $prod $ruleFiles
# $shownLabels $recipients $smtpUser $fromAddress $smarthost; $smtpUser is
# empty when there is no SMTP login, as with xty's own Postfix). A line per
# check; exits 1 when one failed.
#
#   1. production's configuration is valid Alertmanager configuration
#   2. its templates read no label but the shown ones (xty-alerts.nix), no
#      annotation but summary, and have no HTML part
#   3. no alert rule's summary is built from a metric (no {{ in an
#      annotation): what a message says was written in enc
#   4. a firing alert reaches every recipient, one mail each, from the
#      sender, with production's subject and text; a canary label and a
#      canary annotation on it reach no mail
#   5. the Watchdog reaches no one
#   6. with an SMTP login: it uses the password's file (with a wrong
#      password nothing is delivered); without one: the smarthost is on
#      loopback (xty's Postfix, which checks.xty-mail checks)
set -uo pipefail
bad_count=0
check() { # WHAT COMMAND...
  local what=$1; shift
  if "$@"; then echo "ok   $what"; else echo "FAIL $what"; bad_count=$((bad_count + 1)); fi
}

w=$TMPDIR/w
mkdir -p "$w"

# 1. valid configuration (production's, and the two test variants)
pw_good=test-smtp-$RANDOM-$RANDOM
printf '%s' "$pw_good" > "$w/good.pw"
printf '%s' "wrong-$pw_good" > "$w/bad.pw"
sed "s|@GOOD@|$w/good.pw|g" "$good" > "$w/good.yml"
sed "s|@BAD@|$w/bad.pw|g" "$bad" > "$w/bad.yml"
# amtool reads auth_password_file only when it sends: production's path
# need not exist here
check "amtool: production's configuration" amtool check-config "$prod"
check "amtool: the test configuration" amtool check-config "$w/good.yml"

# 2. the templates read only the shown fields
templates=$(jq -r '.receivers[] | (.email_configs // [])[] | .headers.Subject, .text, .html' "$prod")
allowed() {
  local ok=0 f
  for f in $(grep -o -E '\.(Labels|CommonLabels|GroupLabels)\.[A-Za-z_]+' <<< "$templates" | sed -E 's/^\.[A-Za-z]+\.//' | sort -u); do
    if ! grep -qw -- "$f" <<< "$shownLabels"; then echo "     label not allowed: $f"; ok=1; fi
  done
  for f in $(grep -o -E '\.(Annotations|CommonAnnotations)\.[A-Za-z_]+' <<< "$templates" | sed -E 's/^\.[A-Za-z]+\.//' | sort -u); do
    [ "$f" = summary ] || { echo "     annotation not allowed: $f"; ok=1; }
  done
  # whole maps (SortedPairs, Names, Values, range over them) and Alertmanager's
  # default templates print everything
  if grep -q -E 'SortedPairs|\.Names|\.Values|range +\.(Labels|Annotations|CommonLabels|CommonAnnotations|GroupLabels)|template +"|\.Remove' <<< "$templates"; then
    echo "     a template prints a whole map or a default template"; ok=1
  fi
  return $ok
}
check "templates read only: $shownLabels, summary" allowed
nohtml() { [ "$(jq -r '[.receivers[] | (.email_configs // [])[] | .html] | all(. == "")' "$prod")" = true ]; }
check "no HTML part (Alertmanager's default prints every label)" nohtml
# STARTTLS may be off only towards a smarthost on loopback (xty's Postfix,
# which sends onward over TLS only)
sendsresolved() { [ "$(jq -r '[.receivers[] | (.email_configs // [])[] | .send_resolved and (.require_tls or (.smarthost | test("^(127\\.0\\.0\\.1|localhost):")))] | all' "$prod")" = true ]; }
check "production: STARTTLS required (or the smarthost on loopback), resolved sent" sendsresolved
if [ -z "$smtpUser" ]; then
  nologin() { [ "$(jq -r --arg h "$smarthost" '[.receivers[] | (.email_configs // [])[] | (has("auth_username") or has("auth_password_file") | not) and .smarthost == $h] | all' "$prod")" = true ] && [[ $smarthost =~ ^(127\.0\.0\.1|localhost): ]]; }
  check "production: no SMTP login, smarthost $smarthost (loopback)" nologin
fi

# 3. rule annotations are fixed text
static_rules() {
  local f n
  n=0
  for f in $ruleFiles; do
    n=$((n + $(jq '[.groups[].rules[] | select(.alert) | .annotations // {} | to_entries[] | select(.value | contains("{{"))] | length' "$f")))
  done
  [ "$n" -eq 0 ]
}
check "rule annotations are fixed text (no {{)" static_rules

# 4-6. mail, for real, to a mailbox on loopback
auth=()
if [ -n "$smtpUser" ]; then
  htpasswd -nbB "$smtpUser" "$pw_good" > "$w/mailpit.auth"
  auth=(--smtp-auth-file "$w/mailpit.auth" --smtp-auth-allow-insecure)
fi
mailpit --smtp 127.0.0.1:1025 --listen 127.0.0.1:8025 --database "$w/mail.db" \
  "${auth[@]}" --disable-version-check > "$w/mailpit.log" 2>&1 &
alertmanager --config.file "$w/good.yml" --storage.path "$w/am1" \
  --web.listen-address 127.0.0.1:9093 --cluster.listen-address= --log.level=info > "$w/am1.log" 2>&1 &
if [ -n "$smtpUser" ]; then
  alertmanager --config.file "$w/bad.yml" --storage.path "$w/am2" \
    --web.listen-address 127.0.0.1:9094 --cluster.listen-address= --log.level=info > "$w/am2.log" 2>&1 &
fi
trap 'kill $(jobs -p) 2>/dev/null; wait 2>/dev/null' EXIT
up() { curl -sf "$1" > /dev/null; }
up2() { [ -z "$smtpUser" ] || up http://127.0.0.1:9094/-/ready; }
for _ in $(seq 60); do up http://127.0.0.1:8025/api/v1/messages && up http://127.0.0.1:9093/-/ready && up2 && break; sleep 0.5; done

now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
alert() { # NAME EXTRA_LABELS_JSON EXTRA_ANN_JSON
  jq -n --arg n "$1" --argjson l "$2" --argjson a "$3" --arg t "$now" \
    '{labels: ({alertname: $n, severity: "critical", service: "docxty"} + $l),
      annotations: ({summary: "docxty.net API does not answer (check alert)"} + $a), startsAt: $t}'
}
post() { # PORT ALERTS_JSON
  curl -sf -X POST -H 'Content-Type: application/json' --data-binary "$2" "http://127.0.0.1:$1/api/v2/alerts" > /dev/null
}
fired=$(jq -s . <(alert DocxtyApiDown '{"patient":"PHI-CANARY-LABEL","instance":"https://docxty.net/"}' '{"description":"PHI-CANARY-ANNOTATION"}') \
                <(alert Watchdog '{"severity":"none"}' '{}'))
check "alerts posted" post 9093 "$fired"
if [ -n "$smtpUser" ]; then
  check "alert posted to the wrong-password Alertmanager" post 9094 "$(jq -s . <(alert WrongPasswordCanary '{}' '{}'))"
fi

# group_wait is 30 s: wait for one mail per recipient
nrecip=$(wc -w <<< "$recipients")
for _ in $(seq 120); do
  n=$(curl -sf http://127.0.0.1:8025/api/v1/messages | jq '.total')
  [ "${n:-0}" -ge "$nrecip" ] && break
  sleep 1
done
sleep 5   # anything late (the Watchdog, the wrong password) would be here by now
msgs=$(curl -sf 'http://127.0.0.1:8025/api/v1/messages?limit=50')

one_each() {
  local r got
  for r in $recipients; do
    got=$(jq --arg r "$r" '[.messages[] | select(any(.To[]; .Address == $r))] | length' <<< "$msgs")
    [ "$got" -eq 1 ] || { echo "     $r got $got mails"; return 1; }
  done
  [ "$(jq '.total' <<< "$msgs")" -eq "$nrecip" ] || { echo "     total $(jq '.total' <<< "$msgs")"; return 1; }
}
check "one mail to each of: $recipients" one_each
from_ok() { [ "$(jq --arg u "$fromAddress" '[.messages[] | .From.Address == $u] | all' <<< "$msgs")" = true ]; }
check "from the sender ($fromAddress)" from_ok
# the envelope sender too: Postfix on xty takes no other
envelope_ok() {
  local id rp ok=0
  for id in $(jq -r '.messages[].ID' <<< "$msgs"); do
    rp=$(curl -sf "http://127.0.0.1:8025/api/v1/message/$id" | jq -r '.ReturnPath')
    [ "$rp" = "$fromAddress" ] || { echo "     return path: $rp"; ok=1; }
  done
  return $ok
}
check "envelope sender $fromAddress" envelope_ok
subj_ok() { [ "$(jq '[.messages[] | .Subject == "[xty] FIRING: DocxtyApiDown"] | all' <<< "$msgs")" = true ] || { jq -r '.messages[].Subject' <<< "$msgs" | sed 's/^/     subject: /'; return 1; }; }
check "subject: [xty] FIRING: DocxtyApiDown" subj_ok

# each mail as sent (headers, encoded body) and its text as decoded
raw_all=""
for id in $(jq -r '.messages[].ID' <<< "$msgs"); do
  raw_all+=$(curl -sf "http://127.0.0.1:8025/api/v1/message/$id/raw")
  raw_all+=$'\n'
  raw_all+=$(curl -sf "http://127.0.0.1:8025/api/v1/message/$id" | jq -r '.Text')
  raw_all+=$'\n'
done
body_has() { grep -qF -- "$1" <<< "$raw_all"; }
body_lacks() { ! grep -qF -- "$1" <<< "$raw_all"; }
check "text: the alert, its summary, service and target" \
  bash -c 'grep -qF "FIRING: DocxtyApiDown" <<< "$0" && grep -qF "docxty.net API does not answer (check alert)" <<< "$0" && grep -qF "service: docxty" <<< "$0" && grep -qF "target: https://docxty.net/" <<< "$0"' "$raw_all"
check "the canary label reaches no mail" body_lacks PHI-CANARY-LABEL
check "the canary annotation reaches no mail" body_lacks PHI-CANARY-ANNOTATION
check "the Watchdog reaches no one" body_lacks Watchdog
if [ -n "$smtpUser" ]; then
  check "with a wrong SMTP password nothing is delivered" body_lacks WrongPasswordCanary
  refused() { grep -q -i -E 'auth|535|credentials' "$w/am2.log"; }
  check "the wrong password was refused by the server (Alertmanager's log)" refused
fi
plain_only() { ! grep -qi 'Content-Type: text/html' <<< "$raw_all"; }
check "the mails are text only" plain_only

if [ "$bad_count" -ne 0 ]; then
  echo "--- alertmanager (good) log"; tail -20 "$w/am1.log"
  [ -z "$smtpUser" ] || { echo "--- alertmanager (wrong password) log"; tail -5 "$w/am2.log"; }
  echo "--- mailpit log"; tail -10 "$w/mailpit.log"
  echo "$bad_count check(s) failed"
  exit 1
fi
echo "all xty-alerts checks passed"
