# Block Explorer Tabs Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Render the block explorer sidebar as tabs (Content / Design / Layout / etc.) driven by the `layout` section in block front matter, and expand custom types (e.g. `block_padding_v1`) into editable sub-fields.

**Architecture:** Server returns raw `attributes`, `layout`, and `custom_types` from block front matter + `types/` directory. Client (`explorer.js`) walks the layout tree to render tabs, accordions, and custom type sub-fields. No server-side rendering logic — the server is a dumb data layer.

**Tech Stack:** Ruby/Sinatra (server), vanilla JS (client), no new dependencies.

---

### Task 1: Expose `layout` and `custom_types` in the schema API

**Files:**
- Modify: `lib/block_explorer.rb`
- Modify: `lib/server.rb`

**Step 1: Add `custom_types` public method to `BlockExplorer`**

In `lib/block_explorer.rb`, add a new public method after `block_schema`. It reads every `types/*.json` in the theme dir and returns a hash keyed by type key:

```ruby
# Returns hash of custom type definitions from the theme's types/ directory.
# e.g. { "block_padding_v1" => { "key" => "block_padding_v1", "name" => "...", "attributes" => [...] } }
def custom_types
  types_dir = File.join(@theme_dir, "types")
  return {} unless File.directory?(types_dir)

  Dir.glob(File.join(types_dir, "*.json")).each_with_object({}) do |path, result|
    data = JSON.parse(File.read(path))
    result[data["key"]] = data
  rescue JSON::ParserError
    # skip malformed type files
  end
end
```

**Step 2: Update the schema route in `server.rb`**

Replace the existing `/api/blocks/:key/schema` route (lines 86–97) with:

```ruby
get "/api/blocks/:key/schema" do
  key = params[:key]
  schema = self.class.explorer.block_schema(key)

  content_type :json
  {
    key: key,
    name: schema["name"] || key,
    attributes: schema["attributes"] || {},
    layout: schema["layout"],
    custom_types: self.class.explorer.custom_types
  }.to_json
end
```

**Step 3: Verify manually**

Start the server from `~/Repos/helsinki-theme` and hit:
```
curl http://localhost:3000/api/blocks/accordion/schema | ruby -e 'require "json"; j=JSON.parse(STDIN.read); puts j.keys; puts j["layout"]&.length'
```
Expected: keys include `layout` and `custom_types`; layout length is 3 (Content, Layout, Design).

**Step 4: Commit**

```bash
git add lib/block_explorer.rb lib/server.rb
git commit -m "feat: expose layout and custom_types in block schema API"
```

---

### Task 2: Add sidebar tabs container and CSS to `explorer.html`

**Files:**
- Modify: `public/explorer.html`

**Step 1: Add `#sidebar-tabs` element**

In `explorer.html`, find the `.sidebar-body` div (around line 420). Insert a `<div id="sidebar-tabs">` **before** the `<form>`:

```html
<div class="sidebar-body">
  <div id="sidebar-tabs" class="sidebar-tabs"></div>
  <form class="variables-form" id="variables-form"></form>
</div>
```

**Step 2: Add CSS for tabs**

Add the following to the `<style>` block (after the `.no-vars` rule, before `/* Preview pane */`):

