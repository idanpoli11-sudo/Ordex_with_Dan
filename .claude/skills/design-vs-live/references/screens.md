# Figma frame → Ordex route

Match by the frame name (case-insensitive, ignore prefixes like "Desktop /", "01 -", "v2"). If the name is ambiguous, look at the frame's heading text.

| Figma frame name contains | Route | Source |
|---|---|---|
| Home, Dashboard | `/` | `app/(app)/page.tsx` |
| Cases (list) | `/cases` | `app/(app)/cases/page.tsx` |
| Case (single case, has a case title/id like C-1063) | `/cases/<id>` | `app/(app)/cases/[id]/page.tsx` |
| Tasks | `/tasks` | `app/(app)/tasks/page.tsx` |
| Documents | `/documents` | `app/(app)/documents/page.tsx` |
| Clients | `/clients` | `app/(app)/clients/page.tsx` |
| Pricing | `/pricing` | `app/(marketing)/pricing/page.tsx` |

**Case page id:** read the case id or title shown in the Figma frame and find it in `lib/data.ts`. If the frame's case isn't in the data, use the first case and note that the content will differ.

**Skip without asking:** frames of local components ("Search · local components"), loose images/rectangles, and scratch frames with default names ("Frame 1"). List them as skipped in the report.

**States:** frames named like "Tasks / Empty" or "Cases – Filtered" show a state the route doesn't render by default. Compare them only if a URL can reach that state; otherwise list them as skipped ("needs a state the live page can't show yet").

If routes are added to the app, add them here.
