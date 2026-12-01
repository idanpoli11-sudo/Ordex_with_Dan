# Building the comparison page in Figma

Three steps: create the page → build one block per screen → upload the live screenshots into the placeholders. Pass `skillNames: "figma-use"` and the session id on every `use_figma` call. Replace the `__PLACEHOLDERS__` and the `D` object; leave the rest as is unless it errors.

These are annotation layers for designers, not Ordex UI, so the Ordex token rules from CLAUDE.md don't apply here. Inter is used because it's always available in Figma.

## Step 0: read exact values (read-only)

After you've spotted suspects in the screenshots, read just those nodes in one call. Node ids come from `get_metadata`. Instances (sidebar, tabs, cards) hide their inner frames, so search inside them with `findAll`.

```js
const get = id => figma.getNodeByIdAsync(id);
const box = n => n && ({ name: n.name, type: n.type, w: Math.round(n.width), h: Math.round(n.height),
  layout: n.layoutMode, gap: n.itemSpacing,
  pad: n.layoutMode ? [n.paddingTop, n.paddingRight, n.paddingBottom, n.paddingLeft] : undefined,
  sizingV: n.layoutSizingVertical });
const txt = n => n && n.type === "TEXT" ? { text: n.characters.slice(0, 30), size: n.fontSize, font: n.fontName, lh: n.lineHeight, ls: n.letterSpacing } : null;
const out = {};
// examples, replace with your suspects:
out.sidebarChildren = (await get("__SIDEBAR_INSTANCE_ID__")).children.map(box);   // menu gap, spacer
out.subtitle = txt(await get("__SUBTITLE_TEXT_ID__"));                              // font size
out.panel = box(await get("__PANEL_ID__"));                                         // HUG vs FIXED height
out.tableHeader = (await get("__TABLE_HEADER_ID__")).children.map(c => ({ ...box(c), x: Math.round(c.x) })); // column widths
return out;
```

Then open the matching code and find the class that causes each difference (`gap-0`, `py-3`, a missing `items-start`, a missing text size).

## Step 1: the page

```js
const SOURCE_PAGE_ID = "__SOURCE_PAGE_ID__";       // the page that holds the screens
const NAME = "Design vs Live · __YYYY-MM-DD__";
let page = figma.root.children.find(p => p.name === NAME);
let created = false;
if (!page) {
  page = figma.createPage();
  page.name = NAME;
  created = true;
  const i = figma.root.children.findIndex(p => p.id === SOURCE_PAGE_ID);
  if (i >= 0) figma.root.insertChild(i + 1, page);   // right after the designs
}
return { pageId: page.id, created };
```

## Step 2: one block per screen

The script loops over `SCREENS` and stacks each block below the last. Run it first with only one screen and check the result (step 4), then run it again with the remaining screens. That way a broken script costs one block, not five. Don't run screens as parallel calls: each block positions itself below what's already on the page.

