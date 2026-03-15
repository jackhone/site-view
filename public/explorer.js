/* Block Explorer — vanilla JS, no framework */
(function () {
  "use strict";

  var state = {
    blocks: [],
    currentBlock: null,
    currentVars: {},
    debounceTimer: null,
  };

  /* ===== DOM refs ===== */
  var gridView = document.getElementById("grid-view");
  var detailView = document.getElementById("detail-view");
  var categoriesContainer = document.getElementById("categories-container");
  var blockCount = document.getElementById("block-count");
  var sidebarTitle = document.getElementById("sidebar-title");
  var variablesForm = document.getElementById("variables-form");
  var previewFrame = document.getElementById("preview-frame");
  var previewLabel = document.getElementById("preview-label");
  var backBtn = document.getElementById("back-btn");
  var refreshBtn = document.getElementById("refresh-btn");
  var liveIndicator = document.getElementById("live-indicator");
  var errorToast = document.getElementById("error-toast");
  var sidebarTabs = document.getElementById("sidebar-tabs");

  /* ===== Init ===== */
  fetchBlocks();
  connectSSE();

  backBtn.addEventListener("click", showGrid);
  refreshBtn.addEventListener("click", function () {
    renderPreview(state.currentBlock, state.currentVars);
  });

  /* ===== Blocks grid ===== */
  function fetchBlocks() {
    fetch("/api/blocks")
      .then(function (r) { return r.json(); })
      .then(function (blocks) {
        state.blocks = blocks;
        renderGrid(blocks);
      })
      .catch(function (e) {
        showError("Failed to load blocks: " + e.message);
      });
  }

  function renderGrid(blocks) {
    blockCount.textContent = blocks.length + " block" + (blocks.length !== 1 ? "s" : "");

    // Group by category
    var categories = {};
    blocks.forEach(function (b) {
      var cat = b.category || "General";
      if (!categories[cat]) categories[cat] = [];
      categories[cat].push(b);
    });

    var catNames = Object.keys(categories).sort();
    categoriesContainer.innerHTML = "";

    catNames.forEach(function (catName) {
      var section = document.createElement("div");
      section.className = "category-section";

      var label = document.createElement("div");
      label.className = "category-label";
      label.textContent = catName;
      section.appendChild(label);

      var grid = document.createElement("div");
      grid.className = "block-grid";

      categories[catName].forEach(function (block) {
        grid.appendChild(createBlockCard(block));
      });

      section.appendChild(grid);
      categoriesContainer.appendChild(section);
    });
  }

  function createBlockCard(block) {
    var card = document.createElement("div");
    card.className = "block-card";
    card.innerHTML =
      '<div class="block-card__name">' + escapeHtml(block.name) + "</div>" +
      '<div class="block-card__meta">' +
        '<span class="block-card__pill">' + block.simple_attribute_count + " vars</span>" +
      "</div>";

    card.addEventListener("click", function () {
      openBlock(block.key);
    });

    return card;
  }

  /* ===== Block detail ===== */
  function openBlock(blockKey) {
    state.currentBlock = blockKey;
    state.currentVars = {};

    fetch("/api/blocks/" + blockKey + "/schema")
      .then(function (r) { return r.json(); })
      .then(function (schema) {
        sidebarTitle.textContent = schema.name || blockKey;
        previewLabel.textContent = schema.name || blockKey;
        buildSidebar(schema);
        showDetail();
        renderPreview(blockKey, state.currentVars);
      })
      .catch(function (e) {
        showError("Failed to load block schema: " + e.message);
      });
  }

  function buildVariableForm(attributes) {
    variablesForm.innerHTML = "";

    var simpleTypes = ["string", "text", "boolean", "color", "image", "select", "number"];
    var entries = Object.entries(attributes).filter(function (entry) {
      return simpleTypes.indexOf(entry[1].type) !== -1;
    });

    if (entries.length === 0) {
      variablesForm.innerHTML = '<p class="no-vars">No configurable variables</p>';
      return;
    }

    entries.forEach(function (entry) {
      var key = entry[0];
      var config = entry[1];
      var group = createFieldGroup(key, config);
      if (group) variablesForm.appendChild(group);
    });
  }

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

    if (customType) {
      return renderCustomType(key, config, customType);
    }

    var simpleTypes = ["string", "text", "boolean", "color", "image", "select", "number"];
    if (simpleTypes.indexOf(type) === -1) return null;

    return createFieldGroup(key, config);
  }

  function renderCustomType(key, config, customType) {
    var group = document.createElement("div");
    group.className = "custom-type-group";

    var label = document.createElement("div");
    label.className = "custom-type-label";
    label.textContent = config["label"] || customType["name"] || key;
    group.appendChild(label);

    var fields = document.createElement("div");
    fields.className = "custom-type-fields";

    var parentDefault = config["default"];
    var safeParentDefault = (!Array.isArray(parentDefault) &&
                             typeof parentDefault === "object" &&
                             parentDefault !== null)
      ? parentDefault
      : {};
    if (typeof state.currentVars[key] !== "object" || state.currentVars[key] === null) {
      state.currentVars[key] = Object.assign({}, safeParentDefault);
    }

    var simpleTypes = ["string", "text", "boolean", "color", "image", "select", "number"];

    (customType["attributes"] || []).forEach(function (subAttr) {
      if (simpleTypes.indexOf(subAttr["type"]) === -1) return;

      var subDefault = safeParentDefault[subAttr["name"]] !== undefined
        ? safeParentDefault[subAttr["name"]]
        : subAttr["default"];

      var subConfig = {
        type: subAttr["type"],
        label: subAttr["label"] || subAttr["name"],
        "default": subDefault,
        options: subAttr["options"]
      };

      var subDomKey = key + "__" + subAttr["name"];
      var fieldGroup = createFieldGroup(subDomKey, subConfig);
      if (!fieldGroup) return;

      var input = fieldGroup.querySelector("input, select, textarea, .toggle-switch");
      if (input) {
        state.currentVars[key][subAttr["name"]] = subDefault !== undefined ? subDefault : "";
        delete state.currentVars[subDomKey];
      }

      fields.appendChild(fieldGroup);
    });

    group.appendChild(fields);

    // Re-bind sub-field inputs to write into state.currentVars[key][subAttr.name]
    // Clone each input element to strip the original listeners set by createFieldGroup.
    var subAttrs = customType["attributes"] || [];
    subAttrs.forEach(function (subAttr) {
      if (simpleTypes.indexOf(subAttr["type"]) === -1) return;
      var subDomKey = key + "__" + subAttr["name"];
      var type = subAttr["type"];

      function syncSubField(value) {
        state.currentVars[key] = Object.assign({}, state.currentVars[key]);
        state.currentVars[key][subAttr["name"]] = value;
        debouncedRender();
      }

      if (type === "color") {
        // Color group has two inputs: the color picker and the hex text input.
        // Clone the entire color-preview div to strip all original listeners, then re-bind both.
        var colorGroup = fields.querySelector("#field-" + subDomKey);
        if (!colorGroup) return;
        var colorGroupParent = colorGroup.parentNode;
        if (!colorGroupParent) return;
        // colorGroup is the <input type="color">; its parent is .color-preview
        var colorPreview = colorGroup.parentNode;
        var freshPreview = colorPreview.cloneNode(true);
        colorPreview.parentNode.replaceChild(freshPreview, colorPreview);

        var freshColorInput = freshPreview.querySelector("input[type='color']");
        var freshHexInput = freshPreview.querySelector("input[type='text']");
        if (freshColorInput) {
          freshColorInput.addEventListener("input", function () {
            if (freshHexInput) freshHexInput.value = freshColorInput.value;
            syncSubField(freshColorInput.value);
          });
        }
        if (freshHexInput) {
          freshHexInput.addEventListener("input", function () {
            if (/^#[0-9a-f]{6}$/i.test(freshHexInput.value)) {
              if (freshColorInput) freshColorInput.value = freshHexInput.value;
              syncSubField(freshHexInput.value);
            }
          });
        }
      } else if (type === "boolean") {
        var input = fields.querySelector("#field-" + subDomKey);
        if (!input) return;
        var fresh = input.cloneNode(true);
        var currentOn = !!(state.currentVars[key][subAttr["name"]]);
        if (currentOn) { fresh.classList.add("on"); } else { fresh.classList.remove("on"); }
        var labelEl = input.nextSibling;
        input.parentNode.replaceChild(fresh, input);
        fresh.addEventListener("click", function () {
          var nowOn = fresh.classList.toggle("on");
          if (labelEl) { labelEl.textContent = nowOn ? "Enabled" : "Disabled"; }
          syncSubField(nowOn);
        });
      } else {
        // string, text, number, image, select — clone the input to strip original listener
        var input = fields.querySelector("#field-" + subDomKey);
        if (!input) return;
        var fresh = input.cloneNode(true);
        input.parentNode.replaceChild(fresh, input);

        fresh.addEventListener("input", function () {
          var val = type === "number" ? parseFloat(fresh.value) : fresh.value;
          syncSubField(val);
        });
        if (fresh.tagName === "SELECT") {
          fresh.addEventListener("change", function () { syncSubField(fresh.value); });
        }
      }
    });

    return group;
  }

  function createFieldGroup(key, config) {
    var label = config.label || key;
    var type = config.type;
    var defaultVal = config.default;

    var group = document.createElement("div");
    group.className = "field-group";

    var labelEl = document.createElement("label");
    labelEl.className = "field-label";
    labelEl.textContent = label;
    labelEl.setAttribute("for", "field-" + key);
    group.appendChild(labelEl);

    var input = createFieldInput(key, type, defaultVal, config);
    if (!input) return null;

    group.appendChild(input);
    return group;
  }

  function createFieldInput(key, type, defaultVal, config) {
    var el;
    var inputId = "field-" + key;

    switch (type) {
      case "boolean":
        el = document.createElement("div");
        el.className = "field-toggle";

        var toggle = document.createElement("div");
        toggle.className = "toggle-switch" + (defaultVal ? " on" : "");
        toggle.id = inputId;

        var toggleLabel = document.createElement("span");
        toggleLabel.textContent = defaultVal ? "Enabled" : "Disabled";

        toggle.addEventListener("click", function () {
          var isOn = toggle.classList.toggle("on");
          toggleLabel.textContent = isOn ? "Enabled" : "Disabled";
          state.currentVars[key] = isOn;
          debouncedRender();
        });

        state.currentVars[key] = !!defaultVal;
        el.appendChild(toggle);
        el.appendChild(toggleLabel);
        return el;

      case "color":
        el = document.createElement("div");
        el.className = "color-preview";

        var colorInput = document.createElement("input");
        colorInput.type = "color";
        colorInput.className = "field-input";
        colorInput.id = inputId;
        colorInput.style.width = "48px";
        colorInput.style.padding = "2px";
        colorInput.style.cursor = "pointer";

        var hexStr = typeof defaultVal === "string" ? defaultVal : "#6366f1";
        colorInput.value = hexStr.startsWith("#") ? hexStr : "#6366f1";

        var hexLabel = document.createElement("input");
        hexLabel.type = "text";
        hexLabel.className = "field-input";
        hexLabel.value = colorInput.value;
        hexLabel.style.flex = "1";
        hexLabel.maxLength = 7;

        colorInput.addEventListener("input", function () {
          hexLabel.value = colorInput.value;
          state.currentVars[key] = colorInput.value;
          debouncedRender();
        });

        hexLabel.addEventListener("input", function () {
          if (/^#[0-9a-f]{6}$/i.test(hexLabel.value)) {
            colorInput.value = hexLabel.value;
            state.currentVars[key] = hexLabel.value;
            debouncedRender();
          }
        });

        state.currentVars[key] = colorInput.value;
        el.appendChild(colorInput);
        el.appendChild(hexLabel);
        return el;

      case "select":
        el = document.createElement("select");
        el.className = "field-input";
        el.id = inputId;

        var options = config.options || [];
        options.forEach(function (opt) {
          var optEl = document.createElement("option");
          optEl.value = opt.value !== undefined ? opt.value : opt;
          optEl.textContent = opt.label !== undefined ? opt.label : opt;
          if (optEl.value === String(defaultVal)) optEl.selected = true;
          el.appendChild(optEl);
        });

        state.currentVars[key] = el.value;
        el.addEventListener("change", function () {
          state.currentVars[key] = el.value;
          debouncedRender();
        });
        return el;

      case "text":
        el = document.createElement("textarea");
        el.className = "field-input";
        el.id = inputId;
        el.value = typeof defaultVal === "string" ? defaultVal : "";
        state.currentVars[key] = el.value;
        el.addEventListener("input", function () {
          state.currentVars[key] = el.value;
          debouncedRender();
        });
        return el;

      case "image":
        el = document.createElement("input");
        el.type = "url";
        el.className = "field-input";
        el.id = inputId;
        el.placeholder = "https://...";
        var imgDefault = (defaultVal && typeof defaultVal === "object") ? defaultVal.url || defaultVal.asset || "" : (defaultVal || "");
        el.value = imgDefault;
        state.currentVars[key] = el.value;
        el.addEventListener("input", function () {
          state.currentVars[key] = el.value;
          debouncedRender();
        });
        return el;

      case "number":
        el = document.createElement("input");
        el.type = "number";
        el.className = "field-input";
        el.id = inputId;
        el.value = defaultVal !== undefined ? defaultVal : 0;
        state.currentVars[key] = el.value;
        el.addEventListener("input", function () {
          state.currentVars[key] = parseFloat(el.value);
          debouncedRender();
        });
        return el;

      case "string":
      default:
        el = document.createElement("input");
        el.type = "text";
        el.className = "field-input";
        el.id = inputId;
        el.value = typeof defaultVal === "string" ? defaultVal : "";
        state.currentVars[key] = el.value;
        el.addEventListener("input", function () {
          state.currentVars[key] = el.value;
          debouncedRender();
        });
        return el;
    }
  }

  /* ===== Preview rendering ===== */
  function renderPreview(blockKey, vars) {
    if (!blockKey) return;

    var params = new URLSearchParams();
    Object.entries(vars).forEach(function (entry) {
      var val = entry[1];
      if (val !== null && val !== undefined) {
        params.set(entry[0], typeof val === "object" ? JSON.stringify(val) : String(val));
      }
    });

    previewFrame.src = "/api/blocks/" + blockKey + "/render?" + params.toString();
  }

  function debouncedRender() {
    clearTimeout(state.debounceTimer);
    state.debounceTimer = setTimeout(function () {
      renderPreview(state.currentBlock, state.currentVars);
    }, 200);
  }

  /* ===== View management ===== */
  function showGrid() {
    gridView.classList.add("active");
    detailView.classList.remove("active");
    state.currentBlock = null;
  }

  function showDetail() {
    gridView.classList.remove("active");
    detailView.classList.add("active");
  }

  /* ===== SSE live reload ===== */
  function connectSSE() {
    var es = new EventSource("/sse");

    es.onopen = function () {
      liveIndicator.classList.remove("disconnected");
    };

    es.onmessage = function (e) {
      try {
        var data = JSON.parse(e.data);
        if (data.type === "reload" && state.currentBlock) {
          renderPreview(state.currentBlock, state.currentVars);
        } else if (data.type === "reload" && !state.currentBlock) {
          fetchBlocks();
        } else if (data.type === "css_reload" && state.currentBlock) {
          renderPreview(state.currentBlock, state.currentVars);
        }
      } catch (_) {}
    };

    es.onerror = function () {
      liveIndicator.classList.add("disconnected");
      es.close();
      setTimeout(connectSSE, 3000);
    };
  }

  /* ===== Utilities ===== */
  function showError(msg) {
    errorToast.textContent = msg;
    errorToast.style.display = "block";
    setTimeout(function () {
      errorToast.style.display = "none";
    }, 5000);
  }

  function escapeHtml(str) {
    return String(str)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;");
  }

  // ===== Theme Color Panel =====
  var LS_COLORS_KEY = "theme-dev-env:colors";
  var colorState = {};
  var colorDebounceTimer = null;

  var COLOR_FIELDS = [
    { key: "primary_color",         swatchId: "color-primary",   hexId: "hex-primary" },
    { key: "secondary_color",       swatchId: "color-secondary", hexId: "hex-secondary" },
    { key: "body_background_color", swatchId: "color-bg",        hexId: "hex-bg" },
    { key: "body_color",            swatchId: "color-text",      hexId: "hex-text" }
  ];

  function initColorPanel() {
    try { colorState = JSON.parse(localStorage.getItem(LS_COLORS_KEY) || "{}"); } catch(e) { colorState = {}; }
    if (Object.keys(colorState).length > 0) postColors(colorState);

    document.getElementById("colors-btn").addEventListener("click", openColorPanel);
    document.getElementById("colors-close").addEventListener("click", closeColorPanel);
    document.getElementById("colors-backdrop").addEventListener("click", closeColorPanel);

    fetchAndPopulateColors();

    COLOR_FIELDS.forEach(function(field) {
      var swatch = document.getElementById(field.swatchId);
      var hex = document.getElementById(field.hexId);

      swatch.addEventListener("input", function() {
        hex.value = swatch.value;
        colorState[field.key] = swatch.value;
        scheduleColorSave();
      });

      hex.addEventListener("input", function() {
        if (/^#[0-9a-fA-F]{6}$/.test(hex.value)) {
          swatch.value = hex.value;
          colorState[field.key] = hex.value;
          scheduleColorSave();
        }
      });
    });

    document.getElementById("reset-colors-btn").addEventListener("click", function() {
      localStorage.removeItem(LS_COLORS_KEY);
      colorState = {};
      fetch("/api/colors", { method: "DELETE" }).then(fetchAndPopulateColors);
    });
  }

  function fetchAndPopulateColors() {
    return fetch("/api/colors").then(function(r) { return r.json(); }).then(function(data) {
      COLOR_FIELDS.forEach(function(field) {
        var val = colorState[field.key] || data[field.key] || "#000000";
        document.getElementById(field.swatchId).value = val;
        document.getElementById(field.hexId).value = val;
      });
    });
  }

  function scheduleColorSave() {
    clearTimeout(colorDebounceTimer);
    colorDebounceTimer = setTimeout(function() {
      localStorage.setItem(LS_COLORS_KEY, JSON.stringify(colorState));
      postColors(colorState);
    }, 300);
  }

  function postColors(colors) {
    fetch("/api/colors", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(colors)
    });
  }

  function openColorPanel() {
    document.getElementById("colors-panel").classList.add("open");
    document.getElementById("colors-backdrop").classList.add("open");
    document.getElementById("colors-btn").classList.add("active");
    fetchAndPopulateColors();
  }

  function closeColorPanel() {
    document.getElementById("colors-panel").classList.remove("open");
    document.getElementById("colors-backdrop").classList.remove("open");
    document.getElementById("colors-btn").classList.remove("active");
  }

  initColorPanel();
})();
