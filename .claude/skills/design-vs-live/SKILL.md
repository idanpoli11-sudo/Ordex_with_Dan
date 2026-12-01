---
name: design-vs-live
description: Design QA for Ordex. Compares the screens in a Figma design file against the live Ordex pages running from this repo, then builds a new Figma page next to the designs with each screen side by side (Figma design | live screenshot), numbered callouts on the live screenshot, and a list of differences in layout & spacing, colors & tokens, typography, and copy & content. Use this whenever someone shares a Figma link and asks to compare, review, QA, audit, "check against the code", "does the build match the design", "what's different", "design drift", or wants a design-vs-implementation review in Figma — even if they don't say "compare".
---

# Design vs Live

Turn a Figma link into a design-QA page inside that same Figma file: every screen shown next to what the code really renders, with the differences numbered and written up so a designer can scan them in a minute.

The people using this are product designers. Write the differences in plain language ("The page title is 28px in Figma but 24px live"), and say which token or class is involved only as a second detail.

## What you need

- A Figma link (`figma.com/design/<fileKey>/...?node-id=<id>`). The node can be a single frame (compare one screen) or a page/section (compare every top-level frame in it). No `node-id` → list the pages with `get_metadata` and ask which one holds the screens.
- This repo, buildable. The Figma tools: `create_session`, `get_metadata`, `get_screenshot`, `get_design_context`, `get_variable_defs`, `use_figma`, `upload_assets`. Load all of their schemas in one ToolSearch call. Load the `figma:figma-use` skill before the first `use_figma` call.

## Workflow

### 1. Find the screens

1. Parse the link: fileKey, nodeId (`1-2` → `1:2`). Call `create_session` with a short description ("Design QA: compare Figma screens to live pages and add a comparison page").
2. `get_metadata` on the node. The screens are the top-level FRAMEs (skip components, notes, tiny frames under ~600px wide). Record for each: id, name, width, height, and the page it lives on.
3. Map each frame to a route using `references/screens.md`. If a frame doesn't map clearly, ask once for all unmapped frames together instead of guessing; skip a frame only if the user says so.

### 2. Get the live screenshots

Dev mode adds a Next.js badge in the corner that would show up as a false difference, so take screenshots from a production build:

```bash
npm run build                    # a real compile error → stop and report it; the comparison is meaningless on a broken build.
                                 # if it stops with a notice that isn't a compile error, run it once more.
lsof -i :3100 -sTCP:LISTEN       # pick a free port; 3100 is the default
npx next start -p 3100           # run in the background
```

Then for each screen, at the **exact frame size** so the two images line up 1:1:

```bash
.claude/skills/design-vs-live/scripts/capture.sh http://localhost:3100/tasks <out>/tasks-live.png <frameWidth> <frameHeight>
```

Save to the session scratchpad (`<scratchpad>/design-vs-live/`). Stop the production server when you're done.

### 3. Get the Figma side

For each frame:
- `get_screenshot` with `maxDimension` = the larger of width/height (so it's 1:1) and download the PNG with curl. You compare against this.
- Exact values for anything that looks off. Screenshots alone miss 4px differences and "almost the same grey", so confirm each suspect with numbers. The cheap way is one read-only `use_figma` call that reads only the nodes you're unsure about (gap, padding, sizing mode, font size/weight); see "Step 0" in `references/figma-build.md`. Use `get_variable_defs` on a frame when a color is in question. Avoid `get_design_context` on whole screens: it returns a lot of code you don't need for a review.

Do steps 2 and 3 in parallel: the build takes a while.

### 4. Compare

Look at both images (Read the PNGs) and check against the exact values. Open the page's source (`app/(app)/<route>/page.tsx` and the components it uses) to confirm what the code does. A difference you can point to in code is worth much more than "looks slightly off".

Check four areas:

| Area | What to look for |
|---|---|
| Layout & spacing | Element positions, gaps, padding, widths/heights, alignment, order. Figma values that aren't on the 4px scale get rounded in code, so don't report a 1–2px difference that comes from rounding. |
| Colors & tokens | The fill/text color each element uses vs the Figma variable. Map the Figma variable to its `globals.css` token by the comment next to the token. Report the token names on both sides. |
| Typography | Size, weight, line height, letter spacing, font family. |
| Copy & content | Text that differs, elements missing or extra, wrong icon, different data. Placeholder data differences (a different client name from `lib/data.ts`) are low priority. Mention them once as a group, not one by one. |

For each difference record:
- `n`: number, in reading order (top-left to bottom-right)
- `area`: one of the four above
- `severity`: `high` (visible at a glance: wrong color, missing element, broken layout), `medium` (noticeable side by side: size/spacing off by ≥4px, weight), `low` (minor: copy nuance, 1-step spacing)
- `text`: one plain sentence, design value → live value, plus the likely fix location if you found it (`components/app/panel.tsx`)
- `x`, `y`: where to put the callout on the **live** screenshot, in frame pixels (the screenshots are 1:1, so read the position off the image). Put it **next to** the element (just past the end of a text line, in the gap beside a button, in the empty space a layout bug creates), not centered on it: a 32px marker on top of a label hides the very thing it points at.

When the same cause shows up on several screens (a shared component, a missing base font size), list it on each screen where it's visible, but word it the same way and name the shared fix, so the reader sees it's one fix, not five.

Some differences come from the Figma file, not the code (a component instance that doesn't stretch, cards that don't match each other). Report those too and say "Figma-side". The designer needs to know which side to fix.

The live screenshot is exactly as tall as the frame, so anything sized to the viewport (the sidebar, sticky footers) is laid out for that height. Keep that in mind before calling a position difference a bug.

Be honest about matches too. If a screen matches, say so; don't invent differences to fill the list. Aim for the differences a designer would actually flag. Ten sharp items beat thirty noisy ones.

### 5. Build the Figma page

Use `references/figma-build.md`. It has the ready scripts. In short:
1. One `use_figma` call creates the page `Design vs Live · <YYYY-MM-DD>` and moves it right after the page that holds the screens. If that page already exists from today, reuse it and add below what's there.
2. Build the first screen alone and check it, then build the rest in one call (the script loops over screens). Each block has: title, the **Design** column (a clone of the original frame, so it stays exact and inspectable), the **Live** column (a placeholder rectangle at frame size + numbered callouts), and the **Differences** list underneath. It returns the placeholder rectangle id.
3. `upload_assets` with `nodeIds` = the placeholder ids fills them with the live screenshots (POST each PNG with `Content-Type: image/png`).
4. Screenshot each block (`get_screenshot`, maxDimension 2000) and look at it. Check that the image filled the placeholder, no marker covers the text it points to, and no text is clipped. Move misplaced markers with one small `use_figma`; don't rebuild.

### 6. Report back

In chat, short:
- the link to the new page (`https://www.figma.com/design/<fileKey>/?node-id=<pageId>`)
- per screen: number of differences by severity, and the 1–3 most important ones in a sentence each
- anything you skipped or couldn't map

Don't change any code. This skill reports; fixing is a separate step the user can ask for.
