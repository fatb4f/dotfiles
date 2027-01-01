@experiment(functions)

package modules

import "strings"

#RenderBindRowFn: func(b: #WeztermBind) -> string

_renderBindRow: func(b: #WeztermBind) -> string: strings.Join([
	"|",
	if b.followUp != _|_ {"`\(b.label)`, then `\(b.followUp)`"},
	if b.followUp == _|_ {"`\(b.label)`"},
	"|",
	b.action,
	"|",
], " ")

#RenderBindRow: #RenderBindRowFn & _renderBindRow

#RenderBindSectionFn: func(s: #WeztermBindSection) -> string

_renderBindSection: func(s: #WeztermBindSection) -> string: strings.Join([
	"## \(s.heading)",
	"",
	"| Binding | Action |",
	"|---|---|",
	for b in s.binds {#RenderBindRow(b)},
	for n in s.notes {"\n" + n},
], "\n")

#RenderBindSection: #RenderBindSectionFn & _renderBindSection

#RenderCommandRowFn: func(c: #CommandRef) -> string

_renderCommandRow: func(c: #CommandRef) -> string: strings.Join([
	"|",
	"`\(c.command)`",
	"|",
	c.description,
	"|",
], " ")

#RenderCommandRow: #RenderCommandRowFn & _renderCommandRow

#RenderCommandSectionFn: func(s: #WeztermCommandSection) -> string

_renderCommandSection: func(s: #WeztermCommandSection) -> string: strings.Join([
	"## \(s.heading)",
	"",
	"| Command | Description |",
	"|---|---|",
	for c in s.commands {#RenderCommandRow(c)},
	for n in s.notes {"\n" + n},
], "\n")

#RenderCommandSection: #RenderCommandSectionFn & _renderCommandSection

#RenderBindsDocFn: func(doc: #WeztermBindings) -> string

_renderBindsDoc: func(doc: #WeztermBindings) -> string: strings.Join([
	"# \(doc.title)",
	doc.intro,
	for s in doc.sections {#RenderBindSection(s)},
	for s in doc.commandSections {#RenderCommandSection(s)},
], "\n\n") + "\n"

#RenderBindsDoc: #RenderBindsDocFn & _renderBindsDoc

#RenderProjectsSeedFn: func(catalog: #ProjectCatalog) -> string

_renderProjectsSeed: func(catalog: #ProjectCatalog) -> string: strings.Join([
	"# \(catalog.header)",
	for p in catalog.projects {p.path},
], "\n") + "\n"

#RenderProjectsSeed: #RenderProjectsSeedFn & _renderProjectsSeed
