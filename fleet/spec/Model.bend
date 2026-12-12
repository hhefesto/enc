# What plan B's hosting means (denotational design, as directo's spec): each
# thing gets a meaning first.  LAWS.bend states what must hold of these
# meanings, PROOF.bend proves it, and Check.bend checks the facts pulled out
# of topology.nix (facts.nix writes Facts.bend) against them.
#
#   topology checks  facts -> list of failures; Both is ++, Pass is []
#   exactly one      one primary, one standby, one monitor
#   apart            the standby is in another datacenter than the primary;
#                    the monitor in none of production's
#   tofu scope       OpenTofu makes no VPS and no production host (an order
#                    and a termination are a person's)
#   backup copies    none on production, no two on one host, a primary, a
#                    mirror and an offsite copy all there
#   failover         a pair of web hosts: the standby becomes primary only
#                    once the old primary is fenced, so there is never more
#                    than one primary
#
# The proofs cover these meanings and the facts handed to them.  The Nix that
# pulls the facts out of topology.nix is trusted, not verified.

import Base

# Names
# -----

def Nm.elem(+x: String, ys: List<&2, String>) -> Bool:
  match ys:
    case Nil{}:
      False{}
    case Con{h, t}:
      Bool.or(String.eq(x, h), Nm.elem(x, t))

