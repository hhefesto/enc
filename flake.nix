{
  description = "hhefesto's system configurations";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";
    flake-parts.url = "github:hercules-ci/flake-parts";
    deploy-rs = {
      url = "github:serokell/deploy-rs";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # The Refl proof game (Agda / Lean 4 / Bend 2). Its provers keep their
    # own nixpkgs pins on purpose: no `follows`.
    refl.url = "github:hhefesto/refl";
    # mugen (無限): UniiChat in Bend 2, one chat that never ends, in the
    # terminal. Like Refl, it keeps its own nixpkgs and Bend 2 pins: no
    # `follows`. Its flake also gives Emacs M-x mugen (packages.emacs-mugen,
    # linked into ~/.local/share/mugen-emacs by home.nix). Its live branch:
    # the 0.35 line with master's fixes ported (0.35.1: Fable agents, blind
    # ones in a colour of their own), since master's 0.36.0 renames what
    # mugen keeps (a reply's kind is "mugen") and its data dir needs a
    # move first; back to master once it has had it.
    mugen.url = "github:hhefesto/mugen?ref=live";
    # mugen's chat in a browser, and mugen's page (mugen.hhefesto.dev): the
    # backend runs beside mugen on olimpo, xty serves the site and passes
    # /api/ through olimpo's reverse tunnel. Its live branch: master's fixes
    # without master's reply kind "mugen" (32ddb14), which the running mugen
    # does not write yet (it writes "unii"); back to master once it does.
    mugen-web.url = "git+ssh://git@github.com/hhefesto/mugen-app?ref=live";
    # El cubo de Leo (elcubodeleo.hhefesto.dev; El cubo de Edgar, at
    # elcubodeedgar, until 12-04): the page, its solver compiled to
    # JavaScript for the visitor's own device, and its tables, all static
    # files that xty serves. It keeps its own nixpkgs and Bend pins
    # (bend-frp's): no `follows`.
    elcubodeleo.url = "github:hhefesto/elcubodeleo";
    # Telomare's deck (telomare.hhefesto.dev): a bend-frp page, static files
    # that xty serves. It keeps bend-frp's nixpkgs and Bend pins: no `follows`.
    telomare-site.url = "git+ssh://git@github.com/hhefesto/telomare-site";
    # cata's deck (cata.hhefesto.dev): a bend-frp page like telomare-site, with
    # its own bend-frp pins: no `follows`.
    cata-site.url = "git+ssh://git@github.com/hhefesto/cata-site";
    # bendbis's page (bendbis.hhefesto.dev): a bend-frp page like cata-site,
    # with its own bend-frp pins: no `follows`.
    bendbis-site.url = "git+ssh://git@github.com/hhefesto/bendbis-site";
    # The telomare-laws report (telomare-laws.hhefesto.dev): Telomare rebuilt
    # from its laws by a sandboxed model, judged; a bend-frp page like
    # telomare-site, with its own bend-frp pins: no `follows`.
    telomare-laws-site.url = "git+ssh://git@github.com/hhefesto/telomare-laws-site";
    # directo's infrastructure deck (directo-devops.hhefesto.dev), for Flox's
    # Infrastructure & Operations team: a bend-frp page like telomare-site,
    # with its own bend-frp pins: no `follows`.  Since 2026-12-02 it lives in
    # directo's own repository (devops-site/, with its history).
    directo-devops-site.url = "git+ssh://git@github.com/hhefesto/directo?dir=devops-site";
    # The CUDA release lab's deck (cuda-release-lab.hhefesto.dev), for
    # NVIDIA's Kitmaker team (JR2029346): a bend-frp page in the lab's own
    # repository (deck/), with its own bend-frp pins: no `follows`. The
    # user, 12-05: "something similar to what we did for Flox (the deck +
    # infra code) ... no rented or remote server"; "you can create a new
    # github repo, commit, push and deploy".
    cuda-release-lab.url = "github:hhefesto/cuda-release-lab";
    # xpsoasis's infrastructure deck (xpsoasis-devops.hhefesto.dev), the same
    # kind of page: its own bend-frp pins, no `follows`.
    xpsoasis-devops-site.url = "git+ssh://git@github.com/hhefesto/xpsoasis-devops-site";
    # encaje (encaje.hhefesto.dev): check a drawing's proportions against
    # its reference, from the phone's camera; a bend-frp page, static files
    # that xty serves (the photos never leave the phone). Its own bend-frp
    # pins: no `follows`. The user, 12-05: "commit, push and publish encaje".
    encaje.url = "git+ssh://git@github.com/hhefesto/encaje";
    # docxty's end-to-end encryption (its DESIGN-SECURITY.md), deploy 1:
    # branch e2e-server until it is merged into docxty's master. Not master
    # meanwhile: an update to master would bring back the plain server on a
    # database already using the blind store
    docxty.url = "git+ssh://git@github.com/hhefesto/docxty?ref=e2e-server";
    wedding-page.url = "github:hhefesto/wedding-website";
    directo.url = "git+ssh://git@github.com/hhefesto/directo";
    # The branch bend: xpsOasis in Bend, the port of master's a070300f (its
    # PORT.md; the user, 12-12: deploy it to xty, with no backup of the
    # Haskell one). From 969cc1e5 the branch has no Haskell: the Servant
    # backend and the Reflex page of a070300f are back only by a pin at
    # c5323e8f or earlier with the module's implementation = "haskell".
    # Both Olimpo and xty evaluate the same application source, but
    # deployment remains an explicit separate step.
    xpsoasis.url = "git+ssh://git@github.com/rdataa/xpsOasis?ref=bend";
    # Spectra (web AAnalyzer): C++ engine + reflex frontend.
    # Prod home: aaspectra.xpsoasis.org.
    aanalyzer-classic.url = "git+ssh://git@github.com/rdataa/aanalyzer-classic?ref=headless-backend";
    claude-code-nix.url = "github:sadjow/claude-code-nix";
    codex-cli-nix.url = "github:sadjow/codex-cli-nix";
    llm-agents.url = "github:numtide/llm-agents.nix";
    telomare.url = "git+ssh://git@github.com/Stand-In-Language/stand-in-language";
    # Bend, for this repo's own tools (wa-send.bend)
    bend2.url = "github:bendlang/bend";
    bend2.inputs.nixpkgs.follows = "nixpkgs";
    # horas: the calendar in Bend, one copy per machine (olimpo, delfos),
    # joined over ssh and with Google Calendar. It follows this flake's
    # nixpkgs and Bend, so one Bend builds wa-send and horas.
    horas.url = "github:hhefesto/horas";
    horas.inputs.nixpkgs.follows = "nixpkgs";
    horas.inputs.bend2.follows = "bend2";
  };

  outputs = inputs@{ self, flake-parts, nixpkgs, home-manager, deploy-rs, ... }:
    let
      xtyPostgresMajor = "16";
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];

      flake = let
        system = "x86_64-linux";

        home-manager-module = { xmobarrc }: {
          imports = [ home-manager.nixosModules.home-manager ];
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          # A file home-manager would replace is renamed, not fatal: delfos
          # had a plain ~/.spacemacs, and every activation there failed on it.
          home-manager.backupFileExtension = "before-home-manager";
          home-manager.users.hhefesto = import ./home.nix;
          home-manager.extraSpecialArgs = {
            inherit (inputs) telomare mugen;
            inherit xmobarrc;
          };
        };

        # Each project repo exports one canonical NixOS module
        # (nixosModules.default) with a services.<name>.profile.* interface.
        # Only collide-able facts (ports, database name, serverName, mode)
        # live here; everything project-dependent is in the project repos.
        projectModules = [
          inputs.agenix.nixosModules.default
          inputs.docxty.nixosModules.default
          inputs.wedding-page.nixosModules.default
          inputs.directo.nixosModules.default
          inputs.xpsoasis.nixosModules.default
          inputs.aanalyzer-classic.nixosModules.default
          inputs.mugen-web.nixosModules.default
        ];

        workstationServices = {
          imports = projectModules;

          # Workstations decrypt the shared dev secrets (expedientes
          # password hash) with the admin key instead of their host keys.
          age.identityPaths = [ "/home/hhefesto/.ssh/hetzner_ed25519" ];

          # mugen's OVH API key (secrets/secrets.nix), an environment file
          # at /run/agenix/mugen-ovh on olimpo and delfos, for hhefesto
          # (mugen runs as him). xty does not get it.
          age.secrets.mugen-ovh = {
            file = ./secrets/mugen-ovh.age;
            owner = "hhefesto";
            mode = "0400";
          };

          services.expedientes.profile = {
            enable = true;
            mode = "development";
            serverName = "docxty.local";
            ports = { nginx = 80; backend = 3000; };
            startingBackup.dump = "/var/lib/expedientes-bootstrap/expedientes.dump";
          };

          services.wedding.profile = {
            enable = true;
            mode = "development";
            serverName = "wedding.local";
            ports = { nginx = 8084; backend = 3001; };
          };

          services.directo.profile = {
            enable = true;
            mode = "development";
            serverName = "directo.local";
            ports = { nginx = 8085; backend = 3002; };
          };

          services.xpsoasis.profile = {
            enable = true;
            mode = "development";
            serverName = "xpsoasis.local";
            cookieDomain = "xpsoasis.local";
            ports = { nginx = 8086; backend = 3003; };
          };

          # Spectra (web AAnalyzer) — sister app to xpsoasis, local only for now.
          services.aaspectra.profile = {
            enable = true;
            mode = "development";
            serverName = "aaspectra.xpsoasis.local";
            ports = { nginx = 8087; backend = 3004; };
            oasisUrl = "http://xpsoasis.local:8086";
          };
        };

        # xty's alerts by email (xty-alerts.nix), to both of the user's
        # addresses (12-09), from alerts@hhefesto.dev (the user, 12-09: "from
        # alerts@hhefesto.dev", not moperatico), sent by xty itself
        # (xty-mail.nix; the user, 12-09: "Send-only on xty, nothing new
        # listens"): Alertmanager hands each mail to Postfix on loopback,
        # with no login; Postfix sends it on over TLS, DKIM-signed. Postfix
        # takes no other sender and no other recipient.
        xtyAlerts = { config, ... }: {
          xty.alerts.email = {
            enable = true;
            to = [ "hhefesto@rdataa.com" "daniel.herrera.rendon@gmail.com" ];
            from = "xty alerts <alerts@hhefesto.dev>";
            smarthost = "127.0.0.1:25";
            hello = "localhost";
            requireTls = false;
          };
          xty.mail = {
            enable = true;
            senders = [ "alerts@hhefesto.dev" ];
            recipients = config.xty.alerts.email.to;
          };
        };

        xtyServices = { config, ... }: {
          imports = projectModules ++ [ inputs.refl.nixosModules.default ];

          # Refl: nginx + ACME behind the Cloudflare proxy; the game server
          # stays on loopback. The vhost now restores the visitor's address
          # from CF-Connecting-IP so the dashboard can geolocate at all.
          age.secrets.refl-dashboard-password = {
            file = "${inputs.refl}/secrets/refl-dashboard-password.age";
            owner = "root";
            group = "root";
            mode = "0400";
          };

          services.refl.profile = {
            enable = true;
            hostname = "refl.hhefesto.dev";
            backend = { address = "127.0.0.1"; port = 3007; };
            ingress.enable = true;
            # https://refl.hhefesto.dev/dashboard/ — user "refl"
            dashboard.passwordFile = config.age.secrets.refl-dashboard-password.path;
          };

          services.expedientes.profile = {
            enable = true;
            mode = "production";
            serverName = "docxty.net";
            # Two Bend instances behind nginx (3010 free on xty): a deploy
            # restarts them one at a time, each only while the other
            # answers (expedientes-roll, docxty's server/Roll.bend; its laws
            # in server/DEPLOY.bend), as directo's below. The user, 12-09:
            # "In directo we have a way to do an upgrade with almost no
            # downtime (the two backend instances). Let's implement this".
            ports = { nginx = 80; backend = 3000; backendB = 3010; };
            # No startingBackup: xty's database was seeded long ago
            # (/var/lib/expedientes/.seeded), and with end-to-end
            # encryption (docxty's DESIGN-SECURITY.md, phase 4) the
            # bootstrap dump, which holds the records in the clear, is to be
            # removed; while the configuration named it, a missing .seeded
            # would have dropped the database and restored from it. Without
            # it there is no expedientes-seed unit at all.
          };
          # docxty's end-to-end encryption, deploy 1 (its DESIGN-SECURITY.md,
          # phase 4, step 2): enrolling in the blind store open, so the
          # doctor's device can make the account and migrate the plain
          # records; deploy 2 turns it off once the migration is verified
          services.expedientes.backend.e2eEnroll = true;

          services.wedding.profile = {
            enable = true;
            mode = "production";
            serverName = "xty-y-dan.net";
            ports = { nginx = 80; backend = 3001; };
          };

          services.directo.profile = {
            enable = true;
            mode = "production";
            serverName = "directo.hhefesto.dev";
            # Two Bend instances behind nginx (3012 free on xty): a deploy
            # restarts them one at a time, each only while the other answers
            # (directo-roll, directo's server/Roll.bend; its laws in
            # server/DEPLOY.bend). The user, 11-27: "change a site and keep it
            # up at all times".
            ports = { nginx = 80; backend = 3002; backendB = 3012; };
          };

          # A switch that changes nginx's configuration reloads nginx (its
          # workers finish their requests) instead of restarting it, which
          # takes every site on xty down for a moment (directo's rehearsal: 11
          # of 125 requests unanswered). Turning it on restarts nginx once.
          services.nginx.enableReload = true;

          services.xpsoasis.profile = {
            enable = true;
            mode = "production";
            serverName = "xpsoasis.hhefesto.dev";
            # Parent-domain session cookie so the Spectra sibling vhost can
            # authorize through /b/auth/me with the same cookie.
            cookieDomain = "xpsoasis.hhefesto.dev";
            spectraUrl = "https://aaspectra.xpsoasis.hhefesto.dev";
            ports = { nginx = 80; backend = 3003; };
            # The account production mails from and support notices go to:
            # the module's defaults before rdataa/xpsOasis#231 made the
            # deployment name them.
            adminEmail = "moperatico@rdataa.com";
            smtp = {
              from = "moperatico@rdataa.com";
              user = "moperatico@rdataa.com";
            };
          };

          # Spectra (web AAnalyzer) — production sibling of xpsoasis. nginx
          # port must be 80 so the ACME HTTP-01 challenge is reachable; the
          # engine stays on loopback 3004.
          services.aaspectra.profile = {
            enable = true;
            mode = "production";
            serverName = "aaspectra.xpsoasis.hhefesto.dev";
            ports = { nginx = 80; backend = 3004; };
            oasisUrl = "https://xpsoasis.hhefesto.dev";
          };

          # mugen's page and its chat: the site from the store, /api/ to
          # olimpo's tunnel on 127.0.0.1:3008 (services.mugen-web.origin there).
          services.mugen-web.ingress = {
            enable = true;
            serverName = "mugen.hhefesto.dev";
          };

          # El cubo de Leo, Leo's Rubik's cube (elcubodeleo.hhefesto.dev,
          # github:hhefesto/elcubodeleo): static files, served here. The
          # visitor's own device solves (Bend compiled to JavaScript, a Web
          # Worker per core, the tables fetched once from t/), so the site
          # does not depend on delfos. The workers share the tables in a
          # SharedArrayBuffer, which a browser gives only to a cross-origin
          # isolated page: hence the COOP and COEP headers on every answer.
          # The tables are kept brotli'd (t/*.br, sent with Content-Encoding
          # br; the page falls back on t/*.gz). The files sit in the nix
          # store with mtime 1, so no ETag or If-Modified-Since: a changed
          # file must never answer 304. No /api/: the site asks no server (a
          # browser that cannot share memory between its workers gets a
          # quick way on its own device; the user, 11-16: "I don't want
          # Edgar's site to use delfos at all").
          services.nginx.virtualHosts."elcubodeleo.hhefesto.dev" =
            let
              isolated = ''
                add_header Cross-Origin-Opener-Policy same-origin always;
                add_header Cross-Origin-Embedder-Policy require-corp always;
                add_header Cross-Origin-Resource-Policy same-origin always;
                add_header X-Content-Type-Options nosniff always;
              '';
            in
            {
              enableACME = true;
              forceSSL = true;
              root = "${inputs.elcubodeleo.packages.x86_64-linux.www}";
              extraConfig = ''
                etag off;
                if_modified_since off;
              ''
              + isolated;
              locations."/".extraConfig = "expires 5m;";
              locations."= /".extraConfig = "expires -1;";
              locations."= /index.html".extraConfig = "expires -1;";
              locations."= /tables.json".extraConfig = "expires -1;";
              # named by their contents: kept for good
              locations."/t/".extraConfig = ''
                expires max;
                gzip off;
              ''
              + isolated;
              locations."~ ^/t/.+\\.br$".extraConfig = ''
                types { }
                default_type application/octet-stream;
                expires max;
                gzip off;
                add_header Content-Encoding br always;
              ''
              + isolated;
            };
          # its earlier addresses, sent on to the new one with the path (301):
          # the user, 11-15: "instead of edgarsrubikscube, name it
          # elcubodeedgar"; 12-04: "rename elcubodeedgar to elcubodeleo ... if
          # you try to enter elcubodeedgar.hhefesto.dev you should be
          # redirected to elcubodeleo.hhefesto.dev"
          services.nginx.virtualHosts."elcubodeedgar.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            globalRedirect = "elcubodeleo.hhefesto.dev";
          };
          services.nginx.virtualHosts."edgarsrubicscube.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            globalRedirect = "elcubodeleo.hhefesto.dev";
          };

          # Telomare's deck (telomare.hhefesto.dev, hhefesto/telomare-site): the
          # low-level runtime's results and leads, a bend-frp page (the whole
          # deck is in index.html as HTML, the script runs the slides). Static
          # files from the store (mtime 1), so no ETag or If-Modified-Since:
          # a changed file must never answer 304.
          services.nginx.virtualHosts."telomare.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.telomare-site.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # cata's deck (cata.hhefesto.dev, hhefesto/cata-site): its theory, laws,
          # round trips and use cases (telomare first). Same static-file rules
          # as telomare's deck. Its DNS record (A, proxied) was made before this.
          services.nginx.virtualHosts."cata.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.cata-site.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # bendbis's page (bendbis.hhefesto.dev, hhefesto/bendbis-site): Bend
          # written in Bend, its gates and speed, credits to Bend, and what the
          # adjunction gives it (the user, 11-29). Same static-file rules as
          # telomare's deck. Its DNS record (A, proxied) was made before this.
          services.nginx.virtualHosts."bendbis.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.bendbis-site.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # directo's infrastructure deck (directo-devops.hhefesto.dev,
          # hhefesto/directo-devops-site): the OVH lab declared in Nix and
          # proven in Bend, and directo's backups on xty (the user, 11-26: "you
          # can publish"). Same static-file rules as telomare's deck. Its DNS
          # record (A, proxied) was made before this.
          services.nginx.virtualHosts."directo-devops.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.directo-devops-site.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # The CUDA release lab's deck (cuda-release-lab.hhefesto.dev,
          # hhefesto/cuda-release-lab, deck/): the lab itself runs only on
          # olimpo, in VMs; this is its page. Same static-file rules as the
          # other decks. Its DNS record (A, proxied) is made through
          # Cloudflare's API, 12-05.
          services.nginx.virtualHosts."cuda-release-lab.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.cuda-release-lab.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
              charset utf-8;
              charset_types text/plain text/markdown;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # encaje (encaje.hhefesto.dev, hhefesto/encaje): a reference and a
          # canvas photographed (or picked) on the phone, pins on both, the
          # fitted reference over the canvas and the corrections in cm. All
          # on the visitor's device: no /api/, nothing uploaded. Same
          # static-file rules as the decks. Its DNS record (A, proxied) is
          # made through Cloudflare's API, 12-05.
          services.nginx.virtualHosts."encaje.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.encaje.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # The telomare-laws report (telomare-laws.hhefesto.dev,
          # hhefesto/telomare-laws-site): Telomare rebuilt from nine sealed laws,
          # proved, judged on hidden programs (the user, 12-04: "I want a full
          # deck ... I also want a hhefesto.dev subdomain linked to that"). Same
          # static-file rules as telomare's deck. Its DNS record (A, proxied)
          # was made before this, through Cloudflare's API, 12-04.
          services.nginx.virtualHosts."telomare-laws.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.telomare-laws-site.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
            # A slide's own address, /N (bend-deck 651e9c7; the user, 12-09:
            # "/ being the #all view and a single slide to be an api
            # endpoint"): the deck's page, whose script shows slide N alone.
            # Only bare numbers: the page's scripts are relative
            # (./chunk-*.js), so /N/ would ask for /N/chunk-*.js; it is sent
            # to /N.
            locations."~ ^/[1-9][0-9]*$".extraConfig = ''
              try_files /index.html =404;
              expires -1;
            '';
            locations."~ ^/([1-9][0-9]*)/$".return = "301 /$1";
          };

          # xpsoasis's infrastructure deck (xpsoasis-devops.hhefesto.dev,
          # hhefesto/xpsoasis-devops-site): oasis-infra's phase 3 (the user,
          # 11-27: "also publish the xpsoasis deck"). Same rules as directo's
          # deck. Its DNS record (A, proxied) was made before this, by
          # OpenTofu (directo's infra/tf/xty.nix).
          services.nginx.virtualHosts."xpsoasis-devops.hhefesto.dev" = {
            enableACME = true;
            forceSSL = true;
            root = "${inputs.xpsoasis-devops-site.packages.x86_64-linux.www}";
            extraConfig = ''
              etag off;
              if_modified_since off;
              add_header X-Content-Type-Options nosniff always;
            '';
            locations."/".extraConfig = "expires 5m;";
            locations."= /".extraConfig = "expires -1;";
            locations."= /index.html".extraConfig = "expires -1;";
          };

          # All four hhefesto.dev certificates were issued on 2026-09-19 during
          # the first switch (records existed and resolved beforehand). If a
          # vhost is ever added before its DNS record, guard its order unit
          # with `systemd.services."acme-<name>".wantedBy = mkForce [ ]` so a
          # failed order cannot fail the switch (deploy war story 2).
        };

        mkHost = { hostModules, extraSpecialArgs ? {} }: nixpkgs.lib.nixosSystem {
          inherit system;
          modules = [ inputs.determinate.nixosModules.default (import ./enc-update.nix { bend = inputs.bend2.packages.${system}.default; }) ] ++ hostModules;
          specialArgs = { inherit inputs; } // extraSpecialArgs;
        };
      in {
        nixosConfigurations.delfos = mkHost {
          hostModules = [
            ./delfos.nix
            ./configuration.nix
            ./configuration-gui.nix
            workstationServices
            (home-manager-module { xmobarrc = ./xmobarrc-delfos; })
          ];
          extraSpecialArgs = { xmonadLogWidth = 56; tmuxAccent = "#7fff00"; };
        };

        nixosConfigurations.olimpo = mkHost {
          hostModules = [
            ./olimpo.nix
            ./configuration.nix
            ./configuration-gui.nix
            workstationServices
            (home-manager-module { xmobarrc = ./xmobarrc-olimpo; })
          ];
          extraSpecialArgs = { xmonadLogWidth = 60; tmuxAccent = "#7fff00"; };
        };

        nixosConfigurations.xty = mkHost {
          hostModules = [
            ./xty.nix
            ./configuration-core.nix
            xtyServices
            # directo's binary cache, cache.hhefesto.dev (files olimpo signs);
            # directo's ops/cache since 2026-12-02
            inputs.directo.nixosModules.directo-cache
            # loopback-only Prometheus + SLO/host alerts for xty
            ./xty-observability.nix
            # Grafana + a dummy Alertmanager behind the same login, at
            # prometheus.hhefesto.dev/grafana/ and /alertmanager/
            ./xty-dashboards.nix
            # where the alerts go: email to both addresses (the user, 12-09)
            ./xty-alerts.nix
            # xty sends that mail itself: Postfix on loopback, DKIM
            ./xty-mail.nix
            xtyAlerts
          ];
          # Red tmux status bar: this is production.
          extraSpecialArgs = { tmuxAccent = "#ff5f5f"; };
        };

        deploy.nodes.xty = {
          hostname = "62.238.6.4";
          profiles.system = {
            sshUser = "root";
            path = deploy-rs.lib.${system}.activate.nixos self.nixosConfigurations.xty;
            # 2026-07-07: a benign `user activation for root failed`
            # (dbus-broker user-unit reload on a headless host) made
            # magic-rollback treat a successful activation as failed; the
            # rollback re-activation then hung with all services stopped
            # (production outage). Pre-deploy checks gate correctness
            # instead; roll back manually via system profile generations.
            magicRollback = false;
            autoRollback = false;
          };
        };
      };

      perSystem = { pkgs, system, ... }:
        let
          lib = pkgs.lib;
          xtyCfg = self.nixosConfigurations.xty.config;
          xtyPostgresPackageMajor = lib.versions.major xtyCfg.services.postgresql.package.version;
          xtyPostgresUsers = map (user: user.name) xtyCfg.services.postgresql.ensureUsers;
          xtyPostgresSetupPostStart = xtyCfg.systemd.services.postgresql-setup.postStart or "";
          xtyNginxVhosts = xtyCfg.services.nginx.virtualHosts;
          xtyRefl = xtyCfg.systemd.services.refl.serviceConfig;
          hasXtyVhost = name: builtins.hasAttr name xtyNginxVhosts;
          hasSsl443 = name:
            let listen = if hasXtyVhost name then xtyNginxVhosts.${name}.listen else [];
            in builtins.any (entry: entry.port == 443 && (entry.ssl or false)) listen;
          hasAll = expected: actual: builtins.all (value: builtins.elem value actual) expected;
          hasUnit = unit: units: builtins.elem unit units;
          checkFailures =
            lib.optionals (xtyPostgresPackageMajor != xtyPostgresMajor) [
              "xty PostgreSQL package major is ${xtyPostgresPackageMajor}, expected ${xtyPostgresMajor}"
            ]
            ++ lib.optionals (!(hasAll [ "expedientes" "wedding" "directo" "aanalyzer_yesod" ] xtyCfg.services.postgresql.ensureDatabases)) [
              "xty PostgreSQL ensureDatabases must contain expedientes, wedding, directo, and aanalyzer_yesod"
            ]
            ++ lib.optionals (!(hasAll [ "expedientes" "wedding" "directo" "analyzer" ] xtyPostgresUsers)) [
              "xty PostgreSQL ensureUsers must contain expedientes, wedding, directo, and analyzer"
            ]
            ++ lib.optionals (lib.hasInfix "ALTER USER" (xtyCfg.systemd.services.postgresql.postStart or "")) [
              "xty PostgreSQL password hooks must not run in postgresql.postStart"
            ]
            ++ lib.optionals (!(lib.hasInfix "ALTER USER expedientes" xtyPostgresSetupPostStart)) [
              "xty PostgreSQL setup must set the expedientes role password"
            ]
            ++ lib.optionals (!(lib.hasInfix "ALTER USER wedding" xtyPostgresSetupPostStart)) [
              "xty PostgreSQL setup must set the wedding role password"
            ]
            ++ lib.optionals (!(lib.hasInfix "ALTER USER directo" xtyPostgresSetupPostStart)) [
              "xty PostgreSQL setup must set the directo role password"
            ]
            ++ lib.optionals (!(lib.hasInfix "ALTER USER analyzer" xtyPostgresSetupPostStart)) [
              "xty PostgreSQL setup must set the analyzer role password"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.wedding-migrate.after)) [
              "wedding-migrate must start after postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.wedding-migrate.requires)) [
              "wedding-migrate must require postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.wedding-backend.after)) [
              "wedding-backend must start after postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "wedding-migrate.service" xtyCfg.systemd.services.wedding-backend.requires)) [
              "wedding-backend must require wedding-migrate.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.directo-migrate.after)) [
              "directo-migrate must start after postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.directo-migrate.requires)) [
              "directo-migrate must require postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.directo-backend.after)) [
              "directo-backend must start after postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "directo-migrate.service" xtyCfg.systemd.services.directo-backend.requires)) [
              "directo-backend must require directo-migrate.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.xpsoasis-backend.after)) [
              "xpsoasis-backend must start after postgresql-setup.service"
            ]
            ++ lib.optionals (!(hasUnit "postgresql-setup.service" xtyCfg.systemd.services.xpsoasis-backend.requires)) [
              "xpsoasis-backend must require postgresql-setup.service"
            ]
            # xty has no seed unit: the bootstrap dump it restored from holds
            # the records in the clear (docxty's DESIGN-SECURITY.md, phase 4),
            # and a seed unit whose guard went missing would drop the database
            ++ lib.optionals (xtyCfg.systemd.services ? expedientes-seed) [
              "expedientes-seed must not exist on xty: no startingBackup (it would restore the clear bootstrap dump)"
            ]
            ++ lib.optionals (!(hasXtyVhost "docxty.net")) [
              "nginx must define docxty.net vhost"
            ]
            ++ lib.optionals (!(hasXtyVhost "xty-y-dan.net")) [
              "nginx must define xty-y-dan.net vhost"
            ]
            ++ lib.optionals (!(hasXtyVhost "directo.hhefesto.dev")) [
              "nginx must define directo.hhefesto.dev vhost"
            ]
            ++ lib.optionals (!(hasXtyVhost "xpsoasis.hhefesto.dev")) [
              "nginx must define xpsoasis.hhefesto.dev vhost"
            ]
            ++ lib.optionals (!(hasXtyVhost "aaspectra.xpsoasis.hhefesto.dev")) [
              "nginx must define aaspectra.xpsoasis.hhefesto.dev vhost"
            ]
            ++ lib.optionals (!(hasSsl443 "docxty.net")) [
              "docxty.net must listen on 443 with ssl"
            ]
            ++ lib.optionals (!(hasSsl443 "xty-y-dan.net")) [
              "xty-y-dan.net must listen on 443 with ssl"
            ]
            ++ lib.optionals (!(hasSsl443 "directo.hhefesto.dev")) [
              "directo.hhefesto.dev must listen on 443 with ssl"
            ]
            ++ lib.optionals (!(hasSsl443 "xpsoasis.hhefesto.dev")) [
              "xpsoasis.hhefesto.dev must listen on 443 with ssl"
            ]
            ++ lib.optionals (!(hasSsl443 "aaspectra.xpsoasis.hhefesto.dev")) [
              "aaspectra.xpsoasis.hhefesto.dev must listen on 443 with ssl"
            ]
            ++ lib.optionals ((xtyCfg.systemd.services.xpsoasis-backend.environment.AANALYZER_WORKER or "") != "1") [
              "xpsoasis backend must own the deferred-job worker (AANALYZER_WORKER=1)"
            ]
            ++ lib.optionals ((toString xtyCfg.services.wedding.backend.databaseUrlFile) != "/run/agenix/wedding-backend-env") [
              "wedding backend must use the production DATABASE_URL secret"
            ]
            ++ lib.optionals ((toString xtyCfg.services.wedding.backend.adminPasswordHashFile) != "/run/credentials/wedding-backend.service/admin-hash") [
              "wedding backend must read the admin hash via systemd LoadCredential"
            ]
            ++ lib.optionals ((toString (lib.head (xtyCfg.systemd.services.directo-backend.serviceConfig.EnvironmentFile or [ "" ]))) != "/run/agenix/directo-backend-env") [
              "directo backend must use the production env secret (DATABASE_URL + Mercado Pago)"
            ]
            ++ lib.optionals ((xtyCfg.systemd.services.directo-backend.environment.DIRECTO_ADMIN_PASSWORD_HASH_FILE or "") != "/run/credentials/directo-backend.service/admin-hash") [
              "directo backend must read the admin hash via systemd LoadCredential"
            ]
            ++ lib.optionals (!(xtyCfg.systemd.services ? directo-backend-b && xtyCfg.systemd.services ? directo-roll)) [
              "directo must run two instances (directo-backend, directo-backend-b) deployed by directo-roll"
            ]
            ++ lib.optionals ((toString (lib.head (xtyCfg.systemd.services.directo-backend-b.serviceConfig.EnvironmentFile or [ "" ]))) != "/run/agenix/directo-backend-env") [
              "directo's second instance must use the production env secret"
            ]
            ++ lib.optionals ((xtyCfg.systemd.services.directo-backend-b.environment.DIRECTO_ADMIN_PASSWORD_HASH_FILE or "") != "/run/credentials/directo-backend-b.service/admin-hash") [
              "directo's second instance must read the admin hash via systemd LoadCredential"
            ]
            ++ lib.optionals (xtyCfg.systemd.services.directo-backend.restartIfChanged or true || xtyCfg.systemd.services.directo-backend-b.restartIfChanged or true) [
              "a switch must not restart directo's instances (directo-roll does, one at a time)"
            ]
            ++ lib.optionals ((xtyCfg.systemd.services.directo-backend.serviceConfig.MemoryMax or "") != "256M" || (xtyCfg.systemd.services.directo-backend.serviceConfig.TasksMax or 0) != 128
                 || (xtyCfg.systemd.services.directo-backend-b.serviceConfig.MemoryMax or "") != "256M" || (xtyCfg.systemd.services.directo-backend-b.serviceConfig.TasksMax or 0) != 128) [
              "directo backend instances must keep their cgroup limits (MemoryMax=256M, TasksMax=128)"
            ]
            ++ lib.optionals (!xtyCfg.services.nginx.enableReload) [
              "nginx must reload on a configuration change, not restart (every xty site would go down)"
            ]
            ++ lib.optionals ((toString (lib.head (xtyCfg.systemd.services.xpsoasis-backend.serviceConfig.EnvironmentFile or [ "" ]))) != "/run/agenix/xpsoasis-backend-env") [
              "xpsoasis backend must use the production AANALYZER_PGPASS secret"
            ]
            ++ lib.optionals ((xtyRefl.MemoryMax or "") != "2048M" || (xtyRefl.MemorySwapMax or 1) != 0 || (xtyRefl.TasksMax or 0) != 128) [
              "refl must keep its memory, swap and task limits (2048M, no swap, 128 tasks)"
            ]
            ++ lib.optionals ((xtyRefl.CapabilityBoundingSet or "x") != "" || (xtyRefl.NoNewPrivileges or false) != true) [
              "refl must run without capabilities and with NoNewPrivileges"
            ]
            ++ lib.optionals (builtins.elem 3007 xtyCfg.networking.firewall.allowedTCPPorts) [
              "refl must not expose port 3007 once it is behind the ingress"
            ]
            ++ lib.optionals (!(hasXtyVhost "refl.hhefesto.dev")) [
              "nginx must define refl.hhefesto.dev vhost"
            ]
            ++ lib.optionals (!(hasSsl443 "refl.hhefesto.dev")) [
              "refl.hhefesto.dev must listen on 443 with ssl"
            ]
            # Prometheus has no login of its own: its public vhost must be
            # HTTPS-only and password-guarded, and Prometheus itself must
            # stay on loopback.
            ++ lib.optionals (!(hasXtyVhost "prometheus.hhefesto.dev")
                 || xtyNginxVhosts."prometheus.hhefesto.dev".basicAuthFile == null
                 || !xtyNginxVhosts."prometheus.hhefesto.dev".forceSSL
                 || !xtyNginxVhosts."prometheus.hhefesto.dev".enableACME) [
              "prometheus.hhefesto.dev must force SSL (ACME) and require basic auth"
            ]
            ++ lib.optionals (xtyCfg.services.prometheus.listenAddress != "127.0.0.1") [
              "Prometheus must listen on 127.0.0.1 only"
            ]
            # Grafana trusts the X-WEBAUTH-USER header (auth.proxy): it must
            # be reachable only through nginx's login, which sets it.
            ++ lib.optionals (xtyCfg.services.grafana.enable
                 && xtyCfg.services.grafana.settings.server.http_addr != "127.0.0.1") [
              "Grafana must listen on 127.0.0.1 only"
            ]
            ++ lib.optionals (xtyCfg.services.grafana.enable
                 && !(lib.hasInfix "proxy_set_header X-WEBAUTH-USER $remote_user"
                        (xtyNginxVhosts."prometheus.hhefesto.dev".locations."/grafana/".extraConfig or ""))) [
              "nginx must set Grafana's X-WEBAUTH-USER from its own basic auth"
            ]
            ++ lib.optionals (xtyCfg.services.prometheus.alertmanager.enable
                 && xtyCfg.services.prometheus.alertmanager.listenAddress != "127.0.0.1") [
              "Alertmanager must listen on 127.0.0.1 only"
            ]
            # The dashboard must never reach the public internet unprotected,
            # and the password must never be a command-line argument.
            ++ lib.optionals (!(lib.any (a: a == "--dashboard-password-file")
                 (lib.splitString " " (xtyRefl.ExecStart or "")))) [
              "refl must be given a dashboard password file"
            ]
            ++ lib.optionals ((lib.head ((xtyCfg.systemd.services.refl.serviceConfig.LoadCredential or [ "" ]) ++ [ "" ]))
                 != "dashboard-password:/run/agenix/refl-dashboard-password") [
              "refl must read the dashboard password from the agenix secret"
            ]
            # Without the real-IP block every visit geolocates to Cloudflare.
            ++ lib.optionals (!(lib.hasInfix "real_ip_header CF-Connecting-IP"
                 (xtyCfg.services.nginx.virtualHosts."refl.hhefesto.dev".extraConfig or ""))) [
              "refl.hhefesto.dev must recover the client address from CF-Connecting-IP"
            ]
            ++ lib.optionals (!xtyCfg.nix.gc.automatic) [
              "xty must run automatic Nix garbage collection to protect its 75 GB disk"
            ]
            ++ lib.optionals (!(xtyCfg.services.prometheus.enable && xtyCfg.services.prometheus.listenAddress == "127.0.0.1")) [
              "xty must run Prometheus on loopback (127.0.0.1) only"
            ]
            ++ lib.optionals (lib.any (p: builtins.elem p xtyCfg.networking.firewall.allowedTCPPorts) [ 9090 9100 9115 9558 ]) [
              "xty observability ports (9090, 9100, 9115, 9558) must never be opened in the firewall"
            ];
          preDeployXty = pkgs.runCommand "pre-deploy-xty" {} ''
            ${if checkFailures == [] then ''
              echo "pre-deploy-xty pure checks passed"
              touch "$out"
            '' else ''
              printf '%s\n' ${lib.escapeShellArgs checkFailures}
              exit 1
            ''}
          '';
          # Health check for the expedientes (docxty) restic backups on xty.
          # Fails unless the timer is live, the last run succeeded, the latest
          # snapshot is fresh (< 26 h) and contains both the DB dump and the
          # HTML dir, and the repository passes a metadata integrity check.
          checkDocxtyBackups = pkgs.writeShellApplication {
            name = "check-docxty-backups";
            runtimeInputs = [ pkgs.coreutils pkgs.gnugrep pkgs.jq pkgs.openssh ];
            text = ''
              set -euo pipefail

              host="''${DOCXTY_BACKUP_HOST:-root@62.238.6.4}"
              max_age_seconds=$(( 26 * 3600 ))
              # one ssh connection shared by every call (a new one costs
              # ~2.6 s to xty); deploy-xty opens it before its gates
              ssh_opts=(-o BatchMode=yes -o ConnectTimeout=10 -o ControlMaster=auto -o "ControlPath=''${XDG_RUNTIME_DIR:-/tmp}/ssh-xty-%C" -o ControlPersist=120)

              remote() {
                # shellcheck disable=SC2029
                ssh "''${ssh_opts[@]}" "$host" "$@"
              }

              fail() {
                printf 'check-docxty-backups: FAIL: %s\n' "$*" >&2
                exit 1
              }

              echo "==> 1/4 expedientes-backup.timer"
              remote "systemctl is-active --quiet expedientes-backup.timer" \
                || fail "expedientes-backup.timer is not active on $host"
              remote "systemctl show expedientes-backup.timer -p LastTriggerUSec -p NextElapseUSecRealtime --no-pager"

              echo "==> 2/4 last expedientes-backup.service run"
              result="$(remote "systemctl show -p Result --value expedientes-backup.service" | tr -d '[:space:]')"
              [ "$result" = "success" ] \
                || fail "last expedientes-backup.service run: Result=$result (expected success)"
              echo "Result=success"

              echo "==> 3/4 latest restic snapshot (freshness + contents)"
              snapshot_json="$(remote "expedientes-restic snapshots --latest 1 --json")"
              snapshot_count="$(jq 'length' <<< "$snapshot_json")"
              [ "$snapshot_count" -ge 1 ] || fail "restic repository has no snapshots"

              snapshot_time="$(jq -r '.[-1].time' <<< "$snapshot_json")"
              snapshot_epoch="$(date -d "$snapshot_time" +%s)"
              now_epoch="$(date +%s)"
              age_seconds=$(( now_epoch - snapshot_epoch ))
              [ "$age_seconds" -le "$max_age_seconds" ] \
                || fail "latest snapshot is $(( age_seconds / 3600 )) h old (limit: 26 h)"

              jq -e '.[-1].paths | any(endswith("expedientes.dump"))' <<< "$snapshot_json" >/dev/null \
                || fail "latest snapshot does not contain expedientes.dump"
              # Patient HTML lives in the DB (patients.body_html) since the
              # docxty migration. The legacy html dir was deleted from xty on
              # 2026-12-09, after each of its 1586 files was checked equal to
              # its patient's body_html (docxty deea796, README); it is only in
              # older snapshots (e.g. 53235259, 2026-07-04), so a snapshot
              # that has it is the odd one now.
              if jq -e '.[-1].paths | any(. == "/var/lib/expedientes/html")' <<< "$snapshot_json" >/dev/null; then
                echo "note: the latest snapshot has /var/lib/expedientes/html, deleted 2026-12-09 (patient HTML lives in the DB)"
              fi
              jq -r '.[-1] | "id=\(.short_id) time=\(.time) paths=\(.paths | join(","))"' <<< "$snapshot_json"
              echo "snapshot age: $(( age_seconds / 3600 )) h"

              if [ "''${DOCXTY_BACKUP_CHECK_FAST:-0}" = "1" ]; then
                echo "==> 4/4 restic check skipped (DOCXTY_BACKUP_CHECK_FAST=1)"
              else
                echo "==> 4/4 restic repository integrity (metadata)"
                remote "expedientes-restic check" \
                  || fail "restic check reported errors"
              fi

              echo "check-docxty-backups: all checks passed"
            '';
          };
          # Health check for directo's nightly restic backups on olimpo.
          # Fails unless the timer is live, the last run succeeded, the latest
          # snapshot is fresh (< 26 h) and contains /directo.sql, and (unless
          # fast mode) restic check passes.
          checkDirectoBackups = pkgs.writeShellApplication {
            name = "check-directo-backups";
            runtimeInputs = [ pkgs.coreutils pkgs.jq pkgs.restic pkgs.systemd ];
            text = ''
              set -euo pipefail

              repo="''${DIRECTO_BACKUP_REPO:-/home/hhefesto/backups/directo-restic}"
              pw_file="''${RESTIC_PASSWORD_FILE:-/run/agenix/directo-backup-restic}"
              max_age_seconds=$(( 26 * 3600 ))

              fail() {
                printf 'check-directo-backups: FAIL: %s\n' "$*" >&2
                exit 1
              }

              echo "==> 1/4 directo-backup.timer"
              systemctl is-active --quiet directo-backup.timer \
                || fail "directo-backup.timer is not active on olimpo"
              systemctl show directo-backup.timer -p LastTriggerUSec -p NextElapseUSecRealtime --no-pager

              echo "==> 2/4 directo-backup.service last run"
              svc_result="$(systemctl show directo-backup.service -p Result --value)"
              [ "$svc_result" = "success" ] \
                || fail "directo-backup.service last Result is '$svc_result' (expected success)"

              echo "==> 3/4 latest restic snapshot ($repo)"
              [ -r "$pw_file" ] || fail "cannot read restic password file $pw_file"
              snapshot_json="$(RESTIC_PASSWORD_FILE="$pw_file" restic -r "$repo" snapshots --json)" \
                || fail "restic snapshots failed on $repo"
              snapshot_count="$(jq 'length' <<< "$snapshot_json")"
              [ "$snapshot_count" -ge 1 ] || fail "restic repository $repo has no snapshots"

              snapshot_time="$(jq -r '.[-1].time' <<< "$snapshot_json")"
              snapshot_epoch="$(date -d "$snapshot_time" +%s)"
              now_epoch="$(date +%s)"
              age_seconds=$(( now_epoch - snapshot_epoch ))
              [ "$age_seconds" -le "$max_age_seconds" ] \
                || fail "latest directo snapshot is $(( age_seconds / 3600 )) h old (limit: 26 h)"

              jq -e '.[-1].paths | any(endswith("directo.sql"))' <<< "$snapshot_json" >/dev/null \
                || fail "latest directo snapshot does not contain directo.sql"
              jq -r '.[-1] | "id=\(.short_id) time=\(.time) paths=\(.paths | join(","))"' <<< "$snapshot_json"
              echo "snapshot age: $(( age_seconds / 3600 )) h"

              if [ "''${DIRECTO_BACKUP_CHECK_FAST:-0}" = "1" ]; then
                echo "==> 4/4 restic check skipped (DIRECTO_BACKUP_CHECK_FAST=1)"
              else
                echo "==> 4/4 restic repository integrity (metadata)"
                RESTIC_PASSWORD_FILE="$pw_file" restic -r "$repo" check \
                  || fail "restic check reported errors on $repo"
              fi

              echo "check-directo-backups: all checks passed"
            '';
          };
          preDeployXtyLive = pkgs.writeShellApplication {
            name = "pre-deploy-xty-live";
            runtimeInputs = [ pkgs.coreutils pkgs.gnugrep pkgs.openssh ];
            text = ''
              set -euo pipefail

              host="''${PRE_DEPLOY_XTY_HOST:-root@62.238.6.4}"
              desired_major="${xtyPostgresMajor}"
              # one ssh connection shared by every call (a new one costs
              # ~2.6 s to xty); deploy-xty opens it before its gates
              ssh_opts=(-o BatchMode=yes -o ConnectTimeout=10 -o ControlMaster=auto -o "ControlPath=''${XDG_RUNTIME_DIR:-/tmp}/ssh-xty-%C" -o ControlPersist=120)

              remote() {
                # shellcheck disable=SC2029
                ssh "''${ssh_opts[@]}" "$host" "$@"
              }

              fail() {
                printf 'pre-deploy-xty-live: %s\n' "$*" >&2
                exit 1
              }

              live_version_num="$(remote "runuser -u postgres -- psql -tAc 'SHOW server_version_num;'" | tr -d '[:space:]')"
              [[ "$live_version_num" =~ ^[0-9]+$ ]] || fail "could not read live PostgreSQL server_version_num from $host"
              live_major="$((live_version_num / 10000))"
              if [ "$live_major" != "$desired_major" ]; then
                fail "live PostgreSQL major is $live_major, but this deployment is pinned to $desired_major"
              fi

              remote "test -d /var/lib/postgresql/$desired_major" \
                || fail "missing /var/lib/postgresql/$desired_major on $host"
              remote "test -e /var/lib/expedientes/.seeded" \
                || fail "missing /var/lib/expedientes/.seeded; expedientes seed could drop and restore the DB"

              # NOTE first deploy of directo/xpsoasis: these services do not
              # exist on xty yet, so this live check will fail; deploy that
              # one time with `deploy .#xty` directly, then this gate applies.
              for service in postgresql nginx expedientes-backend wedding-migrate wedding-backend directo-migrate directo-backend directo-backend-b directo-roll xpsoasis-backend refl; do
                remote "systemctl is-active --quiet $service" \
                  || fail "$service is not active on $host"
              done

              expedientes_tables="$(remote "runuser -u postgres -- psql -d expedientes -tAc \"select count(*) from information_schema.tables where table_schema='public';\"" | tr -d '[:space:]')"
              [[ "$expedientes_tables" =~ ^[0-9]+$ ]] \
                || fail "could not count expedientes public tables"
              [ "$expedientes_tables" -gt 0 ] \
                || fail "expedientes database has no public tables"

              directo_tables="$(remote "runuser -u postgres -- psql -d directo -tAc \"select count(*) from information_schema.tables where table_schema='public';\"" | tr -d '[:space:]')"
              [[ "$directo_tables" =~ ^[0-9]+$ ]] \
                || fail "could not count directo public tables"
              [ "$directo_tables" -gt 0 ] \
                || fail "directo database has no public tables"

              for port in 3002 3012; do
                code="$(remote "curl -sS -o /dev/null -w '%{http_code}' -m 5 http://127.0.0.1:$port/api/products" | tr -d '[:space:]')"
                [ "$code" = "200" ] \
                  || fail "directo instance on 127.0.0.1:$port returned HTTP $code (expected 200)"
              done

              echo "pre-deploy-xty-live checks passed"
            '';
          };
          deployXty = pkgs.writeShellApplication {
            name = "deploy-xty";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.openssh
              pkgs.nix
              deploy-rs.packages.${system}.deploy-rs
            ];
            text = ''
              set -euo pipefail

              # The gates (the backups, the pure and live checks, the flake's
              # checks) and the closure's build are independent, so they run
              # at once (one after another they took ~4 min of the deploy's
              # ~5); xty is deployed only when every one has passed.
              # One ssh connection to xty is shared by the gates' ~25 calls.
              dir="$(mktemp -d)"
              trap 'rm -rf "$dir"' EXIT
              ssh -fN -o BatchMode=yes -o ConnectTimeout=10 -o ControlMaster=auto \
                -o "ControlPath=''${XDG_RUNTIME_DIR:-/tmp}/ssh-xty-%C" -o ControlPersist=120 \
                root@62.238.6.4 < /dev/null > /dev/null 2>&1 || true

              gate() {
                local name="$1"; shift
                if "$@" > "$dir/$name.log" 2>&1; then echo 0; else echo "$?"; fi > "$dir/$name.rc"
              }
              names=(docxty-backups directo-backups pure-check live-check closure flake-check)
              start=$SECONDS
              echo "==> In parallel: ''${names[*]}"
              gate docxty-backups ${checkDocxtyBackups}/bin/check-docxty-backups &
              gate directo-backups ${checkDirectoBackups}/bin/check-directo-backups &
              gate pure-check nix build .#checks.x86_64-linux.pre-deploy-xty -L &
              gate live-check ${preDeployXtyLive}/bin/pre-deploy-xty-live &
              gate closure nix build --no-link .#nixosConfigurations.xty.config.system.build.toplevel -L &
              # deploy-rs's own check (nix flake check), run here with the
              # others; so deploy below skips it
              gate flake-check nix flake check -L &
              wait

              failed=()
              for name in "''${names[@]}"; do
                rc="$(cat "$dir/$name.rc")"
                echo "==> $name (exit $rc)"
                cat "$dir/$name.log"
                [ "$rc" = 0 ] || failed+=("$name")
              done
              echo "==> gates done in $(( SECONDS - start )) s"
              if [ "''${#failed[@]}" -gt 0 ]; then
                echo "deploy-xty: FAILED: ''${failed[*]}; nothing deployed" >&2
                exit 1
              fi
              if [ "''${DEPLOY_XTY_CHECK_ONLY:-0}" = "1" ]; then
                echo "deploy-xty: every gate passed; not deployed (DEPLOY_XTY_CHECK_ONLY=1)"
                exit 0
              fi

              echo "==> Deploying xty"
              deploy --skip-checks .#xty
            '';
          };

          # catch-up (enc-update.bend, "enc-update catch-up"): ~/src/enc's
          # lock moved up to what this machine runs (enc-update's clone, when
          # its nixpkgs is the running one), committed, not pushed (the
          # user, 2026-12-09: "Make a nix flake app that fixes this and
          # catches up"); nix itself is the caller's own
          catchUp = pkgs.writeShellApplication {
            name = "catch-up";
            runtimeInputs = [
              (import ./enc-update-bin.nix { inherit pkgs; bend = inputs.bend2.packages.${pkgs.stdenv.hostPlatform.system}.default; })
              pkgs.jq
              pkgs.gitMinimal
              pkgs.coreutils
            ];
            text = ''exec enc-update catch-up "$@"'';
          };

          # rotate-keys (rotate-keys.bend, rotate-keys.nix): the user's ssh
          # key rotated by himself in his own terminal. Its config comes from
          # this repo's own options, so it names the keys that are in use
          # without a second list to keep: where deploys log in, the places
          # of ./ssh-keys it may edit, the key files enc-update (the builder's
          # user's ~/.ssh/id_ed25519, ssh's default, from a unit with no
          # agent) and the mugen-web tunnel use, and agenix's recipients.
          rotateKeys =
            let
              olimpoCfg = self.nixosConfigurations.olimpo.config;
              node = self.deploy.nodes.xty;
              encUser = olimpoCfg.services.enc-update.user;
              recipients = lib.unique (lib.concatMap (s: s.publicKeys) (builtins.attrValues (import ./secrets/secrets.nix)));
              blob = k: builtins.elemAt (lib.splitString " " k) 1;
            in
            import ./rotate-keys.nix {
              inherit pkgs;
              bend = inputs.bend2.packages.${system}.default;
              conf = lib.concatMapStrings (l: l + "\n") ([
                "user ${encUser}"
                "xty ${node.profiles.system.sshUser}@${node.hostname}"
                "xty.place root@xty"
                "rotate hhefesto@*"
                "rotate root@xty"
                "need enc-update ${olimpoCfg.users.users.${encUser}.home}/.ssh/id_ed25519"
                "need tunnel ${olimpoCfg.services.mugen-web.origin.tunnel.identityFile}"
              ] ++ map (k: "agenix ${blob k}") recipients);
            };
        in {
        checks.pre-deploy-xty = preDeployXty;

        # xty's alerts mail both addresses, with no label or annotation but
        # the shown ones, through a throwaway mailbox in the sandbox
        # (xty-alerts-check.nix)
        checks.xty-alerts = import ./xty-alerts-check.nix { inherit pkgs xtyCfg; };

        # xty's Postfix: its configuration as xty evaluates it, who it takes
        # mail from and to, and a mail signed by its OpenDKIM configuration
        # verified against the DKIM record as published (xty-mail-check.nix)
        checks.xty-mail = import ./xty-mail-check.nix { inherit pkgs xtyCfg; };

        # rotate-keys' laws (its build proves them) and its dry run, on
        # throwaway keys in the sandbox
        checks.rotate-keys = rotateKeys.check;

        # `nix run .#rotate-keys` in your own terminal; `-- dry-run` anywhere
        apps.rotate-keys = {
          type = "app";
          program = "${rotateKeys.app}/bin/rotate-keys";
        };

        apps.check-docxty-backups = {
          type = "app";
          program = "${checkDocxtyBackups}/bin/check-docxty-backups";
        };

        apps.check-directo-backups = {
          type = "app";
          program = "${checkDirectoBackups}/bin/check-directo-backups";
        };

        # `nix run ~/src/enc#catch-up`, when `ns` is refused for an older
        # nixpkgs than the running one (enc-update switched it, and enc
        # doesn't have that lock yet)
        apps.catch-up = {
          type = "app";
          program = "${catchUp}/bin/catch-up";
        };

        apps.pre-deploy-xty-live = {
          type = "app";
          program = "${preDeployXtyLive}/bin/pre-deploy-xty-live";
        };

        apps.deploy-xty = {
          type = "app";
          program = "${deployXty}/bin/deploy-xty";
        };

        devShells.default = pkgs.mkShell {
          packages = [
            deploy-rs.packages.${system}.deploy-rs
            inputs.agenix.packages.${system}.default
            pkgs.haskell-language-server
            pkgs.nil
          ];
        };

        packages = let
          hosts = self.nixosConfigurations;
          entries = builtins.map (name: {
            inherit name;
            path = hosts.${name}.config.system.build.toplevel;
          }) (builtins.attrNames hosts);
        in {
          default = pkgs.linkFarm "all-hosts" entries;
          llm-transcript = import ./llm-transcript.nix { inherit pkgs; };
          wa-send = import ./wa-send.nix {
            inherit pkgs;
            bend = inputs.bend2.packages.${pkgs.stdenv.hostPlatform.system}.default;
          };
          # `nix run .#rotate-keys`, as apps.rotate-keys
          rotate-keys = rotateKeys.app;
          delfos = hosts.delfos.config.system.build.toplevel;
          olimpo = hosts.olimpo.config.system.build.toplevel;
          xty = hosts.xty.config.system.build.toplevel;
        };
      };
    };
}
