let
  # Recipients able to decrypt this repo's secrets. Add hosts/users here as needed.
  admin  = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBAolzCtF1t8rPKSRzvREQPBUjxRAi5medog8Ebi0n/G hhefesto@rdataa.com";
  olimpo = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP5EUe2fiscGEdLFXkTfxPLRmHuRBwqCbHcFSabqVWN1 root@olimpo";
  delfos = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIINM3/adCok24i8fl600FBto4A/thxXaKpDu5B3ec3QT root@delfos";
  xty    = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ5cWilmgGZa24PrEFftyajabwxHvR4jxvkIvqkyCtmG root@xty";

  users   = [ admin ];
  systems = [ olimpo delfos xty ];
in
{
  # SHA-512 crypt hash of the shared login password for root + hhefesto,
  # consumed via users.users.*.hashedPasswordFile in configuration-core.nix.
  # Rotate with ./rotate-user-password.sh
  "user-password.age".publicKeys = users ++ systems;

  # bcrypt hash of mugen-web's (mugen-app's) sign-in password, linked as
  # ~/.local/state/mugen-web/password.bcrypt on olimpo
  # (services.mugen-web.origin.passwordFile in olimpo.nix).
  # Rotate with ./rotate-mugen-web-password.sh
  "mugen-web-password.age".publicKeys = users ++ [ olimpo ];

  # restic's password for directo's backups (directo-backup.bend), read by
  # olimpo's directo-backup unit as hhefesto; delfos, which keeps the copy,
  # can open it too
  "directo-backup-restic.age".publicKeys = users ++ [ olimpo delfos ];

  # mugen's OVH API key (endpoint ovh-ca; the application's key and secret,
  # the consumer key, the Public Cloud project's id), as an environment
  # file: /run/agenix/mugen-ovh on the two workstations, hhefesto's to read
  # (flake.nix's workstationServices). Not xty's: a server never needs to
  # make or delete servers. Made 2026-12-11 ("mugen-access-key"); a new one
  # is written as rotate-mugen-web-password.sh writes its file (age, these
  # three recipients).
  "mugen-ovh.age".publicKeys = users ++ [ olimpo delfos ];

  # nginx's htpasswd line (user "prometheus", SHA-512 crypt) guarding
  # https://prometheus.hhefesto.dev on xty (xty-observability.nix). The
  # plaintext lives only in olimpo's ~/.config/xty-prometheus/password
  # (mode 600). Rotate with ./rotate-prometheus-password.sh
  "prometheus-htpasswd.age".publicKeys = users ++ [ xty ];

  # Grafana's security.secret_key on xty (xty-dashboards.nix): signs its
  # cookies and encrypts its stored datasource secrets. Random, 64 hex.
  "grafana-secret-key.age".publicKeys = users ++ [ xty ];

  # OpenDKIM's private key on xty (xty-mail.nix): signs xty's mail as
  # hhefesto.dev, selector xty (RSA 2048, made 2026-12-09). Its public half
  # is ./xty-dkim.public, the p= of the DKIM record.
  "xty-dkim.age".publicKeys = users ++ [ xty ];
}