```css
/* Sidebar tabs */
.sidebar-tabs {
  display: none;
  gap: 0;
  border-bottom: 1px solid var(--border);
  margin: -1rem -1rem 1rem -1rem;
  padding: 0 1rem;
  overflow-x: auto;
}

.sidebar-tabs.has-tabs { display: flex; }

.sidebar-tab {
  background: none;
  border: none;
  border-bottom: 2px solid transparent;
  color: var(--text-muted);
  cursor: pointer;
  font-size: 0.8125rem;
  font-weight: 500;
  padding: 0.625rem 0.75rem;
  white-space: nowrap;
  transition: color 0.15s, border-color 0.15s;
  margin-bottom: -1px;
}

.sidebar-tab:hover { color: var(--text); }

.sidebar-tab.active {
  color: var(--text);
  border-bottom-color: var(--accent);
}

.tab-panel { display: none; flex-direction: column; gap: 1rem; }
.tab-panel.active { display: flex; }

/* Accordions */
details.accordion {
  border: 1px solid var(--border);
  border-radius: 6px;
  overflow: hidden;
}

details.accordion > summary {
  list-style: none;
  padding: 0.625rem 0.75rem;
  cursor: pointer;
  font-size: 0.8125rem;
  font-weight: 500;
  color: var(--text-muted);
  display: flex;
  align-items: center;
  justify-content: space-between;
  user-select: none;
  background: var(--surface-2);
}

details.accordion > summary::-webkit-details-marker { display: none; }

details.accordion > summary::after {
  content: "›";
  font-size: 1rem;
  transform: rotate(90deg);
  transition: transform 0.15s;
  display: inline-block;
}

details.accordion[open] > summary::after { transform: rotate(270deg); }
details.accordion > summary:hover { color: var(--text); }

.accordion-body {
  padding: 0.75rem;
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
  border-top: 1px solid var(--border);
}

/* accordion_toggle: summary contains the toggle control */
details.accordion--toggle > summary {
  justify-content: flex-start;
  gap: 0.5rem;
}

details.accordion--toggle > summary::after { margin-left: auto; }

/* Custom type sub-field groups */
.custom-type-group {
  display: flex;
  flex-direction: column;
  gap: 0.5rem;
}

.custom-type-label {
  font-size: 0.7rem;
  font-weight: 600;
  text-transform: uppercase;
  letter-spacing: 0.06em;
  color: var(--text-muted);
  border-bottom: 1px solid var(--border);
  padding-bottom: 0.25rem;
}

.custom-type-fields {
  display: flex;
  flex-direction: column;
  gap: 0.75rem;
  padding-left: 0.5rem;
  border-left: 2px solid var(--border);
}
```

**Step 3: Commit**

```bash
git add public/explorer.html
git commit -m "feat: add sidebar tabs HTML structure and CSS"
```

---

### Task 3: Implement `buildSidebar` and helper functions in `explorer.js`

**Files:**
- Modify: `public/explorer.js`

**Step 1: Add `sidebarTabs` DOM ref**

In the `/* ===== DOM refs ===== */` section (line 12), add:

```javascript
var sidebarTabs = document.getElementById("sidebar-tabs");
```

**Step 2: Wire `openBlock` to call `buildSidebar`**

In `openBlock` (line 109), replace the call to `buildVariableForm(schema.attributes || {})` with:

```javascript
buildSidebar(schema);
```

**Step 3: Add `buildSidebar` function**

Add this function after `buildVariableForm` (after line 137):

```javascript
function buildSidebar(schema) {
  var attributes = schema.attributes || {};
  var layout = schema.layout;
  var customTypes = schema.custom_types || {};

  sidebarTabs.innerHTML = "";
  variablesForm.innerHTML = "";

  if (!layout || layout.length === 0) {
    sidebarTabs.classList.remove("has-tabs");
    buildVariableForm(attributes);
    return;
  }

  sidebarTabs.classList.add("has-tabs");

  var firstTab = true;
  layout.forEach(function (tab, i) {
    if (tab.type !== "tab") return;

    var btn = document.createElement("button");
    btn.type = "button";
    btn.className = "sidebar-tab" + (firstTab ? " active" : "");
    btn.textContent = tab.label;
    btn.dataset.tabIndex = i;

    var panel = document.createElement("div");
    panel.className = "tab-panel" + (firstTab ? " active" : "");

    btn.addEventListener("click", function () {
      sidebarTabs.querySelectorAll(".sidebar-tab").forEach(function (b) {
        b.classList.remove("active");
      });
      variablesForm.querySelectorAll(".tab-panel").forEach(function (p) {
        p.classList.remove("active");
      });
      btn.classList.add("active");
      panel.classList.add("active");
    });

    sidebarTabs.appendChild(btn);
    renderElements(tab.elements || [], attributes, customTypes, panel);
    variablesForm.appendChild(panel);
    firstTab = false;
  });
}
```

**Step 4: Add `renderElements` function**

Add after `buildSidebar`:

```javascript
function renderElements(elements, attributes, customTypes, container) {
  elements.forEach(function (el) {
    if (typeof el === "string") {
      var config = attributes[el];
      if (!config) return;
      var node = renderAttribute(el, config, customTypes);
      if (node) container.appendChild(node);
    } else if (el.type === "accordion") {
      var details = document.createElement("details");
      details.className = "accordion";

      var summary = document.createElement("summary");
      summary.textContent = el.label;
      details.appendChild(summary);

      var body = document.createElement("div");
      body.className = "accordion-body";
      renderElements(el.elements || [], attributes, customTypes, body);
      details.appendChild(body);

      container.appendChild(details);
    } else if (el.type === "accordion_toggle") {
      var toggleKey = el.toggle_attribute;
      var toggleConfig = attributes[toggleKey];
      var isOn = !!(toggleConfig && toggleConfig["default"]);

      var details = document.createElement("details");
      details.className = "accordion accordion--toggle";
      details.open = isOn;

      var summary = document.createElement("summary");
      summary.addEventListener("click", function (e) { e.preventDefault(); });

      if (toggleConfig) {
        var toggleEl = document.createElement("div");
        toggleEl.className = "toggle-switch" + (isOn ? " on" : "");
        toggleEl.id = "field-" + toggleKey;

        var toggleLabel = document.createElement("span");
        toggleLabel.style.fontSize = "0.8125rem";
        toggleLabel.textContent = toggleConfig["label"] || toggleKey;

        toggleEl.addEventListener("click", function () {
          var nowOn = toggleEl.classList.toggle("on");
          details.open = nowOn;
          state.currentVars[toggleKey] = nowOn;
          debouncedRender();
        });

        state.currentVars[toggleKey] = isOn;
        summary.appendChild(toggleEl);
        summary.appendChild(toggleLabel);
      }

      details.appendChild(summary);

      var body = document.createElement("div");
      body.className = "accordion-body";
      renderElements(el.elements || [], attributes, customTypes, body);
      details.appendChild(body);

      container.appendChild(details);
    }
  });
}
```

**Step 5: Add `renderAttribute` function**

Add after `renderElements`:

```javascript
function renderAttribute(key, config, customTypes) {
  if (!config) return null;
  var type = config["type"];
  var customType = customTypes[type];

  if (customType) {
    return renderCustomType(key, config, customType);
  }

  var simpleTypes = ["string", "text", "boolean", "color", "image", "select", "number"];
  if (simpleTypes.indexOf(type) === -1) return null;

  return createFieldGroup(key, config);
}
```

**Step 6: Add `renderCustomType` function**

Add after `renderAttribute`. This initialises `state.currentVars[key]` as an object and renders each sub-field. When a sub-field changes it updates the object in place — `renderPreview` already JSON-encodes object values via `JSON.stringify`:

