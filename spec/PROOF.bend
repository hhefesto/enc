# The proofs of LAWS.bend.  Nothing here is trusted: `bend PROOF.bend
# --verdict` checks every def with Bend's checker, then again with the BendTT
# kernel.  The lemmas are directo's spec/PROOF.bend's, for this Model.
#
# A rewrite `%e : P` with e : {a == b} wants P (the goal with `_` where b
# is) and goes on with a there.

import Base
import ./Model.bend as M
import ./LAWS.bend as Laws

# Lists
# -----

law L.app_assoc:
  for xs: List<&2, String>
  for -ys: List<&2, String>
  for -zs: List<&2, String>
  {M.Nm.app(M.Nm.app(xs, ys), zs) == M.Nm.app(xs, M.Nm.app(ys, zs)) : List<&2, String>}

def L.app_assoc(xs, ys, zs):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      %L.app_assoc(t, ys, zs) : {h <> M.Nm.app(M.Nm.app(t, ys), zs) == h <> _ : List<&2, String>}
      {==}

law L.app_nil:
  for xs: List<&2, String>
  {M.Nm.app(xs, []) == xs : List<&2, String>}

def L.app_nil(xs):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      %L.app_nil(t) : {h <> M.Nm.app(t, []) == h <> _ : List<&2, String>}
      {==}

law L.nil_app:
  for xs: List<&2, String>
  for -ys: List<&2, String>
  {M.Nm.is_nil(M.Nm.app(xs, ys)) == Bool.and(M.Nm.is_nil(xs), M.Nm.is_nil(ys)) : Bool}

def L.nil_app(xs, ys):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      {==}

# putting x in front of r leaves the list empty iff it was empty and x was
# not put
law L.nil_put:
  for b: Bool
  for -x: String
  for -r: List<&2, String>
  {Bool.and(Bool.not(b), M.Nm.is_nil(r)) == M.Nm.is_nil(M.Nm.put(b, x, r)) : Bool}

def L.nil_put(b, x, r):
  match b:
    case True{}:
      {==}
    case False{}:
      {==}

law L.nil_tag:
  for -t: String
  for xs: List<&2, String>
  {M.Nm.is_nil(xs) == M.Nm.is_nil(M.Nm.tag(t, xs)) : Bool}

def L.nil_tag(t, xs):
  match xs:
    case Nil{}:
      {==}
    case Con{h, r}:
      {==}

law L.nil_inter:
  for xs: List<&2, String>
  for +ys: List<&2, String>
  {M.Nm.disjoint(xs, ys) == M.Nm.is_nil(M.Nm.inter(xs, ys)) : Bool}

def L.nil_inter(xs, ys):
  match xs:
    case Nil{}:
      {==}
    case Con{x, t}:
      %L.nil_put(M.Nm.elem(x, ys), x, M.Nm.inter(t, ys)) : {Bool.and(Bool.not(M.Nm.elem(x, ys)), M.Nm.disjoint(t, ys)) == _ : Bool}
      %L.nil_inter(t, ys) : {Bool.and(Bool.not(M.Nm.elem(x, ys)), M.Nm.disjoint(t, ys)) == Bool.and(Bool.not(M.Nm.elem(x, ys)), _) : Bool}
      {==}

# Topology checks
# ---------------

def Laws.check_pass(f):
  {==}

def Laws.check_both(a, b, f):
  {==}

def Laws.check_assoc(a, b, c, f):
  L.app_assoc(M.Check.run(a, f), M.Check.run(b, f), M.Check.run(c, f))

def Laws.check_unit(a, f):
  L.app_nil(M.Check.run(a, f))

def Laws.passes_both(a, b, f):
  L.nil_app(M.Check.run(a, f), M.Check.run(b, f))

# Exactly one
# -----------

def Laws.exactly_one_meaning(w, xs):
  match xs:
    case Nil{}:
      {==}
    case Con{h, t}:
      L.nil_tag(w ++ ": more than one: ", t)

def Laws.one_meaning(r, f):
  Laws.exactly_one_meaning("topology: the " ++ r, M.Host.named(r, M.Facts.hosts(f)))

# Scope
# -----

def Laws.tofu_scope_meaning(f):
  %L.nil_tag("scope: OpenTofu makes a VPS or production host: ", M.Nm.inter(M.Host.tofus(M.Facts.hosts(f)), M.Host.kept(M.Facts.hosts(f)))) : {_ == M.Nm.disjoint(M.Host.tofus(M.Facts.hosts(f)), M.Host.kept(M.Facts.hosts(f))) : Bool}
  %L.nil_inter(M.Host.tofus(M.Facts.hosts(f)), M.Host.kept(M.Facts.hosts(f))) : {_ == M.Nm.disjoint(M.Host.tofus(M.Facts.hosts(f)), M.Host.kept(M.Facts.hosts(f))) : Bool}
  {==}

# Failover
# --------

def Laws.failover_never_splits(p):
  match p:
    case M.Duo{a, b}:
      {==}

def Laws.failover_promotes(p):
  match p:
    case M.Duo{a, b}:
      {==}

def Laws.promote_keeps_split(p):
  match p:
    case M.Duo{a, b}:
      match a:
        case M.Primary{}:
          {==}
        case M.Standby{}:
          {==}
        case M.Fenced{}:
          {==}

def Laws.promote_needs_fence(p):
  match p:
    case M.Duo{a, b}:
      match a:
        case M.Primary{}:
          {==}
        case M.Standby{}:
          {==}
        case M.Fenced{}:
          {==}

def Laws.promote_leaves_a(p):
  match p:
    case M.Duo{a, b}:
      match a:
        case M.Primary{}:
          {==}
        case M.Standby{}:
          {==}
        case M.Fenced{}:
          {==}
