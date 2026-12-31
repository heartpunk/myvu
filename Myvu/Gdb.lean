module

public import Myvu.RideauAyxg
public import Myvu.SoteriaBoundary
public import Myvu.S2eConsistency
public import Myvu.DhyveDirector
public import Mathlib.Data.Set.Image

@[expose] public section

set_option autoImplicit false

namespace Handoff.Gdb

/-- Capture provenance. Start a new epoch on rewind, restore or debugger edits;
equal printed values are not evidence of uninterrupted execution. -/
structure StopKey where
  inferior : Nat
  epoch : Nat
  seq : Nat

structure Capture (Context Probe : Type) (Value : Probe → Type) where
  key : StopKey
  context : Context
  probe : Option Nat
  branchCount : Option Nat
  sample : (p : Probe) → Option (Value p)

def Capture.directorStop {C P : Type} {V : P → Type} (w : Capture C P V) :
    Director.Stop := ⟨w.key.seq, w.branchCount, w.probe⟩

/-- A collector reports a command and its resulting stop. The type checks
provenance and order; it does not infer a resume from two matching snapshots. -/
structure Resume (C P : Type) (V : P → Type) where
  before : Capture C P V
  target : Director.Until
  after : Capture C P V
  sameInferior : before.key.inferior = after.key.inferior
  sameEpoch : before.key.epoch = after.key.epoch
  forward : before.key.seq < after.key.seq

/-- The probe compiler lives here, not in AYXG's model. Context can bind
an executable/map and thread, without prescribing QEMU registers or addresses. -/
structure Binding (S L C P : Type) (V : P → Type) where
  machine : Ayxg.LTS S L
  compatible : C → S → Prop
  read : C → S → (p : P) → Option (V p)

variable {S L C P : Type} {V : P → Type}

def Binding.fits (g : Binding S L C P V) (w : Capture C P V) (s : S) : Prop :=
  g.compatible w.context s ∧
    ∀ (p : P) (v : V p), w.sample p = some v → g.read w.context s p = some v

def Binding.starts (g : Binding S L C P V) (w : Capture C P V) : Set S :=
  {s | g.fits w s}

abbrev NativeTrace (S L : Type) := S2e.Trace S (L × S)

/-- The boundary decoder can inspect intermediate states, e.g. for first-exit
semantics. It returns none for prefixes/non-boundary traces, not a fake reply. -/
abbrev Decode (S L A : Type) := NativeTrace S L → Option A

/-- One candidate explaining a recorded resume, not an assertion that GDB
observed these complete internal states. -/
structure Explained (g : Binding S L C P V) (r : Resume C P V) where
  path : NativeTrace S L
  legal : path ∈ S2e.runsFrom g.machine (g.starts r.before)
  finish : g.fits r.after path.finish

def Explained.rideau {g : Binding S L C P V} {r : Resume C P V} (x : Explained g r) :
    (ayxgRuns g.machine).Arr x.path.start x.path.finish :=
  ⟨x.path.labels.map Prod.fst, S2e.eraseDestinations x.legal.2⟩

/-- Interpret an explanation of this resume when both endpoints are visible. -/
def Explained.readArrow {g : Binding S L C P V} {r : Resume C P V}
    {B : Runs} {visible : S → Prop} (x : Explained g r)
    (i : Interpretation (ayxgRuns g.machine) B visible)
    (entry : visible x.path.start) (exit : visible x.path.finish) :
    B.Arr (i.state ⟨x.path.start, entry⟩) (i.state ⟨x.path.finish, exit⟩) :=
  i.arrow (x := ⟨_, entry⟩) (y := ⟨_, exit⟩) x.rideau

theorem Explained.explains {g : Binding S L C P V} {r : Resume C P V}
    (x : Explained g r) :
    Explains g.machine g.fits r.before r.after x.rideau.val :=
  ⟨x.path.start, x.path.finish, x.legal.1, x.rideau.property, x.finish⟩

/-- A Rideau lift has to start from the independently fixed full state;
compatibility of the recorded observations alone does not fix that state. -/
theorem liftStartsHere {g : Binding S L C P V} {A : Runs} {visible : S → Prop}
    (i : Interpretation (ayxgRuns g.machine) A visible)
    {start : Cut (ayxgRuns g.machine) visible} {finish : A.State}
    {f : A.Arr (i.state start) finish}
    (lift : Realizes i start f) (w : Capture C P V) (known : g.fits w start.val) :
    ∃ t, g.fits w start.val ∧ g.machine.IsTrace start.val lift.path.val t :=
  ⟨lift.finish.val, known, lift.path.property⟩

def Binding.director (g : Binding S L C P V) (context : C) :
    Director.Backend S L P (Sigma V) where
  machine := g.machine
  read s p := (g.read context s p).map fun v => ⟨p, v⟩
  write _ _ _ := none

