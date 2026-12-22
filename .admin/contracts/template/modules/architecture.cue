@experiment(functions)

package modules

// The model describes its own implementation using the same schema as clients.
#Architecture: #Module & {
	packageName: "template"
	modules: {
		"architecture.cue": [
			{name: "#Architecture", kind: "schema", doc: "Registry of this package and its public declarations."},
			{name: "contract", kind: "value", doc: "Concrete introspection data for adapters."},
		]
		"model.cue": [
			{name: "#Toolchain", kind: "schema", doc: "Shared CUE and Python toolchain baseline for contract packages."},
			{name: "#Definition", kind: "schema", doc: "Public CUE definition label."},
			{name: "#Export", kind: "schema", doc: "Documented schema, signature, function or value."},
			{name: "#Module", kind: "schema", doc: "A function package with unique names and resolved signatures."},
		]
		"build.cue": [
			{name: "#Contract", kind: "schema", doc: "Wire shape of a compiled module catalog."},
			{name: "#BuildFn", kind: "signature", doc: "Accept a module and return its catalog."},
			{name: "#Build", kind: "function", signature: "#BuildFn", doc: "Derive a sorted export list and ownership index."},
		]
		"resolve.cue": [
			{name: "#ResolveFn", kind: "signature", doc: "Look up a public declaration by name."},
			{name: "#Resolve", kind: "function", signature: "#ResolveFn", doc: "Return the declaration or fail on an unknown name."},
		]
	}
}

contract: #Build(spec: #Architecture)
