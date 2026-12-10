# Test design: LAD → scenario → case → assertion

## 1. Start from outputs, not inputs

For each block used by the test, list:

- every `Coil`, `SCoil`, `RCoil` (normal, set, reset);
- every `TP`, `TON`, `TOF`, `CTU`, `CTD`;
- every FB/FC call and its `EN` condition;
- every HMI/PLC tag that is written by the logic.

Each output is a candidate scenario. The test judge is almost always an output, not the input that triggered it.

## 2. Reconstruct the condition tree

From the SimaticML `FlgNet`:

- contacts in series → `AND`;
- `O` box → `OR`;
- `Negated` → `NOT`;
- timer → `IN`, `PT`, `Q`, `ET`;
- counter → `CU`, `CD`, `R`, `PV`, `Q`, `CV`;
- multiple coils in series share the **same rung condition**. Do not use the previous coil's state as the next coil's input.

Write one pseudo-expression per coil. Example:

```text
RB-101 = ZS-102 & !tag3 & !ZS-101 & !SIM_RB101 & !ALM_XA103_RB101

CV-101 set paths:
  ZS-101 & !ZS-102 & !ZS-103 & !ZS-104 & !SIM_CV101 & !ALM_XA101
  tag3   & !ZS-101 & !ZS-103 & !ZS-104 & !SIM_CV101 & !ALM_XA101
  ZS-103 & !ZS-101 & !ZS-102 & !FN-101 & !ZS-104 & !SIM_CV101 & !ALM_XA101
```

## 3. Pick scenarios by category

| Category | What to derive from LAD | Example cases |
|---|---|---|
| Nominal | each normal set/reset path | ZS-101→ZS-104 sequence |
| S/R entries | every set and reset coil | set, reset, retrigger |
| Inhibits | every `!SIM_*` / `!ALM_*` | inhibit=1 before stimulus; clear after |
| Boundaries | timer `PT`, counter `PV` | 99 / 100 / 101; 4.9 / 5.0 / 5.1 s |
| Illegal | missing predecessor, two sensors at once | ZS-102 alone, ZS-101+ZS-102 |
| Mode | `Main` call conditions | auto/manual × physical/HMI |
| Safety | ES contacts, enable conditions | ES while running/idle, press/release |
| Power/reset | retained state | power cycle, memory reset |
| Timing | pulse widths, scan cycle | 1 scan, 50 ms, 200 ms |

Do not enumerate all 2^N input combinations. Use exhaustive enumeration only for small critical subsets; otherwise use pairwise/orthogonal coverage plus boundaries and state transitions.

## 4. Split scenarios into cases and checks

- **Scenario**: the risk/behavior to verify (“ES stops running outputs”).
- **Case**: one concrete condition combination (“physical auto, ES pressed while CV=1”).
- **Check/assertion**: one observable (“CV tag=0”, “Q4.0=0”).

One scenario can have many cases; one case can have many checks. Keep separate IDs (`SCN-`, `TC-`, `CHK-`) if the report needs to distinguish them.

## 5. Write assertions

- Read both the symbolic tag and the raw Q/I/M bytes.
- Use state invariants where possible: `ES=1 → all Q=0`, `QI` monotonic, `RB102=0` at count 100.
- Use explicit timing tolerance; HTTP polling is not a PLC timestamp.
- For a sequence, assert the transition, not only the final state.
- Record the reset/clean state before the stimulus.

## 6. Coverage matrix

One row per coil/branch:

| LAD element | Condition | Scenario | Cases | Status |
|---|---|---|---|---|
| `CV-101` S | `ZS101 & ...` | start | TC-01 | covered |
| `CV-101` R | `ZS102 & ...` | stop | TC-02 | covered |
| `ES101` call gate | `... & !ES101` | ES stop | TC-10..13 | **fail** |

A missing row is a coverage gap. In the reference project, ES101 appeared only as a call-gate contact; the first matrix had no ES output row, so the “outputs stay on” defect survived the first round.

## 7. Reset recipe

1. Clear sensors, mode bits, buttons, `SIM_*`, `ALM_*`, `Get*`.
2. `stop → run` to reset Q outputs.
3. Clear internal state (`WP*`, `tag3`, `Send*`, latches).
4. Read back and confirm all zero.
5. If not clean, delete the instance and create a fresh one.

Set inhibits before the stimulus. S/R outputs latch; setting ALM/SIM after the output is already on does not clear it.
