# Loopback-only observability, SLIs/SLOs, and multi-window burn-rate alerts
# for xty (directo + shared host health).
#
# Everything binds to 127.0.0.1 only: no firewall ports are opened, no nginx
# vhosts are changed, and no co-located service is restarted. Inspect via:
#   ssh -L 9090:127.0.0.1:9090 root@62.238.6.4
{ pkgs, ... }:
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
    ];
  });
in
{
  services.prometheus = {
    enable = true;
    listenAddress = "127.0.0.1";
    port = 9090;
    retentionTime = "15d";
    extraFlags = [ "--storage.tsdb.retention.size=512MB" ];
    globalConfig.scrape_interval = "15s";
    ruleFiles = [ alertRules ];

    exporters = {
      node = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = 9100;
        enabledCollectors = [ "systemd" ];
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
