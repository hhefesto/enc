# rotate-keys (rotate-keys.bend at the repo root, where its decisions, its
# docs and its laws are): the user's ssh key rotated by himself, in his own
# terminal. This file is only the shim: the config the program reads, its
# PATH, the three steps that hand the terminal to another program, and the
# dry run's throwaway world.
#
#   conf  the config's lines (flake.nix writes them from this repo's own
#         options: who logs in to xty, which key files enc-update and the
#         mugen-web tunnel use, agenix's recipients)
{ pkgs, bend, conf }:

let
  inherit (pkgs) lib;

  bin = pkgs.runCommand "rotate-keys-bin" { nativeBuildInputs = [ bend ]; } ''
    export HOME=$TMPDIR BEND_NO_TELEMETRY=1
    cp ${./rotate-keys.bend} rotate-keys.bend
    mkdir -p $out/bin
    bend rotate-keys.bend -o $out/bin/rotate-keys-bin
  '';

  confFile = pkgs.writeText "rotate-keys.conf" conf;

  # what both the real run and the dry run may call by name
  base = [ pkgs.coreutils pkgs.findutils pkgs.diffutils pkgs.gnugrep pkgs.gitMinimal pkgs.openssh ];

  sh = name: text: pkgs.writeShellApplication { inherit name text; };

  # The terminal steps. Bend's Process.run gives a program pipes for its
  # stdin, stdout and stderr; these three programs must talk to the person
  # at the terminal themselves (a passphrase must never pass through
  # rotate-keys), so each gets /dev/tty.
  tools = pkgs.symlinkJoin {
    name = "rotate-keys-tools";
    paths = [
      # any program, on the terminal: ssh-keygen making the key, ssh
      # logging in with it, deploy-xty, gh
      (sh "rk-tty" ''
        exec "$@" </dev/tty >/dev/tty 2>&1
      '')
      # a private key's public key on stdout, its passphrase asked on the
      # terminal by ssh-keygen: the proof that a key file is the user's
      (sh "rk-pub" ''
        exec ssh-keygen -y -f "$1" </dev/tty 2>/dev/tty
      '')
      # a program run under a private ssh-agent that holds only KEY (asked
      # by ssh-add on the terminal, for an hour at most), ended after:
      # deploy-xty's ssh calls are BatchMode, they cannot ask a passphrase
      (sh "rk-agent" ''
        key=$1
        shift
        d=$(mktemp -d)
        end() {
          ssh-agent -k >/dev/null 2>&1 || true
          rm -rf "$d"
        }
        trap end EXIT
        eval "$(ssh-agent -s -a "$d/agent")" >/dev/null
        ssh-add -t 3600 "$key" </dev/tty >/dev/tty 2>&1
        "$@" </dev/tty >/dev/tty 2>&1
      '')
    ];
  };

  # The dry run's stand-ins, first in a PATH that holds nothing else that
  # could reach xty, GitHub or nix: each writes what the real run would
  # have sent out to $ROTATE_KEYS_DRY_DIR/would-run and does nothing.
  dryTools = pkgs.symlinkJoin {
    name = "rotate-keys-dry-tools";
    paths = [
      (sh "ssh" ''
        echo "ssh $*" >> "$ROTATE_KEYS_DRY_DIR/would-run"
        case "$*" in
          *"readlink /run/current-system"*) cat "$ROTATE_KEYS_DRY_DIR/running" ;;
        esac
      '')
      (sh "nix" ''
        echo "nix $*" >> "$ROTATE_KEYS_DRY_DIR/would-run"
        sys="/nix/store/dry-run-xty-system-$(git rev-parse --short HEAD)"
        case "$1 ''${2:-}" in
          "build "*) echo "$sys" ;;
          "run .#deploy-xty")
            echo "[dry run] nix run .#deploy-xty: not run; xty is taken as switched to $sys"
            echo "$sys" > "$ROTATE_KEYS_DRY_DIR/running" ;;
        esac
      '')
      (sh "gh" ''
        echo "gh $*" >> "$ROTATE_KEYS_DRY_DIR/would-run"
        case "$1 ''${2:-}" in
          "ssh-key list") cat "$ROTATE_KEYS_DRY_DIR/github" 2>/dev/null || true ;;
          "ssh-key add")
            echo "[dry run] gh ssh-key add: not run; GitHub is taken as having the key"
            cat "$3" >> "$ROTATE_KEYS_DRY_DIR/github" ;;
        esac
      '')
      # the agent holds the throwaway key labelled hhefesto@olimpo, as the
      # real one does
      (sh "ssh-add" ''
        cat "$HOME/.ssh/xpsoasis-ed25519.pub"
      '')
      # no terminal: ssh-keygen gets a throwaway passphrase on its command
      # line (the real run never does that: there ssh-keygen asks)
      (sh "rk-tty" ''
        if [ "$1" = ssh-keygen ]; then
          exec "$@" -q -N "dry-run throwaway passphrase" 2>&1
        fi
        exec "$@" 2>&1
      '')
      (sh "rk-pub" ''
        exec ssh-keygen -y -P "dry-run throwaway passphrase" -f "$1"
      '')
      (sh "rk-agent" ''
        shift
        echo "[dry run] a private ssh-agent would hold only the new key while this runs:"
        exec "$@" 2>&1
      '')
    ];
  };

  # The dry run: the whole rotation, twice (every phase must be safe to
  # repeat), on throwaway keys under the real keys' file names and labels,
  # in a temporary HOME and a temporary copy of this repo. Then what it
  # left is checked.
  dry = pkgs.writeShellApplication {
    name = "rotate-keys-dry-run";
    text = ''

      export PATH=${dryTools}/bin:${lib.makeBinPath base}
      src=$(git rev-parse --show-toplevel 2>/dev/null || true)
      d=$(mktemp -d "''${TMPDIR:-/tmp}/rotate-keys-dry-run.XXXXXX")
      export HOME="$d/home"
      export ROTATE_KEYS_DRY=yes ROTATE_KEYS_DRY_DIR="$d" ROTATE_KEYS_HOST=olimpo ROTATE_KEYS_CONF="$d/conf"
      export SSH_ASKPASS_REQUIRE=never
      export GIT_AUTHOR_NAME=dry-run GIT_AUTHOR_EMAIL=dry-run@localhost
      export GIT_COMMITTER_NAME=dry-run GIT_COMMITTER_EMAIL=dry-run@localhost
      unset SSH_AUTH_SOCK

      fail() {
        echo "DRY RUN FAILED: $*" >&2
        exit 1
      }

      mkdir -p "$HOME/.ssh" "$d/elsewhere"
      chmod 700 "$HOME/.ssh"
      if [ -n "$src" ] && [ -f "$src/ssh-keys" ]; then
        git clone -q "$src" "$d/enc"
      else
        mkdir "$d/enc"
        git -C "$d/enc" init -q
      fi
      cd "$d/enc"

      for f in xpsoasis-ed25519 id_ed25519 hetzner_ed25519; do
        ssh-keygen -q -t ed25519 -N "" -C throwaway -f "$HOME/.ssh/$f"
      done
      k() { cut -d' ' -f1,2 "$HOME/.ssh/$1.pub"; }
      b() { cut -d' ' -f2 "$1.pub"; }
      {
        echo "# dry run: throwaway keys under the real keys' file names and labels"
        echo "hhefesto@* $(k xpsoasis-ed25519) hhefesto@olimpo"
        echo "hhefesto@* $(k id_ed25519)"
        echo "root@xty $(k xpsoasis-ed25519) hhefesto@olimpo"
        echo "root@xty $(k hetzner_ed25519) hhefesto@delfos"
        echo "root@xty $(k id_ed25519)"
        echo "hhefesto@xty restrict,port-forwarding,permitlisten=\"127.0.0.1:3008\" $(k hetzner_ed25519) mugen-web tunnel from olimpo"
        echo "root@delfos $(k id_ed25519)"
      } > ssh-keys
      git add ssh-keys
      git commit -q -m "dry run: throwaway keys in ssh-keys" -- ssh-keys
      cp ssh-keys "$d/ssh-keys.before"

      {
        grep -v '^need \|^agenix ' ${confFile}
        echo "need enc-update $HOME/.ssh/id_ed25519"
        echo "need tunnel $HOME/.ssh/hetzner_ed25519"
        echo "agenix $(b "$HOME/.ssh/hetzner_ed25519")"
      } > "$d/conf"
      echo /nix/store/dry-run-xty-system-before > "$d/running"
      : > "$d/would-run"

      echo "DRY RUN: throwaway keys, a temporary HOME and a temporary copy of this repo, all in $d."
      echo "Your ~/.ssh, xty, GitHub and this repo are not touched; every question is answered for you."

      echo
      echo "######## a key with no passphrase at the new key's path: it must be refused"
      ssh-keygen -q -t ecdsa -b 384 -N "" -C throwaway -f "$d/elsewhere/open_key"
      if ${bin}/bin/rotate-keys-bin --key "$d/elsewhere/open_key" new; then
        fail "a key with no passphrase was accepted"
      fi
      cmp -s ssh-keys "$d/ssh-keys.before" || fail "the refused key changed ssh-keys"

      echo
      echo "######## the whole rotation"
      ${bin}/bin/rotate-keys-bin

      echo
      echo "######## the whole rotation again: every phase must be safe to repeat"
      cp ssh-keys "$d/ssh-keys.after"
      ${bin}/bin/rotate-keys-bin
      cmp -s ssh-keys "$d/ssh-keys.after" || fail "the second run changed ssh-keys"

      new=$(b "$HOME/.ssh/id_ecdsa")
      grep -qxF "hhefesto@* ecdsa-sha2-nistp384 $new id_ecdsa@olimpo" ssh-keys || fail "the new key is not at hhefesto@*"
      grep -qxF "root@xty ecdsa-sha2-nistp384 $new id_ecdsa@olimpo" ssh-keys || fail "the new key is not at root@xty"
      if ssh-keygen -y -P "" -f "$HOME/.ssh/id_ecdsa" >/dev/null 2>&1; then
        fail "the new key has no passphrase"
      fi
      if grep -qF "$(b "$HOME/.ssh/xpsoasis-ed25519")" ssh-keys; then
        fail "the free old key (labelled hhefesto@olimpo) was not retired on yes"
      fi
      grep -qxF "hhefesto@* $(k id_ed25519) id_ed25519@olimpo" ssh-keys || fail "the key enc-update needs left hhefesto@*"
      grep -qxF "root@xty $(k id_ed25519) id_ed25519@olimpo" ssh-keys || fail "the key enc-update needs left root@xty"
      grep -qxF "root@xty $(k hetzner_ed25519) hetzner_ed25519@olimpo" ssh-keys || fail "the tunnel's and agenix's key left root@xty"
      for p in 'hhefesto@xty ' 'root@delfos '; do
        [ "$(grep -F "$p" ssh-keys)" = "$(grep -F "$p" "$d/ssh-keys.before")" ] || fail "a line this app never edits changed: $p"
      done
      [ -z "$(git status --porcelain)" ] || fail "the copy of the repo has uncommitted changes"
      for f in xpsoasis-ed25519 id_ed25519 hetzner_ed25519; do
        [ -f "$HOME/.ssh/$f" ] && [ -f "$HOME/.ssh/$f.pub" ] || fail "a key file is gone: $f"
      done

      echo
      echo "######## what the real run would have sent out (none of it was run)"
      sort "$d/would-run" | uniq -c
      echo
      echo "######## the commits it made in the temporary copy"
      git --no-pager log --format='%h %s' -- ssh-keys | cut -c1-150
      echo
      echo "DRY RUN PASSED: the new key is in at both places with a passphrase, the free old key went on yes,"
      echo "the keys enc-update, the tunnel and agenix need stayed, the tunnel's and delfos's lines are as they"
      echo "were, no key file is gone, and a second run changed nothing. Its files are left in $d."
    '';
  };

  app = pkgs.writeShellApplication {
    name = "rotate-keys";
    text = ''
      case "''${1:-}" in
        dry-run)
          exec ${dry}/bin/rotate-keys-dry-run
          ;;
      esac

      if ! [ -t 0 ] || ! : 2>/dev/null >/dev/tty; then
        echo "rotate-keys: it runs only in a terminal of your own (stdin and /dev/tty): it makes a key whose" >&2
        echo "passphrase only the person at the terminal types. Without one, only: nix run .#rotate-keys -- dry-run" >&2
        exit 2
      fi
      top=$(git rev-parse --show-toplevel 2>/dev/null || true)
      if [ -z "$top" ] || ! [ -f "$top/ssh-keys" ] || ! [ -f "$top/rotate-keys.bend" ]; then
        echo "rotate-keys: run it inside enc's checkout (cd ~/src/enc): it edits ./ssh-keys there" >&2
        exit 2
      fi
      cd "$top"

      # ssh-keygen, ssh and ssh-add ask on the terminal, never through a
      # graphical askpass program
      export SSH_ASKPASS_REQUIRE=never
      export ROTATE_KEYS_CONF=${confFile}
      unset ROTATE_KEYS_DRY ROTATE_KEYS_DRY_DIR ROTATE_KEYS_HOST
      # nix and gh are the system's own (the nix that deploy-xty is run
      # with, the gh that is signed in), from the PATH this was started with
      export PATH=${tools}/bin:${lib.makeBinPath base}:$PATH
      exec ${bin}/bin/rotate-keys-bin "$@"
    '';
  };
in
{
  inherit app bin dry;

  # the laws (the build of bin proves them) and the dry run, in the sandbox
  check = pkgs.runCommand "rotate-keys-check" { } ''
    ${dry}/bin/rotate-keys-dry-run > log 2>&1 || { cat log; exit 1; }
    mkdir -p $out
    cp log $out/dry-run.log
  '';
}
