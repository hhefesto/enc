# Where xty's alerts go (the user, 12-09: "Alerts have nowhere to go yet: no
# channel receives them. wire something up. I want notifications to my emails
# (both hhefesto@rdataa.com and daniel.herrera.rendon@gmail.com) and start the
# work for signal or whatsapp or sms notifications (preference in that order,
# but just one to start and email first and then cellphone notification)").
#
# Prometheus (xty-observability.nix) sends every alert to Alertmanager
# (xty-dashboards.nix); this module is Alertmanager's routing:
#
#   Watchdog (always firing)  -> "null": nothing is sent
#   every other alert         -> "email": one mail to each address in
#                                xty.alerts.email.to, through the smarthost:
#                                xty's own Postfix on loopback
#                                (xty-mail.nix: no login, TLS onward), or an
#                                SMTP account (STARTTLS required)
#                             -> "signal" too, once xty.alerts.signal.enable
#
# What an alert message may say: its status, its alertname, the rule's
# summary (a fixed text written in xty-observability.nix, never a metric's
# value), and the labels service, severity, host and instance (a probed
# site's URL). Nothing else of an alert is ever written into a message:
# Alertmanager's default templates, which print every label and annotation,
# are replaced (html off, text below), so a label nobody vetted can't reach a
# mailbox. No rule on xty reads docxty's data, its logs or its database, so
# no alert has patient data to carry; checks.xty-alerts sends an alert with
# a canary label and a canary annotation and checks neither reaches a mail
# or a Signal message.
#
# With an SMTP account (xty.alerts.email.user), its password is never in the
# store or in this repo: Alertmanager runs as a DynamicUser, so systemd hands
# it the file (LoadCredential) from agenix's decrypted copy, and Alertmanager
# reads it at /run/credentials/alertmanager.service/smtp-password
# (auth_password_file). xty's own Postfix needs no login: it takes mail
# from loopback only, and only from alerts@ to the alert addresses.
# STARTTLS may be off only towards a smarthost on loopback.
{ config, lib, pkgs, ... }:
let
  cfg = config.xty.alerts;

  credDir = "/run/credentials/alertmanager.service";

  # The only fields a message may show (see above). checks.xty-alerts
  # refuses a template that reads any other.
  shownLabels = [ "alertname" "service" "severity" "host" "instance" ];

  subject = ''[xty] {{ if eq .Status "firing" }}FIRING{{ else }}RESOLVED{{ end }}: {{ .CommonLabels.alertname }}{{ if gt (len .Alerts) 1 }} ({{ len .Alerts }}){{ end }}'';

  text = ''
    {{ range .Alerts }}{{ if eq .Status "firing" }}FIRING{{ else }}RESOLVED{{ end }}: {{ .Labels.alertname }}
    {{ .Annotations.summary }}
    service: {{ or .Labels.service "-" }}  host: {{ or .Labels.host "-" }}  severity: {{ or .Labels.severity "-" }}
    {{ if .Labels.instance }}target: {{ .Labels.instance }}
    {{ end }}since: {{ .StartsAt.Format "2006-01-02 15:04 MST" }}{{ if eq .Status "resolved" }}  until: {{ .EndsAt.Format "2006-01-02 15:04 MST" }}{{ end }}

    {{ end }}Alertmanager: ${cfg.externalUrl}
    Grafana: ${cfg.grafanaUrl}
  '';

  loopbackSmarthost = lib.hasPrefix "127.0.0.1:" cfg.email.smarthost || lib.hasPrefix "localhost:" cfg.email.smarthost;

  emailConfig = to: {
    inherit to;
    from = cfg.email.from;
    smarthost = cfg.email.smarthost;
    hello = cfg.email.hello;
    require_tls = cfg.email.requireTls;
  } // lib.optionalAttrs (cfg.email.user != null) {
    auth_username = cfg.email.user;
    auth_password_file = "${credDir}/smtp-password";
  } // {
    send_resolved = true;
    headers.Subject = subject;
    # Alertmanager's default HTML prints every label and annotation: off.
    html = "";
    inherit text;
  };

  receivers =
    [ { name = "null"; } ]
    ++ lib.optional cfg.email.enable {
      name = "email";
      email_configs = map emailConfig cfg.email.to;
    }
    ++ lib.optional cfg.signal.enable {
      name = "signal";
      webhook_configs = [ {
        url = "http://127.0.0.1:${toString cfg.signal.port}/alert";
        send_resolved = true;
        # the adapter reads only the fields above, and at most this many
        max_alerts = 10;
      } ];
    };

  # Every alert but the Watchdog goes to email, and to Signal too once it is
  # on (continue: the next route sees it as well).
  sinkRoutes =
    lib.optional cfg.email.enable { receiver = "email"; continue = true; }
    ++ lib.optional cfg.signal.enable { receiver = "signal"; continue = true; };
