# Block Explorer Tabs & Custom Types — Design

**Date:** 2026-02-21
**Status:** Approved

## Problem

The block explorer sidebar renders a flat list of only 7 "simple" attribute types
(`string`, `text`, `boolean`, `color`, `image`, `select`, `number`). The production
Easol site builder organises attributes into tabs (Content / Design / Layout / etc.)
via a `layout` section in block front matter, and supports composite "custom types"
(e.g. `block_padding_v1`, `block_background_v1`) defined in the theme's `types/`
directory. Neither the `layout` section nor custom types are currently read by the
dev env, so the sidebar is missing most controls.

## Approach

**Server returns raw schema; client resolves and renders.**

The server becomes a dumb data layer: parse front matter, load type definitions,
return everything as-is. All UI logic (tab rendering, accordion behaviour, custom
type expansion) lives in `explorer.js` where it can be iterated without restarting
the server.

## Server Changes (`block_explorer.rb` + `server.rb`)

- `BlockExplorer#load_custom_types` — reads every `types/*.json` in the theme dir,
  returns `{ "block_padding_v1" => { "name" => ..., "attributes" => [...] }, ... }`
- `BlockExplorer#block_schema` — returns full raw front matter (`attributes` +
  `layout` + anything else), no filtering
- `GET /api/blocks/:key/schema` returns:
  ```json
  {
    "key": "hero",
    "name": "Hero",
    "attributes": { ...all raw attributes... },
    "layout": [ ...raw layout array, or null if absent... ],
    "custom_types": { "block_padding_v1": { ... }, ... }
  }
  ```

## JavaScript Changes (`explorer.js`)

`openBlock()` passes the full schema to a new `buildSidebar(schema)` replacing
`buildVariableForm`.

**With `layout`:**
- Render a tab bar (`#sidebar-tabs`) above `#variables-form`
- Active tab switches the content panel
- Walk each tab's `elements` array:
  - String → look up in `attributes`, render field (existing `createFieldInput`)
  - `type: accordion` → `<details>/<summary>` collapsible group
  - `type: accordion_toggle` → accordion whose summary contains the boolean toggle;
    open/close state mirrors the toggle value
  - Attribute with custom type → expand sub-fields inline from `custom_types[type].attributes`,
    grouped under a label

**Without `layout`:** fall back to existing flat list (no regression).

`state.currentVars` stays flat; `renderPreview` and debounce are untouched.

## HTML & CSS Changes (`explorer.html`)

- Add `<div id="sidebar-tabs" class="sidebar-tabs"></div>` above `#variables-form`
- CSS: tab bar (flex row, border-bottom), active tab (accent bottom border),
  `details.accordion` chevron styling, `.custom-type-group` indented label

No new files. No external dependencies.

## Out of Scope

- Custom type array attributes (`array: true`) — rendered as a single expanded
  instance using defaults; array add/remove UI is a future task
- `radio`, `range`, `date`, `link`, `page`, `post`, `product`, `variant`,
  `package`, `modifier`, `experience_date`, `experience_slot` types — remain
  unsupported (no control rendered, value uses default)
- Accordion open/closed persistence across navigations
