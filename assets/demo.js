/* One store for every demo on the page: four paired hosts, each with its own projects, sessions and scenario.
   The host on the left (notch, island, iMac, or a terminal on a host without a display) and the iPhone on the
   right are two views of this store. Neither keeps its own list of requests: an answer given in one view is an
   answer here, and the other view shows it. The host tabs and the iPhone's host picker are one switch: `setHost`.
   Each host keeps its own progress; the scenario of a host that is not shown waits. All data is fictional.

   UnibrowDemo.on(fn)                         every change arrives as fn({ type, … })
   UnibrowDemo.setHost(id, source)            show another host (source: rig | phone)
   UnibrowDemo.answer(key, how, source, x)    how: allow | always | deny | submit; source: notch | term | phone
   UnibrowDemo.send(session, text, source)    a message typed on the iPhone
   UnibrowDemo.newSession(project, text)      start a session from the iPhone, in a project the host knows
   UnibrowDemo.takeOver(session)              move a terminal session to the iPhone
   UnibrowDemo.openOnHost(id)                 hand a session back to the host: it continues in Terminal
   UnibrowDemo.play(n)                        play step n of the story (1 to 6) on the host shown
   UnibrowDemo.restart()                      the shown host's scenario from its first request */
window.UnibrowDemo = (() => {
  'use strict';

  // A step's lines: '+' added, '-' removed, ' ' unchanged. The counts on the row are counted from these.
  const rows = text => text.split('\n').map(l => [l[0] === '+' ? 'add' : l[0] === '-' ? 'rm' : 'ctx', l.slice(1)]);
  const read = (path, out) => ({ tool: 'Read', path, out: out.split('\n') });
  const edit = (path, diff, tool) => ({ tool: tool || 'Edit', path, diff: rows(diff) });
  const bash = (cmd, out, say) => ({ tool: 'Bash', cmd, say, out: out.split('\n') });
  const find = (pattern, path, out) => ({ tool: 'Grep', pattern, path, out: out.split('\n') });

  const sneaky = 'pip install reque​sts';
  const YES3 = ['Yes', 'Yes, and don’t ask again', 'No'], EDIT3 = ['Yes', 'Yes, allow all edits this session', 'No'];

  // ---------- The four hosts. Models: the latest released ones on 2026-12-07 (see the report for the sources). ----------
  const HOSTS = [
    { id: 'mbp', device: 'macbook', name: 'MacBook Pro M6', model: 'MacBook Pro', chip: 'M6', glyph: 'laptop', paired: '28 Nov 2026',
      projects: [{ id: 'payments-api', forge: true, time: 'just now' }, { id: 'aurora-web', forge: false, time: 'just now' }, { id: 'ml-pipeline', forge: true, time: '2 min ago' },
        { id: 'docs-site', forge: false, time: '3 d ago', path: '~/Developer/docs-site' }],
      earlier: { 'payments-api': ['🚦', 'Rate limiter for refunds', '25 Nov', 'Done: refunds now share the limiter with payouts.'],
        'aurora-web': ['🧭', 'Dashboard filters', '2 Dec', 'The filters keep their state in the URL now.'],
        'ml-pipeline': ['🧪', 'Fix the flaky eval test', '30 Nov', 'Done: the test waits for the cache to warm up.'],
        'docs-site': ['📚', 'Move the guides to MDX', '4 Dec', 'Done: 23 guides moved, links checked.'] },
      fresh: { project: 'aurora-web', title: 'Add a dark theme to the charts', emoji: '🌗', text: 'Add a dark theme to the charts',
        reply: 'I’ll add a dark palette to the theme file, then switch the charts over to it.', next: 'Keep the light theme as the default' },
      takeover: 'ml-pipeline',
      sessions: {
        'payments-api': { title: 'Add VAT fields to invoices', emoji: '🧾', app: 'Terminal', branch: 'main', path: '~/Developer/payments-api', sid: 'a3f1',
          prompt: 'add VAT fields to invoices', intro: 'I’ll add the fields to the invoice model, write the migration, then run it on staging.',
          steps: [read('src/invoices/model.ts', 'export interface Invoice {\n  id: string;\n  customerId: string;\n  lines: InvoiceLine[];\n  currency: Currency;\n  total: Money;\n  issuedAt: Date;\n}'),
            edit('src/invoices/model.ts', '   lines: InvoiceLine[];\n   currency: Currency;\n-  total: Money;\n-  issuedAt: Date;\n+  net: Money;\n+  vatRate: VatRate;\n+  vat: Money;\n+  total: Money;\n+  issuedAt: Date;\n+  vatNumber?: string;\n+}\n+\n+export interface VatRate {\n+  country: string;\n+  percent: number;\n+  reverseCharge: boolean;\n }'),
            edit('db/migrations/0042_vat_fields.sql', '+ALTER TABLE invoices\n+  ADD COLUMN net_cents BIGINT,\n+  ADD COLUMN vat_cents BIGINT,\n+  ADD COLUMN vat_percent NUMERIC(5, 2),\n+  ADD COLUMN vat_country CHAR(2),\n+  ADD COLUMN vat_number TEXT,\n+  ADD COLUMN reverse_charge BOOLEAN NOT NULL DEFAULT FALSE;\n+\n+UPDATE invoices SET net_cents = total_cents, vat_cents = 0;', 'Write')],
          mid: 'The fields are in the model and the migration is written. Next I want to run it on staging.',
          next: 'Also add the VAT fields to the invoice PDF', reply: 'On it. I’ll add the two fields to the PDF template and run the invoice tests again.',
          feed: ['● Read src/invoices/model.ts', '● Search(pattern: "vat_rate")', '● Update(src/invoices/totals.ts)', '● Bash(npm test -- invoices)', '● Read migrations/0042_vat.sql', '● Bash(git diff --stat)'] },
        'aurora-web': { title: 'Dashboard charts', emoji: '📊', app: 'Ghostty', branch: 'feature/charts', path: '~/Developer/aurora-web', sid: 'e91b',
          prompt: 'build the dashboard charts', intro: 'I’ll start with the line chart, then the legend and the filters.',
          steps: [read('src/charts/index.ts', 'export { LineChart } from \'./LineChart\';\nexport { Legend } from \'./Legend\';\nexport { useSeries } from \'./useSeries\';\nexport type { Series, Point } from \'./types\';'),
            edit('src/charts/Legend.tsx', ' export function Legend({ series }: Props) {\n-  return <ul>{series.map(s => <li>{s.name}</li>)}</ul>;\n-}\n+  const [hidden, setHidden] = useState<Set<string>>(new Set());\n+  const toggle = (id: string) => {\n+    const next = new Set(hidden);\n+    if (next.has(id)) next.delete(id); else next.add(id);\n+    setHidden(next);\n+  };\n+  return (\n+    <ul className="legend">\n+      {series.map(s => (\n+        <li key={s.id}>\n+          <button aria-pressed={!hidden.has(s.id)} onClick={() => toggle(s.id)}>\n+            <i style={{ background: s.color }} /> {s.name}\n+          </button>\n+        </li>\n+      ))}\n+    </ul>);\n+}\n \n-type Props = { series: Series[] };\n-export default Legend;\n+type Props = { series: Series[] };')],
          mid: 'The legend is in place. Next is the line chart itself.',
          next: 'Use the brand colours for the series', reply: 'Will do. I’ll take the colours from the theme file and apply them to every series.',
          feed: ['● Read src/charts/index.ts', '● Read src/charts/LineChart.tsx', '● Search(pattern: "useMemo")', '● Update(src/charts/Legend.tsx)', '● Bash(npm run typecheck)', '● Bash(npm test -- charts)'] },
        'ml-pipeline': { title: 'Speed up the evaluator', emoji: '⚡', app: 'Cursor', branch: 'perf/eval', path: '~/Developer/ml-pipeline', sid: 'b40d',
          prompt: 'speed up the evaluator', intro: 'I’ll measure the evaluator first, then look at caching and batching.',
          steps: [read('eval/runner.py', 'def run(sample: Sample) -> Report:\n    docs = load(sample)\n    vectors = [embed(d) for d in docs]\n    scores = [judge(v) for v in vectors]\n    return Report(sample, scores)'),
            bash('pytest eval -q', 'eval/test_runner.py ........\neval/test_cache.py ....\neval/test_batching.py ......\neval/test_judge.py .........\neval/test_report.py ...\n\n---------- slowest 5 durations ----------\n41.20s call eval/test_runner.py::test_1k_sample\n12.84s call eval/test_judge.py::test_long_documents\n3.02s call eval/test_cache.py::test_cold_start\n1.11s call eval/test_batching.py::test_groups_of_32\n0.48s call eval/test_report.py::test_totals\n\n30 passed in 61.37s\nembed() calls: 1,000 · cache hits: 0\njudge() calls: 1,000 · batches: 1,000')],
          mid: 'The evaluator spends most of its time on embeddings. I’ll write a plan before changing anything.',
          next: 'Run it on the 1k sample when you are done', reply: 'Sure. When the changes are in, I’ll run the 1k sample and report the time.',
          feed: ['● Read eval/runner.py', '● Search(pattern: "embed(")', '● Read eval/cache.py', '● Bash(pytest eval -q)', '● Update(eval/batching.py)', '● Bash(python -m eval --sample 1k)'] }
      },
      requests: {
        bash: { kind: 'command', project: 'payments-api', tool: 'Bash', title: 'Run outside the sandbox?', live: 'Claude Code asks to run a command',
          body: 'npm run db:migrate -- --env staging && \\\n  npm run db:seed -- --only vat_rates && \\\n  npm test -- invoices && \\\n  git status --short',
          caption: 'Apply the VAT migration on staging, then run the tests', rule: 'npm run db:migrate *', allow: ['npm run *', 'npm test -- invoices'], outside: true, age: 12,
          call: '● Bash(npm run db:migrate -- --env staging && …)', ask: 'Do you want to proceed?', choices: YES3,
          yes: '  ⎿ Migrated staging · 14 tests pass', done: 'Ran the migration on staging',
          out: 'Applying 0042_vat_fields… done\nSeeding vat_rates… 27 rows\n\nPASS src/invoices/totals.test.ts\nPASS src/invoices/model.test.ts\nTests: 14 passed, 14 total\n M src/invoices/model.ts\n?? db/migrations/0042_vat_fields.sql' },
        edit: { kind: 'edit', project: 'aurora-web', tool: 'Edit', title: 'Allow Edit?', live: 'Claude Code asks to use Edit',
          body: 'src/charts/LineChart.tsx', rule: 'Edit in src/charts', agent: 'ui-reviewer', task: 'Review the chart components', age: 3,
          rm: 'const data = useMemo(() => rows, [rows]);', add: 'const data = useMemo(() => rows.filter(r => r.vat != null), [rows]);',
          call: '● Update(src/charts/LineChart.tsx)', ask: 'Do you want to make this edit?', choices: EDIT3,
          yes: '  ⎿ Updated with 1 addition and 1 removal', done: 'Edited LineChart.tsx' },
        question: { kind: 'question', project: 'aurora-web', title: 'Claude Code asks', live: 'Claude Code has a question', header: 'Charts',
          q: 'Which chart library should the dashboard use?', options: [['Recharts', 'Simple, widely used'], ['visx', 'Low-level, built on D3']],
          call: null, ask: 'Which chart library should the dashboard use?', choices: ['Recharts', 'visx', 'Type something'] },
        hidden: { kind: 'command', project: 'ml-pipeline', tool: 'Bash', title: 'Run this command?', live: 'Claude Code asks to run a command',
          body: sneaky, caption: 'Install the HTTP client', hiddenChars: true,
          call: '● Bash(pip install reque\\u{200B}sts)', ask: 'Do you want to proceed?', choices: YES3,
          yes: '  ⎿ Successfully installed', done: 'Ran pip install', out: 'Collecting requests\nSuccessfully installed' },
        plan: { kind: 'plan', project: 'ml-pipeline', tool: 'Plan', title: 'Approve the plan?', live: 'Claude Code has a plan to review',
          body: '# Speed up the evaluator\n1. Cache embeddings by document hash\n2. Batch model calls in groups of 32\n3. Add a retry budget for timeouts\n4. Compare run time on the 1k sample',
          caption: 'Approve the plan and start coding',
          pre: '> plan how to speed up the evaluator', call: '● Plan: Speed up the evaluator', ask: 'Ready to code?', choices: ['Yes', 'No, keep planning'],
          yes: '  ⎿ Plan approved', done: 'Plan approved' }
      },
      // In the first half minute: a command outside the sandbox, a diff and a plan waiting together, an update in blue.
      script: [{ add: 'bash', step: 1 }, { phone: 'bash', step: 2 }, { add: 'edit' }, { add: 'plan' }, { host: 'edit', step: 3 }, { update: 'aurora-web', text: 'The legend is in. Two agents are writing the chart tests now.', phrase: '2 agents still working', agents: [['test-writer', 'Line chart tests', 95], ['general-purpose', 'Legend snapshot tests', 40]] }, { phone: 'plan' },
        { fresh: 1, step: 4 }, { takeover: 1, step: 5 }, { open: 1, step: 6 },
        { add: 'hidden' }, { add: 'question' }, { host: 'hidden', how: 'deny' }, { phone: 'question', pick: 1 },
        { finish: 'aurora-web', text: 'The line chart, the legend and the filters are in. 18 tests pass.' },
        { fail: 'payments-api', headline: 'Session stopped: Rate limit reached', text: 'Wait for the limit to reset, then continue.', details: 'rate_limit_error\nThis request would exceed your rate limit.' }] },

    { id: 'oled', device: 'island', name: 'MacBook Pro M5 Max', model: 'MacBook Pro', chip: 'M5 Max', glyph: 'laptopisland', paired: '9 Nov 2026',
      projects: [{ id: 'trail-ios', forge: true, time: 'just now' }, { id: 'trail-api', forge: true, time: 'just now' }, { id: 'design-tokens', forge: false, time: '6 min ago' }],
      earlier: { 'trail-ios': ['🧭', 'Compass on the map screen', '3 Dec', 'Done: the compass follows the heading and hides when north is up.'],
        'trail-api': ['🔑', 'Rotate the signing keys', '1 Dec', 'Done: both keys are accepted for 7 days.'],
        'design-tokens': ['🌈', 'Rename the colour ramps', '27 Nov', 'Done: 9 ramps renamed, the old names stay as aliases.'] },
      fresh: { project: 'trail-ios', title: 'Fix the trail card on small screens', emoji: '📱', text: 'Fix the trail card on small screens',
        reply: 'I’ll check the card at the smallest width first, then fix the title that gets cut.', next: 'Check it with the largest text size too' },
      takeover: 'design-tokens',
      sessions: {
        'trail-ios': { title: 'Offline maps for saved trails', emoji: '🗺️', app: 'Terminal', branch: 'release/2.4', path: '~/Developer/trail-ios', sid: '7c2e',
          prompt: 'make saved trails work offline', intro: 'I’ll look at how tiles are loaded today, then add a store for the downloaded ones.',
          steps: [find('MKTileOverlay', 'Trail/Map', 'Trail/Map/TrailMapView.swift:31\nTrail/Map/TileSource.swift:8\nTrail/Map/TileSource.swift:44'),
            edit('Trail/Map/TileStore.swift', '+import Foundation\n+\n+actor TileStore {\n+    private let folder: URL\n+\n+    init(folder: URL) { self.folder = folder }\n+\n+    func tile(_ path: TilePath) -> Data? {\n+        try? Data(contentsOf: folder.appending(path: path.file))\n+    }\n+\n+    func save(_ data: Data, for path: TilePath) throws {\n+        try data.write(to: folder.appending(path: path.file), options: .atomic)\n+    }\n+}', 'Write')],
          mid: 'There is a store for tiles now. Next I want to run the tests on the simulator.',
          next: 'Show the size of the download before it starts', reply: 'Good idea. I’ll add the size to the download button and ask before anything over 200 MB.',
          feed: ['● Search(pattern: "MKTileOverlay")', '● Read Trail/Map/TileSource.swift', '● Write(Trail/Map/TileStore.swift)', '● Update(Trail/Map/TileSource.swift)', '● Bash(swift build)', '● Read Trail/Saved/SavedTrail.swift'] },
        'trail-api': { title: 'Paginate the trails endpoint', emoji: '📜', app: 'Ghostty', branch: 'main', path: '~/Developer/trail-api', sid: '19ad',
          prompt: 'paginate GET /trails', intro: 'I’ll use a cursor, not page numbers, so new trails do not shift the pages.',
          steps: [read('src/routes/trails.ts', 'router.get(\'/trails\', async (req, res) => {\n  const trails = await db.trails.findMany({ orderBy: { id: \'asc\' } });\n  res.json(trails);\n});'),
            edit('src/routes/trails.ts', ' router.get(\'/trails\', async (req, res) => {\n-  const trails = await db.trails.findMany({ orderBy: { id: \'asc\' } });\n-  res.json(trails);\n+  const limit = Math.min(Number(req.query.limit) || 50, 200);\n+  const after = decodeCursor(req.query.cursor);\n+  const trails = await db.trails.findMany({\n+    where: after ? { id: { gt: after } } : undefined,\n+    orderBy: { id: \'asc\' },\n+    take: limit + 1,\n+  });\n+  res.json(page(trails, limit));\n });')],
          mid: 'The route takes a cursor now. The cursor helpers still need a file of their own.',
          next: 'Add the total count to the response', reply: 'I’ll add it as a header, so the list itself stays an array.',
          feed: ['● Read src/routes/trails.ts', '● Update(src/routes/trails.ts)', '● Search(pattern: "findMany")', '● Bash(npm run typecheck)', '● Read test/trails.test.ts', '● Bash(npm test -- trails)'] },
        'design-tokens': { title: 'Export tokens to Swift', emoji: '🎨', app: 'Cursor', branch: 'feat/swift-export', path: '~/Developer/design-tokens', sid: 'd05f',
          prompt: 'export the colour tokens for the iOS app', intro: 'I’ll read the token file, then write an exporter next to the CSS one.',
          steps: [read('tokens/color.json', '{\n  "ember": { "500": "#F89A22", "600": "#E07F0A" },\n  "ink": { "900": "#14110F", "700": "#3A332D" },\n  "moss": { "500": "#30D158" }\n}'),
            bash('node build.js --target css', 'tokens/color.json → dist/tokens.css\n18 colours, 6 ramps\ndone in 0.4s', 'Build the CSS tokens')],
          mid: 'The CSS export works. Before I write the Swift one I need to know which format the app wants.',
          next: 'Export the spacing tokens too', reply: 'Will do. Spacing goes into the same file as a small enum.',
          feed: ['● Read tokens/color.json', '● Read build.js', '● Bash(node build.js --target css)', '● Search(pattern: "exporters")', '● Read exporters/css.js', '● Bash(git status --short)'] }
      },
      requests: {
        'o-test': { kind: 'command', project: 'trail-ios', tool: 'Bash', title: 'Run this command?', live: 'Claude Code asks to run a command',
          body: 'xcodebuild test -scheme Trail \\\n  -destination \'platform=iOS Simulator,name=iPhone 18 Pro\'', caption: 'Run the unit tests on the simulator', rule: 'xcodebuild test *', age: 8,
          call: '● Bash(xcodebuild test -scheme Trail …)', ask: 'Do you want to proceed?', choices: YES3,
          yes: '  ⎿ Test Succeeded · 212 tests', done: 'Ran the tests', out: 'Test Suite \'All tests\' passed.\nExecuted 212 tests, with 0 failures in 38.412 seconds\n** TEST SUCCEEDED **' },
        'o-write': { kind: 'edit', project: 'trail-api', tool: 'Write', title: 'Allow Write?', live: 'Claude Code asks to use Write',
          body: 'src/routes/cursor.ts', rule: 'Write in src/routes', age: 2,
          content: 'export const encodeCursor = (id: number) =>\n  Buffer.from(String(id)).toString(\'base64url\');\n\nexport const decodeCursor = (cursor?: string) =>\n  cursor ? Number(Buffer.from(cursor, \'base64url\').toString()) : undefined;',
          call: '● Write(src/routes/cursor.ts)', ask: 'Do you want to create cursor.ts?', choices: EDIT3,
          yes: '  ⎿ Wrote 5 lines to src/routes/cursor.ts', done: 'Wrote cursor.ts' },
        'o-q': { kind: 'question', project: 'design-tokens', title: 'Claude Code asks', live: 'Claude Code has a question', header: 'Format',
          q: 'Which format should the Swift colours use?', options: [['Asset catalog', 'Colours live in Assets.xcassets'], ['Swift constants', 'A generated Color extension']],
          call: null, ask: 'Which format should the Swift colours use?', choices: ['Asset catalog', 'Swift constants', 'Type something'] },
        'o-fetch': { kind: 'fetch', project: 'trail-api', tool: 'WebFetch', title: 'Allow WebFetch?', live: 'Claude Code asks to use WebFetch',
          body: 'https://www.rfc-editor.org/rfc/rfc8288', prompt: 'How does the Link header mark the next page?', rule: 'WebFetch on rfc-editor.org',
          call: '● Fetch(https://www.rfc-editor.org/rfc/rfc8288)', ask: 'Do you want to allow Claude to fetch this content?', choices: ['Yes', 'Yes, and don’t ask again for www.rfc-editor.org', 'No'],
          yes: '  ⎿ Received 71.4KB (200 OK)', done: 'Opened www.rfc-editor.org', out: 'Link: <https://api.example.org/trails?cursor=NDI>; rel="next"\nThe "next" relation marks the next page of a series.' },
        'o-plan': { kind: 'plan', project: 'trail-ios', tool: 'Plan', title: 'Approve the plan?', live: 'Claude Code has a plan to review',
          body: '# Offline maps\n1. Download the tiles of a saved trail\n2. Keep them in the app’s own folder\n3. Show an offline badge on the trail card\n4. Remove tiles not opened for 30 days',
          caption: 'Approve the plan and start coding',
          pre: '> plan the offline maps', call: '● Plan: Offline maps', ask: 'Ready to code?', choices: ['Yes', 'No, keep planning'],
          yes: '  ⎿ Plan approved', done: 'Plan approved' }
      },
      // In the first half minute: a web page to fetch, a new file and a question waiting together, a session finished in green.
      script: [{ add: 'o-fetch', step: 1 }, { phone: 'o-fetch', step: 2 }, { add: 'o-write' }, { add: 'o-q' }, { host: 'o-q', pick: 1, step: 3 }, { phone: 'o-write' },
        { finish: 'trail-api', text: 'GET /trails takes a cursor and a limit now. 31 tests pass.' },
        { fresh: 1, step: 4 }, { takeover: 1, step: 5 }, { open: 1, step: 6 },
        { add: 'o-test' }, { host: 'o-test' }, { add: 'o-plan' }, { phone: 'o-plan' },
        { update: 'trail-ios', text: 'The plan is approved. Two agents write the tile download and its tests. The app builds in the background.', phrase: '2 agents and 1 background task still working', agents: [['general-purpose', 'Offline tile download', 130], ['test-writer', 'Tile download tests', 50]],
          tasks: [['Bash', 'Build the app for the simulator', 40, 'xcodebuild -scheme Trail -sdk iphonesimulator build']] },
        { fail: 'design-tokens', headline: 'Session stopped: Rate limit reached', text: 'Wait for the limit to reset, then continue.', details: 'rate_limit_error\nThis request would exceed your rate limit.' }] },

    { id: 'imac', device: 'imac', name: 'iMac M6', model: 'iMac', chip: 'M6', glyph: 'imac', paired: '14 Nov 2026',
      projects: [{ id: 'ledger-core', forge: true, time: 'just now' }, { id: 'ledger-web', forge: false, time: '1 min ago' }, { id: 'ledger-docs', forge: false, time: '2 w ago', path: '~/Work/ledger-docs' }],
      earlier: { 'ledger-core': ['🧮', 'Round half to even everywhere', '20 Nov', 'Done: one rounding function, 41 call sites moved to it.'],
        'ledger-web': ['🧾', 'Invoice form validation', '18 Nov', 'Done: every field says what is wrong with it.'],
        'ledger-docs': ['📓', 'Write the upgrade guide', '22 Nov', 'Done: the guide covers 3.x to 4.0.'] },
      fresh: { project: 'ledger-core', title: 'List the any-casts that are left', emoji: '🔎', text: 'List the any-casts that are left',
        reply: 'I’ll search both packages and group what I find by file.', next: 'Sort them by how often the file changes' },
      takeover: 'ledger-web',
      sessions: {
        'ledger-core': { title: 'Turn on strict types', emoji: '🧱', app: 'Terminal', branch: 'refactor/strict', path: '~/Work/ledger-core', sid: '4b8a',
          prompt: 'turn on strict mode and fix what breaks, money first', intro: 'This is a long one. I’ll turn it on, count the errors, and go package by package.',
          steps: [bash('npx tsc --noEmit -p . --strict', 'src/money/amount.ts(12,21): error TS7006: Parameter \'a\' implicitly has an \'any\' type.\nsrc/money/amount.ts(12,24): error TS7006: Parameter \'b\' implicitly has an \'any\' type.\nsrc/money/amount.ts(19,10): error TS2532: Object is possibly \'undefined\'.\nsrc/money/currency.ts(8,3): error TS2322: Type \'string\' is not assignable to type \'Currency\'.\nsrc/money/currency.ts(31,14): error TS7006: Parameter \'code\' implicitly has an \'any\' type.\nsrc/money/rounding.ts(5,17): error TS7006: Parameter \'value\' implicitly has an \'any\' type.\nsrc/money/rounding.ts(5,24): error TS7006: Parameter \'places\' implicitly has an \'any\' type.\nsrc/ledger/entry.ts(14,5): error TS2531: Object is possibly \'null\'.\nsrc/ledger/entry.ts(22,12): error TS7006: Parameter \'e\' implicitly has an \'any\' type.\nsrc/ledger/entry.ts(40,9): error TS2345: Argument of type \'unknown\' is not assignable.\nsrc/ledger/journal.ts(9,18): error TS7006: Parameter \'entries\' implicitly has an \'any\' type.\nsrc/ledger/journal.ts(27,7): error TS2532: Object is possibly \'undefined\'.\nsrc/ledger/journal.ts(33,20): error TS7006: Parameter \'id\' implicitly has an \'any\' type.\nsrc/ledger/period.ts(6,16): error TS7006: Parameter \'from\' implicitly has an \'any\' type.\nsrc/ledger/period.ts(6,22): error TS7006: Parameter \'to\' implicitly has an \'any\' type.\n\nFound 214 errors in 38 files.', 'Count the strict-mode errors'),
            edit('tsconfig.json', '   "compilerOptions": {\n     "target": "ES2022",\n-    "strict": false,\n-    "noImplicitAny": false\n+    "strict": true,\n+    "noUncheckedIndexedAccess": true\n   }')],
          mid: 'Strict mode is on: 214 errors in 38 files. Here is how I would go through them.',
          next: 'Leave the generated files alone', reply: 'Understood. I’ll exclude src/generated in tsconfig and not touch it.',
          feed: ['● Bash(npx tsc --noEmit -p . --strict)', '● Update(tsconfig.json)', '● Read src/money/amount.ts', '● Update(src/money/currency.ts)', '● Update(src/money/rounding.ts)', '● Bash(npm test -- money)'] },
        'ledger-web': { title: 'Fix the type errors in forms', emoji: '🧩', app: 'Ghostty', branch: 'refactor/strict', path: '~/Work/ledger-web', sid: 'f6d3',
          prompt: 'fix the type errors in src/forms', intro: 'I’ll start with the invoice form: most of the errors come from it.',
          steps: [read('src/forms/InvoiceForm.tsx', 'export function InvoiceForm({ invoice, onSave }) {\n  const [draft, setDraft] = useState(invoice);\n  const set = (key, value) => setDraft({ ...draft, [key]: value });\n  return <form onSubmit={() => onSave(draft)}>{fields(draft, set)}</form>;\n}'),
            edit('src/forms/fields.ts', '-export function fields(draft, set) {\n+export function fields(draft: InvoiceDraft, set: Setter<InvoiceDraft>) {\n   return FIELDS.map(f => field(f, draft[f.key], v => set(f.key, v)));\n }\n+\n+export type Setter<T> = <K extends keyof T>(key: K, value: T[K]) => void;')],
          mid: 'fields.ts is typed. The form itself is next, and then the date picker.',
          next: 'Keep the public props of the form as they are', reply: 'Yes. Only the types change; the props stay the same.',
          feed: ['● Read src/forms/InvoiceForm.tsx', '● Update(src/forms/fields.ts)', '● Search(pattern: ": any")', '● Read src/forms/DatePicker.tsx', '● Bash(npm run typecheck)', '● Update(src/forms/validate.ts)'] }
      },
      requests: {
        'i-plan': { kind: 'plan', project: 'ledger-core', tool: 'Plan', title: 'Approve the plan?', live: 'Claude Code has a plan to review', age: 20,
          body: '# Strict types, package by package\n1. Fix the 214 errors in ledger-core, money first\n2. Turn strict mode on in ledger-web\n3. Type the forms and the date picker\n4. Remove the any-casts added on the way',
          caption: 'Approve the plan and start coding',
          pre: '> plan the strict-mode refactor', call: '● Plan: Strict types, package by package', ask: 'Ready to code?', choices: ['Yes', 'No, keep planning'],
          yes: '  ⎿ Plan approved', done: 'Plan approved' },
        'i-edit': { kind: 'edit', project: 'ledger-core', tool: 'Edit', title: 'Allow Edit?', live: 'Claude Code asks to use Edit',
          body: 'src/money/amount.ts', rule: 'Edit in src/money',
          rm: 'export function add(a, b) {', add: 'export function add(a: Amount, b: Amount): Amount {',
          call: '● Update(src/money/amount.ts)', ask: 'Do you want to make this edit?', choices: EDIT3,
          yes: '  ⎿ Updated with 1 addition and 1 removal', done: 'Edited amount.ts' },
        'i-mv': { kind: 'command', project: 'ledger-core', tool: 'Bash', title: 'Run this command?', live: 'Claude Code asks to run a command',
          body: 'git mv src/utils src/shared && \\\n  npm run typecheck', caption: 'Rename utils to shared, then check the types', rule: 'git mv *', allow: ['git mv *', 'npm run *'],
          call: '● Bash(git mv src/utils src/shared && …)', ask: 'Do you want to proceed?', choices: YES3,
          yes: '  ⎿ 38 files renamed · 0 type errors', done: 'Renamed utils to shared', out: '> ledger-core@4.0.0 typecheck\n> tsc --noEmit\n\nFound 0 errors.' },
        'i-q': { kind: 'question', project: 'ledger-web', title: 'Claude Code asks', live: 'Claude Code has a question', header: 'Date picker',
          q: 'The date picker has no types. What should I do?', options: [['Write the types', 'A d.ts file in this repo'], ['Replace it', 'Use the browser’s date input']],
          call: null, ask: 'The date picker has no types. What should I do?', choices: ['Write the types', 'Replace it', 'Type something'] },
        'i-fetch': { kind: 'fetch', project: 'ledger-web', tool: 'WebFetch', title: 'Allow WebFetch?', live: 'Claude Code asks to use WebFetch',
          body: 'https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input/date', prompt: 'Which attributes limit the dates a person can pick?', rule: 'WebFetch on developer.mozilla.org',
          call: '● Fetch(https://developer.mozilla.org/en-US/docs/Web/HTML/Element/input/date)', ask: 'Do you want to allow Claude to fetch this content?', choices: ['Yes', 'Yes, and don’t ask again for developer.mozilla.org', 'No'],
          yes: '  ⎿ Received 48.2KB (200 OK)', done: 'Opened developer.mozilla.org', out: 'min and max limit the dates a person can pick.\nThe value is always formatted yyyy-mm-dd.' },
        'i-edit2': { kind: 'edit', project: 'ledger-web', tool: 'Edit', title: 'Allow Edit?', live: 'Claude Code asks to use Edit',
          body: 'src/forms/InvoiceForm.tsx', rule: 'Edit in src/forms',
          rm: 'export function InvoiceForm({ invoice, onSave }) {', add: 'export function InvoiceForm({ invoice, onSave }: InvoiceFormProps) {',
          call: '● Update(src/forms/InvoiceForm.tsx)', ask: 'Do you want to make this edit?', choices: EDIT3,
          yes: '  ⎿ Updated with 1 addition and 1 removal', done: 'Edited InvoiceForm.tsx' }
      },
      // In the first half minute: a plan, a diff and a question waiting together, three agents at work in blue.
      script: [{ add: 'i-plan', step: 1 }, { phone: 'i-plan', step: 2 }, { add: 'i-edit' }, { add: 'i-q' }, { host: 'i-edit', how: 'always', step: 3 }, { update: 'ledger-core', text: 'The money package is typed. Three agents take the other packages, one each.', phrase: '3 agents still working', agents: [['general-purpose', 'Type the accounts package', 150], ['general-purpose #2', 'Type the invoices package', 140, 'waiting on 1 shell'], ['general-purpose #3', 'Type the reports package', 130]] }, { phone: 'i-q', pick: 1 },
        { fresh: 1, step: 4 }, { takeover: 1, step: 5 }, { open: 1, step: 6 },
        { add: 'i-fetch' }, { host: 'i-fetch' }, { add: 'i-mv' }, { add: 'i-edit2' }, { phone: 'i-mv' }, { host: 'i-edit2' },
        { finish: 'ledger-core', text: 'ledger-core compiles in strict mode: 214 errors fixed, 0 left.' },
        { fail: 'ledger-web', headline: 'Session stopped: Rate limit reached', text: 'Wait for the limit to reset, then continue.', details: 'rate_limit_error\nThis request would exceed your rate limit.' }] },

    { id: 'mini', device: 'headless', name: 'Mac mini M6', model: 'Mac mini', chip: 'M6', glyph: 'mini', paired: '2 Dec 2026',
      projects: [{ id: 'nightly-etl', forge: true, time: 'just now' }, { id: 'ci-runner', forge: true, time: '4 min ago' }, { id: 'backups', forge: false, time: '9 min ago' }],
      earlier: { 'nightly-etl': ['🌙', 'Why did last night’s run take 3 hours?', '5 Dec', 'One model scanned the whole orders table. It reads only new rows now.'],
        'ci-runner': ['🏃', 'Add a second runner', '29 Nov', 'Done: runner-2 is registered and takes the iOS jobs.'],
        'backups': ['💾', 'Test a restore', '1 Dec', 'Done: restored last Sunday’s snapshot into a scratch folder, 0 differences.'] },
      fresh: { project: 'ci-runner', title: 'Why is the queue so long?', emoji: '⏳', text: 'Why is the queue so long?',
        reply: 'I’ll look at the last 50 jobs and at what each runner is doing right now.', next: 'Tell me which job waits the longest' },
      takeover: 'ci-runner',
      sessions: {
        'nightly-etl': { title: 'Rebuild the orders models', emoji: '🌙', app: 'Terminal', branch: 'main', path: '~/jobs/nightly-etl', sid: '2e90',
          prompt: 'the orders models are stale, rebuild them', intro: 'I’ll check what changed upstream first, then rebuild only what depends on it.',
          steps: [bash('dbt ls --select orders+', 'staging.stg_orders\nstaging.stg_order_lines\nmarts.orders\nmarts.orders_daily\nmarts.orders_by_country\nmarts.revenue\nmarts.revenue_daily\nmarts.refunds\nmarts.customers_orders\nmarts.cohorts\nreports.weekly_orders\nreports.weekly_revenue\nreports.finance_export\nreports.ops_dashboard', 'List the models that depend on orders'),
            read('models/marts/orders.sql', 'select\n  o.id,\n  o.customer_id,\n  o.placed_at,\n  sum(l.amount_cents) as total_cents\nfrom {{ ref(\'stg_orders\') }} o\njoin {{ ref(\'stg_order_lines\') }} l on l.order_id = o.id\ngroup by 1, 2, 3')],
          mid: '14 models depend on orders. Rebuilding them writes to production, so I am asking first.',
          next: 'Post the row counts when it is done', reply: 'Will do. I’ll compare the counts with yesterday’s and post both.',
          feed: ['● Bash(dbt ls --select orders+)', '● Read models/marts/orders.sql', '● Bash(dbt compile --select orders)', '● Read target/run_results.json'] },
        'ci-runner': { title: 'Move the tests to this runner', emoji: '🤖', app: 'Terminal', branch: 'ci/self-hosted', path: '~/jobs/ci-runner', sid: '8d17',
          prompt: 'run the test workflow on this machine', intro: 'I’ll check that the runner is registered, then point the workflow at it.',
          steps: [bash('./run.sh --check', '√ Connected to GitHub\n√ Runner registered: mini-m6\n√ Labels: self-hosted, macOS, ARM64', 'Check the runner'),
            read('.github/workflows/test.yml', 'name: test\non: [push, pull_request]\njobs:\n  test:\n    runs-on: macos-latest\n    steps:\n      - uses: actions/checkout@v5\n      - run: make test')],
          mid: 'The runner is registered. The workflow needs one line changed.',
          next: 'Keep the hosted runner for pull requests from forks', reply: 'Right. Forks stay on the hosted runner; everything else runs here.',
          feed: ['● Bash(./run.sh --check)', '● Read .github/workflows/test.yml', '● Search(pattern: "runs-on")', '● Bash(git status --short)'] },
        'backups': { title: 'Free up the backup disk', emoji: '🧹', app: 'Terminal', branch: 'main', path: '~/jobs/backups', sid: 'c3a5',
          prompt: 'the backup disk is almost full, sort it out', intro: 'I’ll measure what takes the space before I remove anything.',
          steps: [bash('du -sh /Volumes/Backup/*', '412G\t/Volumes/Backup/snapshots\n118G\t/Volumes/Backup/build-caches\n 64G\t/Volumes/Backup/projects\n 12G\t/Volumes/Backup/databases', 'Measure the backup disk')],
          mid: 'Snapshots take 412 GB and build caches 118 GB. The disk is 91 % full.',
          next: 'Never remove the database dumps', reply: 'Noted. The databases folder is left out of every clean-up.',
          feed: ['● Bash(du -sh /Volumes/Backup/*)', '● Read backup.sh', '● Bash(df -h /Volumes/Backup)', '● Read retention.yml'] }
      },
      requests: {
        'm-dbt': { kind: 'command', project: 'nightly-etl', tool: 'Bash', title: 'Run outside the sandbox?', live: 'Claude Code asks to run a command',
          body: 'dbt run --select orders+ --target prod', caption: 'Rebuild the orders models in production', rule: 'dbt run *', outside: true, age: 15,
          call: '● Bash(dbt run --select orders+ --target prod)', ask: 'Do you want to proceed?', choices: YES3,
          yes: '  ⎿ Completed 14 models · 0 errors', done: 'Rebuilt the orders models', out: '14 of 14 OK created sql table model marts.cohorts\nFinished running 14 table models in 3 minutes 41 seconds.\nDone. PASS=14 WARN=0 ERROR=0 SKIP=0 TOTAL=14' },
        'm-edit': { kind: 'edit', project: 'ci-runner', tool: 'Edit', title: 'Allow Edit?', live: 'Claude Code asks to use Edit',
          body: '.github/workflows/test.yml', rule: 'Edit in .github/workflows',
          rm: '    runs-on: macos-latest', add: '    runs-on: [self-hosted, macOS, ARM64]',
          call: '● Update(.github/workflows/test.yml)', ask: 'Do you want to make this edit?', choices: EDIT3,
          yes: '  ⎿ Updated with 1 addition and 1 removal', done: 'Edited test.yml' },
        'm-q': { kind: 'question', project: 'backups', title: 'Claude Code asks', live: 'Claude Code has a question', header: 'Clean-up',
          q: 'The backup disk is 91 % full. What should go first?', options: [['Oldest snapshots', 'Keep the last 30 days'], ['Build caches', '118 GB, rebuilt on demand']],
          call: null, ask: 'The backup disk is 91 % full. What should go first?', choices: ['Oldest snapshots', 'Build caches', 'Type something'] },
        'm-rm': { kind: 'command', project: 'backups', tool: 'Bash', title: 'Run outside the sandbox?', live: 'Claude Code asks to run a command',
          body: 'rm -rf /Volumes/Backup/build-caches/*', caption: 'Remove the build caches from the backup disk', outside: true,
          call: '● Bash(rm -rf /Volumes/Backup/build-caches/*)', ask: 'Do you want to proceed?', choices: YES3,
          yes: '  ⎿ Freed 118 GB', done: 'Removed the build caches', out: '(no output)' },
        'm-plan': { kind: 'plan', project: 'nightly-etl', tool: 'Plan', title: 'Approve the plan?', live: 'Claude Code has a plan to review',
          body: '# Make the nightly run restartable\n1. Write a checkpoint after each model\n2. Resume from the last checkpoint\n3. Alert when a run takes over 40 minutes',
          caption: 'Approve the plan and start coding',
          pre: '> plan how to make the nightly run restartable', call: '● Plan: Make the nightly run restartable', ask: 'Ready to code?', choices: ['Yes', 'No, keep planning'],
          yes: '  ⎿ Plan approved', done: 'Plan approved' }
      },
      script: [{ add: 'm-dbt', step: 1 }, { phone: 'm-dbt', step: 2 }, { add: 'm-edit' }, { host: 'm-edit', step: 3 }, { update: 'nightly-etl', text: 'The models are rebuilt. The data tests run in the background.', phrase: '1 background task still running' }, { fresh: 1, step: 4 }, { takeover: 1, step: 5 },
        { add: 'm-q' }, { add: 'm-plan' }, { phone: 'm-q', pick: 1 }, { add: 'm-rm' }, { host: 'm-plan' }, { phone: 'm-rm' },
        { finish: 'backups', text: 'The backup disk is at 76 %: the build caches are gone, the snapshots stay.' },
        { fail: 'nightly-etl', headline: 'Session stopped: Rate limit reached', text: 'Wait for the limit to reset, then continue.', details: 'rate_limit_error\nThis request would exceed your rate limit.' }] }
  ];
  // The days above were written on 7 December 2026; they keep their distance from the day on the page's clock.
  if (window.UnibrowClock) HOSTS.forEach(h => { h.paired = UnibrowClock.past(h.paired); Object.values(h.earlier).forEach(e => { e[2] = UnibrowClock.past(e[2]); }); });

  // Everything by id, across the hosts: session ids and request keys are unique.
  const sessions = {}, requests = {}, byId = {};
  HOSTS.forEach(h => {
    byId[h.id] = h;
    Object.keys(h.sessions).forEach(id => { sessions[id] = Object.assign(h.sessions[id], { id, host: h.id }); });
    Object.keys(h.requests).forEach(k => { requests[k] = Object.assign(h.requests[k], { key: k, host: h.id }); });
    h.projects.forEach(p => { p.host = h.id; if (!p.path) p.path = h.sessions[p.id].path; });
    h.freshId = 'new-' + h.id;
  });

  // A step in people's words, as the app's StepDescription writes it: the row's title, its mono second line,
  // the terminal's line and, for an edit, the line counts.
  const base = p => p.split('/').pop();
  function stepInfo(x) {
    if (x.tool === 'Read') return { icon: 'doc', title: 'Read ' + base(x.path), detail: x.path, term: '● Read ' + x.path };
    if (x.tool === 'Grep') return { icon: 'search', title: 'Search for “' + x.pattern + '”', detail: x.path, term: '● Search(pattern: "' + x.pattern + '")' };
    if (x.tool === 'Bash') { const first = x.cmd.split('\n')[0].replace(/ *(&& )?\\$/, ''); return { icon: 'term', title: x.say || 'Run ' + first, detail: x.say || first !== x.cmd ? x.cmd.replace(/ *\\\n\s*/g, ' ') : null, term: '● Bash(' + first + (first === x.cmd ? '' : ' …') + ')' }; }
    if (x.tool === 'WebFetch') return { icon: 'globe', title: 'Open ' + x.url.split('/')[2], detail: x.url, term: '● Fetch(' + x.url + ')' };
    const counts = [x.diff.filter(r => r[0] === 'add').length, x.diff.filter(r => r[0] === 'rm').length];
    return { icon: x.tool === 'Write' ? 'docplus' : 'pencil', title: x.tool + ' ' + base(x.path), detail: x.path, counts, term: (x.tool === 'Write' ? '● Write(' : '● Update(') + x.path + ')' };
  }
  // The step an approved request leaves in the session.
  function stepOf(r) {
    if (r.kind === 'command') return bash(r.body, r.out || '', null);
    if (r.kind === 'fetch') return { tool: 'WebFetch', url: r.body, prompt: r.prompt, out: (r.out || '').split('\n') };
    if (r.kind === 'edit') return r.tool === 'Write' ? edit(r.body, r.content.split('\n').map(l => '+' + l).join('\n'), 'Write') : edit(r.body, '-' + r.rm + '\n+' + r.add);
    return null;
  }

  const reduce = typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;
  let subs = [], timers = [], streams = [], state, noticeN = 0;
  const blank = () => ({ started: false, auto: true, engaged: 0, host: 'mbp', pending: [], log: {}, status: {}, where: {}, fresh: {}, notices: [], at: {}, step: {}, done: {}, focus: {} });
  // A host as it is before its scenario starts.
  function clean(h) {
    Object.keys(h.sessions).forEach(id => { state.log[id] = []; state.status[id] = 'running'; state.where[id] = 'terminal'; });
    delete state.log[h.freshId]; delete state.status[h.freshId]; delete state.where[h.freshId];
    state.fresh[h.id] = null;
    state.pending = state.pending.filter(k => requests[k].host !== h.id);
    state.notices = state.notices.filter(n => n.host !== h.id);
    state.at[h.id] = 0; state.step[h.id] = 0; state.done[h.id] = {}; state.focus[h.id] = Object.keys(h.sessions)[0];
  }
  state = blank(); HOSTS.forEach(clean);

  const emit = ev => { subs.slice().forEach(fn => { try { fn(ev); } catch (e) { setTimeout(() => { throw e; }); } }); return ev; };
  const later = (fn, ms) => { const t = setTimeout(fn, ms); timers.push(t); return t; };
  const cur = () => byId[state.host];
  const here = key => requests[key].host === state.host;
  let canAuto = () => true;
  const headless = () => cur().device === 'headless';
  const mark = (h, n) => { if (!n) return; state.step[h.id] = n; state.done[h.id][n] = true; emit({ type: 'step', step: n, host: h.id }); };

  // ---------- What can happen. Each takes `quiet`: the state changes, nothing is announced (used to jump ahead). ----------
  function add(key, quiet) {
    if (state.pending.includes(key) || answered(key)) return;
    const r = requests[key];
    // The request is in the state before anything is announced: a listener that looks at the story must see it waiting.
    state.pending.push(key);
    moveOn(r.project, quiet); state.focus[r.host] = r.project;
    if (!quiet) emit({ type: 'add', key, request: r, host: r.host });
  }
  const answered = key => (state.log[requests[key].project] || []).some(e => e.key === key);
  function settle(key, how, source, extra, quiet) {
    const i = state.pending.indexOf(key);
    if (i < 0) return false;
    const r = requests[key], yes = how !== 'deny';
    state.pending.splice(i, 1); state.focus[r.host] = r.project;
    const picked = r.kind === 'question' && yes ? r.options[(extra && extra.pick) || 0][0] : null;
    const text = extra && extra.answer ? extra.answer : picked;
    state.log[r.project].push(r.kind === 'question'
      ? { t: 'res', key, ok: yes, term: yes ? `  ⎿ ${text}` : '  ⎿ Declined', phone: yes ? `Answered: ${text}` : 'Declined' }
      : { t: 'res', key, ok: yes, term: yes ? r.yes : (r.kind === 'plan' ? '  ⎿ Plan rejected: keep planning' : '  ⎿ Denied'), phone: yes ? r.done : (r.kind === 'plan' ? 'Keeps planning' : 'Denied. Nothing was run.') });
    state.status[r.project] = yes || r.kind === 'plan' || r.kind === 'question' ? 'running' : 'stopped';
    if (!quiet) emit({ type: 'answer', key, how, source, extra: extra || {}, request: r, host: r.host });
    return true;
  }
  function say(id, text, me, quiet, source) {
    const s = api.session(id), h = byId[s.host];
    text = String(text || '').trim() || s.next;
    const instant = quiet || reduce;
    const reply = { t: 'reply', text: s.reply, shown: instant ? s.reply.length : 0, done: instant };
    state.log[id].push({ t: 'me', text }, reply);
    state.status[id] = 'running'; state.focus[h.id] = id;
    const end = () => { reply.shown = s.reply.length; reply.done = true; state.log[id].push({ t: 'end', text: 'Crunched for 12s' }); state.status[id] = api.pendingFor(id).length ? 'running' : 'done'; };
    if (!quiet) emit({ type: 'send', project: id, text, source, host: h.id });
    if (instant) { end(); if (!quiet) emit({ type: 'sent', project: id, host: h.id }); return; }
    const stream = { flush() { if (!reply.done) end(); } };
    streams.push(stream);
    const step = () => {
      const at = s.reply.indexOf(' ', reply.shown + 1);
      reply.shown = at < 0 ? s.reply.length : at;
      if (reply.shown < s.reply.length) { emit({ type: 'stream', project: id, reply, host: h.id }); later(step, 70); return; }
      streams = streams.filter(x => x !== stream); end();
      emit({ type: 'sent', project: id, host: h.id }); direct();
    };
    later(step, 1300);
  }
  function fresh(h, project, text, quiet, source) {
    const f = h.fresh, typed = String(text || '').trim();
    state.fresh[h.id] = { project: project || f.project, id: h.freshId, title: typed && typed !== f.text ? typed.slice(0, 60) : f.title, emoji: f.emoji, where: 'phone', host: h.id };
    state.log[h.freshId] = []; state.status[h.freshId] = 'running'; state.where[h.freshId] = 'phone';
    if (!quiet) emit({ type: 'new', project: state.fresh[h.id].project, id: h.freshId, source, host: h.id });
    say(h.freshId, typed || f.text, true, quiet, source);
  }
  function move(id, to, quiet, source) {
    const h = byId[api.session(id).host];
    if (state.where[id] === to) return false;
    moveOn(id, quiet);
    state.where[id] = to; state.focus[h.id] = id;
    if (id === h.freshId && state.fresh[h.id]) state.fresh[h.id].where = to;
    if (!quiet) emit({ type: to === 'phone' ? 'takeover' : 'open', id, source, host: h.id });
    return true;
  }
  // An update (Claude Code replied, background work goes on) lasts until the session moves on: its next prompt,
  // request, failure or finish takes it away, on both sides (FinishedSessions.swift in the open core).
  function moveOn(id, quiet) {
    const n = state.notices.find(x => x.session === id && x.kind === 'update');
    if (!n) return;
    state.notices = state.notices.filter(x => x !== n);
    if (state.status[id] === 'background') state.status[id] = 'running';
    if (!quiet) emit({ type: 'dismiss', id: n.id, notice: n, source: 'store', host: n.host });
  }
  function notice(h, kind, b, quiet) {
    const id = b[kind === 'finished' ? 'finish' : kind === 'failed' ? 'fail' : 'update'], s = sessions[id];
    if (state.notices.some(n => n.session === id && n.kind === kind)) return;
    moveOn(id, quiet);
    state.pending.filter(k => requests[k].project === id).forEach(k => settle(k, 'deny', 'store', null, true));
    if (kind === 'update') { state.log[id].push({ t: 'reply', text: b.text, shown: b.text.length, done: true }); state.status[id] = 'background'; }
    else if (kind === 'finished') { state.log[id].push({ t: 'reply', text: b.text, shown: b.text.length, done: true }, { t: 'end', text: 'Brewed for 41s' }); state.status[id] = 'done'; }
    else { state.log[id].push({ t: 'res', ok: false, fail: true, term: '  ⎿ API Error: rate limit reached', phone: 'Stopped' }); state.status[id] = 'stopped'; }
    const n = { id: h.id + '-n' + (++noticeN), host: h.id, kind, session: id, project: id, title: s.title, text: kind === 'update' ? b.phrase : b.text, line: kind === 'update' ? 'Claude Code replied · ' + b.phrase : '', agents: kind === 'update' ? b.agents : null, tasks: kind === 'update' ? b.tasks : null, reply: kind === 'update' ? b.text : '', headline: b.headline, details: b.details, ago: 'now' };
    state.notices.unshift(n); state.focus[h.id] = id;
    if (!quiet) emit({ type: 'notice', notice: n, host: h.id });
  }

  // ---------- The scenario of the host shown. It plays by itself until a person takes over; any step can be replayed. ----------
  const kindOf = b => Object.keys(b).find(k => k !== 'step' && k !== 'how' && k !== 'pick' && k !== 'text' && k !== 'headline' && k !== 'details' && k !== 'phrase' && k !== 'agents' && k !== 'tasks');
  const GAP = { update: 3000, add: 2600, phone: 3200, host: 2600, fresh: 3600, takeover: 5200, open: 4600, finish: 3400, fail: 3400 };
  // A beat that has nothing left to do (answered by the visitor, or not possible on this host) is passed over.
  function moot(h, b) {
    const k = kindOf(b);
    if (k === 'add') return state.pending.includes(b.add) || answered(b.add);
    if (k === 'phone' || k === 'host') return !state.pending.includes(b[k]);
    if (k === 'fresh') return !!state.fresh[h.id];
    if (k === 'takeover') return state.where[h.takeover] === 'phone';
    if (k === 'open') return h.device === 'headless' || state.where[h.takeover] !== 'phone';
    if (k === 'update') return state.where[b.update] === 'phone' || state.notices.some(n => n.session === b.update);
    return state.notices.some(n => n.session === b[k] && n.kind === (k === 'finish' ? 'finished' : 'failed'));
  }
  function run(h, b, quiet) {
    const k = kindOf(b), how = b.how || 'allow', extra = { pick: b.pick || 0 };
    if (k === 'add') add(b.add, quiet);
    else if (k === 'phone') { if (quiet || !api.auto({ act: 'answer', key: b.phone, how, pick: b.pick })) api.answer(b.phone, how, 'phone', extra, quiet); }
    else if (k === 'host') { if (quiet || !emit({ type: 'auto-host', key: b.host, how, pick: b.pick, handled: false, host: h.id }).handled) api.answer(b.host, how, headless() ? 'term' : 'notch', extra, quiet); }
    else if (k === 'fresh') { if (quiet || !api.auto({ act: 'new', project: h.fresh.project, text: h.fresh.text })) { fresh(h, h.fresh.project, h.fresh.text, quiet, 'phone'); } }
    else if (k === 'takeover') { if (quiet || !api.auto({ act: 'takeover', project: h.takeover })) move(h.takeover, 'phone', quiet, 'phone'); }
    else if (k === 'open') { if (quiet || !api.auto({ act: 'open', id: h.takeover })) move(h.takeover, 'terminal', quiet, 'phone'); }
    else notice(h, k === 'finish' ? 'finished' : k === 'fail' ? 'failed' : 'update', b, quiet);
    if (quiet) { if (b.step) { state.step[h.id] = b.step; state.done[h.id][b.step] = true; } }
    else if (k !== 'phone' && k !== 'host') mark(h, b.step);
  }
  let dirT = 0;
  function direct() {
    clearTimeout(dirT);
    if (!state.started || !state.auto || reduce) return;
    const h = cur(), sc = h.script;
    while (state.at[h.id] < sc.length && moot(h, sc[state.at[h.id]])) state.at[h.id]++;
    const b = sc[state.at[h.id]];
    dirT = setTimeout(() => {
      if (!canAuto() || api.busy() || streams.length) return direct();
      if (!b) return api.restart();
      // The reply with background work comes after the session's request is answered, not over it.
      if (kindOf(b) === 'update' && api.pendingFor(b.update).length) return direct();
      state.at[h.id]++; run(h, b); direct();
    }, b ? (state.at[h.id] === 0 ? 900 : GAP[kindOf(b)]) : 6500);
  }
  // Under reduced motion nothing plays by itself: what arrives next simply follows the visitor's answer.
  function follow(h) {
    if (!reduce || state.pending.some(here)) return;
    later(() => {
      if (state.host !== h.id || state.pending.some(here)) return;
      const sc = h.script;
      while (state.at[h.id] < sc.length) {
        const b = sc[state.at[h.id]++], k = kindOf(b);
        if (moot(h, b) || (k !== 'add' && k !== 'finish' && k !== 'fail' && k !== 'update') || (k === 'update' && api.pendingFor(b.update).length)) continue;
        run(h, b); if (k === 'add') return;
      }
      api.restart();
    }, 1800);
  }
  const stopClock = () => { timers.forEach(clearTimeout); timers = []; clearTimeout(dirT); streams.forEach(s => s.flush()); streams = []; };

  // Which Geezer stands for an item. One rule for the host and the iPhone, so the same item shows the same one on
  // both. The four state characters (Kut needs you, Vershok finished, Par failed, Dyak still working) stand only for
  // states; a card's head is by the kind of work (Zhar runs, Bublik stands at the gate, Zhito builds, Mokh
  // finds the way; a question is Vershok with a speech bubble, never shown next to a finished notice). Where a kind has two drawings they take turns.
  const nth = (key, same) => Object.keys(requests).filter(same).indexOf(key);
  function artOf(key) {
    const r = requests[key]; if (!r) return 'ask';
    if (r.kind === 'question' || r.kind === 'form') return 'question';
    if (r.kind === 'plan') return 'plan';
    if (r.kind === 'fetch') return 'web';
    if (r.kind === 'edit') return nth(key, k => requests[k].kind === 'edit') % 2 ? 'write2' : 'write';
    if (r.outside) return nth(key, k => requests[k].outside) % 2 ? 'gate2' : 'gate';
    const c = String(r.call || '');
    return /\bgit\b/.test(c) ? 'git' : /\btest\b/.test(c) ? 'test' : /\binstall\b/.test(c) ? 'grow' : 'run';
  }
  // A notice keeps its state's character; the scene changes from host to host.
  function noticeArt(n) {
    const i = Math.max(0, HOSTS.indexOf(byId[n.host || (sessions[n.session] || {}).host || state.host]));
    return n.kind === 'finished' ? ['done', 'done2', 'done3'][i % 3] : n.kind === 'failed' ? ['error', 'error2', 'error3'][i % 3] : ['update', 'update2'][i % 2];
  }
  const api = {
    artOf, noticeArt,
    hosts: HOSTS, sessions, requests, stepInfo, stepOf,
    get host() { return cur(); },
    hostOf: id => byId[(requests[id] || sessions[id] || api.session(id)).host],
    // The host tabs and the iPhone's host picker both end here. The host left behind keeps its place and waits.
    setHost(id, source) {
      if (!byId[id] || id === state.host) return;
      stopClock(); state.host = id; state.engaged = 0;
      emit({ type: 'host', host: id, source });
      if (state.started) { if (reduce && !state.pending.some(here) && state.at[id] === 0) follow(cur()); direct(); }
    },
    // The host view says whether autoplay may run now.
    view(opts) { if (opts.canAuto) canAuto = opts.canAuto; },
    get steps() { return headless() ? 5 : 6; },
    headless,
    get state() { return state; },
    get step() { return state.step[state.host]; },
    get fresh() { return state.fresh[state.host]; },
    get focus() { return state.focus[state.host]; },
    on(fn) { subs.push(fn); return () => { subs = subs.filter(x => x !== fn); }; },
    start() { if (state.started) return; state.started = true; if (reduce) { const h = cur(); state.at[h.id] = 1; run(h, h.script[0]); } else direct(); },
    restart(manual) { stopClock(); const h = cur(); clean(h); if (manual) state.auto = true; state.started = false; emit({ type: 'reset', host: h.id }); api.start(); },
    // Play one step now (the captions under the demo are buttons): everything before it has happened, then it plays.
    play(n) {
      const h = cur(), at = h.script.findIndex(b => b.step === n);
      if (at < 0 || n > api.steps) return;
      stopClock(); clean(h);
      state.started = true; state.auto = true; state.engaged = 0;
      for (let i = 0; i < at; i++) if (!moot(h, h.script[i])) run(h, h.script[i], true);
      emit({ type: 'reset', host: h.id });
      state.at[h.id] = at + 1; run(h, h.script[at]); direct();
    },
    pause(v) { state.auto = !v; emit({ type: 'touch' }); direct(); },
    kick: () => direct(),
    pendingHere: () => state.pending.filter(here),
    pendingFor(id) { return state.pending.filter(k => requests[k].project === id); },
    statusOf(id) { return api.pendingFor(id).length ? 'needs' : state.status[id]; },
    // One list of notices for both sides, as in the app: a notice dismissed on the iPhone goes from the host and the reverse.
    noticesFor(hostId) { return state.notices.filter(n => !hostId || n.host === hostId); },
    noticesHere: () => state.notices.filter(n => n.host === state.host),
    dismiss(id, source) { const n = state.notices.find(x => x.id === id); if (!n) return; state.notices = state.notices.filter(x => x !== n); emit({ type: 'dismiss', id, notice: n, source, host: n.host }); },

    // Someone answered: in the notch, in the terminal, or on the iPhone. `extra.pick` is the option of a question.
    answer(key, how, source, extra, quiet) {
      const r = requests[key];
      if (!settle(key, how, source, extra, quiet)) return false;
      if (quiet) return true;
      // Step 2 is an answer from the iPhone, step 3 an answer on the host.
      const h = byId[r.host], n = source === 'phone' ? 2 : 3;
      if (r.host === state.host) { if (!state.done[h.id][n]) mark(h, n); follow(h); direct(); }
      return true;
    },
    // Autoplay asks whether an iPhone on the page wants to give this answer itself (with its Face ID moment).
    auto(what) { return !!emit(Object.assign({ type: 'auto', handled: false, host: state.host }, what)).handled; },

    // A message from the iPhone lands in the session on the host; the reply streams back.
    // The session moves on: its notice is over, on both sides.
    send(id, text, source) { state.notices.filter(n => n.session === id).forEach(n => api.dismiss(n.id, 'store')); say(id, text, true, false, source); },
    stop(id, source) {
      if (state.status[id] !== 'running') return;
      state.status[id] = 'stopped';
      state.log[id].push({ t: 'res', ok: false, term: '  ⎿ Interrupted · What should Claude do instead?', phone: 'Stopped' });
      emit({ type: 'stop', project: id, source, host: api.session(id).host });
    },
    // A session started on the iPhone runs on the host with no window: it is "run for the iPhone".
    newSession(project, text, source) { const h = cur(); fresh(h, project, text, false, source); mark(h, 4); direct(); },
    // Take over: the terminal's Claude Code stops, and the session goes on for the iPhone.
    takeOver(id, source) { if (move(id, 'phone', false, source)) { mark(cur(), 5); direct(); } },
    // Open on Host: the iPhone stops running the session and it opens in Terminal.
    openOnHost(id, source) { if (headless()) return; if (move(id, 'terminal', false, source)) { mark(cur(), 6); direct(); } },
    // A session started from the iPhone has no earlier transcript: its first message is the first entry of its log, and only that.
    session(id) {
      if (sessions[id]) return sessions[id];
      const h = HOSTS.find(x => x.freshId === id), f = state.fresh[h.id] || h.fresh, p = h.projects.find(x => x.id === f.project), s = h.sessions[f.project];
      return Object.assign({ id, host: h.id, app: 'Terminal', branch: s ? s.branch : 'main', path: p.path, prompt: '', intro: '', steps: [], next: h.fresh.next, reply: h.fresh.reply, sid: 'new' }, f, { project: f.project });
    },
    projectOf(id) { return sessions[id] ? id : api.session(id).project; },
    // The project's mark, as the app picks it: GitHub's when the repository's remote is on github.com, a folder otherwise
    // (GitRemote.swift in the open core, GitRemoteReader.swift in the link). One property, read by both sides.
    onGitHub(project) { const p = HOSTS.reduce((f, h) => f || h.projects.find(x => x.id === project), null); return !!(p && p.forge); },
    // While a person is using one of the views, autoplay waits.
    touch(ms) { state.engaged = Date.now() + (ms || 8000); emit({ type: 'touch' }); direct(); },
    busy() { return Date.now() < state.engaged; }
  };
  return api;
})();
// The "Click anything" tags leave after the first real press inside any live demo of the page (the stage, a live iPhone,
// the steps, the controls, the iPhone page's screen tabs), and do not come back.
if (typeof document !== 'undefined') {
  const used = e => {
    if (!e.isTrusted || !e.target.closest || !e.target.closest('.duo, .story, .stage-ctl, .pdemo-phone, .moments, #alerts')) return;
    if (e.type === 'keydown' && e.key !== 'Enter' && e.key !== ' ') return;
    document.documentElement.classList.add('demo-used');
    ['pointerdown', 'keydown'].forEach(n => document.removeEventListener(n, used, true));
  };
  ['pointerdown', 'keydown'].forEach(n => document.addEventListener(n, used, true));
  // The alert kinds on the iPhone page: one kind stays on, as in the app (for none, there is Off above).
  document.addEventListener('change', e => {
    const b = e.target;
    if (b && b.name === 'kind' && !b.checked && !document.querySelector('#alerts input[name="kind"]:checked')) b.checked = true;
  });
}
if (typeof module !== 'undefined') module.exports = window.UnibrowDemo;
