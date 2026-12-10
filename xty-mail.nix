# xty's own outgoing mail, for its alerts (xty-alerts.nix). The user, 12-09:
# alerts come from alerts@hhefesto.dev, not moperatico; and, asked how much
# of a mail server that address should have: "Send-only on xty, nothing new
# listens".
#
# Postfix delivers each mail straight to the recipient's MX (Google's, for
# both of the user's addresses), only over TLS (smtp_tls_security_level =
# encrypt: a mail that can't go encrypted waits in the queue), and OpenDKIM
# signs it as hhefesto.dev (selector xty).
#
# What it takes, and from whom:
#   - its one listener is 127.0.0.1:25, which no one off xty can reach (the
#     firewall opens no mail port; the assertions below hold both);
#   - no one on xty may hand it mail with sendmail (authorized_submit_users
#     empty, no sendmail wrapper): only SMTP on loopback, which is what
#     Alertmanager speaks;
#   - and over that, only from an envelope sender in xty.mail.senders
#     (alerts@hhefesto.dev) to a recipient in xty.mail.recipients (the alert
#     addresses): a process on xty can't use it to mail anyone else, or as
#     anyone else at hhefesto.dev.
# It receives no mail: nothing is delivered on xty, and what Postfix itself
# writes back (bounces, postmaster notices, all to hhefesto.dev, which has
# no mailbox) is discarded on xty. A mail still undelivered after a day is
# dropped: an alert that old is stale.
#
# Outside this repo, before a mail can arrive (each waits on the user):
#   - Hetzner unblocks outgoing port 25 for xty (new Hetzner Cloud projects
#     have outgoing 25 and 465 blocked; a request in their console);
#   - 62.238.6.4's reverse DNS says xty.hhefesto.dev (Hetzner's console:
#     the server's primary IP), and xty.hhefesto.dev's A record says
#     62.238.6.4, DNS only: Gmail refuses mail from an IPv4 address whose
#     forward and reverse names don't match;
#   - hhefesto.dev's SPF, DKIM and DMARC records. All of these are
#     xty.mail.dnsRecords:
#       nix eval --json .#nixosConfigurations.xty.config.xty.mail.dnsRecords
#
# The DKIM private key is agenix's (secrets/xty-dkim.age, for the admin key
# and xty only), written as a file only OpenDKIM may read (0400), where it
# reads it; its public half is secrets/xty-dkim.public, the p= of the DKIM
# record. If OpenDKIM can't sign (no key, a refused key, not running),
# Postfix sends the mail unsigned rather than holding it
# (milter_default_action = accept): SPF alone still passes DMARC for it.
#
# checks.xty-mail (xty-mail-check.nix) checks Postfix's configuration as xty
# evaluates it, its sender, recipient and discard tables, and a mail signed
# by OpenDKIM's configuration and verified against the DKIM record as
# published.
{ config, lib, pkgs, ... }:
let
  cfg = config.xty.mail;
  main = config.services.postfix.settings.main;

  socket = "/run/opendkim/opendkim.sock";
  keyFile = "${config.services.opendkim.keyPath}/${cfg.dkim.selector}.private";

  # Postfix's texthash tables: plain files, read as they are (no postmap)
  table = name: lines: "texthash:${pkgs.writeText "postfix-${name}" (lib.concatMapStrings (l: l + "\n") lines)}";
  senders = table "senders" (map (a: "${a} OK") cfg.senders);
  recipients = table "recipients" (map (a: "${a} OK") cfg.recipients);
  discards = table "transport" [ "${cfg.domain} discard:" ".${cfg.domain} discard:" ];

  mailPorts = [ 25 465 587 ];
  openTcp = config.networking.firewall.allowedTCPPorts
    ++ lib.concatMap (i: i.allowedTCPPorts or [ ]) (lib.attrValues config.networking.firewall.interfaces);
  opensMailPort = lib.any (p: lib.elem p mailPorts) openTcp
    || lib.any (r: lib.any (p: r.from <= p && p <= r.to) mailPorts)
         (config.networking.firewall.allowedTCPPortRanges
          ++ lib.concatMap (i: i.allowedTCPPortRanges or [ ]) (lib.attrValues config.networking.firewall.interfaces));
