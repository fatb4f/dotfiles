@experiment(functions)

package system

_scxDefaultConf: """
	# Configuration for scx.service
	#
	# Available schedulers and documentation:
	# https://github.com/sched-ext/scx/blob/main/scheds/rust/README.md

	# Scheduler to launch.
	SCX_SCHEDULER=scx_lavd

	# Optional command-line arguments for the selected scheduler.
	# Available options vary by scheduler; check its --help output.
	# Leave commented out to use the scheduler's built-in defaults.
	#
	# Example:
	# SCX_FLAGS='-s 700 -S'
	"""

systemContract: #SystemContract & {
	schema:             "dotfiles.system.v1"
	cueLanguageVersion: "v0.18.1"
	oomdDropins: {
		rootSlice: {
			absPath:   "/etc/systemd/system/-.slice.d/50-oomd.conf"
			mode:      "0644"
			directive: "ManagedOOMSwap=kill"
		}
		userSlice: {
			absPath:   "/etc/systemd/system/user-.slice.d/50-oomd.conf"
			mode:      "0644"
			directive: "ManagedOOMMemoryPressure=kill"
		}
	}
	sysrqDropin: {
		absPath: "/etc/sysctl.d/99-sysrq.conf"
		mode:    "0644"
		key:     "kernel.sysrq"
		value:   1
	}
	scxConfig: {
		absPath:   "/etc/default/scx"
		mode:      "0644"
		scheduler: "scx_lavd"
		opsPrefix: "lavd_"
		contents:  _scxDefaultConf + "\n"
	}
	requiredBootParams: [
		"zswap.enabled=0",
		"i915.enable_psr=0",
	]
	requiredServices: [
		{scope: "system", unit: "systemd-oomd.service", enabled: true, active: true},
		{scope: "system", unit: "scx.service", enabled: true, active: true},
	]
	requiredBinaries: [
		"/usr/bin/scx_lavd",
		"/usr/bin/fsck.fat",
	]
}