```js
const PAGE_ID = "__PAGE_ID__";
const SCREENS = [
  {
    sourceFrameId: "__FRAME_ID__",
    screen: "Tasks",
    route: "/tasks",
    width: 1440, height: 1024,
    diffs: [
      // { n: 1, area: "Colors & tokens", severity: "high", text: "…", x: 1330, y: 352 },
    ],
  },
];

const page = await figma.getNodeByIdAsync(PAGE_ID);
await figma.setCurrentPageAsync(page);
await Promise.all(["Regular", "Semi Bold", "Bold"].map(style => figma.loadFontAsync({ family: "Inter", style })));

const C = {
  ink: { r: 0.09, g: 0.09, b: 0.11 }, muted: { r: 0.42, g: 0.42, b: 0.45 },
  panel: { r: 1, g: 1, b: 1 }, line: { r: 0.88, g: 0.87, b: 0.85 }, white: { r: 1, g: 1, b: 1 },
  high: { r: 0.86, g: 0.15, b: 0.15 }, medium: { r: 0.92, g: 0.55, b: 0.05 }, low: { r: 0.18, g: 0.39, b: 0.91 },
};
const solid = c => [{ type: "SOLID", color: c }];
const text = (s, size, style = "Regular", color = C.ink) => {
  const t = figma.createText();
  t.fontName = { family: "Inter", style }; t.characters = s; t.fontSize = size; t.fills = solid(color);
  return t;
};
const badge = (n, sev) => {
  const b = figma.createAutoLayout("HORIZONTAL", { name: `#${n}` });
  b.set({ primaryAxisAlignItems: "CENTER", counterAxisAlignItems: "CENTER", cornerRadius: 16,
          fills: solid(C[sev] || C.high), strokes: solid(C.white), strokeWeight: 2 });
  b.appendChild(text(String(n), 14, "Bold", C.white));
  b.resize(32, 32);                       // fixed 32×32 circle
  return b;
};
const results = [];
for (const D of SCREENS) {   // body below is not re-indented, for readability

// Block container, placed below anything already on the page
const bottom = page.children.reduce((m, n) => Math.max(m, n.y + n.height), -200);
const block = figma.createAutoLayout("VERTICAL", { name: `Compare · ${D.screen}`, itemSpacing: 32 });
block.set({ paddingTop: 48, paddingBottom: 48, paddingLeft: 48, paddingRight: 48,
            cornerRadius: 24, fills: solid(C.panel), strokes: solid(C.line), strokeWeight: 1 });
page.appendChild(block);
block.x = 0; block.y = bottom + 200;

// Header
const count = s => D.diffs.filter(d => d.severity === s).length;
const header = figma.createAutoLayout("VERTICAL", { name: "Header", itemSpacing: 8 });
block.appendChild(header);
header.appendChild(text(D.screen, 40, "Bold"));
header.appendChild(text(
  D.diffs.length
    ? `${D.route} · ${D.diffs.length} differences (${count("high")} high, ${count("medium")} medium, ${count("low")} low)`
    : `${D.route} · matches the design`, 18, "Regular", C.muted));

// Side-by-side row
const row = figma.createAutoLayout("HORIZONTAL", { name: "Side by side", itemSpacing: 80 });
block.appendChild(row);

const designCol = figma.createAutoLayout("VERTICAL", { name: "Design", itemSpacing: 16 });
row.appendChild(designCol);
designCol.appendChild(text("Design · Figma", 20, "Semi Bold", C.muted));
const source = await figma.getNodeByIdAsync(D.sourceFrameId);
const clone = source.clone();             // exact copy of the design, stays inspectable
clone.name = `${D.screen} · design`;
designCol.appendChild(clone);

const liveCol = figma.createAutoLayout("VERTICAL", { name: "Live", itemSpacing: 16 });
row.appendChild(liveCol);
liveCol.appendChild(text("Live · production build", 20, "Semi Bold", C.muted));
const holder = figma.createFrame();       // plain frame so callouts can sit at x/y
holder.name = `${D.screen} · live`;
holder.resize(D.width, D.height);
holder.fills = []; holder.clipsContent = false;
liveCol.appendChild(holder);
const rect = figma.createRectangle();
rect.name = "Live screenshot";
rect.resize(D.width, D.height);
rect.fills = solid(C.line);
holder.appendChild(rect);
for (const d of D.diffs) {
  const m = badge(d.n, d.severity);
  holder.appendChild(m);
  m.x = Math.max(0, Math.min(D.width - 32, d.x - 16));
  m.y = Math.max(0, Math.min(D.height - 32, d.y - 16));
}

// Differences list
const list = figma.createAutoLayout("VERTICAL", { name: "Differences", itemSpacing: 16 });
block.appendChild(list);
list.appendChild(text("Differences", 24, "Bold"));
const descWidth = Math.min(D.width * 2 + 80 - 44, 1400);
if (!D.diffs.length) list.appendChild(text("No differences found. This screen matches the design.", 16));
for (const d of D.diffs) {
  const item = figma.createAutoLayout("HORIZONTAL", { name: `Difference ${d.n}`, itemSpacing: 12 });
  list.appendChild(item);
  item.appendChild(badge(d.n, d.severity));
  const body = figma.createAutoLayout("VERTICAL", { itemSpacing: 4 });
  item.appendChild(body);
  body.appendChild(text(`${d.area} · ${d.severity}`, 13, "Semi Bold", C[d.severity] || C.muted));
  const t = text(d.text, 16);
  body.appendChild(t);
  t.resize(descWidth, t.height);
  t.textAutoResize = "HEIGHT";
}

results.push({ screen: D.screen, blockId: block.id, rectId: rect.id, cloneId: clone.id, holderId: holder.id, callouts: D.diffs.length });
}

return { results, createdNodeIds: results.map(r => r.blockId) };
```

If `source.clone()` fails (for example, the frame lives in another file), replace the clone with a second rectangle of the same size and upload the Figma PNG into it in step 3. Say so in the report.

## Step 3: upload the live screenshots

Call `upload_assets` once with `fileKey`, `currentPageId` = the new page, `count` = number of screens, `nodeIds` = the `rectId`s in order, `scaleMode: "FILL"`. Then POST each PNG to its URL:

```bash
curl -sS -X POST -H "Content-Type: image/png" --data-binary @"<scratchpad>/design-vs-live/tasks-live.png" "<upload url>"
```

## Step 4: check

`get_screenshot` on each `blockId` (maxDimension ~2000), download it, and look at it. Check that the image filled the rectangle, no callout covers the text it points to, and no text is clipped. Move misplaced callouts in one small `use_figma`. Markers are named `#<n>` inside the frame named `<screen> · live`:

```js
const page = await figma.getNodeByIdAsync("__PAGE_ID__");
await figma.setCurrentPageAsync(page);
const moves = [["__BLOCK_ID__", "Home · live", "#7", 114, 1277]];   // [block, holder name, marker, x, y] (top-left of the 32px marker)
const mutated = [];
for (const [blockId, holderName, name, x, y] of moves) {
  const holder = (await figma.getNodeByIdAsync(blockId)).findOne(n => n.name === holderName);
  const m = holder.findOne(n => n.name === name); m.x = x; m.y = y; mutated.push(m.id);
}
return { mutatedNodeIds: mutated };
```

Don't rebuild the block.
