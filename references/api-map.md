# TiaLink API map for testing

Base: `http://<tialink-host>:8080/api/v1` (or the MCP tools with the same names).

## Read / baseline

| HTTP | MCP | Notes |
|---|---|---|
| `GET /health` | `tialink_health` | `attached`, project, devices, `dirty`, `prerequisites`, `portals` |
| `GET /devices` | `tialink_devices` | device + software container |
| `GET /model?device=PLC_1&kinds=blocks,tagTables&addresses=true` | `tialink_model` | blocks, tag tables, addresses |
| `GET /export?device=PLC_1&kind=block&name=Main` | `tialink_export` | returns SimaticML XML in the response body |
| `GET /meta?device=PLC_1&kind=block&name=...` | `tialink_meta` | block/UDT/tag-table metadata |
| `GET /interface?device=PLC_1&kind=block&name=...` | `tialink_interface` | call signature |
| `GET /project/simulation` | `tialink_project` | both simulation properties |
| `GET /hardware/protection?device=PLC_1` | `tialink_request` | access level / master secret |

## Compile / project

| HTTP | MCP | Notes |
|---|---|---|
| `POST /compile?device=PLC_1` | `tialink_compile` | software compile |
| `POST /compile?device=PLC_1&hardware=true` | `tialink_compile` | hardware compile; use for download diagnosis |
| `POST /save` | `tialink_save` | **do not call** unless explicitly asked |
| `POST /hardware/protection` | `tialink_request` | set access level/password; record before/after |

## Simulation lifecycle

| HTTP | MCP | Notes |
|---|---|---|
| `GET /sim/status` | `tialink_sim_read` op=`status` | API version, network mode, instances |
| `GET /sim/instances` | `tialink_sim_read` op=`instances` | list |
| `POST /sim/instances?name=&cpuType=&mode=register` | `tialink_sim_write` op=`create-instance` | unique name; `dryRun` is not trustworthy |
| `GET /sim/instance?instance=` | `tialink_sim_read` op=`instance` | state, IP, storage |
| `POST /sim/instance/control?instance=&action=poweron\|poweroff\|run\|stop\|memoryreset` | `tialink_sim_write` op=`control` | `memoryreset` may leave tags `NotUpToDate` |
| `POST /sim/download?device=&instance=&mode=online&pcInterface=PLCSIM&acceptAll=true` | `tialink_sim_write` op=`download` | Softbus, address-less |
| `DELETE /sim/instance?instance=` | `tialink_sim_write` op=`delete-instance` | cleanup |
| `POST /sim/instance/storage/cleanup?instance=` | `tialink_sim_write` op=`storage-cleanup` | clear persistence |

## Tags and I/O

| HTTP | MCP | Notes |
|---|---|---|
| `GET /sim/instance/tags?instance=&refresh=true` | `tialink_sim_read` op=`tags` | refresh after power-on / memoryreset |
| `GET /sim/instance/tags/status?instance=` | `tialink_sim_read` op=`tags-status` | `upToDate`, count |
| `POST /sim/instance/tags/read?instance=` body `{"names":[...]}` | `tialink_sim_read` op=`tag` per name | batch read; preferred for assertions |
| `GET/POST /sim/instance/tag?instance=&name=&value=&type=` | `tialink_sim_read`/`write` op=`tag`/`set-tag` | symbolic read/write |
| `GET/POST /sim/instance/io?instance=&area=I\|Q\|M&offset=&size=` | `tialink_sim_read`/`write` op=`io`/`set-io` | raw process image |
| `GET /sim/instance/io/areas?instance=` | `tialink_sim_read` op=`io-areas` | I/Q/M sizes |

## Download notes

- Softbus uses `pcInterface=PLCSIM`; the interface appears only while the instance is powered on.
- `acceptAll=true` answers unknown TIA download configurations; inspect `configurations[]` and `unhandledConfigurations[]`.
- If hardware compile says `Password must not be empty`, fix the CPU protection in TIA. Test-only workaround: keep protection and pass `unprotect=false`; record what changed.
- A reused instance name can leave a stale memory card. Delete/cleanup and use a fresh name.

## Network mode (HMI)

`POST /sim/config` with `networkMode`:

- `Softbus` — default, address-less, PLC tests only.
- `TCPIPSingleAdapter` — single virtual adapter / promiscuous, for HMI/OPC UA.
- `TCPIPMultipleAdapter` — multi-adapter, bind with `net-mapping`.

Changing network mode is a global PLCSIM setting; no running instances, and the virtual switch/Npcap must be healthy.
