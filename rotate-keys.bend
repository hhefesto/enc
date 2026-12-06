import Base

# rotate-keys: your ssh key on this machine rotated by you, in your own
# terminal, phase by phase, each asked first and safe to run again (the
# user, 2026-12-06: "I want a nix flake app in enc to be able to rotate my
# keys by my own on a separate terminal and with no way for mugen to have
# read them").
#
#   nix run .#rotate-keys              every phase in order, each asked first
#   nix run .#rotate-keys -- status    the keys enc authorizes: which file under
#                                      ~/.ssh each one is, what needs it
#   nix run .#rotate-keys -- new       make the key (ssh-keygen asks you for its
#                                      passphrase), add it to ./ssh-keys, commit
#   nix run .#rotate-keys -- labels    fix the labels in ./ssh-keys, commit
#   nix run .#rotate-keys -- deploy    what a deploy changes on xty, then deploy-xty
#   nix run .#rotate-keys -- verify    log in to xty with only the new key
#   nix run .#rotate-keys -- github    add the new key to GitHub (gh)
#   nix run .#rotate-keys -- retire    take old keys out, key by key, and deploy
#   nix run .#rotate-keys -- dry-run   all of it on throwaway keys, in a
#                                      temporary copy of this repo and a
#                                      temporary HOME: nothing of yours touched
#   --key PATH before a phase: the new key's file (default ~/.ssh/id_ecdsa)
#
# What it keeps:
#   - The private key and its passphrase never pass through this program:
#     ssh-keygen, ssh and ssh-add ask for the passphrase on the terminal
#     themselves. No -N on a command line, no variable, no file, no log.
#     This program reads and prints public keys and fingerprints only.
#   - A key with an empty passphrase is refused: its file could be read by
#     any process of your user. So is a key file that is already there and
#     that you cannot prove yours with its passphrase.
#   - It edits one file, ./ssh-keys, and in it only the places the config
#     names (hhefesto@*, root@xty). The mugen-web tunnel's line, delfos's
#     line, the host keys, lan-cache.nix and secrets/ are never edited.
#   - No key leaves ./ssh-keys without your typed yes for that key, and a
#     key that enc-update, the tunnel or agenix needs only on "retire
#     anyway". No file under ~/.ssh is ever deleted, moved or overwritten.
#   - Nothing is pushed. Each edit is one local commit of ./ssh-keys.
#
# rotate-keys.nix is the shim: the config this program reads, its PATH, and
# the three steps that need the terminal handed to another program.

# Text --------------------------------------------------------------------------

def keep.put(empty: Bool, h: String, r: List<&2, String>) -> List<&2, String>:
  match empty:
    case True{}:
      r
    case False{}:
      h <> r

