# PLC 程序测试验证（博途 + PLCSIM 仿真）· tialink-plc-test

An agent skill for testing and validating a Siemens TIA Portal PLC program through TiaLink and S7-PLCSIM Advanced: derive scenarios from ladder logic, drive a fresh simulation instance, double-read symbolic tags and raw Q bytes, and leave evidence for every assertion.

让 Agent 通过 TiaLink 驱动博途工程与 S7-PLCSIM Advanced，把 PLC 测试做成**可重复、可取证**的一轮实验——而不是"打开仿真点一遍，截图说试过了"。

## 它解决什么

手动测一个 PLC 程序，问题不是不认真，是**不可重复、不可审计、覆盖靠人记**：一个 5 个块、51 个变量的工程，跑主流程要半天；急停、报警、掉电、计数边界基本靠加班。

这个技能把七个动作固定下来：

```
预检/基线 → 导出 LAD → 条件树推场景/用例/断言
  → 新实例 + 下载 → 每条用例前复位 → 双读取证 → 清理与报告
```

## 和"跑一遍看看"的区别

| | 手动点一遍 | 这个技能 |
|---|---|---|
| 预期值从哪来 | 命名、印象、"应该是这样" | LAD 条件树或需求，写不出就说明只证明了"与实现一致" |
| 状态管理 | 上一轮的 WP 位、锁存输出还留着 | 每条用例前：清传感器 → `stop→run` 清 Q → 清 M → 读回确认 |
| 判据 | 看变量表颜色 | 符号值 + 原始 Q 区双读，关键结论用原始 Q 复现 |
| 覆盖 | 记得测的都测了 | 一条线圈/分支一行覆盖矩阵，缺行就是缺口 |
| 证据 | 截图 | 每条断言一行 JSONL：输入、输出、时间、结果 |
| 失败后 | 回不到干净状态 | 先怀疑测试污染，换新实例复现，再报缺陷 |

## 硬规矩（技能里的 non-negotiables）

1. 默认**只测不改**：不保存工程，写入只进虚拟 PLC。
2. 先记 `dirty` 与工程路径，再动任何东西。
3. **预期值来自需求或 LAD，不从标签名猜**。
4. 干净状态是测试的一部分，复位后要读回验证。
5. 安全和输出类结论，必须**符号 + 原始 Q 双读**。
6. 仿真过的 ≠ 逻辑正确：报告要写清覆盖范围与未测部分。
7. **急停是输出测试，不是调用测试**：`ES=1` 必须让相关 Q 归 0；"FB 调用被切断"不算测过。

第 7 条来自一次真实仿真测试：程序里急停只是功能块调用条件上的常闭触点，按下后功能块不执行，已置位的输出保持为 1——200 个循环全过，第一轮覆盖矩阵里却没有"急停 → 输出"这一行。

## 15 类坑（技能里给了症状 → 原因 → 处理）

- 预览模式（`dryRun`）仍会创建实例，必须回查实例列表；
- 内存复位后标签状态是"未更新"，不刷新就全是 422；
- 写 Q 输出清不掉已锁存的输出，清 Q 要靠 `stop→run` 或新实例；
- CPU 保护密码为空时，下载报 `Password must not be empty`；
- 未知标签返回 422 而不是 404，越界 I/O 读返回 200 + 0——别拿状态码当断言；
- HTTP 轮询墙钟会把网关卡顿算进去，不能当 PLC 定时精度；
- 长跑冷复位可能挂几分钟，要加看门狗并记录，不要盲重试。

完整清单见 `references/pitfalls.md`。

## 目录

```
SKILL.md                 工作流 + 硬规矩 + 冒烟配方
references/test-design.md LAD 条件树 → 场景 → 用例 → 断言 → 覆盖矩阵
references/api-map.md    TiaLink 端点 / MCP 工具对照
references/pitfalls.md   15 类坑：症状 → 原因 → 处理
templates/               测试计划、用例矩阵、报告骨架
scripts/probe.sh         只读探针（health / sim status / instances / devices）
```

## 安装

```bash
npx skills add tia-forge/tialink-plc-test
```

其他渠道：

| 渠道 | 地址 |
|---|---|
| SkillHub | https://skillhub.cn/skill/tialink-plc-test |
| 插件包（一次带齐多个技能） | https://github.com/tia-forge/tiaforge-plugins |

前置条件：本机已装 **TiaLink 网关**（连到你已打开的博途工程）与 **S7-PLCSIM Advanced**（未授权时只读，仿真需要授权）。技能本身是 agent-agnostic 的：任何 MCP / HTTP 客户端都能驱动，接口在 TiaLink，不在 Agent。

## 边界

- **不替代安全验收**：F 程序、硬线急停回路、真实 IO 故障不在仿真范围内。
- **不替代工艺验证**：期望值只能来自 LAD 时，证明的是"程序按它自己写的逻辑执行"，不是"工艺要求 5 s 才对"。
- **不替代 HMI / 现场联调**：仿真里的按钮位是写变量，不是点真屏幕。
- 无判定的"随机点一点"只是操作，不是测试。

## 许可

MIT。
