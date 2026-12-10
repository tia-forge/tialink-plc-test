---
name: tialink-plc-test
slug: tialink-plc-test
displayName: PLC 程序测试验证（博途 + PLCSIM 仿真）
version: 1.0.0
summary: 把博途工程变成可重复的仿真测试——从梯形图推导场景与预期，起 PLCSIM Advanced 实例、下载、给激励、符号值与原始 Q 区双读、逐条留证据出报告；含 15 类坑与「急停必须验到输出为 0」这条判据。
description: 通过 TiaLink 网关驱动 TIA Portal 与 S7-PLCSIM Advanced，把西门子 PLC 工程的测试做成可重复、可举证的一轮实验——导出梯形图并推导场景/用例/断言，创建仿真实例并下载，按扫描周期读写 I/Q/M，每条用例前复位，符号值与原始 Q 区双读，逐条落盘证据与覆盖矩阵，最后出报告。覆盖急停、联锁、定时器、计数器、模式切换、掉电复位的仿真验证与回归测试，也能给没有测试文档的老工程补一套回归用例。当用户提到 PLC 测试、PLC 程序验证、仿真测试、PLCSIM Advanced、梯形图验证、急停测试、PLC 回归、测试用例、测试报告、覆盖矩阵时使用。需要本机已装 TiaLink 网关与 PLCSIM Advanced（未授权时只读，仿真需要授权）。 In English — test and validate Siemens TIA Portal PLC programs through TiaLink and S7-PLCSIM Advanced, deriving scenarios and expected results from ladder logic, creating a fresh simulation instance, downloading, driving inputs, double-reading symbolic tags and raw Q bytes, collecting evidence per case, and producing a coverage matrix and report. Use for PLC test plans, simulation regression, emergency-stop and interlock verification, timer and counter boundaries, power-cycle behavior, or a regression suite for a legacy project with no test docs. Requires the TiaLink gateway and PLCSIM Advanced installed locally.
license: MIT
tags: [PLC 测试, PLCSIM Advanced, 博途, TIA Portal, 梯形图, 仿真验证, 回归测试, 急停]
homepage: https://tia.hubwiz.com/tia-link?utm_source=skills-sh&utm_medium=skill
compatibility: A running TiaLink bridge attached to an open TIA Portal project, S7-PLCSIM Advanced, and permission to read the project's blocks/tags. Prefer a project copy or archive; do not modify/save the project unless explicitly asked.
metadata:
  display_name: PLC 程序测试验证
---

# TiaLink PLC Test Verification

Use this skill to turn a TIA Portal project into a repeatable simulation test: export the LAD, derive scenarios and expected results, drive a fresh PLCSIM Advanced instance, read symbols and raw I/Q/M, collect evidence, and clean up.

The skill is agent-agnostic: any MCP or HTTP client can drive TiaLink — WorkBuddy, Claude Code, or a plain script. TiaLink owns the PLC interface, not the reasoning.

## Non-negotiables

1. **Do not modify the PLC program or save the project by default.** Testing is read-only on the project; simulation writes only go to the virtual PLC.
2. **Back up or archive first.** Record `health.dirty` and the project path before touching anything.
3. **Expected results come from requirements or LAD, not from tag names.** If only LAD is available, say so; the test then proves "matches implementation", not "meets the process requirement".
4. **A clean state is part of the test.** Reset sensors, mode bits and outputs before each case; verify the reset.
5. **Symbol + raw Q double-read for safety/output conclusions.** A tag read alone can be a mirror; read `Q` bytes too.
6. **Do not claim "PLC logic is correct" from simulation alone.** State the covered scope and the untested HMI/real IO/safety/F-program parts.
7. **Emergency stop is an output test, not a call test.** `ES=1` must force all relevant Q outputs to 0; a gated FB call is not enough.

## Workflow

### 1. Preflight

- `GET /api/v1/health`: `attached=true`, project name, `devices`, `dirty`, `prerequisites`.
- `GET /api/v1/sim/status`: `enabled`, `available`, `initialized`, API version, `networkMode`, existing `instances`.
- `GET /api/v1/devices`, `GET /api/v1/model`: device/block/tag baseline.
- Record the TiaLink build, TIA generation, CPU order number/firmware.
- If the project is dirty, stop and ask the owner to confirm backup/copy; never save silently.

### 2. Baseline and export

- `tialink_export` / `GET /api/v1/export` for `Main` and each FB/FC/DB used by the test.
- Save SHA-256 of each XML; a later diff means the baseline changed.
- `tialink_compile` / `POST /api/v1/compile?device=...` for a 0-error software compile; hardware compile separately if download fails.
- `tags` snapshot: names, data types, addresses. Keep the raw JSON.

### 3. Derive scenarios and cases from LAD

Read `references/test-design.md` before writing cases.

- List every `Coil` / `SCoil` / `RCoil`, `TP` / `TON`, `CTU`, and FB call.
- Reconstruct each condition tree: series = AND, `O` = OR, `Negated` = NOT; timers use `IN`/`PT`; counters use `CU`/`PV`/`R`.
- Remember **coils in series share the rung condition**; do not use a previous coil's state as the next coil's condition.
- Derive scenarios by category: nominal, S/R entries, inhibits (`SIM_*`, `ALM_*`), boundaries (counter `PV±1`, timer `PT±`), illegal sequences, mode combinations, safety/ES, power/reset.
- Expand each scenario into cases (condition combinations) and each case into observable assertions. One scenario can have many cases; one case can have many checks.
- Build a coverage matrix: one row per coil/branch, columns for case IDs and `covered/partial/uncovered`. This is where missing safety cases show up.

### 4. Fresh instance and download

