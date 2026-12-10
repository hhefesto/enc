#!/usr/bin/env bash
# Mutants of checks.xty-alerts: each is production's Alertmanager
# configuration with one thing made wrong, run through xty-alerts-check.sh;
# each must fail it (else the check would not notice that mistake).
#
#   xty-alerts-mutants.sh ENV_JSON
#
# ENV_JSON: the check's inputs (good, bad, prod, ruleFiles, shownLabels,
# recipients, smtpUser), as `nix derivation show` gives them.
# alertmanager, amtool, mailpit, htpasswd, jq and curl on PATH.
set -uo pipefail
env_json=$1
here=$(cd "$(dirname "$0")" && pwd)
get() { jq -r ".$1" "$env_json"; }
export ruleFiles shownLabels recipients smtpUser
ruleFiles=$(get ruleFiles) shownLabels=$(get shownLabels) recipients=$(get recipients) smtpUser=$(get smtpUser)

mutant() { # NAME JQ_FILTER_ON_EACH_EMAIL_CONFIG
  local name=$1 f=$2 d
  d=$(mktemp -d)
  for k in good bad prod; do
    jq "(.receivers[] | select(.email_configs) | .email_configs[]) |= ($f)" "$(get $k)" > "$d/$k.json"
  done
  if TMPDIR=$d good=$d/good.json bad=$d/bad.json prod=$d/prod.json bash "$here/xty-alerts-check.sh" > "$d/out" 2>&1; then
    echo "SURVIVED $name"; return 1
  else
    echo "killed   $name: $(grep -m3 '^FAIL' "$d/out" | sed 's/^FAIL //' | paste -sd ';')"
  fi
}
survivors=0
mutant "the text shows a label nobody vetted" '.text |= sub("\\{\\{ \\.Annotations\\.summary \\}\\}"; "{{ .Annotations.summary }} {{ .Labels.patient }}")' || survivors=$((survivors + 1))
mutant "the text shows every annotation" '.text += "\n{{ range .Alerts }}{{ .Annotations.SortedPairs }}{{ end }}"' || survivors=$((survivors + 1))
mutant "Alertmanager's default HTML" 'del(.html)' || survivors=$((survivors + 1))
mutant "STARTTLS not required" '.require_tls = false' || survivors=$((survivors + 1))
mutant "one recipient dropped" 'if .to == "daniel.herrera.rendon@gmail.com" then .to = "nobody@example.invalid" else . end' || survivors=$((survivors + 1))
echo "$survivors mutant(s) survived"
[ "$survivors" -eq 0 ]
