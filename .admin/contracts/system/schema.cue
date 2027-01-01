@experiment(functions)

package system

import "strings"

#NonEmptyLine: string & strings.MinRunes(1) & !~"[\r\n]"
#AbsExecPath:  #NonEmptyLine & =~"^/usr/bin/[A-Za-z0-9._+-]+$"

#OomdSliceDropin: close({
	absPath:   #NonEmptyLine & =~"^/etc/systemd/system/[A-Za-z0-9@._-]+\\.slice\\.d/[0-9]{2}-[a-z0-9-]+\\.conf$"
	mode:      "0644"
	directive: "ManagedOOMSwap=kill" | "ManagedOOMMemoryPressure=kill"
	contents:  "[Slice]\n\(directive)\n"
})

#SysctlDropin: close({
	absPath:  #NonEmptyLine & =~"^/etc/sysctl\\.d/[0-9]{2}-[a-z0-9-]+\\.conf$"
	mode:     "0644"
	key:      "kernel.sysrq"
	value:    1
	contents: "\(key) = \(value)\n"
})

#ScxConfig: close({
	absPath:   "/etc/default/scx"
	mode:      "0644"
	scheduler: "scx_lavd" | "scx_bpfland"
	opsPrefix: "lavd_" | "bpfland_"
	if scheduler == "scx_lavd" {
		opsPrefix: "lavd_"
	}
	if scheduler == "scx_bpfland" {
		opsPrefix: "bpfland_"
	}
	contents: string &
		=~"(?m)^SCX_SCHEDULER=\(scheduler)$" &
		!~"/home/"
})

#SystemServiceCheck: close({
	scope:   "system"
	unit:    #NonEmptyLine & =~"^[A-Za-z0-9@._-]+\\.service$"
	enabled: true
	active:  true
})

#SystemContract: close({
	schema:             "dotfiles.system.v1"
	cueLanguageVersion: "v0.18.1"
	oomdDropins: close({
		rootSlice: #OomdSliceDropin & {
			absPath:   "/etc/systemd/system/-.slice.d/50-oomd.conf"
			directive: "ManagedOOMSwap=kill"
		}
		userSlice: #OomdSliceDropin & {
			absPath:   "/etc/systemd/system/user-.slice.d/50-oomd.conf"
			directive: "ManagedOOMMemoryPressure=kill"
		}
	})
	sysrqDropin: #SysctlDropin & {
		absPath: "/etc/sysctl.d/99-sysrq.conf"
		key:     "kernel.sysrq"
		value:   1
	}
	scxConfig:          #ScxConfig
	requiredBootParams: ["zswap.enabled=0", "i915.enable_psr=0", ...#NonEmptyLine]
	requiredServices:   [...#SystemServiceCheck] & [_, ...]
	requiredBinaries:   [...#AbsExecPath] & [_, ...]
})
