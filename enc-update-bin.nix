# enc-update.bend built (its laws proved by the build): for the module
# (enc-update.nix) and for the flake's app catch-up
{ pkgs, bend }:
pkgs.runCommand "enc-update-bin" { nativeBuildInputs = [ bend ]; } ''
  export HOME=$TMPDIR BEND_NO_TELEMETRY=1
  cp ${./enc-update.bend} enc-update.bend
  mkdir -p $out/bin
  bend enc-update.bend -o $out/bin/enc-update
''
