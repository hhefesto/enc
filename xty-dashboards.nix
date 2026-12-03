# Grafana and a dummy Alertmanager for xty's Prometheus (the user, 12-02:
# "Add Grafana and a dummy alertmanager").
#
# Both bind to 127.0.0.1 only and are served by nginx under the same HTTPS
# site and the same basic-auth login as Prometheus (xty-observability.nix):
#
#   https://prometheus.hhefesto.dev/              Prometheus
#   https://prometheus.hhefesto.dev/grafana/      Grafana (dashboard "xty")
#   https://prometheus.hhefesto.dev/alertmanager/ Alertmanager
#
# Grafana trusts nginx's login (auth.proxy): nginx sets X-WEBAUTH-USER to
# the basic-auth user and overwrites whatever the client sent, and Grafana
# only listens on loopback, so no one can reach it without that login.
#
# Alertmanager is "dummy": Prometheus sends it every alert, it groups them
# and shows them, and its only receiver ("null") sends nothing. A real
# receiver (email, Telegram, a webhook) replaces "null" later. The cluster
# (gossip) port is off: one instance, nothing to gossip with. A Watchdog
# alert always fires, so the whole path Prometheus -> Alertmanager is seen
# to work.
{ config, pkgs, lib, ... }:
let
  host = "prometheus.hhefesto.dev";
  grafanaPort = 3030;
  alertmanagerPort = 9093;

  # The "xty" dashboard, provisioned (read from the store; edits made in
  # the UI are not kept across restarts: change it here).
  panel = id: title: type: pos: unit: targets: extra: lib.recursiveUpdate {
    inherit id title type;
    gridPos = pos;
    datasource = { type = "prometheus"; uid = "prometheus"; };
    fieldConfig.defaults.unit = unit;
    targets = lib.imap0 (i: t: {
      refId = builtins.elemAt [ "A" "B" "C" "D" ] i;
      datasource = { type = "prometheus"; uid = "prometheus"; };
      expr = t.expr;
      legendFormat = t.legend or "";
    }) targets;
  } extra;

  dashboard = {
    uid = "xty";
    title = "xty";
    tags = [ "xty" ];
    timezone = "browser";
    refresh = "30s";
    time = { from = "now-6h"; to = "now"; };
    schemaVersion = 39;
    panels = [
      (panel 1 "Availability, last 1h" "stat" { x = 0; y = 0; w = 24; h = 5; } "percentunit"
        [ { expr = "avg by (service) (avg_over_time(probe_success[1h]))"; legend = "{{service}}"; } ]
        { fieldConfig.defaults = {
            min = 0; max = 1; decimals = 2;
            thresholds = { mode = "absolute"; steps = [
              { color = "red"; value = null; }
              { color = "orange"; value = 0.99; }
              { color = "green"; value = 0.999; }
            ]; };
          };
          options.colorMode = "background"; })
      (panel 2 "Probe success (1 = up)" "timeseries" { x = 0; y = 5; w = 12; h = 8; } "none"
        [ { expr = "min by (service) (probe_success)"; legend = "{{service}}"; } ] { })
      (panel 3 "Probe duration" "timeseries" { x = 12; y = 5; w = 12; h = 8; } "s"
        [ { expr = "max by (service) (probe_duration_seconds)"; legend = "{{service}}"; }
          { expr = "directo:probe_duration_seconds:p99_5m"; legend = "directo p99 (SLO < 0.5s)"; } ] { })
      (panel 4 "CPU busy" "timeseries" { x = 0; y = 13; w = 8; h = 7; } "percentunit"
        [ { expr = ''1 - avg(rate(node_cpu_seconds_total{mode="idle"}[5m]))''; legend = "cpu"; } ]
        { fieldConfig.defaults = { min = 0; max = 1; }; })
      (panel 5 "Memory available" "timeseries" { x = 8; y = 13; w = 8; h = 7; } "percentunit"
        [ { expr = "node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes"; legend = "available (alert < 15%)"; } ]
        { fieldConfig.defaults = { min = 0; max = 1; }; })
      (panel 6 "Disk used" "timeseries" { x = 16; y = 13; w = 8; h = 7; } "percentunit"
        [ { expr = ''1 - node_filesystem_avail_bytes{mountpoint=~"/|/boot"} / node_filesystem_size_bytes{mountpoint=~"/|/boot"}''; legend = "{{mountpoint}} (alert > 80%)"; } ]
        { fieldConfig.defaults = { min = 0; max = 1; }; })
      (panel 7 "Alerts firing (Watchdog always)" "stat" { x = 0; y = 20; w = 6; h = 5; } "none"
        [ { expr = ''count(ALERTS{alertstate="firing"}) or vector(0)''; legend = "firing"; } ] { })
      (panel 8 "Failed systemd units" "stat" { x = 6; y = 20; w = 6; h = 5; } "none"
        [ { expr = ''count(systemd_unit_state{state="failed"} == 1) or vector(0)''; legend = "failed"; } ] { })
      (panel 9 "directo backup age" "stat" { x = 12; y = 20; w = 6; h = 5; } "s"
        [ { expr = "time() - directo_backup_primary_success_seconds"; legend = "primary (alert > 26h)"; }
          { expr = "time() - directo_backup_mirror_success_seconds"; legend = "delfos mirror (alert > 7d)"; } ] { })
      (panel 10 "TLS cert, days left (min)" "stat" { x = 18; y = 20; w = 6; h = 5; } "d"
        [ { expr = "min((probe_ssl_earliest_cert_expiry - time()) / 86400)"; legend = "days"; } ] { })
    ];
  };
  dashboards = pkgs.writeTextDir "xty.json" (builtins.toJSON dashboard);

  watchdogRules = pkgs.writeText "xty-watchdog.yml" (builtins.toJSON {
    groups = [ {
      name = "watchdog";
      rules = [ {
        alert = "Watchdog";
        expr = "vector(1)";
        labels.severity = "none";
        annotations.summary = "Always firing: shows that Prometheus reaches Alertmanager.";
      } ];
    } ];
  });