# the non-empty parts
def nonempty(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(String.is_empty(h), h, nonempty(t))

def words(s: String) -> List<&2, String>:
  nonempty(String.split(s, ' '))

def trimmed(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case h <> t:
      String.trim(h) <> trimmed(t)

def lines(s: String) -> List<&2, String>:
  nonempty(trimmed(String.lines(s)))

def unwords(xs: List<&2, String>) -> String:
  String.join(xs, " ")

def has(xs: List<&2, String>, +x: String) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case h <> t:
      Bool.or(String.eq(h, x), has(t, x))

def first.or(xs: List<&2, String>, d: String) -> String:
  match xs:
    case Nil{}:
      d
    case h <> t:
      h

def second.or(xs: List<&2, String>, d: String) -> String:
  match xs:
    case _ <> x <> _:
      x
    case _:
      d

def why.if(bad: Bool, w: String, rest: List<&2, String>) -> List<&2, String>:
  match bad:
    case True{}:
      w <> rest
    case False{}:
      rest

def is.nil(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case h <> t:
      False{}

def without(xs: List<&2, String>, +x: String) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(String.eq(h, x), h, without(t, x))

def uniq.go(xs: List<&2, String>, +seen: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(has(seen, h), h, uniq.go(t, h <> seen))

# each once, in the order first met
def uniq(xs: List<&2, String>) -> List<&2, String>:
  uniq.go(xs, Nil{})

# a path's last part: "/home/h/.ssh/id_ecdsa" "id_ecdsa"
def base.name(p: String) -> String:
  first.or(List.reverse(&2, String, String.split(p, '/')), "")

# The config (rotate-keys.nix writes it; this program adds the home, the
# host, the new key's path) and the facts found on the machine: lines
# KEY VALUE... ------------------------------------------------------------------

def conf.get.pick(hit: Bool, v: String, r: String) -> String:
  match hit:
    case True{}:
      v
    case False{}:
      r

def conf.get.at(ws: List<&2, String>, +k: String, r: String) -> String:
  match ws:
    case +w <> vs:
      conf.get.pick(String.eq(w, k), unwords(vs), r)
    case Nil{}:
      r

# the first line with KEY: its value (all its words)
def conf.get(ls: List<&2, String>, +k: String, d: String) -> String:
  match ls:
    case Nil{}:
      d
    case +l <> t:
      conf.get.at(words(l), k, conf.get(t, k, d))

def conf.all.at(ws: List<&2, String>, +k: String, r: List<&2, String>) -> List<&2, String>:
  match ws:
    case +w <> vs:
      keep.put(Bool.not(String.eq(w, k)), unwords(vs), r)
    case Nil{}:
      r

# every line with KEY: its value
def conf.all(ls: List<&2, String>, +k: String) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +l <> t:
      conf.all.at(words(l), k, conf.all(t, k))

def fact.at(ws: List<&2, String>, k: String, b: String) -> Bool:
  match ws:
    case w <> x <> _:
      Bool.and(String.eq(w, k), String.eq(x, b))
    case _:
      False{}

# is there a line KEY B ...?
def fact(fs: List<&2, String>, +k: String, +b: String) -> Bool:
  match fs:
    case Nil{}:
      False{}
    case h <> t:
      Bool.or(fact.at(words(h), k, b), fact(t, k, b))

def look.at(ws: List<&2, String>, k: String, b: String, r: String) -> String:
  match ws:
    case w <> x <> vs:
      conf.get.pick(Bool.and(String.eq(w, k), String.eq(x, b)), unwords(vs), r)
    case _:
      r

# the first line KEY B VALUE...: its value
def look(fs: List<&2, String>, +k: String, +b: String, d: String) -> String:
  match fs:
    case Nil{}:
      d
    case h <> t:
      look.at(words(h), k, b, look(t, k, b, d))

# ./ssh-keys --------------------------------------------------------------------
#
# A line: PLACE [OPTIONS] KIND KEY [LABEL...], as ssh-keys.nix hands it to
# authorized_keys less the place. OPTIONS is one word (no spaces inside
# quotes). The key itself (KEY, base64) is what names a key here: labels
# are free text and were wrong (the one labelled hhefesto@olimpo is the
# file xpsoasis-ed25519, the one labelled hhefesto@delfos is
# hetzner_ed25519 on olimpo).

type SshKey is Data:
  SshKey{place: String, opts: String, kind: String, blob: String, label: String}

def is.kind(+w: String) -> Bool:
  Bool.or(String.starts_with(w, "ssh-"), Bool.or(String.starts_with(w, "ecdsa-"), String.starts_with(w, "sk-")))

def key.fin(rest: List<&2, String>, place: String, opts: String, kind: String) -> Maybe<&2, SshKey>:
  match rest:
    case blob <> lab:
      Some{SshKey{place, opts, kind, blob, unwords(lab)}}
    case Nil{}:
      None{}

def key.optk(ok: Bool, t: List<&2, String>, place: String, opts: String, k: String) -> Maybe<&2, SshKey>:
  match ok:
    case True{}:
      key.fin(t, place, opts, k)
    case False{}:
      None{}

def key.opt(rest: List<&2, String>, place: String, opts: String) -> Maybe<&2, SshKey>:
  match rest:
    case +k <> t:
      key.optk(is.kind(k), t, place, opts, k)
    case Nil{}:
      None{}

def key.pick(k: Bool, rest: List<&2, String>, place: String, a: String) -> Maybe<&2, SshKey>:
  match k:
    case True{}:
      key.fin(rest, place, "", a)
    case False{}:
      key.opt(rest, place, a)

def key.at(ws: List<&2, String>) -> Maybe<&2, SshKey>:
  match ws:
    case place <> +a <> rest:
      key.pick(is.kind(a), rest, place, a)
    case _:
      None{}

# a line's key; none for a comment, an empty line, anything else
def key.of(+l: String) -> Maybe<&2, SshKey>:
  Bool.pick(Maybe<&2, SshKey>, String.starts_with(l, "#"), None{}, key.at(words(l)))

def k.place(m: Maybe<&2, SshKey>) -> String:
  match m:
    case Some{SshKey{p, o, k, b, l}}:
      p
    case None{}:
      ""

def k.opts(m: Maybe<&2, SshKey>) -> String:
  match m:
    case Some{SshKey{p, o, k, b, l}}:
      o
    case None{}:
      ""

def k.kind(m: Maybe<&2, SshKey>) -> String:
  match m:
    case Some{SshKey{p, o, k, b, l}}:
      k
    case None{}:
      ""

def k.blob(m: Maybe<&2, SshKey>) -> String:
  match m:
    case Some{SshKey{p, o, k, b, l}}:
      b
    case None{}:
      ""

def k.label(m: Maybe<&2, SshKey>) -> String:
  match m:
    case Some{SshKey{p, o, k, b, l}}:
      l
    case None{}:
      ""

def place.of(l: String) -> String:
  k.place(key.of(l))

def opts.of(l: String) -> String:
  k.opts(key.of(l))

def kind.of(l: String) -> String:
  k.kind(key.of(l))

def blob.of(l: String) -> String:
  k.blob(key.of(l))

def label.of(l: String) -> String:
  k.label(key.of(l))

# is this line the key b at the place p?
def line.is(+l: String, p: String, b: String) -> Bool:
  Bool.and(String.eq(place.of(l), p), String.eq(blob.of(l), b))

# is this line the key b at one of the places ps?
def line.in(+l: String, ps: List<&2, String>, b: String) -> Bool:
  Bool.and(has(ps, place.of(l)), String.eq(blob.of(l), b))

def has.at(ls: List<&2, String>, +p: String, +b: String) -> Bool:
  match ls:
    case Nil{}:
      False{}
    case h <> t:
      Bool.or(line.is(h, p, b), has.at(t, p, b))

def any.place(ls: List<&2, String>, +p: String) -> Bool:
  match ls:
    case Nil{}:
      False{}
    case h <> t:
      Bool.or(String.eq(place.of(h), p), any.place(t, p))

# the lines at the places ps
def at.places(ls: List<&2, String>, +ps: List<&2, String>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(Bool.not(has(ps, place.of(h))), h, at.places(t, ps))

# the lines of the key b
def with.blob(ls: List<&2, String>, +b: String) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(Bool.not(String.eq(blob.of(h), b)), h, with.blob(t, b))

def blobs.raw(ls: List<&2, String>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(String.is_empty(blob.of(h)), blob.of(h), blobs.raw(t))

# the keys these lines hold, each once
def blobs(ls: List<&2, String>) -> List<&2, String>:
  uniq(blobs.raw(ls))

# the kind of the key b ("ssh-ed25519")
def kind.for(ls: List<&2, String>, b: String) -> String:
  kind.of(first.or(with.blob(ls, b), ""))

def add.put(here: Bool, h: String, line: String, t: List<&2, String>, rec: List<&2, String>) -> List<&2, String>:
  match here:
    case True{}:
      h <> line <> t
    case False{}:
      h <> rec

# line put after the last line of the place p (no line of p: nothing added)
def add.go(ls: List<&2, String>, +p: String, +line: String) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +h <> +t:
      add.put(Bool.and(String.eq(place.of(h), p), Bool.not(any.place(t, p))), h, line, t, add.go(t, p, line))

# the key b added at the place p, as the line `p tail`, unless it is there
def add.at(+ls: List<&2, String>, +p: String, b: String, tail: String) -> List<&2, String>:
  Bool.pick(List<&2, String>, has.at(ls, p, b), ls, add.go(ls, p, p ++ " " ++ tail))

# the key b (as `KIND KEY LABEL`, tail) added at each of the places ps
def add.all(ps: List<&2, String>, ls: List<&2, String>, +b: String, +tail: String) -> List<&2, String>:
  match ps:
    case Nil{}:
      ls
    case p <> t:
      add.all(t, add.at(ls, p, b, tail), b, tail)

# the key b taken out of the places ps (every other line as it was)
def drop.at(ls: List<&2, String>, +ps: List<&2, String>, +b: String) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +h <> t:
      keep.put(line.in(h, ps, b), h, drop.at(t, ps, b))

# each of the keys bs taken out of the places ps
def drop.all(bs: List<&2, String>, ls: List<&2, String>, +ps: List<&2, String>) -> List<&2, String>:
  match bs:
    case Nil{}:
      ls
    case b <> t:
      drop.all(t, drop.at(ls, ps, b), ps)

def key.line(m: Maybe<&2, SshKey>, lab: String, d: String) -> String:
  match m:
    case Some{SshKey{p, o, k, b, l}}:
      unwords(nonempty([p, o, k, b, lab]))
    case None{}:
      d

def relabel.one(hit: Bool, +h: String, lab: String) -> String:
  match hit:
    case True{}:
      key.line(key.of(h), lab, h)
    case False{}:
      h

# the key b labelled lab at the places ps (every other line as it was)
def relabel(ls: List<&2, String>, +ps: List<&2, String>, +b: String, +lab: String) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case +h <> t:
      relabel.one(line.in(h, ps, b), h, lab) <> relabel(t, ps, b, lab)

# a key's label in ./ssh-keys: its file and its machine, "id_ecdsa@olimpo"
def label.for(file: String, host: String) -> String:
  base.name(file) ++ "@" ++ host

def relabel.if(nofile: Bool, ls: List<&2, String>, ps: List<&2, String>, b: String, lab: String) -> List<&2, String>:
  match nofile:
    case True{}:
      ls
    case False{}:
      relabel(ls, ps, b, lab)

# each of the keys bs whose file is on this machine (the facts' `file KEY
# PATH`) labelled by that file, at the places ps
def relabel.all(bs: List<&2, String>, ls: List<&2, String>, +ps: List<&2, String>, +f: List<&2, String>, +host: String) -> List<&2, String>:
  match bs:
    case Nil{}:
      ls
    case +b <> t:
      relabel.all(t, relabel.if(String.is_empty(look(f, "file", b, "")), ls, ps, b, label.for(look(f, "file", b, ""), host)), ps, f, host)

# is the key b at every one of the places ps? (the new key must be, before
# and after every edit: an edit that would lose it is refused)
def safe(+ls: List<&2, String>, ps: List<&2, String>, +b: String) -> Bool:
  match ps:
    case Nil{}:
      True{}
    case p <> t:
      Bool.and(has.at(ls, p, b), safe(ls, t, b))

# Decisions -----------------------------------------------------------------------

# why the files at the new key's path may not be used; none: they may.
# open: the private key opens with an empty passphrase.
def key.why(priv: Bool, pub: Bool, open: Bool) -> List<&2, String>:
  why.if(Bool.not(priv), "the private key file is missing (only the .pub is there)",
  why.if(Bool.not(pub), "its .pub file is missing",
  why.if(open, "it has NO passphrase: any process of your user could read it, so it is not a key only you hold", Nil{})))

# why the key b stays by default: what needs it (the facts' lines
# `need.enc-update KEY`, `need.tunnel KEY`, `agenix KEY`); none: free to go
def hard.why(+f: List<&2, String>, +b: String) -> List<&2, String>:
  why.if(fact(f, "need.enc-update", b), "enc-update logs in with it unattended (its ssh runs from a system unit with no ssh-agent, so it needs this key's file with no passphrase; before this key can go, enc-update needs a restricted key of its own, which this app does not make)",
  why.if(fact(f, "need.tunnel", b), "it is the mugen-web tunnel's key file (olimpo.nix): the tunnel's own line, hhefesto@xty, is never edited, but the file must stay",
  why.if(fact(f, "agenix", b), "it is an agenix recipient (secrets/secrets.nix): age cannot encrypt to ECDSA, so this Ed25519 key stays the one that opens the secrets, and secrets/ is not rekeyed", Nil{})))

# does the answer a take a key out? A free key goes on "yes"; a key
# something needs (hard: why it stays) only on "retire anyway".
def goes(hard: List<&2, String>, a: String) -> Bool:
  match hard:
    case Nil{}:
      String.eq(a, "yes")
    case h <> t:
      String.eq(a, "retire anyway")

# The laws, checked by the build ------------------------------------------------------

# ./ssh-keys in small: A1 the key labelled hhefesto@olimpo, A2 the
# unlabelled one enc-update uses, A3 the tunnel's and agenix's, N the new one
def fx() -> List<&2, String>:
  ["# a comment",
   "hhefesto@* ssh-ed25519 A1 hhefesto@olimpo",
   "hhefesto@* ssh-ed25519 A2",
   "root@xty ssh-ed25519 A1 hhefesto@olimpo",
   "root@xty ssh-ed25519 A3 hhefesto@delfos",
   "root@xty ssh-ed25519 A2",
   "hhefesto@xty restrict,permitlisten=\"127.0.0.1:3008\" ssh-ed25519 A3 mugen-web tunnel from olimpo",
   "root@delfos ssh-ed25519 A2",
   ""]

def fx.rot() -> List<&2, String>:
  ["hhefesto@*", "root@xty"]

def fx.new() -> List<&2, String>:
  add.all(fx.rot(), fx(), "N", "ecdsa-sha2-nistp384 N id_ecdsa@olimpo")

def fx.facts() -> List<&2, String>:
  ["file A1 /home/h/.ssh/xpsoasis-ed25519", "file A2 /home/h/.ssh/id_ed25519", "agent A1", "need.enc-update A2 /home/h/.ssh/id_ed25519", "need.tunnel A3 /home/h/.ssh/hetzner_ed25519", "agenix A3"]

law the_new_key_goes_after_each_place:
  {fx.new() == ["# a comment",
   "hhefesto@* ssh-ed25519 A1 hhefesto@olimpo",
   "hhefesto@* ssh-ed25519 A2",
   "hhefesto@* ecdsa-sha2-nistp384 N id_ecdsa@olimpo",
   "root@xty ssh-ed25519 A1 hhefesto@olimpo",
   "root@xty ssh-ed25519 A3 hhefesto@delfos",
   "root@xty ssh-ed25519 A2",
   "root@xty ecdsa-sha2-nistp384 N id_ecdsa@olimpo",
   "hhefesto@xty restrict,permitlisten=\"127.0.0.1:3008\" ssh-ed25519 A3 mugen-web tunnel from olimpo",
   "root@delfos ssh-ed25519 A2",
   ""] : List<&2, String>}

def the_new_key_goes_after_each_place():
  {==}

law adding_twice_adds_once:
  {add.all(fx.rot(), fx.new(), "N", "ecdsa-sha2-nistp384 N id_ecdsa@olimpo") == fx.new() : List<&2, String>}

def adding_twice_adds_once():
  {==}

law adding_keeps_every_old_line:
  {drop.all(["N"], fx.new(), fx.rot()) == fx() : List<&2, String>}

def adding_keeps_every_old_line():
  {==}

law retiring_leaves_the_tunnel_and_delfos:
  {drop.all(["A1", "A2", "A3"], fx.new(), fx.rot()) == ["# a comment",
   "hhefesto@* ecdsa-sha2-nistp384 N id_ecdsa@olimpo",
   "root@xty ecdsa-sha2-nistp384 N id_ecdsa@olimpo",
   "hhefesto@xty restrict,permitlisten=\"127.0.0.1:3008\" ssh-ed25519 A3 mugen-web tunnel from olimpo",
   "root@delfos ssh-ed25519 A2",
   ""] : List<&2, String>}

def retiring_leaves_the_tunnel_and_delfos():
  {==}

law the_new_key_is_there_after_retiring:
  {safe(drop.all(["A1", "A2", "A3"], fx.new(), fx.rot()), fx.rot(), "N") == True{} : Bool}

def the_new_key_is_there_after_retiring():
  {==}

law losing_the_new_key_is_seen:
  {safe(drop.all(["N"], fx.new(), fx.rot()), fx.rot(), "N") == False{} : Bool}

def losing_the_new_key_is_seen():
  {==}

law a_place_with_no_line_is_seen:
  {safe(add.all(["root@nowhere"], fx(), "N", "ecdsa-sha2-nistp384 N x"), ["root@nowhere"], "N") == False{} : Bool}

def a_place_with_no_line_is_seen():
  {==}

law the_key_enc_update_needs_stays_on_yes:
  {goes(hard.why(fx.facts(), "A2"), "yes") == False{} : Bool}

def the_key_enc_update_needs_stays_on_yes():
  {==}

law the_tunnel_and_agenix_key_stays_on_yes:
  {goes(hard.why(fx.facts(), "A3"), "yes") == False{} : Bool}

def the_tunnel_and_agenix_key_stays_on_yes():
  {==}

law a_needed_key_goes_only_on_retire_anyway:
  {goes(hard.why(fx.facts(), "A2"), "retire anyway") == True{} : Bool}

def a_needed_key_goes_only_on_retire_anyway():
  {==}

law a_free_key_goes_on_yes:
  {goes(hard.why(fx.facts(), "A1"), "yes") == True{} : Bool}

def a_free_key_goes_on_yes():
  {==}

law no_key_goes_on_enter:
  {goes(hard.why(fx.facts(), "A1"), "") == False{} : Bool}

def no_key_goes_on_enter():
  {==}

law labels_follow_the_files:
  {relabel.all(blobs(at.places(fx(), fx.rot())), fx(), fx.rot(), fx.facts(), "olimpo") == ["# a comment",
   "hhefesto@* ssh-ed25519 A1 xpsoasis-ed25519@olimpo",
   "hhefesto@* ssh-ed25519 A2 id_ed25519@olimpo",
   "root@xty ssh-ed25519 A1 xpsoasis-ed25519@olimpo",
   "root@xty ssh-ed25519 A3 hhefesto@delfos",
   "root@xty ssh-ed25519 A2 id_ed25519@olimpo",
   "hhefesto@xty restrict,permitlisten=\"127.0.0.1:3008\" ssh-ed25519 A3 mugen-web tunnel from olimpo",
   "root@delfos ssh-ed25519 A2",
   ""] : List<&2, String>}

def labels_follow_the_files():
  {==}

law a_line_with_options_reads:
  {key.of("hhefesto@xty restrict,permitlisten=\"127.0.0.1:3008\" ssh-ed25519 A3 mugen-web tunnel from olimpo") == Some{SshKey{"hhefesto@xty", "restrict,permitlisten=\"127.0.0.1:3008\"", "ssh-ed25519", "A3", "mugen-web tunnel from olimpo"}} : Maybe<&2, SshKey>}

def a_line_with_options_reads():
  {==}

law a_key_with_no_passphrase_is_refused:
  {is.nil(key.why(True{}, True{}, True{})) == False{} : Bool}

def a_key_with_no_passphrase_is_refused():
  {==}

law a_key_with_a_passphrase_may_be_used:
  {key.why(True{}, True{}, False{}) == [] : List<&2, String>}

def a_key_with_a_passphrase_may_be_used():
  {==}

# Programs and files ---------------------------------------------------------------

# a program's exit status and its output
type Ran is Data:
  Ran{code: U32, out: String}

# stdout and stderr together (127: it could not start, or it timed out)
def got(r: Result<&1, &1, U32 & String, U32 & (String & String)>) -> Ran:
  match r:
    case Done{(code, (out, err))}:
      Ran{code, String.append(out, err)}
    case Fail{(code, msg)}:
      Ran{127, msg}

def got.out(r: Result<&1, &1, U32 & String, U32 & (String & String)>) -> Ran:
  match r:
    case Done{(code, (out, err))}:
      Ran{code, out}
    case Fail{(code, msg)}:
      Ran{127, ""}

def run.ms(prog: String, args: List<String>, ms: U32) -> IO(Ran):
  do IO<Ran>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run(prog, args, "", 67108864, ms)
    return got(r)

# stdout only (for output to read)
def run.out(prog: String, args: List<String>, ms: U32) -> IO(Ran):
  do IO<Ran>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run(prog, args, "", 67108864, ms)
    return got.out(r)

# stdout only, with text on its stdin
def run.inp(prog: String, args: List<String>, input: String, ms: U32) -> IO(Ran):
  do IO<Ran>:
    r : Result<&1, &1, U32 & String, U32 & (String & String)> <- Process.run(prog, args, input, 67108864, ms)
    return got.out(r)

def ok.of(r: Ran) -> Bool:
  match r:
    case Ran{code, out}:
      U32.is_eq(code, 0)

def out.of(r: Ran) -> String:
  match r:
    case Ran{code, out}:
      String.trim(out)

def file.text.fin(p: File & Result<&1, &1, U32 & String, String>) -> IO(String):
  match p:
    case (f, Done{t}):
      do IO<String>:
        File.close(f)
        return t
    case (f, Fail{_}):
      do IO<String>:
        File.close(f)
        return ""

def file.text.go(r: Result<&1, &1, U32 & String, File>) -> IO(String):
  match r:
    case Done{f}:
      do IO<String>:
        p : File & Result<&1, &1, U32 & String, String> <- File.read(f, 16777216)
        file.text.fin(p)
    case Fail{_}:
      IO.pure(String, "")

# a file's text ("" when it can't be read)
def file.text(path: String) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "r")
    file.text.go(r)

def file.put.fin(p: File & Result<&1, &1, U32 & String, Unit>) -> IO(Unit):
  match p:
    case (f, w):
      File.close(f)

def file.put.go(r: Result<&1, &1, U32 & String, File>, text: String) -> IO(Unit):
  match r:
    case Done{f}:
      do IO<Unit>:
        p : File & Result<&1, &1, U32 & String, Unit> <- File.write(f, text)
        file.put.fin(p)
    case Fail{_}:
      IO.pure(Unit, Unit{})

def file.put(path: String, text: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- File.open(path, "w")
    file.put.go(r, text)

def env.or(r: Result<&1, &1, U32 & String, String>, d: String) -> String:
  match r:
    case Done{v}:
      v
    case Fail{_}:
      d

def say.all(xs: List<&2, String>) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case x <> t:
      do IO<Unit>:
        IO.print(x)
        say.all(t)

def say.pre(xs: List<&2, String>, +pre: String) -> IO(Unit):
  match xs:
    case Nil{}:
      IO.pure(Unit, Unit{})
    case x <> t:
      do IO<Unit>:
        IO.print(pre ++ x)
        say.pre(t, pre)

# a phase that stops here: why, and "do not go on"
def stop(msg: String) -> IO(Bool):
  do IO<Bool>:
    IO.print(msg)
    return False{}

def exists(p: String) -> IO(Bool):
  do IO<Bool>:
    r : Ran <- run.ms("test", ["-e", p], 10000)
    return ok.of(r)

# The config's values -----------------------------------------------------------------

def is.dry(c: List<&2, String>) -> Bool:
  String.eq(conf.get(c, "dry", "no"), "yes")

# the places this app edits
def rot(c: List<&2, String>) -> List<&2, String>:
  conf.all(c, "rotate")

# the new key's file
def keyp(c: List<&2, String>) -> String:
  conf.get(c, "key", "")

# ssh's USER@HOST of xty
def xty(c: List<&2, String>) -> String:
  conf.get(c, "xty", "")

def host(c: List<&2, String>) -> String:
  conf.get(c, "host", "")

# The terminal ------------------------------------------------------------------------

def ask.fin(p: File & Result<&1, &1, U32 & String, String>) -> IO(String):
  match p:
    case (f, Done{t}):
      do IO<String>:
        File.close(f)
        return String.trim(t)
    case (f, Fail{_}):
      do IO<String>:
        File.close(f)
        return ""

def ask.read(p: File & Result<&1, &1, U32 & String, Unit>) -> IO(String):
  match p:
    case (f, w):
      do IO<String>:
        r : File & Result<&1, &1, U32 & String, String> <- File.read_line(f, 4096)
        ask.fin(r)

def ask.tty(r: Result<&1, &1, U32 & String, File>, q: String) -> IO(String):
  match r:
    case Done{f}:
      do IO<String>:
        p : File & Result<&1, &1, U32 & String, Unit> <- File.write(f, q ++ " ")
        ask.read(p)
    case Fail{_}:
      IO.pure(String, "")

# the question on the terminal itself (/dev/tty, not stdin), the line typed
# back ("" when there is no terminal: every question is then a no)
def ask.real(q: String) -> IO(String):
  do IO<String>:
    r : Result<&1, &1, U32 & String, File> <- File.open("/dev/tty", "r+")
    ask.tty(r, q)

def ask.dry(q: String, +a: String) -> IO(String):
  do IO<String>:
    IO.print(q ++ " [dry run answers: \"" ++ a ++ "\"]")
    return a

# a question, and its answer; dry: what the dry run answers
def ask(c: List<&2, String>, +q: String, dry: String) -> IO(String):
  Bool.pick(IO(String), is.dry(c), ask.dry(q, dry), ask.real(q))

def tty.say(r: Ran) -> IO(Ran):
  match r:
    case Ran{+code, +out}:
      do IO<Ran>:
        say.all(lines(out))
        return Ran{code, out}

# a program with the terminal as its stdin, stdout and stderr (rk-tty, in
# rotate-keys.nix: Process.run gives a program pipes, and ssh-keygen, ssh
# and a deploy must talk to you directly)
def tty(args: List<String>, ms: U32) -> IO(Ran):
  do IO<Ran>:
    r : Ran <- run.ms("rk-tty", args, ms)
    tty.say(r)

# The facts: what is on this machine ---------------------------------------------------

# a .pub file's key (its second word), "" when it has none
def pub.blob(text: String) -> String:
  second.or(words(first.or(String.lines(text), "")), "")

def pub.kind(text: String) -> String:
  first.or(words(first.or(String.lines(text), "")), "")

# `file KEY PATH` for the .pub file at path (PATH less its .pub)
def pub.fact(+path: String, text: String) -> String:
  +b = pub.blob(text)
  Bool.pick(String, String.is_empty(b), "", "file " ++ b ++ " " ++ String.take(path, Nat.sub(String.length(path), 4n)))

def pubs.go(ps: List<&2, String>) -> IO(List<&2, String>):
  match ps:
    case Nil{}:
      IO.pure(List<&2, String>, Nil{})
    case +p <> t:
      do IO<List<&2, String>>:
        x : String <- file.text(p)
        r : List<&2, String> <- pubs.go(t)
        return pub.fact(p, x) <> r

def agent.lines(ls: List<&2, String>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case h <> t:
      ("agent " ++ second.or(words(h), "?")) <> agent.lines(t)

# `agent KEY` for each key ssh-add -L lists
def agent.facts(r: Ran) -> List<&2, String>:
  match r:
    case Ran{code, out}:
      Bool.pick(List<&2, String>, U32.is_eq(code, 0), agent.lines(lines(out)), Nil{})

# the config's `need NAME FILE` as `need.NAME KEY FILE`; FILE.pub not
# there: `need.unknown NAME FILE` (retire then refuses: it cannot tell
# which key NAME needs)
def need.fact(ws: List<&2, String>) -> IO(String):
  match ws:
    case +n <> +f <> _:
      do IO<String>:
        x : String <- file.text(f ++ ".pub")
        +b : String = pub.blob(x)
        return Bool.pick(String, String.is_empty(b), "need.unknown " ++ n ++ " " ++ f, "need." ++ n ++ " " ++ b ++ " " ++ f)
    case _:
      IO.pure(String, "")

def needs.go(vs: List<&2, String>) -> IO(List<&2, String>):
  match vs:
    case Nil{}:
      IO.pure(List<&2, String>, Nil{})
    case v <> t:
      do IO<List<&2, String>>:
        x : String <- need.fact(words(v))
        r : List<&2, String> <- needs.go(t)
        return x <> r

# `fp KEY SHA256:...` for each key, by ssh-keygen -l
def fps.go(bs: List<&2, String>, +ls: List<&2, String>) -> IO(List<&2, String>):
  match bs:
    case Nil{}:
      IO.pure(List<&2, String>, Nil{})
    case +b <> t:
      do IO<List<&2, String>>:
        x : Ran <- run.inp("ssh-keygen", ["-lf", "-"], kind.for(ls, b) ++ " " ++ b ++ "\n", 20000)
        r : List<&2, String> <- fps.go(t, ls)
        return ("fp " ++ b ++ " " ++ second.or(words(out.of(x)), "?")) <> r

# the config, and before it what the machine says of the keys in ls
# (./ssh-keys' lines): which file each is (the .pub files of ~/.ssh and the
# new key's, by the key itself), which the agent holds, which enc-update
# and the tunnel need, each one's fingerprint
def facts(+c: List<&2, String>, +ls: List<&2, String>) -> IO(List<&2, String>):
  do IO<List<&2, String>>:
    f : Ran <- run.out("find", [conf.get(c, "home", "") ++ "/.ssh", "-maxdepth", "1", "-name", "*.pub"], 20000)
    ps : List<&2, String> <- pubs.go(List.append(&2, String, lines(out.of(f)), [keyp(c) ++ ".pub"]))
    a : Ran <- run.out("ssh-add", ["-L"], 20000)
    ns : List<&2, String> <- needs.go(conf.all(c, "need"))
    fs : List<&2, String> <- fps.go(blobs(ls), ls)
    return nonempty(List.append(&2, String, ps, List.append(&2, String, agent.facts(a), List.append(&2, String, ns, List.append(&2, String, fs, c)))))

# The table: every key enc authorizes -------------------------------------------------

def opts.show(+o: String) -> String:
  Bool.pick(String, String.is_empty(o), "", "  options " ++ o)

def file.show(+p: String) -> String:
  Bool.pick(String, String.is_empty(p), "not under ~/.ssh on this machine (no .pub file holds this key)", p)

def label.show(+l: String) -> String:
  Bool.pick(String, String.is_empty(l), "  no label", "  label \"" ++ l ++ "\"")

def row.line(+l: String, rot: List<&2, String>) -> String:
  "    at " ++ place.of(l) ++ label.show(label.of(l)) ++ opts.show(opts.of(l)) ++ Bool.pick(String, has(rot, place.of(l)), "", "  (a place this app never edits)")

def row.lines(ls: List<&2, String>, +rot: List<&2, String>) -> List<&2, String>:
  match ls:
    case Nil{}:
      Nil{}
    case h <> t:
      row.line(h, rot) <> row.lines(t, rot)

def pre.all(xs: List<&2, String>, +pre: String) -> List<&2, String>:
  match xs:
    case Nil{}:
      Nil{}
    case h <> t:
      (pre ++ h) <> pre.all(t, pre)

# one key: its kind and fingerprint, its file, its lines, what needs it
def row(+b: String, title: String, +ls: List<&2, String>, +f: List<&2, String>, rot: List<&2, String>) -> List<&2, String>:
  (title ++ " " ++ kind.for(ls, b) ++ " " ++ look(f, "fp", b, "?")) <>
  ("    file: " ++ file.show(look(f, "file", b, ""))) <>
  List.append(&2, String, row.lines(with.blob(ls, b), rot),
  why.if(fact(f, "agent", b), "    in use: your ssh-agent holds it now",
  pre.all(hard.why(f, b), "    needed: ")))

def table.go(bs: List<&2, String>, +n: Nat, +ls: List<&2, String>, +f: List<&2, String>, +rot: List<&2, String>) -> List<&2, String>:
  match bs:
    case Nil{}:
      Nil{}
    case b <> t:
      List.append(&2, String, row(b, "[" ++ Nat.show(n) ++ "]", ls, f, rot), table.go(t, Nat.add(n, 1n), ls, f, rot))

def unknown.say(vs: List<&2, String>) -> List<&2, String>:
  match vs:
    case Nil{}:
      Nil{}
    case v <> t:
      ("    WARNING: cannot tell which key this needs, its .pub file is not there: " ++ v) <> unknown.say(t)

def status(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    x : String <- file.text("ssh-keys")
    +ls : List<&2, String> = String.lines(x)
    +f : List<&2, String> <- facts(c, ls)
    IO.print("")
    IO.print("The keys ./ssh-keys authorizes (a key is told by the key itself, not by its label):")
    say.all(table.go(blobs(ls), 1n, ls, f, rot(c)))
    say.all(unknown.say(conf.all(f, "need.unknown")))
    IO.print("")
    return True{}

# The edit of ./ssh-keys: shown, and committed on a typed yes -------------------------

def edit.fin(go: Bool, old: String, msg: String) -> IO(Bool):
  match go:
    case True{}:
      do IO<Bool>:
        +r : Ran <- run.ms("git", ["commit", "-q", "-m", msg, "--", "ssh-keys"], 60000)
        l : Ran <- run.ms("git", ["--no-pager", "log", "--oneline", "-1", "--", "ssh-keys"], 60000)
        IO.print(Bool.pick(String, ok.of(r), "Committed locally (not pushed): " ++ out.of(l), "git commit failed: " ++ out.of(r)))
        return ok.of(r)
    case False{}:
      do IO<Bool>:
        file.put("ssh-keys", old)
        IO.print("Not committed: ./ssh-keys is back as it was.")
        return False{}

def edit.do(c: List<&2, String>, old: String, new: String, msg: String) -> IO(Bool):
  do IO<Bool>:
    file.put("ssh-keys", new)
    d : Ran <- run.ms("git", ["--no-pager", "diff", "--", "ssh-keys"], 60000)
    IO.print(out.of(d))
    +a : String <- ask(c, "Commit this change of ./ssh-keys (locally, no push)? Type yes:", "yes")
    edit.fin(String.eq(a, "yes"), old, msg)

def edit.clean(clean: Bool, c: List<&2, String>, old: String, new: String, msg: String) -> IO(Bool):
  match clean:
    case True{}:
      edit.do(c, old, new, msg)
    case False{}:
      stop("./ssh-keys has changes that are not committed: commit them, or undo them (git diff -- ssh-keys; git checkout -- ssh-keys), then run again.")

# ./ssh-keys from old to new: its diff shown, committed with msg on a typed
# yes, else put back. True: it is committed.
def edit(c: List<&2, String>, old: String, new: String, msg: String) -> IO(Bool):
  do IO<Bool>:
    g : Ran <- run.ms("git", ["diff", "--quiet", "HEAD", "--", "ssh-keys"], 60000)
    edit.clean(ok.of(g), c, old, new, msg)

# new: the key made, and added to ./ssh-keys -------------------------------------------

# does the private key open with an empty passphrase?
def open.key(p: String) -> IO(Bool):
  do IO<Bool>:
    r : Ran <- run.ms("ssh-keygen", ["-y", "-P", "", "-f", p], 20000)
    return ok.of(r)

# the new key's public key ("" when there is none)
def new.blob(c: List<&2, String>) -> IO(String):
  do IO<String>:
    x : String <- file.text(keyp(c) ++ ".pub")
    return pub.blob(x)

def new.check(e: Bool, o: Bool, +p: String) -> IO(Bool):
  match e o:
    case False{} _:
      stop("No key was made (" ++ p ++ " is not there). Nothing was changed.")
    case True{} True{}:
      stop("The key at " ++ p ++ " was made with an EMPTY passphrase: any process of your user could read it, so it is not used and not authorized anywhere. This app does not delete it. Remove it yourself (rm " ++ p ++ " " ++ p ++ ".pub) and run again, with a passphrase.")
    case True{} False{}:
      do IO<Bool>:
        r : Ran <- run.out("ssh-keygen", ["-lf", p ++ ".pub"], 20000)
        IO.print("The new key: " ++ out.of(r))
        return True{}

def new.make(go: Bool, +c: List<&2, String>, +p: String) -> IO(Bool):
  match go:
    case False{}:
      stop("No key made.")
    case True{}:
      do IO<Bool>:
        IO.print("ssh-keygen asks you for the passphrase now, twice. It must not be empty. This app does not see it.")
        r : Ran <- tty(["ssh-keygen", "-t", "ecdsa", "-b", "384", "-f", p, "-C", conf.get(c, "user", "hhefesto") ++ "@" ++ host(c)], 3600000)
        e : Bool <- exists(p)
        o : Bool <- open.key(p)
        new.check(e, o, p)

def new.proved(same: Bool, +p: String) -> IO(Bool):
  match same:
    case True{}:
      do IO<Bool>:
        IO.print("It opens with your passphrase and matches " ++ p ++ ".pub: it is yours.")
        return True{}
    case False{}:
      stop("It did not open, or it does not match " ++ p ++ ".pub. Not used. Give another path (--key PATH) or move it away yourself.")

def new.prove(go: Bool, +p: String) -> IO(Bool):
  match go:
    case False{}:
      stop("Not used.")
    case True{}:
      do IO<Bool>:
        +r : Ran <- run.out("rk-pub", [p], 3600000)
        x : String <- file.text(p ++ ".pub")
        +b : String = pub.blob(x)
        new.proved(Bool.and(ok.of(r), Bool.and(Bool.not(String.is_empty(b)), String.eq(pub.blob(out.of(r)), b))), p)

def new.old(why: List<&2, String>, +c: List<&2, String>, +p: String) -> IO(Bool):
  match why:
    case Nil{}:
      do IO<Bool>:
        IO.print("  It has a passphrase now. Use it only if you made it yourself, with a passphrase from the start (this app cannot know what it was before). Prove it is yours:")
        +a : String <- ask(c, "Type yes, and ssh-keygen asks for its passphrase (this app does not see it):", "yes")
        new.prove(String.eq(a, "yes"), p)
    case w <> t:
      do IO<Bool>:
        say.pre(w <> t, "  NOT USED: ")
        stop("This app does not use, overwrite or delete it. Move it away yourself, or give the new key another path: nix run .#rotate-keys -- --key PATH new")

# a file is at the new key's path already: whose it is, and whether it may be used
def new.have(+c: List<&2, String>, +p: String) -> IO(Bool):
  do IO<Bool>:
    +priv : Bool <- exists(p)
    pub : Bool <- exists(p ++ ".pub")
    o : Bool <- open.key(p)
    l : Ran <- run.out("ssh-keygen", ["-lf", p ++ ".pub"], 20000)
    d : Ran <- run.out("date", ["-r", p, "+%F %T"], 10000)
    IO.print("There is a key at " ++ p ++ " already (this run made none).")
    IO.print("  it is: " ++ out.of(l))
    IO.print("  dated: " ++ out.of(d))
    new.old(key.why(priv, pub, Bool.and(priv, o)), c, p)

def new.key(any: Bool, +c: List<&2, String>, +p: String) -> IO(Bool):
  match any:
    case True{}:
      new.have(c, p)
    case False{}:
      do IO<Bool>:
        IO.print("A new ECDSA P-384 key will be made at " ++ p ++ " (and " ++ p ++ ".pub), by ssh-keygen, with a passphrase only you know.")
        +a : String <- ask(c, "Make it now? Type yes:", "yes")
        new.make(String.eq(a, "yes"), c, p)

def new.add.safe(ok: Bool, c: List<&2, String>, old: String, new: String, msg: String) -> IO(Bool):
  match ok:
    case True{}:
      do IO<Bool>:
        IO.print("The new key goes into ./ssh-keys beside the old ones (no line is removed):")
        edit(c, old, new, msg)
    case False{}:
      stop("./ssh-keys has no line yet at one of the places this app edits, so the new key cannot be put after it. Nothing was changed.")

def new.add.go(ready: Bool, +c: List<&2, String>) -> IO(Bool):
  match ready:
    case False{}:
      IO.pure(Bool, False{})
    case True{}:
      do IO<Bool>:
        +p : String = keyp(c)
        +old : String <- file.text("ssh-keys")
        +x : String <- file.text(p ++ ".pub")
        +b : String = pub.blob(x)
        f : Ran <- run.out("ssh-keygen", ["-lf", p ++ ".pub"], 20000)
        +lab : String = label.for(p, host(c))
        +new : List<&2, String> = add.all(rot(c), String.lines(old), b, pub.kind(x) ++ " " ++ b ++ " " ++ lab)
        new.add.safe(safe(new, rot(c), b), c, old, String.join(new, "\n"), "ssh-keys: the new key " ++ lab ++ " (" ++ second.or(words(out.of(f)), "?") ++ ", ECDSA P-384, made by its owner with rotate-keys) authorized beside the old keys, which all stay")

def new.go(done: Bool, +c: List<&2, String>) -> IO(Bool):
  match done:
    case True{}:
      do IO<Bool>:
        IO.print("The key at " ++ keyp(c) ++ " is in ./ssh-keys already, at every place this app edits: nothing to do.")
        return True{}
    case False{}:
      do IO<Bool>:
        a : Bool <- exists(keyp(c))
        b : Bool <- exists(keyp(c) ++ ".pub")
        r : Bool <- new.key(Bool.or(a, b), c, keyp(c))
        new.add.go(r, c)

def new.phase(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    IO.print("")
    IO.print("== new: the new key, and its line in ./ssh-keys")
    +b : String <- new.blob(c)
    x : String <- file.text("ssh-keys")
    new.go(Bool.and(Bool.not(String.is_empty(b)), safe(String.lines(x), rot(c), b)), c)

# labels ---------------------------------------------------------------------------------

def labels.go(same: Bool, c: List<&2, String>, old: String, new: String) -> IO(Bool):
  match same:
    case True{}:
      do IO<Bool>:
        IO.print("Every key whose file is on this machine is labelled by that file already: nothing to do.")
        return True{}
    case False{}:
      do IO<Bool>:
        IO.print("Labels that do not say which file the key is, set to FILE@MACHINE (only labels change, at the places this app edits; a key whose file is not on this machine keeps its label):")
        x : Bool <- edit(c, old, new, "ssh-keys: each key labelled by its file under ~/.ssh and its machine (the labels did not say which key was which; no key added or removed)")
        return True{}

def labels.phase(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    IO.print("")
    IO.print("== labels: the labels in ./ssh-keys, by the files the keys are")
    +old : String <- file.text("ssh-keys")
    +ls : List<&2, String> = String.lines(old)
    +f : List<&2, String> <- facts(c, ls)
    +new : String = String.join(relabel.all(blobs(at.places(ls, rot(c))), ls, rot(c), f, host(c)), "\n")
    labels.go(String.eq(old, new), c, old, new)

# deploy ---------------------------------------------------------------------------------

# the deploy's command: deploy-xty as it is, or (via agent: after a retire)
# under rk-agent, a private ssh-agent that holds only the new key
def deploy.cmd(agent: Bool, key: String) -> List<String>:
  match agent:
    case True{}:
      ["rk-agent", key, "nix", "run", ".#deploy-xty"]
    case False{}:
      ["nix", "run", ".#deploy-xty"]

def deploy.done(ok: Bool, asked: Bool, same: Bool, new: String, now: String) -> IO(Bool):
  match ok asked same:
    case False{} _ _:
      stop("deploy-xty did not finish well: read its output above. Nothing else was done.")
    case True{} False{} _:
      do IO<Bool>:
        IO.print("deploy-xty ended well. (xty could not be asked which system it runs, with the keys of your agent and your default key files.)")
        return True{}
    case True{} True{} True{}:
      do IO<Bool>:
        IO.print("xty now runs " ++ new)
        return True{}
    case True{} True{} False{}:
      stop("deploy-xty ended well, but xty says it runs " ++ now ++ ", not " ++ new)

def deploy.run(go: Bool, +c: List<&2, String>, +new: String) -> IO(Bool):
  match go:
    case False{}:
      stop("Not deployed.")
    case True{}:
      do IO<Bool>:
        r : Ran <- tty(deploy.cmd(String.eq(conf.get(c, "via", ""), "agent"), keyp(c)), 4294967295)
        +s : Ran <- run.out("ssh", ["-o", "BatchMode=yes", "-o", "ConnectTimeout=15", xty(c), "readlink", "/run/current-system"], 60000)
        deploy.done(ok.of(r), ok.of(s), String.eq(new, out.of(s)), new, out.of(s))

def diff.say(r: Ran, none: String) -> IO(Unit):
  match r:
    case Ran{code, +out}:
      Bool.pick(IO(Unit), String.is_empty(String.trim(out)), IO.print(none), IO.print(out))

def deploy.show(+c: List<&2, String>, +new: String, +now: String) -> IO(Bool):
  do IO<Bool>:
    h : Bool <- exists(now)
    d : Ran <- run.ms("nix", ["store", "diff-closures", now, new], 600000)
    k : Ran <- run.out("diff", [now ++ "/etc/ssh/authorized_keys.d/root", new ++ "/etc/ssh/authorized_keys.d/root"], 60000)
    IO.print("xty runs:    " ++ now)
    IO.print("this repo:   " ++ new)
    IO.print("Packages that change (nix store diff-closures):")
    Bool.pick(IO(Unit), h, diff.say(d, "  none"), IO.print("  (the system xty runs is not in this machine's store: no package list)"))
    IO.print("root's authorized keys on xty that change (< goes, > comes):")
    diff.say(k, "  none")
    IO.print("The deploy carries everything in this checkout (committed or not), not only the keys.")
    +a : String <- ask(c, "Deploy to xty now (nix run .#deploy-xty: its backup checks, its pure and live checks, then the switch)? Type yes:", "yes")
    deploy.run(String.eq(a, "yes"), c, new)

def deploy.cmp(ok: Bool, same: Bool, +c: List<&2, String>, +new: String, now: String) -> IO(Bool):
  match ok same:
    case False{} _:
      stop("xty's system could not be built here, or xty did not answer over ssh with the keys you have now. See: nix build .#nixosConfigurations.xty.config.system.build.toplevel ; ssh " ++ xty(c) ++ " true")
    case True{} True{}:
      do IO<Bool>:
        IO.print("xty already runs this repo's system (" ++ new ++ "): nothing to deploy.")
        return True{}
    case True{} False{}:
      deploy.show(c, new, now)

def deploy.pre(why: List<&2, String>, +c: List<&2, String>) -> IO(Bool):
  match why:
    case w <> t:
      do IO<Bool>:
        say.pre(w <> t, "Not deployed: ")
        return False{}
    case Nil{}:
      do IO<Bool>:
        IO.print("Building xty's system from this repo, to see what a deploy would change (a minute or so, silent) ...")
        +n : Ran <- run.out("nix", ["build", ".#nixosConfigurations.xty.config.system.build.toplevel", "--no-link", "--print-out-paths"], 7200000)
        +r : Ran <- run.out("ssh", ["-o", "BatchMode=yes", "-o", "ConnectTimeout=15", xty(c), "readlink", "/run/current-system"], 60000)
        deploy.cmp(Bool.and(ok.of(n), Bool.and(ok.of(r), Bool.not(String.is_empty(out.of(n))))), String.eq(out.of(n), out.of(r)), c, out.of(n), out.of(r))

def deploy.phase(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    IO.print("")
    IO.print("== deploy: xty takes this repo's system, and with it what ./ssh-keys says")
    +b : String <- new.blob(c)
    x : String <- file.text("ssh-keys")
    g : Ran <- run.ms("git", ["diff", "--quiet", "HEAD", "--", "ssh-keys"], 60000)
    deploy.pre(
      why.if(String.is_empty(b), "there is no new key at " ++ keyp(c) ++ " (run: nix run .#rotate-keys -- new)",
      why.if(Bool.not(safe(String.lines(x), rot(c), b)), "./ssh-keys does not hold the new key at every place this app edits (run: nix run .#rotate-keys -- new)",
      why.if(Bool.not(ok.of(g)), "./ssh-keys has changes that are not committed", Nil{}))), c)

# verify ---------------------------------------------------------------------------------

def old.try(usable: Bool, +c: List<&2, String>, +file: String) -> IO(Bool):
  match usable:
    case False{}:
      do IO<Bool>:
        IO.print("  " ++ file ++ ": not tried (it has a passphrase, or its private file is not there; this app asks for no old key's passphrase)")
        return True{}
    case True{}:
      do IO<Bool>:
        +r : Ran <- run.ms("ssh", ["-o", "BatchMode=yes", "-o", "IdentitiesOnly=yes", "-o", "IdentityAgent=none", "-o", "ConnectTimeout=15", "-i", file, xty(c), "true"], 60000)
        IO.print("  " ++ file ++ Bool.pick(String, ok.of(r), ": still logs in", ": does NOT log in"))
        return ok.of(r)

def old.one(nofile: Bool, +c: List<&2, String>, +file: String) -> IO(Bool):
  match nofile:
    case True{}:
      do IO<Bool>:
        IO.print("  a key whose file is not on this machine: not tried")
        return True{}
    case False{}:
      do IO<Bool>:
        o : Bool <- open.key(file)
        old.try(o, c, file)

# each old key that root@xty's lines hold and that has a file here with no
# passphrase: does it still log in? After one that does not, no more are
# tried (xty's fail2ban counts failed logins).
def olds.go(bs: List<&2, String>, on: Bool, +c: List<&2, String>, +f: List<&2, String>) -> IO(Unit):
  match bs on:
    case Nil{} _:
      IO.pure(Unit, Unit{})
    case _ False{}:
      IO.print("  (the rest not tried)")
    case +b <> t True{}:
      do IO<Unit>:
        ok : Bool <- old.one(String.is_empty(look(f, "file", b, "")), c, look(f, "file", b, ""))
        olds.go(t, ok, c, f)

def verify.new(ok: Bool, +c: List<&2, String>) -> IO(Bool):
  match ok:
    case False{}:
      stop("The new key does NOT log in to xty. Nothing was removed: the old keys are as they were. (Is the deploy done? nix run .#rotate-keys -- deploy)")
    case True{}:
      do IO<Bool>:
        IO.print("OK: the new key alone logs in to xty as root.")
        IO.print("The old keys (they must still work until you retire them):")
        +b : String <- new.blob(c)
        x : String <- file.text("ssh-keys")
        +ls : List<&2, String> = String.lines(x)
        +f : List<&2, String> <- facts(c, ls)
        olds.go(without(blobs(at.places(ls, [conf.get(c, "xty.place", "root@xty")])), b), True{}, c, f)
        return True{}

def verify.go(e: Bool, +c: List<&2, String>) -> IO(Bool):
  match e:
    case False{}:
      stop("There is no new key at " ++ keyp(c) ++ " (run: nix run .#rotate-keys -- new)")
    case True{}:
      do IO<Bool>:
        IO.print("Logging in to xty as root with ONLY the new key: no agent, no other identity. ssh asks for its passphrase; this app does not see it.")
        r : Ran <- tty(["ssh", "-o", "IdentitiesOnly=yes", "-o", "IdentityAgent=none", "-o", "PreferredAuthentications=publickey", "-o", "ConnectTimeout=15", "-i", keyp(c), xty(c), "true"], 3600000)
        verify.new(ok.of(r), c)

def verify.phase(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    IO.print("")
    IO.print("== verify: the new key, alone, on xty")
    e : Bool <- exists(keyp(c))
    verify.go(e, c)

# github ---------------------------------------------------------------------------------

def github.add(go: Bool, +p: String, title: String) -> IO(Bool):
  match go:
    case False{}:
      do IO<Bool>:
        IO.print("Not added. The command above adds it whenever you want.")
        return True{}
    case True{}:
      do IO<Bool>:
        r : Ran <- tty(["gh", "ssh-key", "add", p ++ ".pub", "-t", title, "--type", "authentication"], 600000)
        IO.print(Bool.pick(String, ok.of(r), "Added to GitHub as an authentication key. No key was removed there.", "gh did not add it: run the command above yourself."))
        return True{}

def github.go(nokey: Bool, there: Bool, +c: List<&2, String>, +title: String) -> IO(Bool):
  match nokey there:
    case True{} _:
      stop("There is no new key at " ++ keyp(c) ++ " (run: nix run .#rotate-keys -- new)")
    case False{} True{}:
      do IO<Bool>:
        IO.print("GitHub has the new key already: nothing to do.")
        return True{}
    case False{} False{}:
      do IO<Bool>:
        IO.print("GitHub does not list the new key. The command (an authentication key; no signing key, nothing removed):")
        IO.print("  gh ssh-key add " ++ keyp(c) ++ ".pub -t " ++ title ++ " --type authentication")
        +a : String <- ask(c, "Run it now? Type yes (Enter: not now):", "yes")
        github.add(String.eq(a, "yes"), keyp(c), title)

def github.phase(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    IO.print("")
    IO.print("== github: the new key as one of your GitHub authentication keys")
    +b : String <- new.blob(c)
    +l : Ran <- run.out("gh", ["ssh-key", "list"], 60000)
    d : Ran <- run.out("date", ["+%Y-%m"], 5000)
    github.go(String.is_empty(b), Bool.and(ok.of(l), String.contains(out.of(l), b)), c, host(c) ++ "-ecdsa-p384-" ++ out.of(d))

# retire ---------------------------------------------------------------------------------

def retire.q(hard: List<&2, String>) -> String:
  match hard:
    case Nil{}:
      "    Take this key out of ./ssh-keys? Type yes (Enter keeps it):"
    case h <> t:
      "    It STAYS unless you type: retire anyway  (Enter keeps it):"

def retire.dry(hard: List<&2, String>) -> String:
  match hard:
    case Nil{}:
      "yes"
    case h <> t:
      ""

# each old key shown and asked, one by one: the ones to take out
def retire.ask(bs: List<&2, String>, +c: List<&2, String>, +ls: List<&2, String>, +f: List<&2, String>) -> IO(List<&2, String>):
  match bs:
    case Nil{}:
      IO.pure(List<&2, String>, Nil{})
    case +b <> t:
      do IO<List<&2, String>>:
        IO.print("")
        say.all(row(b, "  old key:", at.places(ls, rot(c)), f, rot(c)))
        a : String <- ask(c, retire.q(hard.why(f, b)), retire.dry(hard.why(f, b)))
        r : List<&2, String> <- retire.ask(t, c, ls, f)
        return keep.put(Bool.not(goes(hard.why(f, b), a)), b, r)

def fps.of(bs: List<&2, String>, +f: List<&2, String>) -> List<&2, String>:
  match bs:
    case Nil{}:
      Nil{}
    case b <> t:
      look(f, "fp", b, "?") <> fps.of(t, f)

def retire.after(d: Bool, +c: List<&2, String>) -> IO(Bool):
  match d:
    case False{}:
      stop("The retired keys are out of ./ssh-keys (committed) but xty was not deployed: it still accepts them. Later: nix run .#rotate-keys -- deploy (it logs in with the keys of your agent and your default key files: ssh-add the new key first if those are the ones you retired)")
    case True{}:
      do IO<Bool>:
        IO.print("Once more, the new key alone on xty:")
        verify.phase(c)

def retire.done(ok: Bool, +c: List<&2, String>) -> IO(Bool):
  match ok:
    case False{}:
      IO.pure(Bool, False{})
    case True{}:
      do IO<Bool>:
        IO.print("xty still accepts the retired keys until it is deployed. This deploy goes over the new key: a private ssh-agent holds only the new key while deploy-xty runs (ssh-add asks its passphrase, for one hour at most), and is ended after.")
        d : Bool <- deploy.phase("via agent" <> c)
        retire.after(d, c)

def retire.edit(chosen: List<&2, String>, +c: List<&2, String>, +old: String, +b: String, +f: List<&2, String>) -> IO(Bool):
  match chosen:
    case Nil{}:
      do IO<Bool>:
        IO.print("")
        IO.print("No key retired: ./ssh-keys is as it was.")
        return True{}
    case +h <> +t:
      do IO<Bool>:
        +new : List<&2, String> = drop.all(h <> t, String.lines(old), rot(c))
        IO.print("")
        IO.print("The keys you chose leave the places this app edits (the tunnel's line and delfos's line are never edited):")
        ok : Bool <- Bool.pick(IO(Bool), safe(new, rot(c), b), edit(c, old, String.join(new, "\n"), "ssh-keys: old keys retired by their owner with rotate-keys, the new key proven on xty first (" ++ String.join(fps.of(h <> t, f), ", ") ++ ")"), stop("REFUSED: that edit would take the new key itself out. Nothing was changed."))
        retire.done(ok, c)

def retire.go(why: List<&2, String>, +c: List<&2, String>) -> IO(Bool):
  match why:
    case w <> t:
      do IO<Bool>:
        say.pre(w <> t, "Nothing retired: ")
        return False{}
    case Nil{}:
      do IO<Bool>:
        +old : String <- file.text("ssh-keys")
        +ls : List<&2, String> = String.lines(old)
        +f : List<&2, String> <- facts(c, ls)
        +b : String <- new.blob(c)
        IO.print("")
        IO.print("The old keys at the places this app edits, one by one. A key that enc-update, the tunnel or agenix needs stays unless you insist. No file under ~/.ssh is deleted, whatever you answer.")
        IO.print("A key taken out here stops logging in to enc's machines only (xty at its deploy; olimpo and delfos at their next ns). Wherever else it is authorized (GitHub, xpsoasis's servers, any other machine) nothing changes.")
        chosen : List<&2, String> <- retire.ask(without(blobs(at.places(ls, rot(c))), b), c, ls, f)
        retire.edit(chosen, c, old, b, f)

def retire.pre(v: Bool, +c: List<&2, String>) -> IO(Bool):
  match v:
    case False{}:
      stop("Nothing is retired before the new key is proven on xty.")
    case True{}:
      do IO<Bool>:
        x : String <- file.text("ssh-keys")
        f : List<&2, String> <- facts(c, String.lines(x))
        g : Ran <- run.ms("git", ["diff", "--quiet", "HEAD", "--", "ssh-keys"], 60000)
        retire.go(
          why.if(Bool.not(is.nil(conf.all(f, "need.unknown"))), "it cannot be told which key enc-update or the tunnel needs (a .pub file is missing, see status), so no key can be shown safe to take out",
          why.if(Bool.not(ok.of(g)), "./ssh-keys has changes that are not committed", Nil{})), c)

def retire.head() -> IO(Unit):
  do IO<Unit>:
    IO.print("")
    IO.print("== retire: old keys out of ./ssh-keys, key by key, only after the new key is proven")

# on its own, retire proves the new key first
def retire.phase(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    retire.head()
    v : Bool <- verify.phase(c)
    retire.pre(v, c)

# in the whole rotation verify has just passed: not asked twice
def retire.next(+c: List<&2, String>) -> IO(Bool):
  do IO<Bool>:
    retire.head()
    retire.pre(True{}, c)

# The whole rotation, and main --------------------------------------------------------

def notes() -> List<&2, String>:
  ["rotate-keys: your ssh key rotated to ECDSA P-384, by you, phase by phase.",
   "",
   "  - The new key's passphrase is asked by ssh-keygen, ssh and ssh-add on this terminal. This app never sees it or the private key: it reads public keys only. With a passphrase the key's file is of no use to another process of your user (mugen runs as you).",
   "  - If you load the new key into an ssh-agent, processes of your user (mugen too) can sign with it for as long as it is loaded. They still cannot read it.",
   "  - age/agenix cannot encrypt to ECDSA: the agenix recipient (your Ed25519 key) stays, and secrets/ is not rekeyed.",
   "  - enc-update logs in unattended with ~/.ssh/id_ed25519 (no passphrase): that key cannot be retired until enc-update has a restricted key of its own, which this app does not make.",
   "  - olimpo and delfos take the new authorized key at their next rebuild (ns), on each machine.",
   "  - Each phase asks first and is safe to run again. Nothing is pushed, no key file is deleted, and no key leaves ./ssh-keys without your typed yes for that key."]

def outro() -> List<&2, String>:
  ["",
   "Done. What is left for you:",
   "  - ns on olimpo, and on delfos, for each to take the new authorized key.",
   "  - git push in enc, soon (nothing was pushed): enc-update's nightly cycle deploys xty from GitHub's master, and would put xty back on the keys master has.",
   "  - Use the new key: ssh -i it, or ssh-add it (see the note on the agent above)."]

def then(ok: Bool, next: IO(Bool)) -> IO(Bool):
  match ok:
    case True{}:
      next
    case False{}:
      IO.pure(Bool, False{})

def finish(ok: Bool) -> IO(Unit):
  match ok:
    case True{}:
      say.all(outro())
    case False{}:
      do IO<Unit>:
        IO.print("")
        IO.print("Stopped here. Nothing after this point was run. Run again to go on: each phase is safe to repeat.")
        IO.exit(1)

def walk(+c: List<&2, String>) -> IO(Unit):
  do IO<Unit>:
    say.all(notes())
    s : Bool <- status(c)
    a : Bool <- new.phase(c)
    b : Bool <- then(a, labels.phase(c))
    d : Bool <- then(b, deploy.phase(c))
    e : Bool <- then(d, verify.phase(c))
    g : Bool <- then(e, github.phase(c))
    r : Bool <- then(g, retire.next(c))
    finish(r)

def one(r: IO(Bool)) -> IO(Unit):
  do IO<Unit>:
    ok : Bool <- r
    IO.exit(Bool.pick(U32, ok, 0, 1))

def usage() -> String:
  "usage: rotate-keys [--key PATH] [status | new | labels | deploy | verify | github | retire]   (no phase: all, in order, each asked first; dry-run: on throwaway keys)"

def phase(xs: List<String>, +c: List<&2, String>) -> IO(Unit):
  match xs:
    case Nil{}:
      walk(c)
    case "status" <> Nil{}:
      do IO<Unit>:
        say.all(notes())
        one(status(c))
    case "new" <> Nil{}:
      one(new.phase(c))
    case "labels" <> Nil{}:
      one(labels.phase(c))
    case "deploy" <> Nil{}:
      one(deploy.phase(c))
    case "verify" <> Nil{}:
      one(verify.phase(c))
    case "github" <> Nil{}:
      one(github.phase(c))
    case "retire" <> Nil{}:
      one(retire.phase(c))
    case _:
      IO.die(Unit, 2, usage())

# the config with what this run adds: the home, the machine, the new key's file
def args(xs: List<String>, +c: List<&2, String>, +home: String) -> IO(Unit):
  match xs:
    case "--key" <> p <> rest:
      phase(rest, ("key " ++ p) <> c)
    case _:
      phase(xs, ("key " ++ home ++ "/.ssh/id_ecdsa") <> c)

def args.main(xs: List<String>, +c: List<&2, String>, +home: String) -> IO(Unit):
  match xs:
    case _ <> rest:
      args(rest, c, home)
    case Nil{}:
      IO.die(Unit, 2, usage())

def main() -> IO(Unit):
  do IO<Unit>:
    cf : Result<&1, &1, U32 & String, String> <- IO.get_env("ROTATE_KEYS_CONF")
    x : String <- file.text(env.or(cf, "/dev/null"))
    hm : Result<&1, &1, U32 & String, String> <- IO.get_env("HOME")
    +home : String = env.or(hm, "")
    hn : Result<&1, &1, U32 & String, String> <- IO.get_env("ROTATE_KEYS_HOST")
    u : Ran <- run.out("uname", ["-n"], 5000)
    dr : Result<&1, &1, U32 & String, String> <- IO.get_env("ROTATE_KEYS_DRY")
    argv : List<String> <- IO.args()
    args.main(argv, ("home " ++ home) <> ("host " ++ env.or(hn, out.of(u))) <> ("dry " ++ env.or(dr, "no")) <> lines(x), home)