in
{
  options.xty.alerts = {
    shownLabels = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = shownLabels;
      readOnly = true;
      internal = true;
      description = "The labels a message may show (checks.xty-alerts holds the templates to it).";
    };
    externalUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://prometheus.hhefesto.dev/alertmanager/";
      description = "Alertmanager's page, linked from each message.";
    };
    grafanaUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://prometheus.hhefesto.dev/grafana/d/xty";
      description = "The xty dashboard, linked from each message.";
    };

    email = {
      enable = lib.mkEnableOption "alerts by email";
      to = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        description = "Each address gets its own copy (a failure to one does not stop the other).";
      };
      from = lib.mkOption {
        type = lib.types.str;
        description = "The From: address, and the envelope sender (an SMTP account, such as Gmail's, sends only as itself or an alias of it).";
      };
      user = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "The SMTP login; null: none (xty's own Postfix on loopback).";
      };
      passwordFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = ''
          The SMTP password's file on the host (an agenix secret's path): given
          to Alertmanager by systemd's LoadCredential, never put in the store.
          Set exactly when user is.
        '';
      };
      smarthost = lib.mkOption {
        type = lib.types.str;
        default = "smtp.gmail.com:587";
        description = "host:port of the SMTP server (587: STARTTLS).";
      };
      hello = lib.mkOption {
        type = lib.types.str;
        default = "xty";
        description = "The name Alertmanager greets the SMTP server with.";
      };
      requireTls = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Refuse to send unless the connection is upgraded to TLS (STARTTLS). Off only towards a smarthost on loopback (xty's own Postfix, which sends onward over TLS only; checks.xty-alerts' mailbox).";
      };
    };

    signal = {
      enable = lib.mkEnableOption "alerts by Signal (alert-signal.bend, through signal-cli)";
      port = lib.mkOption {
        type = lib.types.port;
        default = 9097;
        description = "Loopback port the adapter listens on for Alertmanager's webhook.";
      };
      account = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "The Signal account (a phone number, +52...) signal-cli is registered as, in its state directory.";
      };
      to = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Signal recipients (phone numbers).";
      };
      package = lib.mkOption {
        type = lib.types.nullOr lib.types.package;
        default = null;
        description = "alert-signal (alert-signal.nix).";
      };
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = cfg.signal.enable -> (cfg.signal.account != "" && cfg.signal.to != [ ] && cfg.signal.package != null);
          message = "xty.alerts.signal needs an account, recipients and the alert-signal package";
        }
        {
          assertion = cfg.email.enable -> ((cfg.email.user == null) == (cfg.email.passwordFile == null));
          message = "xty.alerts.email: a login (user) and its passwordFile, or neither";
        }
        {
          assertion = cfg.email.enable -> (cfg.email.requireTls || loopbackSmarthost);
          message = "xty.alerts.email: STARTTLS may be off only towards a smarthost on loopback";
        }
        {
          assertion = cfg.email.enable -> (cfg.email.user != null || loopbackSmarthost);
          message = "xty.alerts.email: without a login, the smarthost must be on loopback (xty's own Postfix)";
        }
      ];

      services.prometheus.alertmanager.configuration = {
        route = {
          receiver = if cfg.email.enable then "email" else "null";
          group_by = [ "alertname" "service" ];
          group_wait = "30s";
          group_interval = "5m";
          repeat_interval = "12h";
          routes =
            # the Watchdog only shows that Prometheus reaches Alertmanager:
            # it fires always, so it never sends anything
            [ { receiver = "null"; matchers = [ ''alertname="Watchdog"'' ]; } ]
            ++ sinkRoutes;
        };
        inherit receivers;
      };
    }

    (lib.mkIf (cfg.email.enable && cfg.email.passwordFile != null) {
      systemd.services.alertmanager.serviceConfig.LoadCredential = [ "smtp-password:${cfg.email.passwordFile}" ];
    })

    (lib.mkIf cfg.signal.enable {
      # The adapter: Alertmanager's webhook in, one signal-cli send out per
      # notification (alert-signal.bend). signal-cli's keys live in its own
      # state directory, made by `signal-cli -a ACCOUNT register` (or link)
      # by hand once.
      systemd.services.alert-signal = {
        description = "Alertmanager -> Signal (alert-signal.bend)";
        wantedBy = [ "multi-user.target" ];
        after = [ "network-online.target" ];
        wants = [ "network-online.target" ];
        environment = {
          ALERT_SIGNAL_PORT = toString cfg.signal.port;
          ALERT_SIGNAL_ACCOUNT = cfg.signal.account;
          ALERT_SIGNAL_TO = lib.concatStringsSep "," cfg.signal.to;
          ALERT_SIGNAL_CLI = "${pkgs.signal-cli}/bin/signal-cli";
          ALERT_SIGNAL_CONFIG = "/var/lib/alert-signal";
          BEND_NO_TELEMETRY = "1";
        };
        serviceConfig = {
          ExecStart = "${cfg.signal.package}/bin/alert-signal";
          DynamicUser = true;
          StateDirectory = "alert-signal";
          StateDirectoryMode = "0700";
          Restart = "on-failure";
          RestartSec = "5s";
          NoNewPrivileges = true;
          PrivateTmp = true;
          PrivateDevices = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          CapabilityBoundingSet = "";
          RestrictAddressFamilies = [ "AF_UNIX" "AF_INET" "AF_INET6" ];
          MemoryMax = "384M";
          OOMScoreAdjust = 300;
        };
      };
    })
  ];
}
