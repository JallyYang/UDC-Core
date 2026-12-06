# RTL style

- In UDDC decode RTL and the shared register slice, use explicitly sized
  `logic` vectors and single-bit `logic`. Express datapaths directly without
  user-defined functions. Declare format constants locally in each decoder
  module. Keep decoder RTL free of package declarations, imports and scope-qualified names. Use named `for (genvar ...)` blocks inside explicit
  `generate/endgenerate` regions for replicated hardware, including nested
  channel and sample lanes.
- Declare one variable per declaration and per line, including function
  arguments, local variables, parameters and unpacked arrays.
- Each `always`, `always_comb` or `always_ff` process assigns only one target
  variable. Array elements and slices count as one signal. Loop-control
  variables are not state outputs.
- Do not use packed/unpacked structures, anonymous structures, or typedef
  structures anywhere in RTL. Keep fields at call sites as named signals or
  arrays. The shared `de_rs_reg` stores its generic payload as a bus. Function/
  interface concatenations must have explicit widths and order.
- Write state machines in three parts: a dedicated current-state register,
  combinational next-state `case`, and separate output logic. Split the output
  part into one process per variable. Preserve the existing combinational or
  registered output timing; adding a register solely for style changes latency.
- Use `de_rs_reg` for registered valid/ready transport stages: two entries,
  one-cycle minimum latency, and ready from local occupancy only. Optional bypass
  stays combinational. Slot/order queues and partial arithmetic state retain
  their own capacity/controls. See [the module description](../docs/DE_RS_REG.md).
- Preserve reset behavior, clock enables and the priority of multiple writes
  to one variable when splitting a process.
- Express competing updates to the same register bit with explicit `if / else if`
  branches rather than relying on the order of nonblocking assignments. For
  indexed flags, update each slot independently so different slots can still
  change in the same cycle.
- All connected modules share reset; no transfer is valid while `rst_n=0`.
  Do not gate combinational datapaths, next-state logic or ready/valid outputs
  directly with reset. Keep sequential reset/write guards;
  ready/valid levels during reset do not represent accepted transactions.
  `de_rs_reg` with `NORST=1` follows the restored primitive: payload writes have
  no reset guard; reset control bits keep all such data invalid.
- Prefer descriptive event names such as `input_accepted` and
  `package_dispatch_finished` over abbreviations such as `fire`.

- Keep file headers free of explanatory comments and omit `default_nettype`
  directives. Do not add `translate_off/on` simulation blocks to RTL.
- Update architecture, interfaces, cycle tables, test commands and code comments
  together with functional or pipeline changes; label nondefault configurations.
  Parser changes must also update [the module explanation](../docs/UDDC_CHANNEL_SPLIT.md)
  in the same commit, following the maintenance map in AGENTS.md.

Run `python3 tests/check_rtl_style.py` with `pyslang==12.1.0` installed to check
the structure ban, declarations, assignment targets, both dispatch FSMs and
RTL elaboration. Repository-wide Codex rules are in [AGENTS.md](../AGENTS.md).
Run `bash tests/run_uddc.sh` to check decoder functionality and cycle latency.
