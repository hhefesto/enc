#!/usr/bin/env bash
# Rotate the password of https://prometheus.hhefesto.dev (user "prometheus").
# Asks for the new password (never echoed; empty = a random one), keeps it in
# olimpo's ~/.config/xty-prometheus/password (mode 600), and writes its
# SHA-512 crypt hash, as an htpasswd line, age-encrypted for the admin key and
# xty. It counts once xty is redeployed (nix run .#deploy-xty).
set -euo pipefail
cd "$(dirname "$0")"

recipients=(
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBAolzCtF1t8rPKSRzvREQPBUjxRAi5medog8Ebi0n/G hhefesto@rdataa.com"
  "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ5cWilmgGZa24PrEFftyajabwxHvR4jxvkIvqkyCtmG root@xty"
)
args=()
for r in "${recipients[@]}"; do
  args+=(-r "$r")
done

umask 077
dir="$HOME/.config/xty-prometheus"
mkdir -p "$dir"
read -rsp "new password for prometheus.hhefesto.dev (empty = random): " pw
echo
if [ -z "$pw" ]; then
  pw=$(nix run nixpkgs#openssl -- rand -base64 24 | tr -d '\n/+=')
fi
printf '%s' "$pw" > "$dir/password"
hash=$(nix run nixpkgs#openssl -- passwd -6 -stdin < "$dir/password")
unset pw
printf 'prometheus:%s\n' "$hash" | nix run nixpkgs#age -- "${args[@]}" -o prometheus-htpasswd.age
echo "wrote $(pwd)/prometheus-htpasswd.age; the password is in $dir/password"
echo "now: git add secrets/prometheus-htpasswd.age && nix run .#deploy-xty"