theorem Explained.director {g : Binding S L C P V} {r : Resume C P V}
    (x : Explained g r)
    (allowed : r.target.after r.before.directorStop)
    (reached : r.target.reached r.after.directorStop) :
    (Director.protocol (g.director r.before.context)).IsTrace
      (.paused r.before.key.inferior x.path.start r.before.directorStop)
      [.resume (some r.before.key.seq) r.target, .stopped x.rideau.val r.after.directorStop]
      (.paused r.before.key.inferior x.path.finish r.after.directorStop) :=
  .cons _ _ (.resume rfl allowed)
    (.cons _ _ (.stopped x.rideau.property reached) (.nil _))

/-- Range over all starts compatible with the earlier stop. The observed
later stop constrains a witness, not the domain of alternate continuations. -/
def strictFrom {A : Type} (g : Binding S L C P V) (w : Capture C P V)
    (decode : Decode S L A) : Set A :=
  {a | some a ∈ S2e.globallyFeasible g.machine (g.starts w) decode}

theorem Explained.strict {A : Type} {g : Binding S L C P V} {r : Resume C P V}
    (x : Explained g r) (decode : Decode S L A) (a : A) (h : decode x.path = some a) :
    a ∈ strictFrom g r.before decode :=
  ⟨x.path, x.legal, h⟩

/-- Same paths and decoder as strictFrom, retaining pre/post state for effects. -/
def outcomesFrom {A : Type} (g : Binding S L C P V) (w : Capture C P V)
    (decode : Decode S L A) : Soteria.Proc S A :=
  fun s a t => ∃ ls,
    (⟨s, ls, t⟩ : NativeTrace S L) ∈ S2e.runsFrom g.machine (g.starts w) ∧
    decode ⟨s, ls, t⟩ = some a

theorem strict_iff_outcome {A : Type} (g : Binding S L C P V) (w : Capture C P V)
    (decode : Decode S L A) (a : A) :
    a ∈ strictFrom g w decode ↔ ∃ s t, outcomesFrom g w decode s a t := by
  constructor
  · rintro ⟨⟨s, ls, t⟩, hp, ha⟩
    exact ⟨s, t, ls, hp, ha⟩
  · rintro ⟨s, t, ls, hp, ha⟩
    exact ⟨⟨s, ls, t⟩, hp, ha⟩

theorem Explained.soteria {A T B : Type} {g : Binding S L C P V} {r : Resume C P V}
    (x : Explained g r) (decode : Decode S L A) (a : A) (h : decode x.path = some a)
    (view : S → T) (reply : A → B) (spec : Soteria.Proc T B)
    (covered : Soteria.CoveredBoundary (outcomesFrom g r.before decode) view reply spec) :
    Soteria.spec spec (view x.path.start) (reply a) (view x.path.finish) :=
  covered.admittedBySpec ⟨x.path.labels, x.legal, h⟩


/-- Inspect is a controller observation, not another native transition. -/
theorem observedInspect (g : Binding S L C P V) (w : Capture C P V) (s : S)
    (fit : g.fits w s) (p : P) (v : V p) (read : w.sample p = some v) :
    (Director.protocol (g.director w.context)).Tr
      (.paused w.key.inferior s w.directorStop) (.inspect p ⟨p, v⟩)
      (.paused w.key.inferior s w.directorStop) :=
  .inspect (by simp [Binding.director, fit.2 p v read])

/-- To use consecutive recorded segments, both the shared capture and the
full middle model state must agree. Equal displayed registers are not enough. -/
structure Join {g : Binding S L C P V} {r₁ r₂ : Resume C P V}
    (x : Explained g r₁) (y : Explained g r₂) : Prop where
  sameCapture : r₁.after = r₂.before
  sameState : x.path.finish = y.path.start

theorem Join.continuous {g : Binding S L C P V} {r₁ r₂ : Resume C P V}
    {x : Explained g r₁} {y : Explained g r₂} (join : Join x y) :
    Explains g.machine g.fits r₁.before r₂.after (x.rideau.val ++ y.rideau.val) := by
  refine ⟨x.path.start, y.path.finish, x.legal.1, ?_, y.finish⟩
  apply x.rideau.property.append
  rw [join.sameState]
  exact y.rideau.property

/-- S2E's RC-LC dependency check is an additional obligation. A Soteria
outcome contract alone does not justify continuing the concrete environment. -/
theorem localWithContract {A T : Type} {spec : Soteria.Proc T A} {before after : T}
    {reply : A} {depends : Prop} (admitted : Soteria.spec spec before reply after)
    (independent : ¬ depends) :
    S2e.localResume (spec before) depends reply after :=
  ⟨(Soteria.spec_iff spec before reply after).mp admitted, independent⟩

end Handoff.Gdb
