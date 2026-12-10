# checks.xty-alerts: xty's Alertmanager configuration (xty-alerts.nix, as
# the xty host evaluates it) sends real mail, in the build sandbox, to a
# throwaway mailbox (mailpit on loopback) instead of its smarthost (xty's
# Postfix, checked by checks.xty-mail). Only what reaching mailpit needs is
# swapped: the smarthost (mailpit's port), STARTTLS (mailpit has no
# certificate) and, with an SMTP login, the password's file (a test
# password; mailpit refuses any other). Routes, receivers, recipients, the
# sender and the templates are production's. xty-alerts-check.sh says what
# is checked.
{ pkgs, xtyCfg }:
let
  lib = pkgs.lib;
  am = xtyCfg.services.prometheus.alertmanager;

  testConfig = passwordFile: am.configuration // {
    receivers = map (r: r // lib.optionalAttrs (r ? email_configs) {
      email_configs = map (e: e // {
        smarthost = "127.0.0.1:1025";
        require_tls = false;
      } // lib.optionalAttrs (e ? auth_password_file) {
        auth_password_file = passwordFile;
      }) r.email_configs;
    }) am.configuration.receivers;
  };

  good = pkgs.writeText "alertmanager-test.json" (builtins.toJSON (testConfig "@GOOD@"));
  bad = pkgs.writeText "alertmanager-test-bad.json" (builtins.toJSON (testConfig "@BAD@"));
  prod = pkgs.writeText "alertmanager-prod.json" (builtins.toJSON am.configuration);

  emailCfg = xtyCfg.xty.alerts.email;
in
pkgs.runCommand "xty-alerts-check" {
  nativeBuildInputs = [ am.package pkgs.mailpit pkgs.curl pkgs.jq pkgs.apacheHttpd pkgs.gnused pkgs.gnugrep pkgs.coreutils ];
  ruleFiles = lib.concatStringsSep " " (map toString xtyCfg.services.prometheus.ruleFiles);
  shownLabels = lib.concatStringsSep " " xtyCfg.xty.alerts.shownLabels;
  recipients = lib.concatStringsSep " " emailCfg.to;
  # empty: no SMTP login (xty's own Postfix)
  smtpUser = if emailCfg.user == null then "" else emailCfg.user;
  # the address in From: ("name <address>" or a bare address)
  fromAddress = let m = builtins.match ".*<([^>]+)>.*" emailCfg.from; in if m == null then emailCfg.from else lib.head m;
  smarthost = emailCfg.smarthost;
  inherit good bad prod;
} ''
  export HOME=$TMPDIR
  bash ${./xty-alerts-check.sh}
  touch $out
''
