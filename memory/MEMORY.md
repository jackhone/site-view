# Theme Dev Env — Session Memory

## Font issue (pending — fix after issue 1)

`css_compiler.rb` wraps font-family values in outer double-quotes:
  `--font-family-base: "Inter, sans-serif";`

In CSS a quoted value is a single literal font name. No browser recognises "Inter, sans-serif"
as a font name, so it falls back to the UA default — **Times New Roman** (default serif).
The CSS looks correct in DevTools because the custom property value is technically valid.

**Fix:** Remove outer quotes in `css_compiler.rb`:
  `--font-family-base: #{font_base};`  (same for headings)
Also update `fixtures/site.json` `font_family_base` from `"Inter, sans-serif"` to
  `system-ui, -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif`
