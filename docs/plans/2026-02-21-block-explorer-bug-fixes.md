# Block Explorer Bug Fixes

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Fix three root causes making block colour fields, array-type attributes, and the colour panel non-functional.

**Architecture:** Two files touched — `lib/renderer.rb` (palette resolution, Ruby) and `public/explorer.js` (array + state init, JS). No new files. Server restart required first.

**Tech stack:** Ruby (Liquid renderer), vanilla JS (block explorer frontend)

---

## Root causes

| Symptom | Root cause |
|---|---|
| All colour panel failures (swatches black, no persistence, changes ignored) | Server running old code — `/api/colors` returns 404 |
| Accordion items show 3 empty rows; editing title/content does nothing | `array: true` attributes treated as single custom type; JS overwrites the default array with `{}`, Liquid iterates hash keys instead of items |
| Block colour fields (background_colour, text_color etc.) do nothing | Palette defaults `{palette: "body-bg"}` passed to Liquid as-is; templates use `.rgba` which is nil because we never resolve palettes to actual colour values |

---

## Task 1: Restart the server

**Files:** none

**Step 1: Kill the running server**

In the terminal that's running `serve.rb`, press `Ctrl+C`.
If it was started in the background from this session, run:

```bash
pkill -f serve.rb
```

**Step 2: Start fresh**

```bash
cd ~/Repos/helsinki-theme && ruby ~/Repos/theme-dev-env/serve.rb
```

**Step 3: Verify colour panel now works**

```bash
curl -s http://localhost:3000/api/colors
```

Expected: `{"primary_color":"#2563eb","secondary_color":"#7c3aed","body_background_color":"#ffffff","body_color":"#111827"}`

**Step 4: Open browser and manually verify**

- Open palette panel → swatches should now show correct colours (not black)
- Change Primary → wait 300ms → any button in a block preview should change colour
- Reload → open panel → Primary should still show the changed colour

---

## Task 2: Palette resolution in renderer.rb

**Files:**
- Modify: `lib/renderer.rb`

Palette-based colour defaults look like `{"palette" => "primary"}`. Liquid templates access them as `{{ text_color.rgba }}` or `{{ block_background.background_colour.rgba }}`. The real Easol app resolves these to `{palette: "primary", rgba: "rgba(37,99,235,1)", hex: "#2563eb"}`. We need to do the same.

The three palette names used in helsinki-theme:

| Palette name | Site config key |
|---|---|
| `primary` | `primary_color` |
| `body-color` | `body_color` |
| `body-bg` | `body_background_color` |

**Step 1: Add palette resolution constants and methods**

Add after the `BLOCK_FRONT_MATTER_SEP` constant (line 59 of renderer.rb):

```ruby
PALETTE_MAP = {
  "primary"    => "primary_color",
  "secondary"  => "secondary_color",
  "body-color" => "body_color",
  "body-bg"    => "body_background_color"
}.freeze
```

Add these three private methods inside the `private` section (after `error_fragment`):

```ruby
def resolve_palette_values(obj)
  case obj
  when Hash
    if obj.key?("palette")
      resolve_single_palette(obj)
    else
      obj.transform_values { |v| resolve_palette_values(v) }
    end
  when Array
    obj.map { |v| resolve_palette_values(v) }
  else
    obj
  end
end

def resolve_single_palette(obj)
  palette_name = obj["palette"].to_s
  site_key     = PALETTE_MAP[palette_name]
  site_config  = @fixtures["site"] || {}
  hex          = (site_key && site_config[site_key]) || "#000000"
  obj.merge("rgba" => hex_to_rgba(hex), "hex" => hex, "value" => hex)
end

def hex_to_rgba(hex)
  hex = hex.delete("#")
  r, g, b = hex.scan(/../).map { |h| h.to_i(16) }
  "rgba(#{r}, #{g}, #{b}, 1)"
end
```

**Step 2: Call resolve_palette_values in render_block**

In `render_block`, change the line after `defaults.merge`:

```ruby
# Before:
variables = defaults.merge(variable_overrides)

# After:
variables = resolve_palette_values(defaults.merge(variable_overrides))
```

