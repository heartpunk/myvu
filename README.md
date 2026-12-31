# MYVU — Borrowed Sight

**Design under review.** MYVU uses an existing observer to obtain an executable view of the system it observes. The first application is GDB inspecting an emulator. The construction depends on how the observer gets information from the system. It requires no debugger-specific interface.

## Existing observations

[Monitor](Myvu/Monitor.lean) captures the entry environment once and uses
it at a matching exit. [Observation](Myvu/Observation.lean) reads a host
through an AYXG symbolic view and proves agreement of the symbolic stop test
with the monitor. [Gdb](Myvu/Gdb.lean) retains the Handoff.Gdb namespace.
It relates typed captures to compatible states and composes explanations
through the same intermediate state. The binding supplies the read operation.

[The live GDB observer](python/myvu/gdb.py) evaluates queries on the stopped
inferior. UFDA records the live and projected results separately in
`experiments/observations/Handoff.md`. The live path uses OQQO on the
resulting values. The model-to-model construction below requires the observer
computation to obtain its inputs through the corresponding system state.

## What we want to construct

Start with AYXG models of the observer and the observed system. Use UTEM to specialize the observer for a query and the known part of its evaluation context. Keep the residual initializer. Connect the remaining requests to the modeled system through the same interactions the original observer uses.

```mermaid
flowchart LR
    O["Observer AYXG"] --> U[UTEM]
    Q[Query] --> U
    U --> R[Specialized observer]
    R <-->|Observation interface| S["Observed AYXG"]
    R --> V[Borrowed view]
```

**GDB instance**

```mermaid
flowchart LR
    O["GDB AYXG"] --> U[UTEM]
    Q["cpu→pc"] --> U
    U --> R[Specialized GDB]
    R <-->|Memory and registers| S["Emulator AYXG"]
    R --> V[Guest PC]
```

The linked computation is the view. AYXG can execute it concretely or symbolically even when the observer itself only knows how to compute concrete answers. The interface in the diagram names the interactions to recover from the implementations. A caller supplying arbitrary responses would sever the connection to the observed system.

A claim about the original system depends on the fidelity of both models and their interaction. Record which implementations, invocation, observation point and access history produced a reading. Preserve failures and distinguish divergence from a returned value. If an observation can change the system, account for the effect before treating it as a read.

## First application

For Simmerv, GDB evaluates `$hart->pc`. GDB observes the host emulator process. The value we want is the guest program counter held inside that process. On a matched return, the pointer comes from the invocation's entry register, while the field is read from memory at return. Reusing the entry memory or looking up the pointer in a clobbered return register can give the wrong answer.

A useful test keeps the entry pointer fixed, varies the pointed-to field at return and checks that the reading follows it. Varying only the clobbered return register should leave that reading unchanged. A saved answer could pass a single replay and fail this test.

The existing UFDA work supplies starting points in local revision `e59115ff0715a8f663b9b6d82988ba42ed50872c`.

- `annotations/simmerv/gdb/launch.json` and `annotations/probe.py` record the query and how the probe uses entry state.
- `experiments/GdbDirectProjection.lean` defines `wire`, `source`, `residual` and `result` for modeled GDB. Generating a residual still leaves the work of initializing GDB and connecting its accesses to the observed model.

## What the relationship means

For successful linked executions W, let p select the observed state with its invocation context and q select the returned value. For a predicate B on values, the states where B can be observed form the existential image ∃ₚ(q*B). Here q* takes the inverse image along q, and ∃ₚ is left adjoint to inverse image along p.

This describes possible readings. It says nothing by itself about whether every invocation returns, whether the answer is unique, or whether a particular connection implements the original interactions. Those questions require the actual executions, including unsuccessful ones.

## Bootstrap order

Use the executable observation in downstream work such as MUPU as soon as it works. It may retain substantial opaque observer state. Later stages may supply the very information needed to simplify it. Eliminating internal state, compiling the computation and obtaining compact solver expressions are separate research questions.

This repository currently records the design. The linked construction and its correctness proof remain open.

## License

GNU General Public License version 3. See [LICENSE](LICENSE).

## Checking the design

Run `nix develop --command python3 -m unittest discover -s .ci -v` to check
local inline file links and the two Mermaid flowcharts. The diagrams share
role IDs so that the GDB instance can be checked against the construction
even when the labels differ. The check covers the edge syntax used here and
the direction of each connection. It does not render Mermaid, resolve the
external UFDA revision, or verify the proposed computation.
