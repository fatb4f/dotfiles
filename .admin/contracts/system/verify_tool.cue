@experiment(functions)

package system

import (
	"encoding/json"
	"strings"
	"tool/cli"
	"tool/exec"
)

command: verify: {
	probe: exec.Run & {
		stdin:  json.Marshal(systemContract)
		stdout: string
		cmd: ["python3", "-I", "-c", #"""
			import json, os, subprocess, sys
			from pathlib import Path

			c = json.load(sys.stdin)
			checks = []

			# 1. systemd-oomd slice drop-ins
			for name, dropin in c["oomdDropins"].items():
			    p = Path(dropin["absPath"])
			    assert p.is_file(), f"missing oomd drop-in: {p}"
			    actual = p.read_text(encoding="utf-8")
			    assert actual == dropin["contents"], f"{p} contents drifted: {actual!r} != {dropin['contents']!r}"
			checks.append(f"oomd_dropins={len(c['oomdDropins'])}_OK")

			# 2. Magic SysRq drop-in and live proc value
			sysrq = c["sysrqDropin"]
			sp = Path(sysrq["absPath"])
			assert sp.is_file(), f"missing sysrq drop-in: {sp}"
			assert sp.read_text(encoding="utf-8") == sysrq["contents"], f"{sp} contents drifted"
			live_sysrq = Path("/proc/sys/kernel/sysrq").read_text(encoding="utf-8").strip()
			assert live_sysrq == str(sysrq["value"]), f"live /proc/sys/kernel/sysrq={live_sysrq!r}, expected {sysrq['value']}"
			checks.append(f"sysrq={live_sysrq}_OK")

			# 3. /etc/default/scx and live sched_ext state
			scx = c["scxConfig"]
			scxp = Path(scx["absPath"])
			assert scxp.is_file(), f"missing scx config: {scxp}"
			scx_lines = [ln.strip() for ln in scxp.read_text(encoding="utf-8").splitlines() if ln.strip() and not ln.strip().startswith("#")]
			expected_assign = f"SCX_SCHEDULER={scx['scheduler']}"
			assert expected_assign in scx_lines, f"{scxp} missing {expected_assign!r}: {scx_lines!r}"
			ext_state = Path("/sys/kernel/sched_ext/state").read_text(encoding="utf-8").strip()
			assert ext_state == "enabled", f"sched_ext state={ext_state!r}, expected 'enabled'"
			ext_ops = Path("/sys/kernel/sched_ext/root/ops").read_text(encoding="utf-8").strip()
			assert ext_ops.startswith(scx["opsPrefix"]), f"sched_ext ops={ext_ops!r} does not start with {scx['opsPrefix']!r}"
			checks.append(f"sched_ext={ext_ops}_OK")

			# 4. Kernel boot parameters in /etc/kernel/cmdline and live /proc/cmdline
			etc_tokens = Path("/etc/kernel/cmdline").read_text(encoding="utf-8").split()
			proc_tokens = Path("/proc/cmdline").read_text(encoding="utf-8").split()
			for param in c["requiredBootParams"]:
			    assert param in etc_tokens, f"/etc/kernel/cmdline missing {param!r}"
			    assert param in proc_tokens, f"/proc/cmdline missing {param!r}"
			checks.append(f"boot_params={len(c['requiredBootParams'])}_OK")

			# 5. Required system services enabled and active
			for svc in c["requiredServices"]:
			    for sub in ("is-enabled", "is-active"):
			        r = subprocess.run(["systemctl", sub, "--quiet", svc["unit"]], capture_output=True, text=True, check=False)
			        assert r.returncode == 0, f"system service {svc['unit']} failed {sub}"
			checks.append(f"services={len(c['requiredServices'])}_ENABLED_ACTIVE_OK")

			# 6. Required executable binaries
			for b in c["requiredBinaries"]:
			    bp = Path(b)
			    assert bp.is_file() and os.access(bp, os.X_OK), f"missing or non-executable binary: {b}"
			checks.append(f"binaries={len(c['requiredBinaries'])}_EXEC_OK")

			print("SYSTEM_CONTRACT_VERIFIED: " + ", ".join(checks))
			"""#]
	}
	report: cli.Print & {
		text: strings.TrimSpace(probe.stdout)
	}
}
