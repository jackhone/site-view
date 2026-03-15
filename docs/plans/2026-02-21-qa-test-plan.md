# QA Test Plan — theme-dev-env

**Date:** 2026-02-21
**Server:** `http://localhost:3000` (running against `helsinki-theme`)
**Goal:** Verify expected behaviour of all major features and surface issues

---

## How to use this doc

Work through each section in order. For each test, follow the steps, check the expected result, and note any deviation. Mark each as ✅ pass / ❌ fail / ⚠️ partial.

---

## 1. Startup & Header

### 1.1 Page loads

**Steps:**
1. Open `http://localhost:3000`

**Expected:**
- Block Explorer grid appears
- Header shows: `⬡ theme-dev-env` logo, palette icon, nav links (Block Explorer, Product, Homepage, Blog, Cart), green pulsing live dot

**Watch for:** White flash, 500 error, live dot starting red

---

### 1.2 Live indicator

**Expected:** Green pulsing dot in top right = SSE connected.

If red → server is not running or SSE is broken. Do not continue until green.

---

### 1.3 Nav links open in new tab

**Steps:**
1. Click **Product** → should open `/pages/product` in a new tab
2. Click **Homepage** → `/pages/homepage`
3. Click **Blog** → `/pages/blog_post`
4. Click **Cart** → `/pages/cart`

**Expected:** Each opens a new tab with a rendered page (not a blank page or 500 error). They don't need to look polished — they just need to render.

---

## 2. Block Explorer — Grid View

### 2.1 Blocks load

**Expected:**
- Block count badge shows a number (e.g. "24 blocks")
- Blocks are grouped under category headings (e.g. Editorial, Layout, Hero…)
- Each card shows block name + "X vars" count

**Watch for:** "loading…" stuck, zero blocks, uncategorised mess

```
## Jack's thoughts
How are the block categories defined?
```
---

### 2.2 Block cards

**Steps:**
1. Note the category groupings — are they sensible?
2. Click any block card


**Expected:** Transitions to detail view with sidebar + preview iframe

---

## 3. Block Explorer — Detail View

### 3.1 Basic layout

**Expected after clicking a block:**
- Left sidebar: block name in header, back `←` button, form fields or tab bar
- Right pane: block name in toolbar, `↺ Refresh` button, iframe with rendered block

**Watch for:** Blank iframe, sidebar with no fields, missing block name

---

### 3.2 Tab bar (blocks with layout)

Find a block that has a tab bar (Content / Design tabs at the top of the sidebar).

**Expected:**
- Two or more tabs (e.g. Content, Design)
- First tab active by default (underlined in accent colour)
- Clicking a tab switches the fields shown below
- Fields from the previous tab are hidden (not just moved below)

---

### 3.3 String / text fields

**Steps:**
1. Find a block with a text heading field
2. Change the value
3. Wait ~200ms

**Expected:** Preview iframe reloads with the new value reflected in the block output.

```
## Jack's feedback
In the accordian block i see accodion items and item title, when i input an item title or item content, i don’t see the preview update. if i inspect, i see this

<div class="accordion-block__content" role="group" aria-label="sdvds">
        
          <details class="accordion-block__item">
            <summary class="accordion-block__item-title">
              <span></span>
              <i class="fa-solid fa-chevron-right accordion-block__chevron" aria-hidden="true"></i>
            </summary>
            <div class="accordion-block__item-content">
              

              
            </div>
          </details>
        
          <details class="accordion-block__item">
            <summary class="accordion-block__item-title">
              <span></span>
              <i class="fa-solid fa-chevron-right accordion-block__chevron" aria-hidden="true"></i>
            </summary>
            <div class="accordion-block__item-content">
              

              
            </div>
          </details>
        
          <details class="accordion-block__item">
            <summary class="accordion-block__item-title">
              <span></span>
              <i class="fa-solid fa-chevron-right accordion-block__chevron" aria-hidden="true"></i>
            </summary>
            <div class="accordion-block__item-content">
              

              
            </div>
          </details>
        
      </div>
      
      
I'm getting a similar issue for content in the text carousel. its just not showing  anythign i add.
```