- Use a unique instance name (e.g. `ZZ_TEST_<date>_<n>`); never reuse a stale memory-card name.
- Create: `POST /api/v1/sim/instances?name=<name>&cpuType=<CPU>&mode=register`.
- Power on: `POST /api/v1/sim/instance/control?instance=<name>&action=poweron`.
- Wait for `Stop`; refresh tags: `GET /api/v1/sim/instance/tags?instance=<name>&refresh=true`.
- Download: `POST /api/v1/sim/download?device=<PLC>&instance=<name>&mode=online&pcInterface=PLCSIM&acceptAll=true`.
- If hardware compile fails with `Password must not be empty`, prefer fixing the CPU protection in TIA. As a test-only workaround, keep the protection and download with `unprotect=false`; record the original/final protection state.
- Run: `action=run`; confirm `operatingState=Run`.

### 5. Reset before every case

1. Clear sensors, HMI mode bits, buttons, `SIM_*`, `ALM_*`, `Get*`.
2. `stop → run` to reset Q outputs (tag writes to Q are unreliable).
3. Write internal state bits to 0 (`WP*`, `tag3`, `Send*`, latches).
4. Read back all reset signals and confirm 0.
5. If still dirty, delete the instance and use a fresh one.

Set inhibits **before** the stimulus. S/R outputs are latched: putting `ALM/SIM=1` after the output is already set does not clear it.

### 6. Execute and assert

- Use `POST /api/v1/sim/instance/tags/read` with `{"names":[...]}` for batch reads.
- Use `POST /api/v1/sim/instance/tag?instance=&name=&value=&type=` for symbolic writes.
- Use `POST /api/v1/sim/instance/io` for raw `I`/`Q`/`M` reads/writes (`area`, `offset`, `size|bit`, `value|bytes`).
- Poll with a deadline; do not assume one scan is enough. For timers, state the tolerance (e.g. ±2 scans + 100 ms) and remember HTTP polling inflates wall-clock measurements.
- Record each case as JSONL: `case`, `step`, `expected`, `actual`, `result`, `timestamp`, optional `raw_q`.
- On failure, first suspect test state (stale WP/ZS/latch), then the program. Re-run from a clean state or a fresh instance before filing a defect.

### 7. Long runs and cleanup

- Long loops: write one line per cycle, checkpoint, monitor `/health` and `/sim/instance`, and add a watchdog. A TiaLink cold-reset call can hang for minutes; do not blind-retry.
- Cleanup: `stop → poweroff → storage/cleanup → delete-instance`; confirm `instances=[]`.
- Do not save the project. Report `dirty` and any in-memory protection change.
- Produce: plan, coverage matrix, evidence JSONL, summary JSON, report.

## Minimal smoke recipe

```jsonc
{"tool":"tialink_health","args":{}}
{"tool":"tialink_sim_read","args":{"op":"status"}}
{"tool":"tialink_sim_read","args":{"op":"instances"}}
{"tool":"tialink_model","args":{"kinds":"blocks,tagTables","addresses":true}}
{"tool":"tialink_sim_write","args":{"op":"create-instance","params":{"name":"ZZ_TEST_01","mode":"register","cpuType":"CPU1513F"}}}
{"tool":"tialink_sim_write","args":{"op":"control","params":{"name":"ZZ_TEST_01","action":"poweron"}}}
{"tool":"tialink_sim_write","args":{"op":"download","params":{"device":"PLC_1","instance":"ZZ_TEST_01","mode":"online","pcInterface":"PLCSIM","acceptAll":true}}}
{"tool":"tialink_sim_write","args":{"op":"control","params":{"name":"ZZ_TEST_01","action":"run"}}}
{"tool":"tialink_sim_read","args":{"op":"tags","params":{"instance":"ZZ_TEST_01","refresh":true}}}
```

## Critical tool pitfalls

Read `references/pitfalls.md` before a real run. The short list:

- `create-instance` with `dryRun=true` may still create the instance; verify `instances` afterward.
- `memoryreset` leaves the tag list `NotUpToDate`; refresh before reads. Timer/counter DBs are not guaranteed to clear; recreate the instance for repeatable tests.
- `set-tag` on a Q output may not clear a latched output; use `stop → run` or a fresh instance.
- Empty CPU protection password can block download with `Password must not be empty`; `unprotect=false` is a workaround, not a fix.
- Unknown tags may return 422 (not 404); out-of-range I/O reads may return 200 + 0. Don't build assertions on assumed status codes.
- HTTP wall-clock timing includes TiaLink/host stalls; use PLC-side timestamps for real timer accuracy.
- A TiaLink cold reset after a long run can time out for minutes; add a watchdog and record the event.

## Deliverables

```
test-reports/
├── plans/<date>-<project>-test-plan.md
├── plans/<date>-<project>-coverage-matrix.md
├── evidence/<date>-<project>/
│   ├── 00_health.jsonl
│   ├── 01_baseline.jsonl
│   ├── 02_sim.jsonl
│   ├── 03_cases.jsonl
│   ├── 04_soak.jsonl
│   └── artifacts/summary.json
└── reports/<date>-<project>-test-report.md
```

Every conclusion in the report must point to an evidence file. Separate "raw failure", "retested pass", and "final verdict"; do not let a contaminated first run become a defect.

## References

- `references/test-design.md` — LAD condition extraction, scenario categories, coverage matrix, reset recipe.
- `references/api-map.md` — TiaLink endpoints/MCP ops used by the workflow.
- `references/pitfalls.md` — symptom → cause → fix, including protection, dryRun, memoryreset, Q writes, soak hangs.
- `templates/test-plan.md` — fill-in test plan.
- `templates/case-matrix.md` — scenario/case/check matrix.
- `templates/report.md` — report skeleton.
- `scripts/probe.sh` — read-only health/sim probe.
