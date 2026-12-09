# Loopback-only observability, SLIs/SLOs, and multi-window burn-rate alerts
# for xty (directo + shared host health).
#
# Everything binds to 127.0.0.1 only: no firewall ports are opened and no
# co-located service is restarted. Prometheus's own page is reached through
# nginx at https://prometheus.hhefesto.dev (the user, 12-02: "Setup so that I
# can access Prometheus from a subdomain"), behind HTTPS and basic auth
# (user "prometheus"; the password is olimpo's
# ~/.config/xty-prometheus/password). Or, with no nginx in the way:
#   ssh -L 9090:127.0.0.1:9090 root@62.238.6.4
{ config, pkgs, ... }:
let
  blackboxConfig = pkgs.writeText "blackbox.yml" (builtins.toJSON {
    modules = {
      http_2xx = {
        prober = "http";
        timeout = "5s";
        http = {
          valid_http_versions = [ "HTTP/1.1" "HTTP/2.0" ];
          valid_status_codes = [ 200 ];
          method = "GET";
          preferred_ip_protocol = "ip4";
        };
      };
      # docxty's backend answers GET /api/me with 401 when no session is
      # sent, and listens only once it has reached the database and
      # brought the schema up to date (expedientes-roll's own health check)
      http_401 = {
        prober = "http";
        timeout = "5s";
        http = {
          valid_http_versions = [ "HTTP/1.1" "HTTP/2.0" ];
          valid_status_codes = [ 401 ];
          method = "GET";
          preferred_ip_protocol = "ip4";
        };
      };
    };
  });

  alertRules = pkgs.writeText "xty-alerts.yml" (builtins.toJSON {
    groups = [
      {
        name = "directo-slo";
        interval = "15s";
        rules = [
          {
            record = "directo:probe_success:ratio_rate5m";
            expr = ''avg_over_time(probe_success{service="directo"}[5m])'';
          }
          {
            record = "directo:probe_success:ratio_rate1h";
            expr = ''avg_over_time(probe_success{service="directo"}[1h])'';
          }
          {
            record = "directo:probe_duration_seconds:p99_5m";
            expr = ''quantile_over_time(0.99, probe_duration_seconds{service="directo"}[5m])'';
          }
          {
            # 99.9% availability SLO (30 d): 14.4x burn consumes 2% budget in 1 h.
            alert = "DirectoAvailabilityFastBurn";
            expr = ''(1 - avg_over_time(probe_success{service="directo"}[5m])) > (14.4 * 0.001) and (1 - avg_over_time(probe_success{service="directo"}[1h])) > (14.4 * 0.001)'';
            labels = { severity = "critical"; service = "directo"; };
            annotations = {
              summary = "directo fast error-budget burn (>14.4x for 99.9% SLO)";
              runbook = "docs/RUNBOOK.md#1-triage-storefront-or-api-returning-502--5xx--high-latency";
            };
          }
          {
            # 99.9% availability SLO (30 d): 6x burn consumes 5% budget in 6 h.
            alert = "DirectoAvailabilitySlowBurn";
            expr = ''(1 - avg_over_time(probe_success{service="directo"}[30m])) > (6 * 0.001) and (1 - avg_over_time(probe_success{service="directo"}[6h])) > (6 * 0.001)'';
            labels = { severity = "warning"; service = "directo"; };
            annotations = {
              summary = "directo slow error-budget burn (>6x for 99.9% SLO)";
              runbook = "docs/RUNBOOK.md#1-triage-storefront-or-api-returning-502--5xx--high-latency";
            };
          }
          {
            alert = "DirectoInstanceDown";
            expr = ''probe_success{service="directo-instance"} == 0'';
            "for" = "2m";
            labels = { severity = "warning"; service = "directo"; };
            annotations = {
              summary = "A directo backend instance is down (redundancy degraded)";
              runbook = "docs/RUNBOOK.md#1-triage-storefront-or-api-returning-502--5xx--high-latency";
            };
          }
          {
            alert = "DirectoHighLatency";
            expr = ''quantile_over_time(0.99, probe_duration_seconds{service="directo"}[10m]) > 0.5'';
            "for" = "5m";
            labels = { severity = "warning"; service = "directo"; };
            annotations = {
              summary = "directo p99 probe latency exceeds 500 ms SLO";
            };
          }
          {
            alert = "DirectoCacheDown";
            expr = ''probe_success{service="directo-cache"} == 0'';
            "for" = "5m";
            labels = { severity = "warning"; service = "directo-cache"; };
            annotations = {
              summary = "Nix binary cache https://cache.hhefesto.dev/nix-cache-info is unreachable";
            };
          }
          {
            # 99.9% availability SLO (30 d) for docxty.net: 14.4x fast burn.
            alert = "DocxtyAvailabilityFastBurn";
            expr = ''(1 - avg_over_time(probe_success{service="docxty"}[5m])) > (14.4 * 0.001) and (1 - avg_over_time(probe_success{service="docxty"}[1h])) > (14.4 * 0.001)'';
            labels = { severity = "critical"; service = "docxty"; };
            annotations = {
              summary = "docxty.net fast error-budget burn (>14.4x for 99.9% SLO)";
            };
          }
          {
            # 99.9% availability SLO (30 d) for docxty.net: 6x slow burn.
            alert = "DocxtyAvailabilitySlowBurn";
            expr = ''(1 - avg_over_time(probe_success{service="docxty"}[30m])) > (6 * 0.001) and (1 - avg_over_time(probe_success{service="docxty"}[6h])) > (6 * 0.001)'';
            labels = { severity = "warning"; service = "docxty"; };
            annotations = {
              summary = "docxty.net slow error-budget burn (>6x for 99.9% SLO)";
            };
          }
          {
            # docxty's API through nginx (and Cloudflare): the backend
            # answers, whichever instance
            alert = "DocxtyApiDown";
            expr = ''probe_success{service="docxty-api"} == 0'';
            "for" = "2m";
            labels = { severity = "critical"; service = "docxty"; };
            annotations = {
              summary = "docxty.net's API does not answer (no backend instance answers through nginx)";
            };
          }
          {
            # one of docxty's two instances (expedientes-backend on 3000,
            # expedientes-backend-b on 3010) does not answer: the site is up
            # on the other, but the next deploy would take it down
            alert = "DocxtyInstanceDown";
            expr = ''probe_success{service="docxty-instance"} == 0'';
            "for" = "5m";
            labels = { severity = "warning"; service = "docxty"; };
            annotations = {
              summary = "A docxty backend instance is down (redundancy degraded)";
            };
          }
          {
            alert = "XtySiteDown";
            expr = ''probe_success{service=~"docxty|xpsoasis|wedding|refl|mugen|static-sites"} == 0'';
            "for" = "3m";
            labels = { severity = "warning"; host = "xty"; };
            annotations = {
              summary = "A hosted site on xty is failing HTTP 2xx probes";
            };
          }
        ];
      }
      {
        name = "xty-host";
        interval = "30s";
        rules = [
          {
            alert = "XtyRootDiskHigh";
            expr = ''(1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) > 0.80'';
            "for" = "10m";
            labels = { severity = "warning"; host = "xty"; };
            annotations = {
              summary = "xty root filesystem above 80% used";
              runbook = "docs/RUNBOOK.md#5-host-capacity-triage-xty-disk--boot--ram";
            };
          }
          {
            alert = "XtyRootDiskCritical";
            expr = ''(1 - node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) > 0.90'';
            "for" = "5m";
            labels = { severity = "critical"; host = "xty"; };
            annotations = {
              summary = "xty root filesystem above 90% used";
              runbook = "docs/RUNBOOK.md#5-host-capacity-triage-xty-disk--boot--ram";
            };
          }
          {
            alert = "XtyBootDiskHigh";
            expr = ''(1 - node_filesystem_avail_bytes{mountpoint="/boot"} / node_filesystem_size_bytes{mountpoint="/boot"}) > 0.80'';
            "for" = "10m";
            labels = { severity = "warning"; host = "xty"; };
            annotations = {
              summary = "xty /boot partition (253 MB) above 80% used";
            };
          }
          {
            alert = "XtyMemoryLow";
            expr = ''(node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes) < 0.15'';
            "for" = "5m";
            labels = { severity = "critical"; host = "xty"; };
            annotations = {
              summary = "xty available RAM below 15% (host has 0 swap)";
            };
          }
          {
            alert = "XtyTLSCertExpiringSoon";
            expr = ''(probe_ssl_earliest_cert_expiry - time()) < (14 * 86400)'';
            "for" = "1h";
            labels = { severity = "warning"; host = "xty"; };
            annotations = {
              summary = "TLS certificate expires in less than 14 days";
            };
          }
          {
            alert = "XtySystemdUnitFailed";
            expr = ''systemd_unit_state{state="failed"} == 1'';
            "for" = "2m";
            labels = { severity = "critical"; host = "xty"; };
            annotations = {
              summary = "A monitored systemd unit on xty is in failed state";
            };
          }
        ];
      }
      # docxty's nightly restic backup to the Hetzner Storage Box: each
      # success stamps the node exporter's textfile directory (below); a
      # failure is XtySystemdUnitFailed already, a timer that stops firing
      # is this. RPO 24 h.
      {
        name = "docxty-backups";
        interval = "5m";
        rules = [
          {
            alert = "DocxtyBackupStale";
            expr = ''(time() - docxty_backup_success_seconds) > 26 * 3600'';
            "for" = "15m";
            labels = { severity = "critical"; service = "docxty"; };
            annotations = {
              summary = "docxty's restic backup to the Storage Box has not succeeded for 26 hours";
            };
          }
          {
            alert = "DocxtyBackupStampMissing";
            expr = ''absent(docxty_backup_success_seconds)'';
            "for" = "27h";
            labels = { severity = "critical"; service = "docxty"; };
            annotations = {
              summary = "docxty's restic backup has not stamped a success since this alert was set up";
            };
          }
        ];
      }
      # directo's two backup copies (directo's ops/backup): olimpo's
      # directo-backup stamps xty after each success, over ssh, into the
      # node exporter's textfile directory.  RPO 24 h for the primary; the
      # mirror (delfos, a laptop) a week.
      {
        name = "directo-backups";
        interval = "5m";
        rules = [
          {
            alert = "DirectoBackupPrimaryStale";
            expr = ''(time() - directo_backup_primary_success_seconds) > 26 * 3600'';
            "for" = "15m";
            labels = { severity = "critical"; service = "directo"; };
            annotations = {
              summary = "olimpo's directo backup (dump, snapshot, drill) has not succeeded for 26 hours";
              runbook = "docs/RUNBOOK.md#4-database-disaster-recovery-restore-from-olimpo";
            };
          }
          {
            alert = "DirectoBackupMirrorStale";
            expr = ''(time() - directo_backup_mirror_success_seconds) > 7 * 86400'';
            "for" = "1h";
            labels = { severity = "warning"; service = "directo"; };
            annotations = {
              summary = "delfos has not received a copy of directo's backups for 7 days (turn it on, on the LAN)";
            };
          }
          {
            alert = "DirectoBackupStampMissing";
            expr = ''absent(directo_backup_primary_success_seconds)'';
            "for" = "27h";
            labels = { severity = "critical"; service = "directo"; };
            annotations = {
              summary = "no directo backup has ever stamped xty (olimpo's directo-backup never succeeded, or cannot reach xty)";
            };
          }
        ];
      }
    ];
  });