---

### 3.4 Boolean toggle

**Steps:**
1. Find a block with a boolean field (toggle switch)
2. Click the toggle

**Expected:**
- Toggle animates on/off
- Label changes between "Enabled" / "Disabled"
- If inside an `accordion_toggle`, the accordion opens/closes accordingly
- Preview re-renders

```
## Jack's feedback
Again inside the accorian items section of the accordion block settings, the toggle button to 'display button' does nothing to the preview.
```

---

### 3.5 Color field

**Steps:**
1. Find a block with a color attribute (e.g. background color, text color)
2. Click the colour swatch — pick a new colour
3. Check the hex input updates to match
4. Type a valid hex directly into the hex input (e.g. `#ff0000`)
5. Check the swatch updates to match
6. Type an invalid hex (e.g. `#gg0000` or `#fff`)

**Expected:**
- Swatch ↔ hex stay in sync
- Invalid hex: swatch does not change, no error thrown
- Preview re-renders on valid change
```
## Jack's thoughts
I've tested changing the colors of many elements in many blocks, it does nothing.
```
---

### 3.6 Select field

**Steps:**
1. Find a block with a select/dropdown field
2. Change the selected option

**Expected:** Preview re-renders with new option value applied

---

### 3.7 Accordions

**Steps:**
1. Find a block with an accordion (collapsible group) in the sidebar
2. Click the accordion summary to expand it
3. Click again to collapse

**Expected:**
- Smooth expand/collapse (CSS transition)
- Arrow rotates 90° when open
- Fields inside are visible when open, hidden when closed
```
## Jack's thoughts
Arrow rotates 180, but I like it.
```

---

### 3.8 Custom type fields

Find a block that uses a custom type (e.g. `block_padding_v1`, `block_background_v1`). These appear as an indented group with a label above and a left border.

**Steps:**
1. Locate a custom type group (e.g. "Padding" with sub-fields like top, bottom, left, right)
2. Change a sub-field value

**Expected:**
- Sub-fields are grouped under their type label
- Changing a sub-field re-renders the preview
- The nested object (e.g. `{ top: "10px" }`) is passed correctly — check the preview reflects the change

**Known fragile area:** The JS clones DOM nodes to strip original listeners and rebind. If something's wrong here, you'll see the preview not updating when you change sub-fields.

---

### 3.9 Back button

**Steps:**
1. Click `←` in sidebar

**Expected:** Returns to grid view, grid still shows all blocks (no re-fetch needed)

---

### 3.10 Refresh button

**Steps:**
1. In detail view, click `↺ Refresh`

**Expected:** Iframe reloads with current field values

---

## 4. Color Customization Panel

### 4.1 Open the panel

**Steps:**
1. Click the palette icon button (next to the logo, left of the nav)

**Expected:**
- Panel slides in from the right (280px wide)
- Semi-transparent backdrop appears behind it
- Palette icon turns accent colour (active state)
- Panel shows: "Theme Colors" header, 4 colour fields (Primary, Secondary, Background, Text), "Reset to defaults" button

---

### 4.2 Color fields populated

**Expected:**
- Each field has a colour swatch + hex text input
- Inputs are pre-populated (not blank) — either from site.json or previous session

**Default values if no site.json override:**
- Primary: `#2563eb`
- Secondary: `#7c3aed`
- Background: `#ffffff`
- Text: `#111827`

```
## Jack's feedback
the swatches are all black even though i can see the hexcode defaults are not.  
```
---

### 4.3 Change a color — preview updates

**Steps:**
1. Open the panel
2. Open a block in the detail view (keep panel open)
3. Change the Primary colour swatch
4. Wait ~300ms

**Expected:**
- Block preview iframe reloads with new colour applied (CSS variables updated)
- No full page reload — just the iframe

**Watch for:** Iframe doesn't update, whole page refreshes, error in console

