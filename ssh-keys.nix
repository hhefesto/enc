# The lines of ./ssh-keys for one place, as authorized_keys takes them:
#   (import ./ssh-keys.nix) "root@xty"
# ./ssh-keys is the one file a key rotation edits (rotate-keys.bend); its
# lines are `PLACE KEY...`, `#` lines are comments.
place:
let
  lines = builtins.filter
    (l: builtins.isString l && l != "" && builtins.substring 0 1 l != "#")
    (builtins.split "\n" (builtins.readFile ./ssh-keys));
  p = place + " ";
  n = builtins.stringLength p;
in
map (l: builtins.substring n (builtins.stringLength l) l)
  (builtins.filter (l: builtins.substring 0 n l == p) lines)