def Nm.is_nil(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{h, t}:
      False{}

def Nm.app(xs: List<&2, String>, ys: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      ys
    case Con{h, t}:
      h <> Nm.app(t, ys)

# x in front of r when hit, else r
def Nm.put(hit: Bool, x: String, r: List<&2, String>) -> List<&2, String>:
  match hit:
    case True{}:
      x <> r
    case False{}:
      r

# the names of xs that are in ys
def Nm.inter(xs: List<&2, String>, +ys: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{+x, t}:
      Nm.put(Nm.elem(x, ys), x, Nm.inter(t, ys))

# the names of xs that are not in ys
def Nm.minus(xs: List<&2, String>, +ys: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{+x, t}:
      Nm.put(Bool.not(Nm.elem(x, ys)), x, Nm.minus(t, ys))

def Nm.disjoint(xs: List<&2, String>, +ys: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{x, t}:
      Bool.and(Bool.not(Nm.elem(x, ys)), Nm.disjoint(t, ys))

# each name of xs prefixed by tag (what a rule reports)
def Nm.tag(+tag: String, xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{x, t}:
      (tag ++ x) <> Nm.tag(tag, t)

# the names that occur twice or more in xs
def Nm.dups(xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      []
    case Con{+x, +t}:
      Nm.put(Nm.elem(x, t), x, Nm.dups(t))

# xs has exactly one name
def Nm.is_one(xs: List<&2, String>) -> Bool:
  match xs:
    case Nil{}:
      False{}
    case Con{h, t}:
      Nm.is_nil(t)

# what a rule reports unless xs (the hosts with some role) has exactly one
def Nm.exactly_one(+what: String, xs: List<&2, String>) -> List<&2, String>:
  match xs:
    case Nil{}:
      [what ++ ": none"]
    case Con{h, t}:
      Nm.tag(what ++ ": more than one: ", t)

# Facts: what facts.nix pulls out of topology.nix
# -----------------------------------------------

# a host: its name, kind ("vps", "cloud", "home", "legacy"), datacenter
# ("" for none), role, whether it is production, whether OpenTofu makes it
type Host is Data:
  Host{name: String, kind: String, dc: String, role: String, prod: Bool, tofu: Bool}

# a backup copy: the host it is on ("s3" for the offsite bucket), and its
# role ("primary": olimpo pulls from production; "mirror": delfos copies
# olimpo; "offsite": the object-locked bucket)
type Copy is Data:
  Copy{host: String, role: String}

type Facts is Data:
  Facts{hosts: List<&2, Host>, copies: List<&2, Copy>}

def Facts.hosts(f: Facts) -> List<&2, Host>:
  match f:
    case Facts{hs, cs}:
      hs

def Facts.copies(f: Facts) -> List<&2, Copy>:
  match f:
    case Facts{hs, cs}:
      cs

# the names of the hosts whose role is r
def Host.named(+r: String, hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, k, d, s, p, t}, rest}:
      Nm.put(String.eq(r, s), n, Host.named(r, rest))

# the datacenters of the hosts whose role is r
def Host.dcs(+r: String, hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, k, d, s, p, t}, rest}:
      Nm.put(String.eq(r, s), d, Host.dcs(r, rest))

# the hosts whose role is r and whose datacenter is one of ds
def Host.within(+r: String, +ds: List<&2, String>, hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, k, +d, s, p, t}, rest}:
      Nm.put(Bool.and(String.eq(r, s), Nm.elem(d, ds)), n, Host.within(r, ds, rest))

def Host.prods(hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, k, d, s, p, t}, rest}:
      Nm.put(p, n, Host.prods(rest))

# the datacenters of production hosts
def Host.prod_dcs(hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, k, d, s, p, t}, rest}:
      Nm.put(p, d, Host.prod_dcs(rest))

def Host.tofus(hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, k, d, s, p, t}, rest}:
      Nm.put(t, n, Host.tofus(rest))

# the hosts OpenTofu must never make: a VPS (with OpenTofu an apply orders
# it and a destroy terminates it) and production
def Host.kept(hs: List<&2, Host>) -> List<&2, String>:
  match hs:
    case Nil{}:
      []
    case Con{Host{n, +k, d, s, p, t}, rest}:
      Nm.put(Bool.or(p, String.eq(k, "vps")), n, Host.kept(rest))

def Copy.hosts(cs: List<&2, Copy>) -> List<&2, String>:
  match cs:
    case Nil{}:
      []
    case Con{Copy{h, r}, rest}:
      h <> Copy.hosts(rest)

def Copy.roles(cs: List<&2, Copy>) -> List<&2, String>:
  match cs:
    case Nil{}:
      []
    case Con{Copy{h, r}, rest}:
      r <> Copy.roles(rest)

# the roles a backup must have a copy in (3-2-1)
def Copy.needed() -> List<&2, String>:
  ["primary", "mirror", "offsite"]

# Topology checks
# ---------------

type Rule is Data:
  # exactly one host has this role
  One{role: String}
  # no standby in a datacenter of a primary
  StandbyApart{}
  # no monitor in a datacenter of a production host, and no monitor is
  # production
  MonitorApart{}
  # OpenTofu makes no VPS and no production host
  TofuScope{}
  # the backup copies: none on production, no two on one host, and the
  # primary, the mirror and the offsite copy all there
  Copies{}

def Rule.run(r: Rule, +f: Facts) -> List<&2, String>:
  match r:
    case One{+role}:
      Nm.exactly_one("topology: the " ++ role, Host.named(role, Facts.hosts(f)))
    case StandbyApart{}:
      Nm.tag("apart: standby in the primary's datacenter: ",
        Host.within("standby", Host.dcs("primary", Facts.hosts(f)), Facts.hosts(f)))
    case MonitorApart{}:
      Nm.app(
        Nm.tag("apart: monitor in a production datacenter: ",
          Host.within("monitor", Host.prod_dcs(Facts.hosts(f)), Facts.hosts(f))),
        Nm.tag("apart: monitor that is production: ",
          Nm.inter(Host.named("monitor", Facts.hosts(f)), Host.prods(Facts.hosts(f)))))
    case TofuScope{}:
      Nm.tag("scope: OpenTofu makes a VPS or production host: ",
        Nm.inter(Host.tofus(Facts.hosts(f)), Host.kept(Facts.hosts(f))))
    case Copies{}:
      Nm.app(
        Nm.tag("backups: copy on a production host: ",
          Nm.inter(Copy.hosts(Facts.copies(f)), Host.prods(Facts.hosts(f)))),
        Nm.app(
          Nm.tag("backups: two copies on one host: ", Nm.dups(Copy.hosts(Facts.copies(f)))),
          Nm.tag("backups: no copy that is the ", Nm.minus(Copy.needed(), Copy.roles(Facts.copies(f))))))

# a check is built from rules; its meaning is the failures it names
type Check is Data:
  Pass{}
  Only{rule: Rule}
  Both{a: Check, b: Check}

def Check.run(c: Check, +f: Facts) -> List<&2, String>:
  match c:
    case Pass{}:
      []
    case Only{r}:
      Rule.run(r, f)
    case Both{a, b}:
      Nm.app(Check.run(a, f), Check.run(b, f))

def Check.passes(c: Check, +f: Facts) -> Bool:
  Nm.is_nil(Check.run(c, f))

# every rule: the check topology.nix's facts must pass
def Check.all() -> Check:
  Both{Both{Both{Only{One{"primary"}}, Only{One{"standby"}}}, Both{Only{One{"monitor"}}, Only{StandbyApart{}}}}, Both{Both{Only{MonitorApart{}}, Only{TofuScope{}}}, Only{Copies{}}}}

# Failover
# --------

# a web host's state: serving writes, replicating, or fenced (stopped
# through the OVH API, so it can take no write)
type Role is Data:
  Primary{}
  Standby{}
  Fenced{}

def Role.is_primary(r: Role) -> Bool:
  match r:
    case Primary{}:
      True{}
    case Standby{}:
      False{}
    case Fenced{}:
      False{}

def Role.is_fenced(r: Role) -> Bool:
  match r:
    case Primary{}:
      False{}
    case Standby{}:
      False{}
    case Fenced{}:
      True{}

# web-a and web-b
type Duo is Data:
  Duo{a: Role, b: Role}

def Duo.a(p: Duo) -> Role:
  match p:
    case Duo{a, b}:
      a

def Duo.b(p: Duo) -> Role:
  match p:
    case Duo{a, b}:
      b

# split brain: both take writes
def Duo.split(p: Duo) -> Bool:
  match p:
    case Duo{a, b}:
      Bool.and(Role.is_primary(a), Role.is_primary(b))

# fence a: stop it through the OVH API (it may already be down)
def Duo.fence_a(p: Duo) -> Duo:
  match p:
    case Duo{a, b}:
      Duo{Fenced{}, b}

# promote b: only once a is fenced; otherwise nothing changes
def Duo.promote_b(p: Duo) -> Duo:
  match p:
    case Duo{a, b}:
      match a:
        case Fenced{}:
          Duo{Fenced{}, Primary{}}
        case Primary{}:
          Duo{Primary{}, b}
        case Standby{}:
          Duo{Standby{}, b}

# the failover command: fence, then promote
def Duo.failover(p: Duo) -> Duo:
  Duo.promote_b(Duo.fence_a(p))
