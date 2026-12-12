# The hosting topology of plan B (the owner, 2026-12-12: "Choose the plan
# without a Cardano node [...] Run the plan."): the one source of truth.
# tf/*.nix, hosts/*.nix and the facts spec/Check.bend checks all read it.
#
# Kinds:
#   vps    an OVH VPS, ordered by a person (monthly; with OpenTofu an order
#          would be an apply and a termination a destroy), never made or
#          destroyed by OpenTofu
#   cloud  an OVH Public Cloud instance, hourly, made and destroyed by
#          OpenTofu (the rehearsal, the builder)
#   home   a machine at home (olimpo, delfos): control plane and backups
#   legacy what runs today and is not touched: xty (Hetzner, ~/src/enc) and
#          the Hetzner XPSOasis project (rdataa/oasis-infra)
#
# No address is typed here.
{
  ovh = {
    endpoint = "ovh-ca";
    # Object Storage for the third backup copy: away from web-a (BHS) and
    # web-b (GRA)
    backupRegion = "DE";
    # project users (and so S3 keys): refused to a new project (12-12)
    s3Users = false;
  };

  hosts = {
    # the web tier: every xty site, xpsoasis (Bend), aaspectra, xesoasis
    web-a = {
      kind = "vps"; plan = "VPS-3"; dc = "BHS";
      role = "primary"; production = true; tofu = false;
    };
    web-b = {
      kind = "vps"; plan = "VPS-3"; dc = "GRA";
      role = "standby"; production = true; tofu = false;
    };
    # Prometheus, blackbox, Alertmanager, Grafana: outside what it watches
    mon = {
      kind = "vps"; plan = "VPS-1"; dc = "WAW";
      role = "monitor"; production = false; tofu = false;
    };
    dev = {
      kind = "vps"; plan = "VPS-1"; dc = "BHS";
      role = "dev"; production = false; tofu = false;
    };
    # made for a build, destroyed after it
    builder = {
      kind = "cloud"; region = "BHS5"; flavor = "b3-16"; image = "Debian 12";
      role = "builder"; production = false; tofu = true; rehearsal = false;
    };

    # the rehearsal (phase 2, on the $200 credit, the owner 12-12: "Yes"):
    # destroyed after each run.  Both in GRA11: a new project's quota is
    # 0 everywhere else (BHS5 refused, 409 "instance quota 0 reached",
    # 12-12), so BHS's distance from Mexico is measured against OVH's own
    # hosts there instead
    rh-gra2 = {
      kind = "cloud"; region = "GRA11"; flavor = "d2-4"; image = "Debian 12";
      role = "rehearsal"; production = false; tofu = true; rehearsal = true;
    };
    rh-gra = {
      kind = "cloud"; region = "GRA11"; flavor = "d2-4"; image = "Debian 12";
      role = "rehearsal"; production = false; tofu = true; rehearsal = true;
    };

    olimpo = { kind = "home"; role = "control"; production = false; tofu = false; };
    delfos = { kind = "home"; role = "mirror"; production = false; tofu = false; };
    xty = { kind = "legacy"; role = "legacy"; production = true; tofu = false; };
  };

  # where each backup copy lives (3-2-1): never on a production host, no two
  # on one host
  copies = [
    { host = "olimpo"; role = "primary"; }
    { host = "delfos"; role = "mirror"; }
    { host = "s3"; role = "offsite"; }
  ];
}
