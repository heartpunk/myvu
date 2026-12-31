module

public import Ayxg.QfAbv.SymbolicView
public import Ayxg.LTS.QfAbv.Region

@[expose] public section

namespace Myvu
open Ayxg.QfAbv Ayxg.LTS.QfAbv
variable [FPInterpretation]

/-- The invocation frame is bound once, even when the machine recurs.
    Exit selection never inspects the expected result. -/
structure Monitor (C : Type) (H I O : Ctx) where
  K : Ctx
  entry : Region C H
  capture : SymbolicView H K
  exit : Bool → Region C (H ++ K)
  input : SymbolicView H I
  output : SymbolicView (H ++ K) O

namespace Monitor
variable {C : Type} {H I O : Ctx} (m : Monitor C H I O)

def bound (start now : Env H) : Env (H ++ m.K) :=
  pairEnv now (Subst.eval m.capture start)

def matchedExit (start : Env H) (first : Bool) (now : Config C H) : Prop :=
  (m.exit first).Holds ⟨now.control, m.bound start now.env⟩

def readPacket (start finish : Env H) : Env I × Env O :=
  (Subst.eval m.input start, Subst.eval m.output (m.bound start finish))

end Monitor

end Myvu
