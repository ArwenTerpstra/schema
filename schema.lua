--- Schema - A simple schema validation library for Lua
---
--- Every validator returned by the functions below exposes a
--- `:validate(value, path, errors)` method with a dual calling convention:
---
---   - Entry point: `validator:validate(data)`
---     `path` and `errors` are omitted. Returns `(ok, errors)` where
---     `ok` is a boolean and `errors` is a list of human-readable
---     error strings describing every problem found.
---
---   - Recursive/internal: `validator:validate(value, path, errors)`
---     Used internally when validators call into nested validators
---     (object fields, array items, optional wrappers). Appends to
---     the shared `errors` list and returns nothing.
---
--- Author: Arwen Terpstra
--- Version: 1.0.0
--- License: MIT
-- ================================================================
-- Setup
-- ================================================================
local ok, Chronicle = pcall(require, "chronicle")
local log = ok and Chronicle.new("Schema") or nil

local function log_warn(msg, ctx)
    if log then
        log:warn(msg, ctx)
    else
        print("[WARN] [Schema] " .. msg)
    end
end

local Schema = {}

-- ================================================================
-- Public
-- ================================================================

--- Creates a validator that checks a value is a boolean.
--- @return table A Schema validator
function Schema.boolean()
    local validator = {}

    function validator:validate(value, path, errors)
        local is_root = errors == nil
        path = path or ""
        errors = errors or {}

        if type(value) ~= "boolean" then
            table.insert(errors, path .. ": expected boolean, got " .. type(value))
        end

        if is_root then
            return #errors == 0, errors
        end
    end

    return validator
end

--- Creates a validator that checks a value is a string,
--- optionally constrained by length.
--- @param opts table? Optional settings:
---   - min_length number: minimum allowed string length
---   - max_length number: maximum allowed string length
--- @return table A Schema validator
function Schema.string(opts)
    opts = opts or {}
    local validator = {}

    function validator:validate(value, path, errors)
        local is_root = errors == nil
        path = path or ""
        errors = errors or {}

        if type(value) ~= "string" then
            table.insert(errors, path .. ": expected string, got " .. type(value))
            if is_root then return #errors == 0, errors end
            return
        end

        if opts.min_length and #value < opts.min_length then
            table.insert(errors, path .. ": string length " .. #value .. " is less than minimum length " .. opts.min_length)
        end

        if opts.max_length and #value > opts.max_length then
            table.insert(errors, path .. ": string length " .. #value .. " exceeds maximum length " .. opts.max_length)
        end

        if is_root then
            return #errors == 0, errors
        end
    end

    return validator
end

--- Creates a validator that checks a value is a number,
--- optionally constrained by range or integer-ness.
--- @param opts table? Optional settings:
---   - min number: minimum allowed value
---   - max number: maximum allowed value
---   - integer boolean: if true, value must be a whole number
--- @return table A Schema validator
function Schema.number(opts)
    opts = opts or {}
    local validator = {}

    function validator:validate(value, path, errors)
        local is_root = errors == nil
        path = path or ""
        errors = errors or {}

        if type(value) ~= "number" then
            table.insert(errors, path .. ": expected number, got " .. type(value))
            if is_root then return #errors == 0, errors end
            return
        end

        if opts.min and value < opts.min then
            table.insert(errors, path .. ": number " .. value .. " is less than minimum " .. opts.min)
        end

        if opts.max and value > opts.max then
            table.insert(errors, path .. ": number " .. value .. " exceeds maximum " .. opts.max)
        end

        if opts.integer and value % 1 ~= 0 then
            table.insert(errors, path .. ": expected integer, got decimal " .. value)
        end

        if is_root then
            return #errors == 0, errors
        end
    end

    return validator
end

--- Creates a validator that checks a value is a table with the
--- given named fields, each validated against its own schema.
--- @param fields table Map of field name  validator for that field
--- @param opts table? Optional settings:
---   - warn_unknown_fields boolean: log a warning for any field
---     present in the data but not declared in `fields`
--- @return table A Schema validator
function Schema.object(fields, opts)
    opts = opts or {}
    fields = fields or {}
    local validator = {}

    function validator:validate(value, path, errors)
        local is_root = errors == nil
        path = path or ""
        errors = errors or {}

        if type(value) ~= "table" then
            table.insert(errors, path .. ": expected object, got " .. type(value))
            if is_root then return #errors == 0, errors end
            return
        end

        if opts.warn_unknown_fields then
            for key in pairs(value) do
                if fields[key] == nil then
                    local field_path = path == "" and key or (path .. "." .. key)
                    log_warn(field_path .. " is not a recognized field. Possible typo?")
                end
            end
        end

        for name, field_validator in pairs(fields) do
            local field_value = value[name]
            local field_path = path == "" and name or (path .. "." .. name)
            field_validator:validate(field_value, field_path, errors)
        end

        if is_root then
            return #errors == 0, errors
        end
    end

    return validator
end

--- Creates a validator that checks a value is a table (array),
--- optionally validating its length and the type of each element.
--- @param opts table? Optional settings:
---   - min_length number: minimum number of elements
---   - max_length number: maximum number of elements
---   - warn_if_empty boolean: log a warning if the array has no elements
---   - items table: validator applied to every element in the array
--- @return table A Schema validator
function Schema.array(opts)
    opts = opts or {}
    local validator = {}

    function validator:validate(value, path, errors)
        local is_root = errors == nil
        path = path or ""
        errors = errors or {}

        if type(value) ~= "table" then
            table.insert(errors, path .. ": expected array, got " .. type(value))
            if is_root then return #errors == 0, errors end
            return
        end

        if opts.min_length and #value < opts.min_length then
            table.insert(errors, path .. ": array length " .. #value .. " is less than minimum length " .. opts.min_length)
        end

        if opts.max_length and #value > opts.max_length then
            table.insert(errors, path .. ": array length " .. #value .. " exceeds maximum length " .. opts.max_length)
        end

        if opts.warn_if_empty and #value == 0 then
            log_warn(path .. " is an empty array. Did you forget to populate it?")
        end

        if opts.items then
            for i, item in ipairs(value) do
                local item_path = path .. "[" .. i .. "]"
                opts.items:validate(item, item_path, errors)
            end
        end

        if is_root then
            return #errors == 0, errors
        end
    end

    return validator
end

--- Wraps another validator, allowing the value to be nil.
--- If the value is nil, validation passes with no errors.
--- If the value is present, it is validated normally.
--- @param inner_validator table The validator to apply when present
--- @return table A Schema validator
function Schema.optional(inner_validator)
    local validator = {}

    function validator:validate(value, path, errors)
        local is_root = errors == nil
        path = path or ""
        errors = errors or {}

        if value ~= nil then
            inner_validator:validate(value, path, errors)
        end

        if is_root then
            return #errors == 0, errors
        end
    end

    return validator
end

return Schema
