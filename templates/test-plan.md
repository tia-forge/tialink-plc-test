# <Project> PLC 仿真测试方案

- 日期：
- 被测工程：
- TIA / CPU：
- TiaLink / PLCSIM：
- 测试载体：工程副本 / 原工程 + 归档
- 约束：只测试，不修改程序；是否允许保存：

## 1. 目标与范围

**目标**

- 验证工程可编译、可下载、可运行；
- 验证主流程、模式、报警/联锁、定时/计数、安全相关行为；
- 形成可重复的证据与回归基线。

**范围内**

- 手动/自动流程；
- S/R 输出、定时器、计数器；
- SIM/ALM 联锁；
- 模式互斥、急停；
- 掉电/复位；
- 数据访问与错误路径。

**范围外**

- 真实 ET 200SP IO；
- F 安全程序与安全验收；
- HMI 实际联机（如本轮跳过，写明）；
- 现场网络/驱动/性能。

## 2. 环境基线

| 项 | 值 |
|---|---|
| TiaLink | |
| TIA Portal | |
| 工程 / 设备数 | |
| CPU / 固件 | |
| PLCSIM | API / 网络模式 |
| 实例命名 | `ZZ_TEST_<date>_<n>` |
| 工程状态 | dirty / 备份位置 |

## 3. 进入条件

- [ ] 工程已备份/副本可用；
- [ ] `health.attached=true`，前置检查有结论；
- [ ] 无遗留 PLCSIM 实例；
- [ ] 仿真属性已开启；
- [ ] 编译 0 error；
- [ ] LAD 已导出，基线 SHA-256 已记录；
- [ ] 测试窗口独占；
- [ ] 已知 S1/S2 缺陷已记录，不会被当作“新发现”。

## 4. 测试设计

1. 从 LAD 列出输出、条件树、定时器/计数器；
2. 按场景类别选择：正常、S/R、联锁、边界、非法、模式、安全、掉电；
3. 场景拆成 case，case 写断言；
4. 建覆盖矩阵，标 `covered / partial / uncovered`；
5. 每个 case 前置状态清零并读回确认。

## 5. 阶段与用例

| 阶段 | 内容 | 门禁 |
|---|---|---|
| P0 基线 | health / model / export / compile | 全通过 |
| P1 实例 | create / poweron / run / delete | 可创建、可清理 |
| P2 下载 | dryRun / download / run / tags | 下载成功、标签刷新 |
| P3 数据 | 符号 / 原始 I/Q/M / 负向 | 读写一致 |
| P4 逻辑 | 手动、自动、联锁、模式、定时/计数 | 核心 case 通过 |
| P5 安全 | ES/急停、非法序列 | `ES=1 → Q=0` |
| P6 掉电/长稳 | power cycle / memoryreset / soak | 无自动重启、无卡死 |

## 6. 证据

```
test-reports/evidence/<date>-<project>/
├── 00_health.jsonl
├── 01_baseline.jsonl
├── 02_sim.jsonl
├── 03_cases.jsonl
├── 04_soak.jsonl
└── artifacts/summary.json
```

每条记录：`case`, `step`, `expected`, `actual`, `result`, `timestamp`；关键结论附 `raw_q`。

## 7. 风险

| 风险 | 应对 |
|---|---|
| 工程 dirty / 保护密码 | 先备份；不保存；记录保护前后 |
| `dryRun` 副作用 | 调用后复查实例列表 |
| `memoryreset` 标签失效 | `tags?refresh=true` 或新实例 |
| Q 输出写不清 | `stop→run` / 新实例 |
| 测试状态残留 | 每条 case 清零并读回 |
| 长跑工具卡顿 | 看门狗、逐条落盘、超时熔断 |
| 仿真不能替代安全验收 | 报告中明确范围 |

## 8. 退出条件

- P0/P1 100% 通过；
- P4 核心 case 通过，S1/S2 有结论；
- 所有失败都有“原始失败 / 复测 / 最终判定”记录；
- 实例删除、存储清理；
- 工程状态与保护变更已记录；
- 报告和证据可追溯。

## 9. 回滚

1. 停止/断电/删除实例，清理存储；
2. 不保存工程；需要时用归档/副本恢复；
3. 恢复 PLCSIM 网络模式与保护状态；
4. 记录所有残留。
