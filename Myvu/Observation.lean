module

public import Myvu.Monitor
public import Ayxg.LTS.QfAbv.SymbolicStep

@[expose] public section

namespace Myvu
open Ayxg Ayxg.QfAbv Ayxg.LTS.QfAbv
set_option autoImplicit false

/-- A direct observation reads through a symbolic monitor. Its two readings are AYXG environments. -/
structure Observation (C : Type) (Γ I O : Ctx) {H : Ctx}
    (original : SymbolicView Γ H) where
  monitor : Monitor C H I O

namespace Observation
variable {C : Type} {Γ I O : Ctx} [FPInterpretation]
variable {H : Ctx} {original : SymbolicView Γ H} (o : Observation C Γ I O original)

def host (original : SymbolicView Γ H) (s : Config C Γ) : Env H := Subst.eval original s.env

def guestEnter (input : Env I) (s : Config C Γ) : Prop :=
  o.monitor.entry.Holds ⟨s.control, host original s⟩ ∧
  Subst.eval o.monitor.input (host original s) = input

def read (start s : Config C Γ) : Env O :=
  (o.monitor.readPacket (host original start) (host original s)).2

def stop (start : Config C Γ) (first : Bool) (s : Config C Γ) : Prop :=
  o.monitor.matchedExit (host original start) first ⟨s.control, host original s⟩

end Observation

namespace Observation
variable {Γ I O : Ctx} [FPInterpretation]
variable {H : Ctx} {original : SymbolicView Γ H} (o : Observation Unit Γ I O original)

def stopExpr (first : Bool) (now : StateUpdate Γ Γ) : Expr Γ .bool :=
  SymbolicView.bind
    (fun v => (original v).subst now.toSubst)
    (fun v => (o.monitor.capture v).subst original)
    ((o.monitor.exit first).formulaAt ())

theorem stopExpr_iff (v : Env Γ) (first : Bool) (now : StateUpdate Γ Γ) :
    Eval.evalBool v (o.stopExpr first now) = true ↔
      o.stop ⟨(), v⟩ first ⟨(), now.eval v⟩ := by
  have compose {U V W : Ctx} (a : SymbolicView U V) (b : SymbolicView V W) (x : Env U) :
      Subst.eval (fun i => (b i).subst a) x = Subst.eval b (Subst.eval a x) := by
    apply SymbolicView.env_ext
    intro d i
    rw [Subst.eval_lookup, Subst.eval_lookup, Expr.eval_subst]
  unfold stopExpr
  rw [SymbolicView.eval_bind, compose, compose, ← StateUpdate.eval_eq_subst_eval]
  rfl

end Observation

end Myvu