**Step 3: Verify manually**

Open the Accordion block. The "Design" tab → Background accordion → "Block Background Colour" swatch should now match the site background colour rather than being non-functional. Changing it should update the block background in the preview iframe.

**Step 4: Commit**

```bash
git add lib/renderer.rb
git commit -m "feat: resolve palette colour references in block renderer"
```

---

## Task 3: Fix array-type custom attributes in explorer.js

**Files:**
- Modify: `public/explorer.js`

When an attribute has `array: true` (e.g. `accordion_items: { type: accordion_item_v1, array: true, default: [...] }`), we currently treat it as a single custom type. This overwrites the default array with `{}` and corrupts the Liquid for loop.

The fix: detect `array: true` in `renderAttribute`, initialize state from the default array, and render nothing (the block will display correctly with defaults, and editing individual array items is out of scope for now).

**Step 1: Add the array guard at the top of renderAttribute**

Find the `renderAttribute` function in `explorer.js`. It currently starts:

```javascript
function renderAttribute(key, config, customTypes) {
  if (!config) return null;
  var type = config["type"];
  var customType = customTypes[type];
```

Change to:

```javascript
function renderAttribute(key, config, customTypes) {
  if (!config) return null;

  // Array-type attributes: pass the default array through as-is; no UI
  if (config["array"] === true) {
    var arrDefault = config["default"];
    if (Array.isArray(arrDefault)) {
      state.currentVars[key] = arrDefault;
    }
    return null;
  }

  var type = config["type"];
  var customType = customTypes[type];
```

**Step 2: Verify manually**

Open the Accordion block → Content tab. You should no longer see "Accordion Items" sub-fields in the sidebar. The preview should show all three default accordion items with their correct titles and content.

**Step 3: Commit**

```bash
git add public/explorer.js
git commit -m "fix: pass array-type custom attributes as defaults; skip UI rendering"
```

---

## Task 4: Fix custom type state initialization in explorer.js

**Files:**
- Modify: `public/explorer.js`

The `renderCustomType` function initialises `state.currentVars[key] = {}` unconditionally. This discards any sub-fields we can't render (e.g. palette colours). When the partial state `{opacity: 0.7}` is sent to the server, Ruby's shallow `Hash#merge` replaces the entire `block_background` default — losing `background_colour` entirely.

The fix: seed `state.currentVars[key]` from the attribute's default object so unrenderable sub-fields survive.

**Step 1: Update the state initialization in renderCustomType**

Find this block in `renderCustomType`:

```javascript
var parentDefault = config["default"] || {};
if (typeof state.currentVars[key] !== "object" || state.currentVars[key] === null) {
  state.currentVars[key] = {};
}
```

Change to:

```javascript
var parentDefault = config["default"];
if (typeof state.currentVars[key] !== "object" || state.currentVars[key] === null) {
  var defaultObj = (!Array.isArray(parentDefault) &&
                   typeof parentDefault === "object" &&
                   parentDefault !== null)
    ? parentDefault
    : {};
  state.currentVars[key] = Object.assign({}, defaultObj);
}
```

**Step 2: Verify manually**

Open any block with a `block_background` attribute (e.g. Accordion → Design tab → Background). Toggle "Show Overlay" on. The preview should show an overlay. The background colour field — now resolved via Task 2 — should render the block with the site background colour by default.

**Step 3: Commit**

```bash
git add public/explorer.js
git commit -m "fix: seed custom type state from attribute default to preserve unrenderable sub-fields"
```

---

## Verification checklist

After all tasks:

- [ ] `/api/colors` returns JSON (not 404)
- [ ] Colour panel swatches show correct colours on open
- [ ] Changing Primary in colour panel updates button colour in block preview within ~300ms
- [ ] Colour persists after page reload
- [ ] Accordion block → Content tab: no "Accordion Items" sub-fields shown; 3 default items visible in preview with correct titles
- [ ] Accordion block → Design tab → Background: colour swatch resolves to site bg colour; changing it updates the block background in preview
- [ ] Accordion block → Design tab → text colour swatches show non-black defaults
