# schema

A simple schema validation library for Lua.
Describe the shape of your data once, then validate it everywhere — with clear,
collected error messages when something doesn't match.

## Features

* Validators for `boolean`, `string`, `number`, `object`, and `array`
* Nested validation for objects and arrays of any depth
* Collects *all* errors in one pass, not just the first
* Clear, path-based error messages (`drops[2].chance: expected number...`)
* Optional fields via `Schema.optional`
* Range/length constraints (`min`, `max`, `min_length`, `max_length`)
* Integer constraint for numbers
* Optional warnings for empty arrays and unrecognized fields
* Uses [chronicle](https://github.com/ArwenTerpstra/chronicle) for warnings if present, falls back to `print`
* No required dependencies

## Installation

Copy `schema.lua` into your project and require it:

```lua
local Schema = require("schema")
```

## Usage

### Define a schema

```lua
local enemy_schema = Schema.object({
    name = Schema.string({ min_length = 1 }),
    health = Schema.number({ min = 1, integer = true }),
    damage = Schema.number({ min = 0 }),
    tags = Schema.array({ items = Schema.string() }),
    drops = Schema.array({
        items = Schema.object({
            item = Schema.string(),
            chance = Schema.number({ min = 0, max = 1 })
        })
    }),
    boss_music = Schema.optional(Schema.string())
})
```

### Validate data

```lua
local ok, errors = enemy_schema:validate({
    name = "Skeleton",
    health = 30,
    damage = -5,
    tags = "undead",
    drops = {
        { item = "bone", chance = 1.7 }
    }
})

if not ok then
    for _, err in ipairs(errors) do
        print(err)
    end
end
```

Output:

```text
damage: number -5 is less than minimum 0
tags: expected array, got string
drops[1].chance: number 1.7 exceeds maximum 1
```

### Optional warnings

```lua
local enemy_schema = Schema.object({
    name = Schema.string(),
    drops = Schema.array({ items = Schema.string(), warn_if_empty = true })
}, { warn_unknown_fields = true })
```

* `warn_if_empty` — logs a warning if an array has no elements
* `warn_unknown_fields` — logs a warning for fields present in the data
  but not declared in the schema (helps catch typos)

These are warnings, not validation errors — they don't affect `ok`.

## Compatibility

Works in both pure Lua and LÖVE2D. Optionally integrates with
[chronicle](https://github.com/ArwenTerpstra/chronicle) for warning output if
it's present in your project.

## License

MIT
