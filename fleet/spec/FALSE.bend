# A law that is false on purpose: the spec check must report it.  If
# `bend FALSE.bend --verdict` ever prints ALL PROOFS CHECK, the check could
# pass on anything, and the flake's spec-must-fail check fails.

import Base
import ./Model.bend as M

# a topology with the standby in the primary's datacenter
def bad() -> M.Facts:
  M.Facts{[M.Host{"web-a", "vps", "BHS", "primary", True{}, False{}}, M.Host{"web-b", "vps", "BHS", "standby", True{}, False{}}], [M.Copy{"olimpo", "primary"}, M.Copy{"delfos", "mirror"}, M.Copy{"s3", "offsite"}]}

# "a standby beside the primary passes the apart rule"
law standby_beside_passes:
  {M.Check.passes(M.Only{M.StandbyApart{}}, bad()) == True{} : Bool}

def standby_beside_passes():
  {==}
