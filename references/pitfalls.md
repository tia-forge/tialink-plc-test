# Pitfalls: symptom → cause → fix

## 1. Download fails: `Password must not be empty`

**Symptom**

```
硬件配置编译完成，但出现错误。
Password must not be empty
```

**Cause**

CPU access level is set (often `FullAccessIncludingFailsafe`) but no password is configured. TIA refuses the hardware compile that an online download performs.

**Fix**

- Proper fix: set the CPU protection level and password in TIA, then save/confirm with the owner.
- Test-only workaround: keep the current protection and download with `unprotect=false`; record the original/final access level and do not save the project.
- Do not silently change protection and forget it; the next run may fail again.

## 2. `create-instance` with `dryRun=true` creates the instance

**Symptom**

A “dry run” returns 201; the following real create returns `422 AlreadyExists`.

**Cause**

`dryRun` is not honored on this endpoint.

**Fix**

- Treat `dryRun` as unsafe for creation.
- Read `GET /sim/instances` before and after; delete the unexpected instance or continue with it deliberately.
- Use a unique name per run; never assume a dry run had no side effect.

## 3. `memoryreset` leaves tags `NotUpToDate`

**Symptom**

After `memoryreset` + `poweron`, every read returns `422 NotUpToDate`; `tags/status` shows `count=0`.

**Cause**

The tag list is invalidated by the reset; timer/counter instance DBs are not guaranteed to be cleared.

**Fix**

- Call `GET /sim/instance/tags?refresh=true` after power-on and before the first read.
- For repeatable tests, delete the instance and create a fresh one instead of relying on `memoryreset`.
- Re-check `upToDate` before executing assertions.

## 4. Writing a Q output with `set-tag` does not clear it

**Symptom**

`POST /sim/instance/tag?name=CV-101&value=false` returns 200, but the output stays 1.

**Cause**

Q outputs are driven by the process image/program; a tag write may not override a latched S/R output.

**Fix**

- Reset outputs with `stop → run` (verify they are 0), or create a fresh instance.
- Do not use tag writes to Q as a generic “clear state” mechanism.
- For assertions, read raw Q bytes, not only the tag.

## 5. S/R latch and inhibit ordering

**Symptom**

`ALM/SIM=1` was set, but the output is still 1; the inhibit looks broken.

**Cause**

The output was already set before the inhibit. `ALM/SIM` only blocks the set condition; it does not reset a latched coil.

**Fix**

- Set the inhibit **before** the stimulus.
- To test “inhibit blocks”, start from a clean 0 state, set inhibit, then apply the sensor/button.
- Clear the inhibit and re-apply the stimulus to test recovery.

## 6. Misreading coils in series

**Symptom**

The derived condition contains `SCoil(WP102)` or another coil as if it were a contact; the test expects an output to stay on when it is actually momentary.

**Cause**

Multiple coils in one rung share the rung condition. A coil’s `out` wire is power flow, not the tag state.

**Fix**

- When tracing back from a coil, pass through previous coils without changing the condition.
- A contact on `WP102` is a tag contact; a wire from the `SCoil WP102` part is the same rung power.
- Re-check momentary vs latched behavior with a raw observation before writing a case.

## 7. Stale state creates false failures

**Symptom**

`WP101` is still 1 from the previous test; alarm/ES cases fail only because of the leftover bit.

**Cause**

No clean reset between cases; S/R coils and M bits retain state.

**Fix**

- Reset sensors → `stop→run` → clear M state → read back zero.
- Use a fresh instance for a new scenario group.
- If a failure appears only once, retest from a clean state before filing it.

## 8. Stale instance / memory card

**Symptom**

Download shows a password prompt that no password satisfies, or behaves oddly after reusing a name.

**Cause**

The instance name still maps to an old memory card.

**Fix**

- Delete the instance and `storage/cleanup`.
- Use a new unique name.
- Do not recycle names across runs.

## 9. HTTP wall-clock is not PLC timer accuracy

**Symptom**

A 5 s TP measures 8.1 s; a 1 s TON measures 2.94 s during a long run.

**Cause**

HTTP polling, host scheduling, TiaLink stalls and scan-phase alignment inflate the measurement.

**Fix**

- Use HTTP timing for trend/outlier detection only.
- For accuracy, add a PLC-side timestamp (e.g. `RD_SYS_T`) or measure at the output with a deterministic harness.
- Report the measurement method and tolerance explicitly.

## 10. Cold reset hangs TiaLink sim endpoints

**Symptom**

After a long run, `stop → memoryreset → poweron` leaves the instance `Off`; `/sim/instance` times out for minutes while `/health` still returns 200.

**Cause**

The sim call is blocked inside TiaLink/PLCSIM; the HTTP client waits.

**Fix**

- Add a watchdog around every sim call; on timeout, stop issuing calls and record the state.
- Wait for `/sim/instance` to recover, then `poweron → tags refresh → run`; or delete/recreate the instance.
- Do not blind-retry the reset; it can extend the hang.

## 11. API status-code assumptions

**Symptom**

A test expects 404 for an unknown tag but gets 422; an out-of-range I/O read returns 200 with value 0.

**Cause**

TiaLink maps some simulator errors to 422 `DoesNotExist`; raw I/O reads are clamped rather than rejected.

**Fix**

- Assert the documented behavior or record the actual status as an API deviation.
- Do not use status codes alone as the PLC logic oracle.
- Keep API deviations separate from PLC logic defects.

## 12. Project dirty / unsaved protection changes

**Symptom**

The test “passes”, but the project is dirty and the protection state changed in memory.

**Cause**

Download/test operations can change project simulation/protection state; saving is a separate action.

**Fix**

- Record `dirty` and protection before/after.
- Do not call `/save` unless asked.
- Tell the owner exactly what changed and whether closing without saving restores the original.

## 13. Softbus cannot reach HMI by IP

**Symptom**

HMI cannot connect to the instance; `net-mapping` returns `NotAllowed`.

**Cause**

Softbus is address-less. HMI/OPC UA needs a TCP/IP virtual adapter.

**Fix**

- Use `networkMode=TCPIPSingleAdapter` (no running instances) for HMI.
- Set the instance IP while stopped, download with the adapter's exact `pcInterface` name.
- Restore `Softbus` after the HMI test.

## 14. ET 200SP / F program are not simulated

**Symptom**

CPU shows BF/SF, IO inputs read 0, or safety behavior is missing.

**Cause**

PLCSIM Advanced simulates the CPU, not the distributed IO device; an F program requires safety validation.

**Fix**

- Use `SIM_*`/raw I/O for logic tests and declare the IO gap.
- Do not claim safety validation from a standard simulation.
- For F-CPU safety, use the safety acceptance process or a hardware/HIL setup.

## 15. Emergency stop is a call gate, not an output reset

**Symptom**

`ES=1` disables the FB call, but `CV`/`RB` outputs remain 1.

**Cause**

The program only gates the FB call; no reset branch exists, and the FB’s coils keep their last state.

**Fix**

- Test `ES=1 → all relevant Q=0`, not just “FB not called”.
- If it fails, report it as a safety/logic defect; do not “fix” by changing the test.
- A hardware safety relay or F program may mitigate it, but that must be verified separately.
