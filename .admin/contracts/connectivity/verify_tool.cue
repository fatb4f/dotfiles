@experiment(functions)

package connectivity

import (
	"encoding/json"
	"strings"
	"tool/cli"
	"tool/exec"
)

command: verify: {
	probe: exec.Run & {
		stdin:  json.Marshal(connectivityContract)
		stdout: string
		cmd: ["python3", "-I", "-c", #"""
			import configparser, json, os, subprocess, sys
			from pathlib import Path

			c = json.load(sys.stdin)
			checks = []

			# 1. /etc/resolv.conf resolves to /run/systemd/resolve/stub-resolv.conf
			resolv_target = os.path.realpath("/etc/resolv.conf")
			expected_resolv = c["resolvConfTarget"]
			assert resolv_target == expected_resolv, f"/etc/resolv.conf resolves to {resolv_target!r}, expected {expected_resolv!r}"
			checks.append("resolv_conf=STUB_OK")

			# 2. /etc/systemd/network/*.network [Match] sections use explicit Type=ether|wlan|wwan (no Name=* or wg*)
			net_dir = Path("/etc/systemd/network")
			network_files = sorted(net_dir.glob("*.network"))
			assert network_files, f"no .network files found under {net_dir}"
			allowed_types = {"ether", "wlan", "wwan"}
			for nf in network_files:
			    parser = configparser.ConfigParser(strict=False, interpolation=None)
			    parser.optionxform = str
			    parser.read(nf, encoding="utf-8")
			    assert parser.has_section("Match"), f"{nf} missing [Match] section"
			    match = parser["Match"]
			    types = [t.strip() for t in match.get("Type", "").split() if t.strip()]
			    assert types and all(t in allowed_types for t in types), (
			        f"{nf} [Match] Type={match.get('Type')!r} must use explicit ether|wlan|wwan"
			    )
			    if "Name" in match:
			        names = [n.strip() for n in match["Name"].split() if n.strip()]
			        for nm in names:
			            assert nm != "*" and "*" not in nm and not nm.startswith("wg"), (
			                f"{nf} [Match] forbids catch-all or WireGuard Name={nm!r}"
			            )
			checks.append(f"networkd_match={len(network_files)}_EXPLICIT_OK")

			# 3. Zero WireGuard interface overlap between /etc/systemd/network/*.netdev and readable /etc/wireguard/*.conf
			networkd_wg = set()
			for nd in sorted(net_dir.glob("*.netdev")):
			    parser = configparser.ConfigParser(strict=False, interpolation=None)
			    parser.optionxform = str
			    parser.read(nd, encoding="utf-8")
			    if parser.has_section("NetDev") and parser["NetDev"].get("Kind", "").strip() == "wireguard":
			        name = parser["NetDev"].get("Name", "").strip()
			        if name:
			            networkd_wg.add(name)

			wg_dir = Path("/etc/wireguard")
			wg_quick = set()
			wg_note = ""
			if not wg_dir.exists():
			    wg_note = "wg_quick=ABSENT"
			else:
			    try:
			        wg_files = sorted(f for f in os.listdir(wg_dir) if f.endswith(".conf"))
			        for wf in wg_files:
			            wg_quick.add(Path(wf).stem)
			        wg_note = f"wg_quick={len(wg_quick)}"
			    except PermissionError:
			        wg_note = "wg_quick=SKIPPED(permission_denied)"

			overlap = sorted(networkd_wg & wg_quick)
			assert not overlap, f"WireGuard dual ownership detected: {overlap}"
			checks.append(f"wireguard_overlap=NONE(networkd={len(networkd_wg)},{wg_note})")

			# 4. Active systemd services (system + user)
			for svc in c["requiredServices"]:
			    cmd = ["systemctl"]
			    if svc["scope"] == "user":
			        cmd.append("--user")
			    cmd.extend(["is-active", "--quiet", svc["unit"]])
			    p = subprocess.run(cmd, capture_output=True, text=True, check=False)
			    assert p.returncode == 0, f"{svc['scope']} service {svc['unit']} is not active"
			checks.append(f"services={len(c['requiredServices'])}_ACTIVE_OK")

			# 5. Required executable binaries
			for b in c["requiredBinaries"]:
			    bp = Path(b)
			    assert bp.is_file() and os.access(bp, os.X_OK), f"missing or non-executable binary: {b}"
			checks.append(f"binaries={len(c['requiredBinaries'])}_EXEC_OK")

			print("CONNECTIVITY_CONTRACT_VERIFIED: " + ", ".join(checks))
			"""#]
	}
	report: cli.Print & {
		text: strings.TrimSpace(probe.stdout)
	}
}
