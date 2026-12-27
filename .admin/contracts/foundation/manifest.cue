@experiment(functions)

package foundation

import "list"

#WriteFSEntry:
	close({
		type:     "file"
		encoding: "text"
		contents: string
	}) |
		close({
			type:     "symlink"
			contents: string
		})

#WriteFS: close({
	create: [string]: #WriteFSEntry
})

#Manifest: close({
	artifacts:      [...#Artifact]
	writefs:        #WriteFS
	actionCatalog?: #ActionCatalog
	bindsDoc?:      string & !=""
})

#ManifestFn: func(items: [...#Artifact]) -> #Manifest

BuildManifest: #ManifestFn & (func(items: [...#Artifact]) -> #Manifest: {
	_relPaths:       [for a in items {a.relPath}]
	_ids:            [for a in items {a.id}]
	_uniqueRelPaths: true & list.UniqueItems(_relPaths)
	_uniqueIDs:      true & list.UniqueItems(_ids)

	artifacts: items
	writefs: create: {
		for a in items {
			if a.kind == "file" {
				(a.relPath): {
					type:     "file"
					encoding: "text"
					contents: a.contents
				}
			}
			if a.kind == "symlink" {
				(a.relPath): {
					type:     "symlink"
					contents: a.linkTarget
				}
			}
		}
	}
})
