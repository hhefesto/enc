#!/usr/bin/env bash
# What checks.xty-mail checks (xty-mail-check.nix gives the files and the
# expected values in the environment). A line per check; exits 1 when one
# failed.
#
#   1. Postfix reads production's main.cf and master.cf without a warning
#      (no unknown or misspelt parameter)
#   2. it listens on 127.0.0.1 only, takes mail from loopback only, has no
#      listener but smtp, and no one may hand it mail with sendmail
#   3. it delivers nothing on xty, and sends only over TLS, as $hostname
#   4. its tables: the senders and recipients xty.mail names are taken, no
#      other; hhefesto.dev's mail (bounces) is discarded, no other domain's
#   5. its milter is OpenDKIM's socket
#   6. the DKIM key in the repo is an RSA key of 2048 bits, the record's p=
#   7. OpenDKIM, on production's configuration (with a throwaway key),
#      signs an alert mail as d=$domain s=$dkimSelector, rsa-sha256,
#      relaxed/relaxed, From oversigned; the signature verifies against a
#      record written as production's (its p= the throwaway key's); a
#      changed body or From: no longer verifies
set -uo pipefail
bad_count=0
check() { # WHAT COMMAND...
  local what=$1; shift
  if "$@"; then echo "ok   $what"; else echo "FAIL $what"; bad_count=$((bad_count + 1)); fi
}
w=$TMPDIR/w
mkdir -p "$w/conf"
cp "$mainCf" "$w/conf/main.cf"
cp "$masterCf" "$w/conf/master.cf"
pc() { postconf -c "$w/conf" "$@"; }
is() { # PARAM EXPECTED
  local got
  got=$(pc -h "$1" 2>&1)
  [ "$got" = "$2" ] || { echo "     $1 = '$got' (expected '$2')"; return 1; }
}

# 1. read as Postfix reads it
pc -n > "$w/n.txt" 2> "$w/n.err"
pc -M > "$w/M.txt" 2>> "$w/n.err"
nowarn() { [ ! -s "$w/n.err" ] || { sed 's/^/     /' "$w/n.err"; return 1; }; }
check "postconf reads main.cf and master.cf without a warning" nowarn

# 2. who can reach it
check "inet_interfaces = loopback-only" is inet_interfaces loopback-only
check "inet_protocols = ipv4" is inet_protocols ipv4
check "mynetworks = 127.0.0.0/8" is mynetworks 127.0.0.0/8
check "smtpd_client_restrictions: loopback, else reject" is smtpd_client_restrictions "permit_mynetworks, reject"
check "smtpd_relay_restrictions: loopback, else reject" is smtpd_relay_restrictions "permit_mynetworks, reject"
check "authorized_submit_users empty: no one may use sendmail" is authorized_submit_users ""
listeners() {
  local inet
  inet=$(awk '$2 == "inet" { print $1 }' "$w/M.txt" | sort | tr '\n' ' ')
  [ "$inet" = "smtp " ] || { echo "     inet services: $inet"; return 1; }
}
check "master.cf: one inet service, smtp (bound by inet_interfaces)" listeners

# 3. delivery
check "mydestination empty: nothing is delivered on xty" is mydestination ""
check "local_transport refuses" is local_transport "error:xty receives no mail"
check "smtp_tls_security_level = encrypt" is smtp_tls_security_level encrypt
check "myhostname = $hostname" is myhostname "$hostname"
check "myorigin = $domain" is myorigin "$domain"

# 4. the tables. postmap can't run here (Postfix wants three unprivileged
# users, each with a group of its own; the sandbox has two), so each table
# is held to exactly its lines: a texthash table is a key and a value per
# line, looked up by the whole key, so what isn't a line is refused.
# smtpd looks a sender or recipient up as the whole address, then its
# domain, then its local part with @: no line names a domain or a local
# part alone.
table_of() { # PARAM -> the file of the texthash table it names
  pc -h "$1" | grep -o 'texthash:/nix/store/[^ ,]*' | head -1 | sed 's/^texthash://'
}
exactly() { # FILE LINE... : the table's lines, as key and value, are these
  local f=$1; shift
  [ -n "$f" ] && [ -f "$f" ] || { echo "     no table"; return 1; }
  local got want
  got=$(awk 'NF && $1 !~ /^#/ { print $1, $2 }' "$f" | sort)
  want=$(printf '%s\n' "$@" | sort)
  [ "$got" = "$want" ] || { echo "     table: $(tr '\n' '|' <<< "$got")"; echo "     wanted: $(tr '\n' '|' <<< "$want")"; return 1; }
}
ok_lines() { local a; for a in "$@"; do echo "$a OK"; done; }
mapfile -t sender_lines < <(ok_lines $senders)
mapfile -t recipient_lines < <(ok_lines $recipients)
check "sender table: exactly $senders" exactly "$(table_of smtpd_sender_restrictions)" "${sender_lines[@]}"
check "recipient table: exactly $recipients" exactly "$(table_of smtpd_recipient_restrictions)" "${recipient_lines[@]}"
nodomain() { ! awk '{ print $1 }' "$(table_of "$1")" | grep -q -v '.@.'; }
check "no sender line is a domain or a local part alone" nodomain smtpd_sender_restrictions
check "no recipient line is a domain or a local part alone" nodomain smtpd_recipient_restrictions
check "sender check then reject" bash -c '[[ $0 == "check_sender_access texthash:"*", reject" ]]' "$(pc -h smtpd_sender_restrictions)"
check "recipient check then reject" bash -c '[[ $0 == "check_recipient_access texthash:"*", reject" ]]' "$(pc -h smtpd_recipient_restrictions)"
check "transport: exactly $domain and its subdomains discarded (bounces)" exactly "$(table_of transport_maps)" "$domain discard:" ".$domain discard:"
fromdomain() { [[ $alertFrom == *"@$domain>"* || $alertFrom == *"@$domain" ]]; }
check "the alerts' From ($alertFrom) is at $domain" fromdomain

