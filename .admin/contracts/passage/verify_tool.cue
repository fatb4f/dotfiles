@experiment(functions)

package passage

import (
	"encoding/json"
	"strings"
	"tool/cli"
	"tool/exec"
)

command: workflows: {
	print: cli.Print & {
		text: strings.Join([
			"Passage + Rage Usage Workflows (\(usageContract.schema)):",
			for id, wf in usageContract.workflows {
				let trigger = [
					if wf.command != _|_ {wf.command},
					if wf.command == _|_ && wf.keybinding != _|_ {wf.keybinding},
					if wf.command == _|_ && wf.keybinding == _|_ && wf.browserAction != _|_ {wf.browserAction},
				][0]
				"- [\(wf.surface)] \(id): \(wf.summary)\n    -> \(trigger)"
			},
		], "\n")
	}
}

command: verify: {
	let _artifacts = artifacts
	probe: exec.Run & {
		stdin: json.Marshal({
			contract:  usageContract
			artifacts: _artifacts
		})
		stdout: string
		cmd: ["python3", "-I", "-c", #"""
			import json, os, struct, subprocess, sys
			from pathlib import Path

			payload = json.load(sys.stdin)
			c = payload["contract"]
			arts = payload["artifacts"]
			checks = []

			# 1a. Live non-secret files match CUE-rendered artifact mode and bytes
			home = Path.home()
			for a in arts:
			    lp = home / a["relPath"]
			    assert lp.exists(), f"missing live artifact {a['id']}: {lp}"
			    actual_mode = f"{lp.stat().st_mode & 0o777:04o}"
			    assert actual_mode == a["mode"], f"mode drift on {a['id']}: {actual_mode} != {a['mode']}"
			    actual_bytes = lp.read_bytes()
			    expected_bytes = a["contents"].encode("utf-8")
			    assert actual_bytes == expected_bytes, f"content drift on {a['id']}: {lp} differs from CUE artifact"
			checks.append(f"rendered_artifacts={len(arts)}_OK")

			# 1b. Secret-state paths under ~/.passage retain 0600/0700 without reading secrets
			secret_count = 0
			for fid, f in sorted(c["files"].items()):
			    if not f["containsSecrets"]:
			        continue
			    lp = Path(f["livePath"])
			    assert lp.exists(), f"missing secret-state path {fid}: {lp}"
			    actual_mode = f"{lp.stat().st_mode & 0o777:04o}"
			    assert actual_mode in ("0600", "0700"), f"unsafe mode on {fid}: {actual_mode}"
			    assert actual_mode == f["mode"], f"mode drift on {fid}: {actual_mode} != {f['mode']}"
			    secret_count += 1
			checks.append(f"secret_state_modes={secret_count}_OK")

			# 2. Encrypted identity header (line 1 only!) & PQ recipient prefix
			crypto = c["cryptography"]
			with open(crypto["identitiesPath"], "r", encoding="utf-8") as fh:
			    hdr = fh.readline().rstrip("\r\n")
			assert hdr == crypto["identitiesAtRestHeader"], f"identities not encrypted at rest: {hdr!r}"
			rec = Path(crypto["recipientsFilePath"]).read_text(encoding="utf-8").strip()
			assert rec.startswith(crypto["recipientPrefix"]), "recipient does not match PQ prefix"
			checks.append("crypto_at_rest=ARMORED_AGE_AND_PQ_OK")

			# 3. Forbidden browserpass manifest dirs absent
			for bad_dir in c["browserpass"]["forbiddenManifestDirs"]:
			    assert not Path(bad_dir).exists(), f"forbidden manifest dir exists: {bad_dir}"
			checks.append("manifest_location=MOZILLA_ONLY_OK")

			# 4. Fish 00-env.fish environment.d loader gate
			fish_loader = c["fishCompletion"]["envLoaderLivePath"]
			env_probe = dict(os.environ)
			env_probe.pop("DOTFILES_ENV_SBOM_ROOT", None)
			p_env = subprocess.run(
			    [
			        "/usr/bin/fish",
			        "--no-config",
			        "-c",
			        f"source {fish_loader}; "
			        "for v in PASSAGE_AGE PASSAGE_DIR PASSAGE_IDENTITIES_FILE PASSAGE_EXTENSIONS_DIR PASSWORD_STORE_CLIP_TIME PINENTRY_PROGRAM BEMENU_OPTS; "
			        "set -q $v; or exit 1; "
			        "test -n \"$$v\"; or exit 1; "
			        "end",
			    ],
			    env=env_probe,
			    capture_output=True,
			    text=True,
			    check=False,
			)
			assert p_env.returncode == 0 and not p_env.stderr, (
			    f"fish 00-env.fish failed (rc={p_env.returncode}): {p_env.stderr}"
			)
			checks.append("fish_env_load=OK")

			# 5. Pinentry Assuan dry handshakes (BYE only, zero GUI windows)
			wrap = c["pinentry"]["wrapperPath"]
			for label, extra_env in [
			    ("wayland", {"WAYLAND_DISPLAY": "wayland-1", "SSH_CONNECTION": "", "SSH_TTY": ""}),
			    ("ssh_fallback", {"WAYLAND_DISPLAY": "wayland-1", "SSH_CONNECTION": "1", "TERM": "xterm-256color"}),
			]:
			    p_pe = subprocess.run(
			        [wrap],
			        input=b"SETTIMEOUT 30\nSETREPEAT Confirm\nBYE\n",
			        env=dict(os.environ, **extra_env),
			        capture_output=True,
			        check=False,
			    )
			    lines = p_pe.stdout.decode("utf-8", errors="replace").splitlines()
			    assert p_pe.returncode == 0 and lines and all(ln.startswith("OK") for ln in lines), (
			        f"pinentry {label} failed: {lines}"
			    )
			checks.append("pinentry_assuan_wayland_and_ssh=OK")

			# 6. Browserpass native-messaging non-decrypt protocol + traversal rejection
			host = c["browserpass"]["hostExecutablePath"]
			def bp_call(req):
			    raw = json.dumps(req).encode("utf-8")
			    p = subprocess.run(
			        [host],
			        input=struct.pack("<I", len(raw)) + raw,
			        capture_output=True,
			        check=True,
			    )
			    (n,) = struct.unpack("<I", p.stdout[:4])
			    return json.loads(p.stdout[4:4 + n].decode("utf-8"))

			assert bp_call({"action": "echo", "echoResponse": "ok"}) == "ok"
			cfg = bp_call({"action": "configure", "settings": {"stores": {}}})
			assert cfg["status"] == "ok" and cfg["version"] >= c["browserpass"]["minProtocolVersion"]
			lst = bp_call({"action": "list", "settings": {"stores": {}}})
			files = lst["data"]["files"]["default"]
			assert lst["status"] == "ok" and len(files) > 0
			assert all(f.endswith(".gpg") and not f.startswith("chrome-no-password/") for f in files)
			for bad in ("../../etc/passwd.gpg", ".age-recipients.gpg", "chrome-no-password/github.com/default.gpg"):
			    assert bp_call({"action": "fetch", "storeId": "default", "file": bad, "settings": {"stores": {}}})["status"] == "error"
			checks.append(f"browserpass_host={len(files)}_ENTRIES_AND_TRAVERSAL_GUARD_OK")

			print("PASSAGE_CONTRACT_VERIFIED: " + ", ".join(checks))
			"""#]
	}
	report: cli.Print & {
		text: strings.TrimSpace(probe.stdout)
	}
}
