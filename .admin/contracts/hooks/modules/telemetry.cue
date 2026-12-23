package modules

import (
	"list"
	"strings"
)

// One bounded counter per hook evaluation. Zero conversationId, branch, path,
// PR, or user labels may appear in metric attributes.
_hooksGates:     #Projection.vocabulary.Gate
_hooksEvents:    ["PreToolUse", "PostToolUse"]
_hooksDecisions: #Projection.vocabulary.Decision
_hooksCounter:   "host.hooks.evaluations"

#HooksMetricAttributes: close({
	"host.hooks.gate"!:     or(_hooksGates)
	"host.hooks.event"!:    or(_hooksEvents)
	"host.hooks.decision"!: or(_hooksDecisions)
})

#HooksMetrics: close({
	name!: _hooksCounter
	unit!: "{evaluation}"
	points!: [...close({
		attributes!: #HooksMetricAttributes
		value!:      int & >0
	})]
	_unique: [for p in points {p.attributes}] & list.UniqueItems()
})

// Executable reference for aggregating raw bounded label rows into counter points.
#HooksMetricProjection: {
	labels!: [...#HooksMetricAttributes]
	snapshot: #HooksMetrics & {
		name: _hooksCounter
		unit: "{evaluation}"
		points: [
			for gate in list.SortStrings(_hooksGates)
			for event in list.SortStrings(_hooksEvents)
			for decision in list.SortStrings(_hooksDecisions)
			let n = len([for row in labels if row["host.hooks.gate"] == gate && row["host.hooks.event"] == event && row["host.hooks.decision"] == decision {true}])
			if n > 0 {
				attributes: {
					"host.hooks.gate":     gate
					"host.hooks.event":    event
					"host.hooks.decision": decision
				}
				value: n
			},
		]
	}
}

telemetry: {
	inputs: {
		genai: {
			repository:   "https://github.com/open-telemetry/semantic-conventions-genai"
			tag:          "v0.1.0"
			requiresCore: "v1.45.0"
		}
	}
	inference:         {enabledByDefault: false, captureContent: false}
	provesConvergence: false
	manifest: {
		file_format: "definition_manifest/2.0"
		description: "Dotfiles host hooks offline evaluation counters"
		schema_url:  "https://github.com/fatb4f/dotfiles/schemas/hooks/0.1.0"
	}
	model: groups: [{
		id:          "metric.\(_hooksCounter)"
		type:        "metric"
		metric_name: _hooksCounter
		instrument:  "counter"
		unit:        "{evaluation}"
		stability:   "development"
		brief:       "Number of hook evaluations grouped by gate, event, and decision."
		attributes: [for dim in [
			{id: "gate", brief: "Evaluated workflow gate.", values: _hooksGates},
			{id: "event", brief: "Antigravity lifecycle hook event.", values: _hooksEvents},
			{id: "decision", brief: "Hook evaluation decision.", values: _hooksDecisions},
		] {
			id:                "host.hooks.\(dim.id)"
			brief:             dim.brief
			requirement_level: "required"
			stability:         "development"
			type: members: [for symbol in dim.values {
				id:        strings.Replace(symbol, "-", "_", -1)
				value:     symbol
				brief:     symbol
				stability: "development"
			}]
		}]
	}]
}
