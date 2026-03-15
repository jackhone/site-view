# site-preview

A standalone local preview server for Easol themes. Gives theme developers a fully offline, live-reloading preview environment — no Easol account, no S3, no production login required.

## Features

- **Block Explorer** — browse all blocks with tabs, accordions, and custom type sub-fields matching the real site builder; live variable controls; instant preview
- **Colour Panel** — override site colours (primary, secondary, body background, body text) and see changes applied live across all block previews; colour overrides persist across reloads
- **Page Previews** — full assembled pages (product, homepage, blog, cart) with fixture data
- **Live Reload** — browser auto-refreshes when theme files change (<1 second)
- **CSS Hot-swap** — CSS-only changes swap without full page reload
- **Error Overlay** — Liquid/SASS errors surfaced directly in the browser

## Setup

**One-time:**
```bash
git clone git@github.com:easolhq/theme-dev-env.git ~/theme-dev-env
cd ~/theme-dev-env
bundle install
```

## Daily Usage

```bash
# Navigate to your theme directory
cd ~/projects/helsinki-theme

# Start the dev server
ruby ~/theme-dev-env/serve.rb

# Browser opens automatically at localhost:3000
```

## What you get

| URL | Description |
|-----|-------------|
| `localhost:3000` | Block Explorer — all blocks with live controls |
| `localhost:3000/pages/product` | Product page with fixture data |
| `localhost:3000/pages/homepage` | Homepage with fixture data |
| `localhost:3000/pages/blog_post` | Blog post with fixture data |
| `localhost:3000/pages/blog_overview` | Blog overview with fixture data |
| `localhost:3000/pages/cart` | Cart page with fixture data |
| `localhost:3000/pages/content` | Generic content page |

## Customising Fixture Data

Create a `.theme-dev-env/fixtures/` directory in your theme repo to override default fixtures:

```
your-theme/
└── .theme-dev-env/
    └── fixtures/
        ├── products.json   ← override with edge-case data
        ├── site.json       ← override colors, fonts
        └── cart.json       ← override cart state
```

The server checks your theme's `.theme-dev-env/fixtures/` first, then falls back to the built-in defaults.

### Fixture files

| File | Contents |
|------|----------|
| `site.json` | Site name, colors, fonts, currencies |
| `company.json` | Company info, logo |
| `products.json` | Products with variants, slots, gallery, pricing |
| `cart.json` | Cart items, totals, deposit |
| `blog_posts.json` | Blog posts with images and metadata |
| `page.json` | Page title and metadata |

## Testing Edge Cases

Use custom fixtures to test:

```json
// .theme-dev-env/fixtures/products.json — very long name, no variants, sold out
[{
  "title": "An Incredibly Long Product Name That Might Break Your Layout If You're Not Careful",
  "variants": [],
  "sold_out": true,
  "gallery": []
}]
```

## Live Reload

The dev server watches `blocks/`, `templates/`, `partials/`, and `assets/` for changes:

- **`.liquid` changes** → full page/block reload
- **`.css` / `.scss` changes** → CSS hot-swap (no full reload)

## Syncing from Easol

When the Easol codebase changes (new filters, tag interface changes), run:

```bash
EASOL_PATH=~/Repos/easol ruby sync.rb
```

This syncs the color system files and shows a diff of tag changes for you to review manually.

## Supported Liquid Tags

All Easol custom tags are stubbed with realistic mock output:

| Tag | Mock behaviour |
|-----|---------------|
| `{% form "create_line_item" %}` | Real `<form>` with correct input names |
| `{% variant_pricing variant: v %}` | Price display from fixture variant |
| `{% accommodation_availability %}` | 90-day availability calendar |
| `{% currency_switcher %}` | Currency `<select>` from company fixture |
| `{% cache %}` | Pass-through (renders content) |
| `{% product_search %}` | Sets `result.items` from products fixture |
| `{% experience_slot_calendar %}` | 30-day calendar grid |
| `{% package_availability %}` | Sets `result.is_available`, `result.price` |
| `{% json var_name %}` | Parses JSON and sets variable |
| `{% easol_badge %}` | "Powered by Easol" link |

## Supported Liquid Filters

| Filter | Behaviour |
|--------|----------|
| `money` | Currency formatting (symbol + amount) |
| `parameterize` | Slugify a string |
| `pluralize` | Singular/plural based on count |
| `to_sentence` | Array to "a, b, and c" |
| `group_by` | Group array by property |
| `default_pagination` | Render pagination HTML |

## Requirements

- Ruby >= 3.1
- Bundler
