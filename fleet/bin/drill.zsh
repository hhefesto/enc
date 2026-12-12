#!/usr/bin/env zsh
# The failover drill on the rehearsal boxes, in spec/Model.bend's order:
# fence the primary through the OVH API, and promote the standby only once
# the API says the primary is SHUTOFF (Duo.promote_b: no fence, no
# promotion).  Then start the old primary again and check its PostgreSQL
# stayed down (no second primary after a reboot).
#
# usage: bin/drill.zsh <primary-ip> <primary-instance-id> <standby-ip>
emulate -L zsh
set -u
zmodload zsh/datetime
cd ${0:A:h}/..
P=$1 PID=$2 SB=$3
S() { ssh -o BatchMode=yes -o ConnectTimeout=5 -o UserKnownHostsFile=run/kh-nixos "$@" }
q() { S root@$1 "sudo -u postgres psql -XAtc \"$2\"" }
api() { bin/ovh.zsh "$@" }
status() { api GET "/cloud/project/{project}/instance/$PID" | head -1 | jq -r .status }
say() { printf '%6.1fs  %s\n' $(( EPOCHREALTIME - t0 )) "$*" }

[[ $(q $P "select pg_is_in_recovery()") == f ]] || { print -u2 "$P is not a primary"; exit 1 }
[[ $(q $SB "select pg_is_in_recovery()") == t ]] || { print -u2 "$SB is not a standby"; exit 1 }
q $P "insert into drill(note) select 'drill' from generate_series(1,500)" >/dev/null
last=$(q $P "insert into drill(note) values ('last-before-fence') returning id" | head -1)
rows=$(q $P "select count(*) from drill")

t0=$EPOCHREALTIME
say "primary's last committed id: $last; fencing $PID"
api POST "/cloud/project/{project}/instance/$PID/stop" | tail -1 | grep -q 'HTTP 200' || { say "stop refused: no promotion"; exit 1 }
st=
for i in {1..60}; do
  st=$(status)
  [[ $st == SHUTOFF ]] && break
  sleep 2
done
if [[ $st != SHUTOFF ]]; then
  say "the API says $st, not SHUTOFF: no promotion"
  exit 1
fi
say "fenced (SHUTOFF)"
q $SB "select pg_promote(true, 60)" >/dev/null
say "promoted: in recovery $(q $SB "select pg_is_in_recovery()")"
first=$(q $SB "insert into drill(note) values ('first-after-failover') returning id" | head -1)
say "writable: id $first"
say "rows committed on the old primary: $rows; on the new one up to id $last: $(q $SB "select count(*) from drill where id <= $last")"

api POST "/cloud/project/{project}/instance/$PID/start" | tail -1 >/dev/null
for i in {1..60}; do S root@$P true 2>/dev/null && break; sleep 3; done
say "old primary back up: postgresql $(S root@$P 'systemctl is-active postgresql')"
