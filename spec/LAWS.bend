# The claims about plan B's hosting (spec/Model.bend): what its meanings
# promise.  PROOF.bend proves them; a law that turns out false is reported,
# not reworded.

import Base
import ./Model.bend as M

# Topology checks: a check means the list of its failures, and building
# checks is a monoid homomorphism onto lists (Both is ++, Pass is [])
# -------------------------------------------------------------------

law check_pass:
  for +f: M.Facts
  {M.Check.run(M.Pass{}, f) == [] : List<&2, String>}

law check_both:
  for -a: M.Check
  for -b: M.Check
  for +f: M.Facts
  {M.Check.run(M.Both{a, b}, f) == M.Nm.app(M.Check.run(a, f), M.Check.run(b, f)) : List<&2, String>}

law check_assoc:
  for a: M.Check
  for -b: M.Check
  for -c: M.Check
  for +f: M.Facts
  {M.Check.run(M.Both{M.Both{a, b}, c}, f) == M.Check.run(M.Both{a, M.Both{b, c}}, f) : List<&2, String>}

law check_unit:
  for a: M.Check
  for +f: M.Facts
  {M.Check.run(M.Both{a, M.Pass{}}, f) == M.Check.run(a, f) : List<&2, String>}

# a topology passes both checks iff it passes each
law passes_both:
  for a: M.Check
  for -b: M.Check
  for +f: M.Facts
  {M.Check.passes(M.Both{a, b}, f) == Bool.and(M.Check.passes(a, f), M.Check.passes(b, f)) : Bool}

# Exactly one: the rule is silent iff exactly one host has the role
# ------------------------------------------------------------------

law exactly_one_meaning:
  for -w: String
  for xs: List<&2, String>
  {M.Nm.is_one(xs) == M.Nm.is_nil(M.Nm.exactly_one(w, xs)) : Bool}

law one_meaning:
  for +r: String
  for +f: M.Facts
  {M.Nm.is_one(M.Host.named(r, M.Facts.hosts(f))) == M.Nm.is_nil(M.Rule.run(M.One{r}, f)) : Bool}

# Scope: the scope rule is silent iff OpenTofu makes no VPS and no
# production host
# -----------------------------------------------------------------

law tofu_scope_meaning:
  for +f: M.Facts
  {M.Nm.is_nil(M.Rule.run(M.TofuScope{}, f)) == M.Nm.disjoint(M.Host.tofus(M.Facts.hosts(f)), M.Host.kept(M.Facts.hosts(f))) : Bool}

# Failover: never two primaries
# -----------------------------

# whatever state the pair is in, the failover command leaves exactly web-b
# taking writes: web-a fenced, never both primary
law failover_never_splits:
  for p: M.Duo
  {M.Duo.split(M.Duo.failover(p)) == False{} : Bool}

law failover_promotes:
  for p: M.Duo
  {M.Role.is_primary(M.Duo.b(M.Duo.failover(p))) == True{} : Bool}

# promoting alone never makes a split brain that was not there
law promote_keeps_split:
  for p: M.Duo
  {M.Duo.split(M.Duo.promote_b(p)) == M.Duo.split(p) : Bool}

# web-b ends primary iff web-a was fenced or web-b already was
law promote_needs_fence:
  for p: M.Duo
  {M.Role.is_primary(M.Duo.b(M.Duo.promote_b(p))) == Bool.or(M.Role.is_fenced(M.Duo.a(p)), M.Role.is_primary(M.Duo.b(p))) : Bool}

# promoting web-b never touches web-a
law promote_leaves_a:
  for p: M.Duo
  {M.Duo.a(M.Duo.promote_b(p)) == M.Duo.a(p) : M.Role}