```
## Jack's feedback
The colors of elements in the preview do not update when the colors in the theme are changesd. they don't even match the default. the preview colors are all black and white no color at all, changing the theme colors does nothing.
```
---

### 4.4 Swatch ↔ hex sync in panel

**Steps:**
1. Change the colour via the swatch picker
2. Check hex input updates
3. Type a valid hex (`#123456`) in the hex input
4. Check swatch updates
5. Type an invalid hex (`#xyz`) — should be ignored

---

### 4.5 Close the panel

**Steps:**
1. Click the `×` button in panel header → panel slides out
2. Re-open panel
3. Click backdrop (dark overlay) → panel slides out

All three close methods should work.

---

### 4.6 Persistence across reload

**Steps:**
1. Change Primary to a distinctive colour (e.g. `#e50000`)
2. Reload the page (`⌘R`)

**Expected:**
- Panel is closed (default state)
- Open panel → Primary still shows `#e50000`
- Any open block preview uses the persisted colour


**How it works:** Colours are saved to `localStorage`. On load, JS reads localStorage and POSTs to server to restore the overrides.

```
## Jack's feedback
Failed. Color is not persisted.
```

---

### 4.7 Reset to defaults

**Steps:**
1. Make some colour changes
2. Click "Reset to defaults"

**Expected:**
- All 4 inputs reset to site.json defaults (or hard-coded defaults if no site.json)
- If a block is open, preview re-renders with original colours
- Reload the page — defaults stick (localStorage cleared)

---

## 5. Live Reload (SSE)

### 5.1 CSS hot-swap on file change

**Steps:**
1. Open a block in detail view
2. Edit `assets/index.css` in the theme directory (add or change a CSS rule)
3. Save

**Expected:**
- Preview iframe reloads within ~1 second
- Live dot stays green (no reconnect)

---

### 5.2 Block reload on .liquid change

**Steps:**
1. Open a block in detail view
2. Edit the block's `block.liquid` template (change some text in the Liquid)
3. Save

**Expected:**
- Preview iframe reloads with the new output
- No full page refresh

```
## Jack's feedback
this is great, changes to the block html update straight away. changes to block config options require me to navigate in and out of the block in the theme dev env, but that's fine for now.
```
---

### 5.3 Disconnect / reconnect

**Steps:**
1. Stop the server (`Ctrl+C`)
2. Watch the live indicator

**Expected:** Dot turns red within a few seconds.

3. Restart the server
4. Wait up to 3 seconds

**Expected:** Dot turns green again (auto-reconnect).

```
## Jack's feedback
I don't know what youre referring to, the keyboard shortcut ctlr-c while in the browser does nothing. youve not explained how to restart the server 
```

---

## 6. Page Previews

```
## Jack's feedback
Let's skip page previews for now and focus only on the block explorer feature and getting that perfect!
```


### 6.1 Product page

**Steps:**
1. Click **Product** in nav (opens new tab: `/pages/product`)

**Expected:**
- Renders with product data from `fixtures/products.json`
- Product title, price, image visible
- Menu/footer partials rendered (if theme has them)
- No "undefined" or Liquid error output

---

### 6.2 Blog post page

**Steps:**
1. Click **Blog** → `/pages/blog_post`

**Expected:** Renders first blog post from `fixtures/blog_posts.json`

---

### 6.3 Cart page

**Steps:**
1. Click **Cart** → `/pages/cart`

**Expected:** Renders cart with line items from `fixtures/cart.json`

---

## 7. Error Handling

### 7.1 Non-existent page type

**Steps:**
1. Navigate to `http://localhost:3000/pages/nonexistent`

**Expected:** Page renders (no 500), but with a placeholder comment or blank content area — not a crash.

---

### 7.2 Error toast

**Steps:**
1. Open browser dev tools (Network tab)
2. With the explorer open, temporarily break the network (or test by opening `/api/blocks/invalid_key_____/schema`)

**Expected:** If a fetch fails, an error toast appears bottom-right, auto-dismisses after 5 seconds.

---