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

#RenderBindsDocFn: func(doc: #WeztermBindings) -> string

_renderBindsDoc: func(doc: #WeztermBindings) -> string: strings.Join([
	"# \(doc.title)",
	doc.intro,
	for s in doc.sections {#RenderBindSection(s)},
], "\n\n") + "\n"

#RenderBindsDoc: #RenderBindsDocFn & _renderBindsDoc
