# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A standalone local preview server for Easol themes. Theme developers run it from their theme directory to get a live-reloading preview without needing an Easol account or production access.

## Commands

```bash
# Install dependencies (one-time)
bundle install

# Start the dev server (run from a theme directory)
cd ~/projects/some-theme
ruby ~/theme-dev-env/serve.rb

# Sync color system and filters from the Easol app repo
EASOL_PATH=~/Repos/easol ruby sync.rb
```

No test suite or linter is configured.

## Architecture

**Entry point:** `serve.rb` reads `Dir.pwd` as the theme directory, then calls `ThemeDevEnv::Server.run!`.

**`lib/server.rb`** — Sinatra app. On startup it instantiates:
- `ThemeRenderer` — renders Liquid templates and blocks
- `BlockExplorer` — parses `blocks/index.json` + block front matter for the explorer UI
- `ThemeWatcher` — watches `blocks/`, `templates/`, `partials/`, `assets/` via the `listen` gem
- Fixtures hash — loaded from `fixtures/*.json` (overridable per-theme via `.theme-dev-env/fixtures/`)

Routes:
- `GET /` → serves `public/explorer.html`
- `GET /api/blocks` and `/api/blocks/:key/*` → block explorer API
- `GET /api/css` → compiled CSS (used for hot-swap)
- `GET /pages/:type` → full page preview (product, homepage, blog_post, blog_overview, cart, content)
- `GET /sse` → Server-Sent Events stream for live reload

**`lib/renderer.rb`** — Two classes:
- `ThemeFileSystem` — custom `Liquid::FileSystem` that resolves partials from the theme's `partials/` directory, with in-memory caching invalidated on file changes
- `ThemeRenderer` — sets up Liquid context with fixture data and renders templates. Key methods:
  - `render_page(page_type)` — loads a template from `templates/`, wraps it with menu/footer partials, injects the live-reload SSE script
  - `render_block(block_key, overrides)` — parses block front matter (YAML between `---` fences), merges defaults with variable overrides, renders the Liquid template
  - `page_assigns(page_type)` — builds the Liquid variable context per page type (e.g. `product` → sets `product`, `variants`, `variant`)

Liquid data is kept as nested `Hash` (not `OpenStruct`) for Liquid compatibility. `json_to_liquid_data` handles this conversion; `json_to_ostruct` exists for Ruby-side tag code that uses OpenStruct.

**`lib/watcher.rb`** — `ThemeWatcher` uses the `listen` gem. CSS/SCSS changes broadcast `css_reload` events; all other changes broadcast `reload`. Each SSE client gets a `Queue`; the watcher pushes JSON event strings to all queues. The server overrides `broadcast_change` to also invalidate the partial cache on `.liquid` changes under `partials/`.

**`lib/css_compiler.rb`** — `CssCompiler` generates SCSS variables from `site.json` color config (using `ColorSystem::TokenGenerator`), prepends them to `assets/index.css`, and compiles via `sass-embedded`.

**`lib/block_explorer.rb`** — Reads `blocks/index.json` for block list metadata, then reads each `blocks/<key>/block.liquid` to parse YAML front matter for attribute schemas. `SIMPLE_TYPES` are the attribute types the explorer UI can render controls for. Also loads custom type definitions from the theme's `types/` directory (JSON files like `block_padding_v1.json`).

**`lib/filters/easol_filters.rb`** — Liquid filters adapted from the Easol Rails app (Rails dependencies stripped). Registered globally on `Liquid::Environment.default`.

**`lib/tags/`** — Custom Liquid tag stubs. Tags are registered globally in `renderer.rb`. `pass_through_tags.rb` contains the majority. Non-trivial stubs:
- `FormTag` (`form_tag.rb`) — renders a real `<form>` with correct input names for the `create_line_item` action
- `VariantPricingTag` — reads variant price from fixture data
- `AccommodationAvailabilityTag` — renders a 90-day calendar grid
- `CurrencySwitcherTag` — renders a `<select>` from the company fixture

**`fixtures/`** — Default JSON fixture data. Theme repos can override individual files by placing them in `.theme-dev-env/fixtures/`.

**`public/`** — Static files for the block explorer UI (served directly by Sinatra). `explorer.js` communicates with the `/api/blocks` endpoints and renders block previews in iframes via `/api/blocks/:key/render`.

**`sync.rb`** — One-shot script to sync `color_system/` Ruby files from the Easol app repo (stripping Rails requires) and report filter/tag changes that need manual stub updates.

## Theme directory structure expected

```
your-theme/
├── blocks/
│   ├── index.json          # block registry: { "hero": { "name": "Hero", "category": "..." } }
│   └── hero/
│       └── block.liquid    # YAML front matter + Liquid template
├── templates/
│   └── product/
│       └── index.liquid
├── partials/
│   └── menu.liquid
├── assets/
│   └── index.css
└── types/
    └── block_padding_v1.json  # custom type definitions (key, name, attributes[])
```

Block `block.liquid` front matter format:
```yaml
---
attributes:
  heading:
    type: string
    default: "Welcome"
  show_button:
    type: boolean
    default: true
  block_padding:
    type: block_padding_v1   # custom type — defined in types/block_padding_v1.json
  block_background:
    type: block_background_v1
layout:
  - type: tab
    label: Content
    elements:
      - type: accordion_toggle   # shows/hides nested elements based on a boolean
        toggle_attribute: show_button
        elements:
          - heading
  - type: tab
    label: Design
    elements:
      - type: accordion          # collapsible group within a tab
        label: Background
        elements:
          - block_background
      - type: accordion
        label: Padding
        elements:
          - block_padding
---
{{ heading }}
```

### Block schema: attributes vs layout

- **`attributes`** — flat map of all variables with their types and defaults. Variable types: `string`, `text`, `boolean`, `color`, `image`, `select`, `number`, `radio`, `range`, `date`, `link`, `page`, `post`, `product`, `variant`, `package`, `modifier`, `experience_date`, `experience_slot`, or a **custom type key** (e.g. `block_padding_v1`).
- **`layout`** — optional array that defines how the site builder organises attributes into tabs and accordions. If absent, all attributes appear flat. Layout element types:
  - `tab` — top-level tab. Has `label` and `elements`. Can only appear at root.
  - `accordion` — collapsible group inside a tab. Has `label` and `elements`.
  - `accordion_toggle` — like accordion but toggled by a boolean attribute. Has `toggle_attribute` and `elements`.
  - Plain string in `elements` — references an attribute by key.

### Custom types

Themes define reusable composite types in `types/<key>.json`. Each file has `key`, `name`, and `attributes` (array of `{name, type, label, ...}`). Common built-ins in helsinki-theme: `block_padding_v1`, `block_background_v1`, `button_content_v1`, `button_style_v1`, `accordion_item_v1`, etc. When the explorer encounters a custom-type attribute, it should expand the sub-fields from the type definition.

### Block explorer UI (desired behaviour)

The production Easol site builder renders the block sidebar as tabs (Content / Design / Layout / Block Styles). The dev env block explorer should replicate this:
- Parse the `layout` section and render a tab bar at the top of the sidebar
- Each tab shows its attributes (and nested accordions/accordion_toggles)
- Attributes with custom types should expand to show their sub-fields inline
- If a block has no `layout` section, fall back to the current flat list
