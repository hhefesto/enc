{
  description = "enc/fleet: plan B on OVH (web-a, web-b, mon, dev) and its rehearsal";

  inputs = {
    # the pins directo's plan-terranix ran with
    nixpkgs.url = "github:NixOS/nixpkgs/0bb7ec54c8483066ec9d7720e780a5caa71f8612";
    terranix = {
      url = "github:terranix/terranix/163b78792792fcdf24571856028997d0dd5b2e9a";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    disko = {
      url = "github:nix-community/disko/ff8702b4de27f72b4c78573dfb89ec74e36abdf1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # the pinned Bend with its kernel (`bend FILE --verdict`), as directo has it
    bend-frp.url = "github:hhefesto/bend-frp";
  };

  outputs = inputs@{ self, nixpkgs, terranix, disko, bend-frp }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = nixpkgs.lib;
      topology = import ./topology.nix;
      keys = import ./keys.nix;

      tfConfig = name: terranix.lib.terranixConfiguration {
        inherit system;
        modules = [ ./tf/${name}.nix ];
        extraArgs = { inherit topology keys; };
      };
      tf = { rehearsal = tfConfig "rehearsal"; };

      rehearsalHosts = lib.attrNames (lib.filterAttrs (_: h: h.rehearsal or false) topology.hosts);
      nixosFor = name: role: lib.nixosSystem {
        specialArgs = { inherit inputs topology keys; hostName = name; };
        modules = [ ./hosts/${role}.nix ];
      };

      tofu = pkgs.opentofu.withPlugins (p: [ p.ovh_ovh ]);

      die = ''die () { echo "$*" >&2; exit 1; }'';
      # fleet/ lives inside enc (moved from ~/src/hosting on 12-12)
      root = ''top=$(git rev-parse --show-toplevel 2>/dev/null) && root=$top/fleet && [ -f "$root/topology.nix" ] || die "run it inside enc"'';

      tfApp = pkgs.writeShellApplication {
        name = "tf";
        runtimeInputs = [ tofu pkgs.age pkgs.jq pkgs.git pkgs.coreutils ];
        text = ''
          ${die}
          ${root}
          [ $# -ge 2 ] || die "usage: tf rehearsal <plan|apply|destroy|output|show|validate|state> [args]"
          cfg=$1 cmd=$2
          shift 2
          case $cfg in
            rehearsal) conf=${tf.rehearsal} ;;
            *) die "no OpenTofu config named $cfg" ;;
          esac
          work=$root/tf/$cfg
          mkdir -p "$work"
          cd "$work"
          ln -sf "$conf" config.tf.json

          # mugen's OVH key (enc's secrets/mugen-ovh.age), never printed
          ovh=/run/agenix/mugen-ovh
          [ -r "$ovh" ] || die "no $ovh"
          set -a
          # shellcheck disable=SC1090
          . "$ovh"
          set +a
          [ -n "''${OVH_PROJECT:-}" ] || die "$ovh sets no OVH_PROJECT"
          export TF_VAR_ovh_project=$OVH_PROJECT

          # the state and plans, encrypted by OpenTofu with a passphrase
          # only olimpo's key opens
          pass=$(age -d -i "''${HOSTING_AGE_KEY:-$HOME/.ssh/id_ed25519}" "$root/secrets/tofu-passphrase.age") \
            || die "cannot decrypt secrets/tofu-passphrase.age"
          TF_ENCRYPTION=$(cat <<HCL
          key_provider "pbkdf2" "main" {
            passphrase = "$pass"
          }
          method "aes_gcm" "main" {
            keys = key_provider.pbkdf2.main
          }
          state {
            method = method.aes_gcm.main
            enforced = true
          }
          plan {
            method = method.aes_gcm.main
            enforced = true
          }
          HCL
          )
          export TF_ENCRYPTION
          unset pass

          plan () {
            tofu init -input=false >/dev/null
            rm -f plan.bin plan.ok
            tofu plan -input=false -out=plan.bin "$@"
            sha256sum plan.bin > plan.ok
            echo "saved: $work/plan.bin (nix run .#tf -- $cfg apply)"
          }
          apply_saved () {
            { [ -f plan.ok ] && sha256sum -c --quiet plan.ok; } || die "no saved plan: run plan first"
            tofu apply -input=false plan.bin
            rm -f plan.bin plan.ok
          }
          case $cmd in
            plan) plan "$@" ;;
            apply) apply_saved ;;
            destroy) plan -destroy "$@"; apply_saved ;;
            *) tofu init -input=false >/dev/null; tofu "$cmd" "$@" ;;
          esac
        '';
      };

      installApp = pkgs.writeShellApplication {
        name = "install";
        runtimeInputs = [ pkgs.nixos-anywhere pkgs.openssh pkgs.git ];
        text = ''
          ${die}
          ${root}
          [ $# -eq 2 ] || die "usage: install <host> <ip>  (erases the host's disk)"
          host=$1 ip=$2
          allowed=" ${toString rehearsalHosts} "
          case $allowed in
            *" $host "*) ;;
            *) die "install only puts NixOS on a rehearsal host, not $host" ;;
          esac
          nixos-anywhere --flake "$root#$host" --target-host "debian@$ip" \
            -i "''${HOSTING_SSH_KEY:-$HOME/.ssh/id_ed25519}"
        '';
      };

      # the spec (spec/): the laws, and topology.nix's facts
      bend = bend-frp.packages.${system}.bend;
      factsOf = t: pkgs.writeText "Facts.bend" (import ./facts.nix { inherit lib; } t);
      spec = builtins.path { path = ./spec; name = "hosting-spec"; };
      inSpec = name: facts: script: pkgs.runCommand "hosting-${name}" { nativeBuildInputs = [ bend ]; } ''
        export HOME=$TMPDIR
        cp -r ${spec} spec
        chmod -R u+w spec
        cp ${facts} spec/Facts.bend
        cd spec
        ${script}
      '';
      # the file must check, with the kernel
      holds = file: ''
        bend ${file} --verdict > log 2>&1 || { cat log; exit 1; }
        cat log
        grep -q 'ALL PROOFS CHECK' log
        cp log $out
      '';
      # the file must not check: a gate that cannot fail proves nothing
      fails = file: ''
        if bend ${file} --verdict > log 2>&1; then
          cat log
          echo "${file} checked, and it must not: this gate could pass on anything" >&2
          exit 1
        fi
        cat log
        grep -q 'SOME PROOFS FAIL' log
        cp log $out
      '';
      # topology.nix with web-b moved beside web-a: Check.bend must refuse it
      besides = lib.recursiveUpdate topology { hosts.web-b.dc = "BHS"; };
    in
    {
      checks.${system} = {
        spec = inSpec "spec" (factsOf topology) (holds "PROOF.bend");
        spec-must-fail = inSpec "spec-must-fail" (factsOf topology) (fails "FALSE.bend");
        facts = inSpec "facts" (factsOf topology) (holds "Check.bend");
        facts-must-fail = inSpec "facts-must-fail" (factsOf besides) (fails "Check.bend");
      };

      nixosConfigurations = lib.genAttrs rehearsalHosts (n: nixosFor n "rehearsal");

      apps.${system} = {
        tf = { type = "app"; program = "${tfApp}/bin/tf"; };
        install = { type = "app"; program = "${installApp}/bin/install"; };
      };

      packages.${system} = {
        tf-rehearsal = tf.rehearsal;
        facts = factsOf topology;
        inherit tofu bend;
      };
    };
}
