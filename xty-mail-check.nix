# checks.xty-mail: xty's send-only mail (xty-mail.nix), as the xty host
# evaluates it, in the build sandbox. Postfix can't run here (its master
# runs as root, and postmap wants users the sandbox lacks), so its files
# are checked as postconf reads them and its tables line by line; OpenDKIM
# runs for real, on production's
# configuration with a throwaway key in place of agenix's.
# xty-mail-check.sh says what is checked. $out/dns-records.json is
# xty.mail.dnsRecords, what must be published before a mail can arrive.
{ pkgs, xtyCfg }:
let
  lib = pkgs.lib;
  mail = xtyCfg.xty.mail;
  dkim = xtyCfg.services.opendkim;

  # production's main.cf and master.cf: the store files postfix-setup links
  # into /var/lib/postfix/conf (the match drops the string's context; the
  # script's is put back, so the sandbox has them)
  setup = xtyCfg.systemd.services.postfix-setup.script;
  confFile = name:
    let m = builtins.match ".*ln -sf (/nix/store/[a-z0-9]{32}-postfix-${name}\\.cf) .*" setup;
    in if m == null then throw "xty-mail-check: no ${name}.cf in postfix-setup" else lib.addContextFrom setup (lib.head m);
in
pkgs.runCommand "xty-mail-check" {
  nativeBuildInputs = [ pkgs.postfix pkgs.opendkim pkgs.openssl pkgs.jq pkgs.gnused pkgs.gnugrep pkgs.coreutils ];
  mainCf = confFile "main";
  masterCf = confFile "master";
  dkimConf = dkim.configFile;
  dkimDomains = dkim.domains;
  dkimSelector = dkim.selector;
  dkimSocket = dkim.socket;
  dkimRecord = mail.dkim.record;
  publicKeyFile = ./secrets/xty-dkim.public;
  hostname = mail.hostname;
  domain = mail.domain;
  senders = lib.concatStringsSep " " mail.senders;
  recipients = lib.concatStringsSep " " mail.recipients;
  alertFrom = xtyCfg.xty.alerts.email.from;
  dnsRecords = builtins.toJSON mail.dnsRecords;
  passAsFile = [ "dnsRecords" ];
} ''
  export HOME=$TMPDIR
  bash ${./xty-mail-check.sh}
  mkdir -p $out
  jq . "$dnsRecordsPath" > $out/dns-records.json
''
