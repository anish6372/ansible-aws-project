# Dockerfile rules, checked with Conftest.
package main

import rego.v1

# Conftest may hand over the instruction list on its own or wrapped in an outer list.
instructions := [instr |
	walk(input, [_, instr])
	is_object(instr)
	instr.Cmd
]

last_stage := max([i.Stage | some i in instructions])

from_images := [img |
	some instr in instructions
	instr.Cmd == "from"
	img := instr.Value[0]
]

# Pin base images to a tag; never float on latest.
deny contains msg if {
	some img in from_images
	not contains(img, ":")
	not is_stage(img)
	msg := sprintf("FROM %s: pin the base image to a tag", [img])
}

deny contains msg if {
	some img in from_images
	endswith(img, ":latest")
	msg := sprintf("FROM %s: do not use the latest tag", [img])
}

is_stage(name) if {
	some instr in instructions
	instr.Cmd == "from"
	count(instr.Value) == 3
	lower(instr.Value[2]) == lower(name)
}

# The final image must drop root.
deny contains "the image must switch to a non-root USER" if {
	users := [u |
		some instr in instructions
		instr.Cmd == "user"
		instr.Stage == last_stage
		u := instr.Value[0]
	]
	not non_root(users)
}

non_root(users) if {
	count(users) > 0
	last := users[count(users) - 1]
	not last in {"root", "0"}
}

# No secrets baked into the image.
deny contains msg if {
	some instr in instructions
	instr.Cmd in {"env", "arg"}
	some v in instr.Value
	regex.match(`(?i)(password|secret|token|api_key)`, v)
	msg := sprintf("%s %v: do not put secrets in the image", [upper(instr.Cmd), instr.Value])
}