in
{
  options.xty.mail = {
    enable = lib.mkEnableOption "xty's send-only mail (Postfix on loopback, DKIM-signed as hhefesto.dev)";
    hostname = lib.mkOption {
      type = lib.types.str;
      default = "xty.hhefesto.dev";
      description = "The name xty greets MXs with: its address's reverse DNS and this name's A record must agree.";
    };
    address = lib.mkOption {
      type = lib.types.str;
      default = "62.238.6.4";
      description = "xty's public IPv4 address, the one mail leaves from (SPF, reverse DNS).";
    };
    domain = lib.mkOption {
      type = lib.types.str;
      default = "hhefesto.dev";
      description = "The domain the mail is from (SPF, DKIM d=, DMARC).";
    };
    senders = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "alerts@hhefesto.dev" ];
      description = "The only envelope senders Postfix takes mail from.";
    };
    recipients = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = "The only addresses Postfix takes mail to (lower case).";
    };
    dkim = {
      selector = lib.mkOption {
        type = lib.types.str;
        default = "xty";
        description = "The DKIM selector (s=): the record is SELECTOR._domainkey.DOMAIN.";
      };
      publicKey = lib.mkOption {
        type = lib.types.str;
        default = lib.trim (builtins.readFile ./secrets/xty-dkim.public);
        description = "The key's public half, base64 DER (the record's p=).";
      };
      record = lib.mkOption {
        type = lib.types.str;
        readOnly = true;
        default = "v=DKIM1; k=rsa; p=${cfg.dkim.publicKey}";
        description = "The DKIM record's text, as published.";
      };
    };
    dnsRecords = lib.mkOption {
      type = lib.types.listOf (lib.types.attrsOf lib.types.str);
      readOnly = true;
      description = "What must be published outside this repo before mail from xty can arrive.";
      default = [
        { type = "A"; name = cfg.hostname; content = cfg.address; where = "Cloudflare, DNS only (not proxied)"; }
        { type = "PTR"; name = cfg.address; content = cfg.hostname; where = "Hetzner console: the server's primary IP, reverse DNS"; }
        { type = "TXT"; name = cfg.domain; content = "v=spf1 ip4:${cfg.address} -all"; where = "Cloudflare"; }
        { type = "TXT"; name = "${cfg.dkim.selector}._domainkey.${cfg.domain}"; content = cfg.dkim.record; where = "Cloudflare"; }
        { type = "TXT"; name = "_dmarc.${cfg.domain}"; content = "v=DMARC1; p=quarantine; adkim=s; aspf=s"; where = "Cloudflare"; }
      ];
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      { assertion = main.inet_interfaces == "loopback-only" && main.inet_protocols == "ipv4";
        message = "xty's Postfix must listen on loopback (127.0.0.1) only"; }
      { assertion = main.mynetworks == [ "127.0.0.0/8" ];
        message = "xty's Postfix must take mail from loopback only"; }
      { assertion = !opensMailPort;
        message = "xty's firewall must open no mail port (25, 465, 587)"; }
      { assertion = !config.services.postfix.enableSubmission && !config.services.postfix.enableSubmissions;
        message = "xty's Postfix must have no submission listener"; }
      { assertion = main.authorized_submit_users == "" && !config.services.postfix.setSendmail;
        message = "no one on xty may hand Postfix mail with sendmail"; }
      { assertion = main.smtp_tls_security_level == "encrypt";
        message = "xty's Postfix must send only over TLS"; }
      { assertion = main.mydestination == "" && main.local_transport == "error:xty receives no mail";
        message = "xty's Postfix must deliver nothing on xty"; }
      { assertion = cfg.recipients != [ ] && lib.all (r: r == lib.toLower r) cfg.recipients;
        message = "xty.mail.recipients: at least one, all lower case"; }
    ];

    services.postfix = {
      enable = true;
      setSendmail = false;
      settings.main = {
        myhostname = cfg.hostname;
        mydomain = cfg.domain;
        myorigin = cfg.domain;
        inet_interfaces = "loopback-only";
        inet_protocols = "ipv4";
        mynetworks = [ "127.0.0.0/8" ];

        # it receives nothing
        mydestination = "";
        local_recipient_maps = "";
        local_transport = "error:xty receives no mail";
        transport_maps = [ discards ];

        # who may hand it what
        authorized_submit_users = "";
        smtpd_client_restrictions = [ "permit_mynetworks" "reject" ];
        smtpd_relay_restrictions = [ "permit_mynetworks" "reject" ];
        smtpd_sender_restrictions = [ "check_sender_access ${senders}" "reject" ];
        smtpd_recipient_restrictions = [ "check_recipient_access ${recipients}" "reject" ];
        disable_vrfy_command = true;

        # out: TLS only, signed
        smtp_tls_security_level = "encrypt";
        smtp_tls_loglevel = "1";
        smtpd_milters = [ "unix:${socket}" ];
        non_smtpd_milters = [ "unix:${socket}" ];
        milter_default_action = "accept";

        maximal_queue_lifetime = "1d";
        bounce_queue_lifetime = "1d";
      };
    };

    services.opendkim = {
      enable = true;
      selector = cfg.dkim.selector;
      domains = "csl:${cfg.domain}";
      settings = {
        Mode = "s";
        Canonicalization = "relaxed/relaxed";
        # a From: added after signing breaks the signature
        OversignHeaders = "From";
        # the socket: opendkim's group (Postfix is in it), no one else
        UMask = "0007";
        # OpenDKIM's own key check walks every directory up to / and
        # refuses one writable by an owner not root: under the unit's
        # PrivateUsers root shows as nobody, so it refuses every key (and
        # did in checks.xty-mail's sandbox). The key is agenix's file,
        # 0400 and OpenDKIM's, in OpenDKIM's 0700 state directory.
        RequireSafeKeys = "false";
      };
    };
    systemd.services.opendkim = {
      # the key is agenix's: never make one in its place (a key no DNS
      # record names would sign every mail wrongly)
      preStart = lib.mkForce ''
        test -s ${keyFile} || { echo "no DKIM key at ${keyFile} (agenix's xty-dkim)" >&2; exit 1; }
      '';
      serviceConfig.UMask = lib.mkForce "0007";
      before = [ "postfix.service" ];
    };
    users.users.postfix.extraGroups = [ "opendkim" ];

    age.secrets.xty-dkim = {
      file = ./secrets/xty-dkim.age;
      path = keyFile;
      symlink = false;
      owner = "opendkim";
      group = "opendkim";
      mode = "0400";
    };
  };
}
