# topology.nix passes every topology check: the list of failures of
# M.Check.all on its facts, computed by the checker and again by the BendTT
# kernel, is empty.  When a rule fails, bend prints the list it computed.
#
# Facts.bend is generated (facts.nix); `nix build .#checks.x86_64-linux.facts`
# checks this file against the flake's facts.

import Base
import ./Model.bend as M
import ./Facts.bend as F

def main() -> {M.Check.run(M.Check.all(), F.facts()) == [] : List<&2, String>}:
  {==}