in
{
  systemd.tmpfiles.rules = [ "d /var/lib/prometheus-node-exporter-text 0755 root root -" ];

  # docxty's backup stamps its success for DocxtyBackupStale (written to a
  # temporary file and renamed, so the exporter never reads half a file)
  systemd.services.expedientes-backup.serviceConfig.ExecStartPost = [
    "${pkgs.writeShellScript "docxty-backup-stamp" ''
      f=/var/lib/prometheus-node-exporter-text/docxty_backup.prom
      printf '# TYPE docxty_backup_success_seconds gauge\ndocxty_backup_success_seconds %s\n' "$(${pkgs.coreutils}/bin/date +%s)" > "$f.tmp"
      ${pkgs.coreutils}/bin/mv "$f.tmp" "$f"
    ''}"
  ];

  age.secrets.prometheus-htpasswd = {
    file = ./secrets/prometheus-htpasswd.age;
    owner = "nginx";
    group = "nginx";
    mode = "0400";
  };

  # Prometheus's UI (graphs, alerts, targets) on its own subdomain. Its DNS
  # record (A, proxied) is directo's OpenTofu (infra/tf/xty.nix). Prometheus
  # has no login of its own, so nginx asks for one; the API's admin
  # endpoints stay off (Prometheus's default).
  services.nginx.virtualHosts."prometheus.hhefesto.dev" = {
    enableACME = true;
    forceSSL = true;
    basicAuthFile = config.age.secrets.prometheus-htpasswd.path;
    extraConfig = ''
      add_header X-Content-Type-Options nosniff always;
      add_header X-Frame-Options DENY always;
      add_header Referrer-Policy no-referrer always;
    '';
    locations."/" = {
      proxyPass = "http://127.0.0.1:9090";
      proxyWebsockets = true;
    };
  };

  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 9090;
    webExternalUrl = "https://prometheus.hhefesto.dev/";
    retentionTime = "15d";
    extraFlags = [ "--storage.tsdb.retention.size=512MB" ];
    globalConfig.scrape_interval = "15s";
    ruleFiles = [ alertRules ];

    exporters = {
      node = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = 9100;
        enabledCollectors = [ "systemd" "textfile" ];
        # olimpo's directo-backup writes its success stamps here (as root,
        # over ssh); the exporter only reads
        extraFlags = [ "--collector.textfile.directory=/var/lib/prometheus-node-exporter-text" ];
      };
      systemd = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = 9558;
        extraFlags = [
          "--systemd.collector.unit-include=(postgresql|nginx|fail2ban|directo-.*|expedientes-.*|wedding-.*|xpsoasis-.*|aaspectra|refl|prometheus.*)\\.service"
        ];
      };
      blackbox = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = 9115;
        configFile = blackboxConfig;
      };
    };

    scrapeConfigs = [
      {
        job_name = "node";
        static_configs = [ { targets = [ "127.0.0.1:9100" ]; } ];
      }
      {
        job_name = "systemd";
        static_configs = [ { targets = [ "127.0.0.1:9558" ]; } ];
      }
      {
        job_name = "blackbox-directo";
        metrics_path = "/probe";
        params = { module = [ "http_2xx" ]; };
        static_configs = [
          {
            targets = [
              "https://directo.hhefesto.dev/"
              "https://directo.hhefesto.dev/api/products"
            ];
            labels = { service = "directo"; };
          }
          {
            targets = [
              "http://127.0.0.1:3002/api/products"
              "http://127.0.0.1:3012/api/products"
            ];
            labels = { service = "directo-instance"; };
          }
          {
            targets = [ "https://cache.hhefesto.dev/nix-cache-info" ];
            labels = { service = "directo-cache"; };
          }
          {
            targets = [ "https://directo-devops.hhefesto.dev/" ];
            labels = { service = "directo-devops"; };
          }
          {
            targets = [ "https://docxty.net/" ];
            labels = { service = "docxty"; };
          }
          {
            targets = [
              "https://xpsoasis.hhefesto.dev/"
              "https://aaspectra.xpsoasis.hhefesto.dev/"
            ];
            labels = { service = "xpsoasis"; };
          }
          {
            targets = [ "https://xty-y-dan.net/" ];
            labels = { service = "wedding"; };
          }
          {
            targets = [ "https://refl.hhefesto.dev/" ];
            labels = { service = "refl"; };
          }
          {
            targets = [ "https://mugen.hhefesto.dev/" ];
            labels = { service = "mugen"; };
          }
          {
            targets = [
              "https://elcubodeleo.hhefesto.dev/"
              "https://telomare.hhefesto.dev/"
              "https://cata.hhefesto.dev/"
              "https://bendbis.hhefesto.dev/"
              "https://telomare-laws.hhefesto.dev/"
              "https://xpsoasis-devops.hhefesto.dev/"
              "https://cuda-release-lab.hhefesto.dev/"
              "https://encaje.hhefesto.dev/"
            ];
            labels = { service = "static-sites"; };
          }
        ];
        relabel_configs = [
          {
            source_labels = [ "__address__" ];
            target_label = "__param_target";
          }
          {
            source_labels = [ "__param_target" ];
            target_label = "instance";
          }
          {
            target_label = "__address__";
            replacement = "127.0.0.1:9115";
          }
        ];
      }
      {
        # docxty's backend: each instance on loopback, and the API through
        # nginx and Cloudflare; GET /api/me with no session answers 401
        job_name = "blackbox-docxty-api";
        metrics_path = "/probe";
        params = { module = [ "http_401" ]; };
        static_configs = [
          {
            targets = [
              "http://127.0.0.1:3000/api/me"
              "http://127.0.0.1:3010/api/me"
            ];
            labels = { service = "docxty-instance"; };
          }
          {
            targets = [ "https://docxty.net/api/me" ];
            labels = { service = "docxty-api"; };
          }
        ];
        relabel_configs = [
          {
            source_labels = [ "__address__" ];
            target_label = "__param_target";
          }
          {
            source_labels = [ "__param_target" ];
            target_label = "instance";
          }
          {
            target_label = "__address__";
            replacement = "127.0.0.1:9115";
          }
        ];
      }
    ];
  };

  # Bound Prometheus memory on swapless xty so observability never competes
  # with production databases or backends.
  systemd.services.prometheus.serviceConfig = {
    MemoryMax = "512M";
    OOMScoreAdjust = 300;
  };
}