in
{
  age.secrets.grafana-secret-key = {
    file = ./secrets/grafana-secret-key.age;
    owner = "grafana";
    group = "grafana";
    mode = "0400";
  };

  services.prometheus = {
    ruleFiles = [ watchdogRules ];

    alertmanagers = [ {
      path_prefix = "/alertmanager/";
      static_configs = [ { targets = [ "127.0.0.1:${toString alertmanagerPort}" ]; } ];
    } ];

    scrapeConfigs = [
      {
        job_name = "alertmanager";
        metrics_path = "/alertmanager/metrics";
        static_configs = [ { targets = [ "127.0.0.1:${toString alertmanagerPort}" ]; } ];
      }
      {
        job_name = "grafana";
        # Grafana serves from /grafana/ (serve_from_sub_path): its /metrics
        # answers 301 to https://prometheus.hhefesto.dev/grafana/metrics, and
        # Prometheus, following it, met nginx's basic auth (401). Scrape the
        # sub-path on loopback directly.
        metrics_path = "/grafana/metrics";
        static_configs = [ { targets = [ "127.0.0.1:${toString grafanaPort}" ]; } ];
      }
    ];

    alertmanager = {
      enable = true;
      listenAddress = "127.0.0.1";
      port = alertmanagerPort;
      webExternalUrl = "https://${host}/alertmanager/";
      extraFlags = [ "--cluster.listen-address=" ];
      configuration = {
        route = {
          receiver = "null";
          group_by = [ "alertname" "service" ];
          group_wait = "30s";
          group_interval = "5m";
          repeat_interval = "12h";
        };
        receivers = [ { name = "null"; } ];
      };
    };
  };

  services.grafana = {
    enable = true;
    settings = {
      server = {
        http_addr = "127.0.0.1";
        http_port = grafanaPort;
        domain = host;
        root_url = "https://${host}/grafana/";
        serve_from_sub_path = true;
        enforce_domain = false;
      };
      security = {
        secret_key = "$__file{${config.age.secrets.grafana-secret-key.path}}";
        cookie_secure = true;
        disable_gravatar = true;
      };
      "auth.proxy" = {
        enabled = true;
        header_name = "X-WEBAUTH-USER";
        header_property = "username";
        auto_sign_up = true;
        whitelist = "127.0.0.1";
      };
      auth.disable_login_form = true;
      "auth.basic".enabled = false;
      "auth.anonymous".enabled = false;
      users = {
        allow_sign_up = false;
        auto_assign_org_role = "Admin";
      };
      analytics = {
        reporting_enabled = false;
        check_for_updates = false;
        check_for_plugin_updates = false;
      };
      metrics.enabled = true;
    };
    provision = {
      enable = true;
      datasources.settings = {
        apiVersion = 1;
        datasources = [
          {
            name = "Prometheus";
            type = "prometheus";
            uid = "prometheus";
            url = "http://127.0.0.1:${toString config.services.prometheus.port}";
            isDefault = true;
          }
          {
            name = "Alertmanager";
            type = "alertmanager";
            uid = "alertmanager";
            url = "http://127.0.0.1:${toString alertmanagerPort}/alertmanager";
            jsonData.implementation = "prometheus";
          }
        ];
      };
      dashboards.settings = {
        apiVersion = 1;
        providers = [ {
          name = "xty";
          type = "file";
          allowUiUpdates = false;
          options.path = dashboards;
        } ];
      };
    };
  };

  services.nginx.virtualHosts.${host}.locations = {
    "/grafana/" = {
      proxyPass = "http://127.0.0.1:${toString grafanaPort}";
      proxyWebsockets = true;
      extraConfig = ''
        proxy_set_header Host $host;
        proxy_set_header X-WEBAUTH-USER $remote_user;
      '';
    };
    "/alertmanager/".proxyPass = "http://127.0.0.1:${toString alertmanagerPort}";
  };

  # swapless xty: neither may crowd out the databases or backends
  systemd.services.grafana.serviceConfig = { MemoryMax = "512M"; OOMScoreAdjust = 300; };
  systemd.services.alertmanager.serviceConfig = { MemoryMax = "64M"; OOMScoreAdjust = 300; };
}