# 5. the milter
sock=${dkimSocket#local:}
check "smtpd_milters = OpenDKIM's socket" is smtpd_milters "unix:$sock"
check "non_smtpd_milters = OpenDKIM's socket" is non_smtpd_milters "unix:$sock"
check "milter_default_action = accept (unsigned beats unsent)" is milter_default_action accept

# 6. the key in the repo
p=$(tr -d '\n' < "$publicKeyFile")
rsa2048() { base64 -d <<< "$p" | openssl pkey -pubin -inform DER -text -noout 2>&1 | grep -q 'Public-Key: (2048 bit)'; }
check "secrets/xty-dkim.public is an RSA key of 2048 bits" rsa2048
check "the DKIM record is v=DKIM1; k=rsa; p=<that key>" bash -c '[ "$0" = "v=DKIM1; k=rsa; p=$1" ]' "$dkimRecord" "$p"

# 7. OpenDKIM signs, the record verifies
cd "$w"
opendkim-genkey -b 2048 -d "$domain" -s "$dkimSelector" -D "$w" > /dev/null 2>&1
chmod 600 "$w/$dkimSelector.private"
tp=$(openssl pkey -in "$w/$dkimSelector.private" -pubout -outform DER 2>/dev/null | base64 -w0)
printf '%s %s\n' "$dkimSelector._domainkey.$domain" "${dkimRecord%%p=*}p=$tp" > "$w/keys.txt"
printf 'Mode v\nTestPublicKeys %s/keys.txt\n' "$w" > "$w/verify.conf"
crlf() { sed 's/$/\r/'; }
printf '%s\n' "From: $alertFrom" "To: ${recipients%% *}" "Subject: [xty] FIRING: DocxtyApiDown" \
  "Date: Wed, 09 Dec 2026 19:40:00 -0600" "Message-Id: <check.1@$hostname>" "" \
  "FIRING: DocxtyApiDown" "docxty.net API does not answer (check alert)" | crlf > "$w/msg.eml"
opendkim -x "$dkimConf" -d "$dkimDomains" -s "$dkimSelector" -k "$w/$dkimSelector.private" -t "$w/msg.eml" > "$w/sign.out" 2>&1
signed() { grep -q '^DKIM-Signature:' "$w/sign.out" || { sed 's/^/     /' "$w/sign.out"; return 1; }; }
check "OpenDKIM (production's configuration) signs" signed
tail -n +2 "$w/sign.out" | crlf > "$w/sig.hdr"
cat "$w/sig.hdr" "$w/msg.eml" > "$w/signed.eml"
sig=$(tr -d '\r\n\t ' < "$w/sig.hdr")
tag() { grep -q -- "$1" <<< "$sig" || { echo "     no $1 in: $sig"; return 1; }; }
check "d=$domain" tag ";d=$domain;"
check "s=$dkimSelector" tag ";s=$dkimSelector;"
check "a=rsa-sha256" tag ";a=rsa-sha256;"
check "c=relaxed/relaxed" tag ";c=relaxed/relaxed;"
oversigned() { [ "$(grep -o 'h=[^;]*' <<< "$sig" | tr ':' '\n' | grep -c -i '^\(h=\)\?from$')" -ge 2 ]; }
check "From oversigned (h= names it twice)" oversigned
verify() { opendkim -x "$w/verify.conf" -t "$1" 2>&1; }
verifies() { verify "$w/signed.eml" | grep -q 'verification (.*) succeeded' || { verify "$w/signed.eml" | sed 's/^/     /'; return 1; }; }
check "the signature verifies against the record" verifies
sed 's/^FIRING: DocxtyApiDown\r$/FIRING: SomethingElse\r/' "$w/signed.eml" > "$w/body.eml"
sed 's/^From: .*\r$/From: someone <someone@example.com>\r/' "$w/signed.eml" > "$w/from.eml"
changed() { ! cmp -s "$1" "$w/signed.eml" && ! verify "$1" | grep -q 'succeeded'; }
check "a changed body no longer verifies" changed "$w/body.eml"
check "a changed From: no longer verifies" changed "$w/from.eml"

if [ "$bad_count" -ne 0 ]; then
  echo "--- postconf -n"; cat "$w/n.txt"
  echo "$bad_count check(s) failed"
  exit 1
fi
echo "all xty-mail checks passed"
