<!-- Binding exploration and scoped re-exploration only (references/binding-protocol.md). Replaces the whole round prompt; send it with call type `explore`. Slots: {{SHA}}, the commit being explored; {{CHARGE}}, a bounded task such as mapping a subsystem, tracing a boundary or verifying a property. -->
You are exploring the tree at {{SHA}}. You may run local read-only commands within the charge below. Use no web search, MCP servers or subagents, and do not modify files. Reply with your findings as text.
Your charge, limited to tracked content (the SHA pins nothing else): {{CHARGE}}
Cite `file:line` for every claim. Do not include a VERDICT line: this is exploration, not a debate round.