```javascript
function renderCustomType(key, config, customType) {
  var group = document.createElement("div");
  group.className = "custom-type-group";

  var label = document.createElement("div");
  label.className = "custom-type-label";
  label.textContent = config["label"] || customType["name"] || key;
  group.appendChild(label);

  var fields = document.createElement("div");
  fields.className = "custom-type-fields";

  var parentDefault = config["default"] || {};
  // Initialise the parent key as an object in currentVars
  if (typeof state.currentVars[key] !== "object" || state.currentVars[key] === null) {
    state.currentVars[key] = {};
  }

  var simpleTypes = ["string", "text", "boolean", "color", "image", "select", "number"];

  (customType["attributes"] || []).forEach(function (subAttr) {
    if (simpleTypes.indexOf(subAttr["type"]) === -1) return;

    var subDefault = parentDefault[subAttr["name"]] !== undefined
      ? parentDefault[subAttr["name"]]
      : subAttr["default"];

    var subConfig = {
      type: subAttr["type"],
      label: subAttr["label"] || subAttr["name"],
      "default": subDefault,
      options: subAttr["options"]
    };

    // Use a namespaced key for the DOM element id only; state uses the parent key
    var subDomKey = key + "__" + subAttr["name"];
    var fieldGroup = createFieldGroup(subDomKey, subConfig);
    if (!fieldGroup) return;

    // Re-wire the input's event to update state.currentVars[key][subAttr.name]
    // instead of state.currentVars[subDomKey]
    var input = fieldGroup.querySelector("input, select, textarea, .toggle-switch");
    if (input) {
      state.currentVars[key][subAttr["name"]] = subDefault !== undefined ? subDefault : "";
      // createFieldGroup already set state.currentVars[subDomKey]; clean that up
      delete state.currentVars[subDomKey];
    }

    fields.appendChild(fieldGroup);
  });

  group.appendChild(fields);

  // Now replace the event handlers: after all sub-fields are built,
  // re-bind inputs to write into state.currentVars[key][subAttr.name]
  var subAttrs = customType["attributes"] || [];
  subAttrs.forEach(function (subAttr) {
    if (simpleTypes.indexOf(subAttr["type"]) === -1) return;
    var subDomKey = key + "__" + subAttr["name"];
    var input = fields.querySelector("#field-" + subDomKey);
    if (!input) return;

    function syncSubField(value) {
      state.currentVars[key] = Object.assign({}, state.currentVars[key]);
      state.currentVars[key][subAttr["name"]] = value;
      debouncedRender();
    }

    // Rebind based on type
    var type = subAttr["type"];
    if (type === "boolean") {
      // toggle-switch: remove old listener by cloning the node
      var fresh = input.cloneNode(true);
      var currentOn = !!(state.currentVars[key][subAttr["name"]]);
      if (currentOn) fresh.classList.add("on"); else fresh.classList.remove("on");
      var labelEl = input.nextSibling;
      input.parentNode.replaceChild(fresh, input);
      fresh.addEventListener("click", function () {
        var nowOn = fresh.classList.toggle("on");
        if (labelEl) labelEl.textContent = nowOn ? "Enabled" : "Disabled";
        syncSubField(nowOn);
      });
    } else if (type === "color") {
      var colorInput = fields.querySelector("#field-" + subDomKey);
      if (colorInput) {
        colorInput.addEventListener("input", function () {
          syncSubField(colorInput.value);
        });
      }
    } else {
      input.addEventListener("input", function () {
        var val = type === "number" ? parseFloat(input.value) : input.value;
        syncSubField(val);
      });
      if (input.tagName === "SELECT") {
        input.addEventListener("change", function () { syncSubField(input.value); });
      }
    }
  });

  return group;
}
```

**Note on the rebinding approach:** `createFieldGroup` sets `state.currentVars[subDomKey]` and attaches event listeners that write to that key. For custom type sub-fields we need writes to go to `state.currentVars[key][subAttr.name]` instead. The steps above delete the wrong key and clone/rebind the toggle (which uses a closure). For text/select/color/number we add a second listener — that's fine since they're additive and the first listener's writes to `subDomKey` are harmless (the key is deleted and never sent).

**A cleaner alternative** (refactor if the double-listener approach feels brittle): extract a `createFieldInput(key, config, onChange)` that takes an explicit `onChange` callback instead of closing over `state.currentVars[key]`. Then `renderCustomType` can pass its own callback. This is out of scope for this task but noted for a follow-up.

**Step 7: Commit**

```bash
git add public/explorer.js
git commit -m "feat: implement block explorer tab sidebar with accordions and custom type expansion"
```

---

### Task 4: Manual smoke test

Start the server from `~/Repos/helsinki-theme`:

```bash
cd ~/Repos/helsinki-theme && ruby ~/Repos/theme-dev-env/serve.rb
```

Open `http://localhost:3000` and verify:

1. **Grid loads** — 24 blocks visible, categories correct
2. **Click Accordion block** — sidebar shows 3 tabs: Content, Layout, Design
3. **Content tab** — accordion_toggle for "Display Heading" shows a toggle in the summary; heading_text and heading_size appear inside when open
4. **Layout tab** — accordion_width select appears
5. **Design tab** — three accordions: Padding, Background, Colour; each expands to show sub-fields from the custom type definitions
6. **Changing a field** — preview iframe reloads with updated value
7. **Click Hero block** — also shows tabs (Content / Design / Layout)
8. **Click Embed Code block** (1 var, no layout) — flat list still works as fallback

If everything passes:

```bash
git add .
git commit -m "chore: verify block explorer tabs smoke test passes"
```
