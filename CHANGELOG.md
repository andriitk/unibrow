# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/).

## [1.0.1] - 2026-12-22

### Fixed

- Red notices pile up: when several agents of a session fail, the notch
  shows one row, "3 agents failed", that unfolds to a line per agent, and the
  strip counts each of them. Before, each failure replaced the last, and the
  next thing the session did took the red row away, often within seconds.
- A subagent's failure stays until you open or dismiss it, the session ends
  or 30 minutes pass. The main agent's next turn, including the one Claude
  Code starts by itself when a background agent ends, no longer takes it.
  The main agent's own failure still ends with its next prompt.
- A failure shows even while another agent's request waits, and an agent
  waiting for input no longer replaces a red notice.
- A subagent's failure no longer closes the main agent's requests, or the
  session's update about the agents still working.
- `brew upgrade --cask unibrow` no longer leaves Unibrow disconnected from
  Claude Code. Homebrew runs the cask's uninstall step on upgrades too, and
  that step takes the hooks out; run by Homebrew, it now leaves a note, and
  Unibrow connects again when it starts. Your own Disconnect stays as it is.
  Coming from 1.0.0 with Homebrew, the first start offers to connect once
  more, since 1.0.0 left no note.
- Hovering a red row's drawing says whose failure it is: "An agent of this
  session stopped on an error" for a subagent, "3 agents of this session
  stopped on errors" for the row that holds several. Before, every red row
  said the session stopped.

### Changed

- On the iPhone, an update names every background task, not only how many there
  are, and says how long each agent and task has been running, as the notch
  does. It needs Unibrow 1.0.1 on the host and on the iPhone.
- The released app's drawings are drawn again with twice the detail. Each
  plays its scene once when it appears, then rests, and moves only while
  you can see it.

## [1.0.0] - 2026-12-18

Unibrow comes to the iPhone.

### Added

- **Unibrow: Agent Remote**, the iPhone app, is in the App Store. See your
  hosts and their Claude Code sessions as chats, read replies, send messages
  and approve or deny requests with Face ID. Free to download and pair; one
  $14.99 purchase opens sessions and answers. No subscription.
- **Pair iPhone…** in the menu replaces "Connect iPhone · Coming Soon". No app
  yet? Scan the QR code to open it in the App Store. Then the host shows a
  6-digit code; type it on the iPhone and compare a check value on both.
- No servers: the host and the iPhone talk through your own private iCloud
  database. Nothing to sign up for, no port to open.
- Plan limits per account: the iPhone shows how much of your plan is left for
  the account a session runs on, with the time the numbers are from, even
  after you go back to the terminal.
- The `unibrow` command pairs too: `pair`, `unpair`, `pause`, `resume`,
  `rebuild-index`, and `status` shows the iPhone link.
- A dialog can show a picture under its message (drawn pixel for pixel when
  asked, for a code to scan) and a link that opens in the default browser.
- **Claude Code Projects** in the menu: the projects you worked on, last
  used first, with GitHub's mark for repositories. Click one and choose one of
  your terminals, which starts Claude Code there, one of your editors, or any
  other app.
- A symbol before every line of the menu, and the Activity grid in line with
  them.
- **Settings** in the menu: one panel with everything there is to choose, in
  place of a long list. Point at it, click, and it stays open.
- **Show in the Notch** in Settings: choose which notices show, by colour:
  needs input, failed, updates, finished. One kind always stays on, and
  requests always show.
- **Any curl command**: for `curl` and network lookups, **Always** can allow
  every call of the program, not only the exact line.
- **A mark for each state** in the notch, in place of the dots and the badge:
  a globe turns while agents work, a question waits for you, a world cracks
  when a session fails, an orbit closes into a check when one finishes. **Marks** in
  Settings has five for each state. The closed notch now says how many, whatever the
  state.
- **Open Notch** in Settings, on macOS 26 and later: the open list in black,
  **Smoke Liquid Glass** or **Clear Liquid Glass**. Closed, the notch and the
  Island stay black. With Reduce Transparency on, so does the list.
- **Activity** counts every account on the host (`~/.claude`,
  `~/.claude-work`, …) and tokens: the last half year's above the grid, a day's on
  the card under the grid, subagents included, with a bar for **Input** and
  **Output**. **Weekly** and **Cumulative** show the same half year as a bar per week.

### Changed

- **Activity** reads only what is new in Claude Code's history when the app
  starts. Before, every start read all of it again, which took seconds of work
  and a lot of memory with a long history. The first start of this version
  reads it once more, for the tokens.
- **Always** shows what it allows before you allow it: in words and as the
  rule, for this session or this project. Before, it could turn on "accept all
  edits" without saying so.
- **Show in the Notch** replaces **Show Finished Sessions**; if that was off,
  updates and finished stay off. The choice is about this screen only: the
  iPhone gets every notice and has its own choice of alerts.
- On a MacBook with a Dynamic Island the menu and the first question say
  Island, not Notch.
- The README says the drawings in the released app are the Geezers,
  Unibrow's own.
- A build from source, which has no iPhone link, no longer shows
  "Connect iPhone · Coming Soon": its menu starts with the notch.
- A request from a subagent says so next to its title, `Bash ↳ Explore`, with
  the same arrow a session uses for its working subagents, and a small robot:
  `Bash ↳ 🤖 general-purpose`. It always names the agent's type; hover it to
  read the whole task, even for an agent that started before the app.
- Hover anything in the notch to read what it is: the session chip shows the
  whole session ID, the branch chip the whole branch, the drawing what the
  session is waiting for, the project its folder, the buttons what they do.
  Tooltips never showed in the notch before.
- The open notch says what it holds in words beside the camera: up to two of
  "needs you" (orange), "failed" (red), "working" (blue, with Claude Code's
  spinner) and "finished" (green), the most urgent first. Closed, it looks as
  before; open, the drawing and the pill make room for these words.
- When something arrives and the notch opens for a moment, it says what waits
  in the same words ("1 needs you", "2 working"), as it does when you hover
  it. The drawing is there once, next to the preview, not twice. That short
  preview is a little wider when the words need the room, so the camera never
  covers them. At rest the notch looks as before.
- Every card shows where its event comes from ("✳ Claude Code").
- A command waiting for approval sits in its own inset field.
- An update lists each working subagent on its own line, with its type, task,
  a spinner and how long it has been working, instead of a count chip. A row
  goes away as soon as its agent ends; when the last one ends, the update
  becomes a finish.
- Each background task an update waits on (a shell Claude Code left
  running) has its own line too, after the agents: a small terminal, `Bash`,
  what it is for or its command, a spinner and its age, also when it started
  before Unibrow did. The spinners and ages stand in one column. Hover a row
  for the whole command.
- A card names its project by the folder the session started in, not the
  folder it moved to later.

## [0.5.0] - 2026-12-08

### Added

- One `unibrow` command for a terminal and for a macOS host without a display:
  `status`, `start`, `quit`, `autostart on|off`, `connect`, `disconnect`,
  `update`, `uninstall`, `logs`, `version`, `help` (docs/CLI.md). Homebrew puts
  it in your PATH.
- The Geezers: Unibrow's own characters show whether a session needs you, is
  still working, has finished or has failed.

### Changed

- A session names the subagents that work in it and what each is on, instead of
  only counting them. One that waits for its own background command is counted
  too.
- A request from a subagent names the task that subagent is on.
- Alerts, updates and finished sessions start the same way: GitHub's mark or a
  folder, the project, the branch and the session.
- `unibrow status` is a dashboard. `connect`, `disconnect` and `status` print
  their results to standard output; `status` exits with 5 when connected but
  Unibrow is not running.
- `make uninstall` and `install.sh --uninstall` disconnect Claude Code first.
- The notch draws Unibrow's own mark, an orange brow over two white eyes.
- The menu's "Connect iPhone" line starts with an iPhone symbol.

## [0.4.12] - 2026-12-03

### Added

- An extension's menu section can show a state line: a symbol before the
  title and a green dot after it while the state is on.

### Changed

- A request from a subagent says which subagent asks: the chip reads
  **subagent: general-purpose**, with **#2** when several of that type started
  in the session. Request cards no longer carry the **2 agents** count, which
  read as "agent number 2"; alerts, updates and finished rows keep it.

### Fixed

- A dialog that goes to a step of another height no longer ends the app. On
  macOS 27 the window's layout could throw while the dialog was resizing.
- `Unibrow --help`, `Unibrow --version` and an unknown command print the usage or
  the version and exit. They used to start a second copy of the app.
- A background subagent's permission request stays on the notch until it is
  answered. Its card was closed, with the terminal still asking, when the main
  agent finished its reply or when another background subagent finished; a
  request that arrived just before that never showed at all.
- **Exact Window Focus** turns on as soon as it is allowed in System Settings.
  On macOS 27 the menu item kept no tick and the exact window was not raised
  until Unibrow was started again.

## [0.4.11] - 2026-12-01

### Changed

- The menu's "Connect iPhone" line carries an amber **Coming Soon** label
  instead of the words in brackets.

### Fixed

- Quitting from a dialog, after an update or after Uninstall first stops
  everything and then quits. A build with an extension could hang there with
  its menu bar icon left behind.
- Uninstall lets an extension remove what it keeps before it is stopped, and
  an extension that refuses keeps running. A change of mind in a question the
  extension asks is no longer reported as a failed uninstall.

## [0.4.10] - 2026-12-01

Tagged, not published as a release: what it changed ships with 0.4.11.

### Changed

- The released app is now built, signed and notarized by the maintainer's
  release pipeline from the tagged commit, and published as before on the
  Releases page and in Homebrew ([docs/RELEASING.md](docs/RELEASING.md)).
  This repository only tests and tags a version. Nothing changes in how the
  app behaves or updates.

## [0.4.9] - 2026-12-01

### Changed

- Every dialog is Unibrow's own: dark, compact, with the app's face at the
  top, one clear main button, Return and Esc. This replaces the system alerts
  for the Connect offer, updates, Uninstall and a second copy of the app.
- **Update to x.y.z** installs the update by itself and shows its progress
  (Download, Check, Restart). If it fails, the dialog says why and offers
  **Try Again**. **Check for Updates…** offers **Install Update** when a newer
  version exists. Only a copy that cannot replace itself (built from source)
  is pointed at the releases page.
- Uninstall: Return no longer confirms; it cancels, like Esc. Click
  **Uninstall** to remove the app.
- The app's folder is `~/Library/Application Support/Unibrow` (was
  `cc-unibrow`). The first launch moves the old folder, rewrites Unibrow's
  own hooks in Claude Code's settings with the new path (a copy of the file
  is kept, as with Connect) and leaves a link under the old name for the
  sessions that are already running. The next launch removes the link.
- `install.sh`: the variables are `UNIBROW_REF` and `UNIBROW_SRC`, and the
  source is kept in `~/.local/share/unibrow/src`.
- A second copy of the app no longer holds up the notch at launch while its
  question is open. When the other copy is newer, the dialog offers **Quit
  This Copy**.

### Fixed

- On a Mac without Claude Code, Unibrow creates nothing: no settings file and
  no folder. It says once that Claude Code was not found, the menu says so
  for as long as it is missing, and Connect is offered as soon as Claude Code
  is there. `Unibrow connect` does the same from a script: it changes nothing
  and exits with code 4.
- A failed Connect or Disconnect is shown in a dialog, not only as a line in
  the menu.

## [0.4.8] - 2026-11-30

### Fixed

- **Connect** stays in the menu after the Claude Code plugin was removed.
  Sessions that had loaded the plugin keep sending its hooks until they end,
  and the app took that for an installed plugin and offered nothing.

### Changed

- The disk image opens as a small window with Unibrow, an arrow and the
  Applications folder, instead of Finder's default window.

### Removed

- The plugin's files are no longer in the repository. A copy that is already
  installed keeps working, but it can no longer be installed or updated from
  here.

## [0.4.7] - 2026-11-30

### Added

- A disk image, `Unibrow.dmg`, in every release: open it and drag Unibrow to
  Applications. It is signed and notarized like the zip, which stays for
  Homebrew and for the app's own update.

### Deprecated

- The Claude Code plugin is retired. Unibrow connects to Claude Code by
  itself (**Connect**), so the ways to install are Homebrew and the download
  from Releases. A plugin already installed keeps working without updates;
  the README says how to move over. `install.sh` builds and installs only the
  app.

## [0.4.6] - 2026-11-30

### Changed

- The app is also a library (`UnibrowApp`): another build can start the same
  app and add to it through `AppExtension`. Nothing changes for the app built
  here; every way a request ends now goes through one place (`NotchInbox`),
  covered by new tests.

## [0.4.5] - 2026-11-30

### Added

- MacBook Pros with a Dynamic Island: Unibrow tells the island from a notch
  by its shape and floats as a pill around it, rounded all round, instead of
  hanging from the top edge. `Unibrow screen` prints what the app sees on
  each display.

## [0.4.4] - 2026-11-30

### Added

- Unibrow checks for a new version once a day. When one is out, the menu bar
  icon gets an orange dot and **Check for Updates…** becomes
  **Update to 0.x.y ●**, which updates in one click. The daily check can be
  turned off with
  `defaults write dev.andriitk.unibrow checksForUpdatesAutomatically -bool false`.

### Changed

- The website is now <https://getunibrow.app>. **About Unibrow** opens it;
  the old address redirects.
- The README is easier to scan: a features table, and the long details and
  FAQ answers fold open.

## [0.4.3] - 2026-11-29

### Added

- **Connect iPhone (Coming Soon)** in the menu: answering Claude Code's
  requests from an iPhone is on its way. The item does nothing yet.

- **About Unibrow** in the menu opens the website.

- **Activity** in the menu: a square per day for the last half year, coloured
  by how many prompts you typed that day; point at a day for its prompts,
  tool calls and sessions. Counted on this Mac from Claude Code's own
  history; the totals stay in the app's folder and go nowhere.

- **Uninstall Unibrow…** in the menu: disconnects from Claude Code, moves
  the app's folder and the app to the Trash and removes its settings.

- **Pick the sound.** Under **Play Sound** there is a row of sounds: Tink
  (as before), Pop, Chime, Drop, HUD and Power Up. A click picks one and
  plays it.

### Changed

- **New app icon.**

- **The menu has sections** (Remote, Notch, Activity), and the eyebrow winks
  when you open it. **Copy Install Command** is gone. The menu bar shows the eyebrow only; the number of waiting
  requests is in the notch.

- The repository is now `andriitk/unibrow` (was `cc-unibrow`), and the
  website is <https://andriitk.github.io/unibrow/>. Old repository links
  redirect; the install command, the plugin and the settings folder keep
  their names.

## [0.4.2] - 2026-11-29

### Added

- **Update Now.** **Check for Updates…** no longer only tells you about a
  newer version: it downloads it, checks it and restarts Unibrow. The
  download must match its published checksum, be signed by the same developer
  as the app you run and be notarized, or nothing is replaced. From a script:
  `Unibrow update`.

- **One copy is enough.** The plugin installs the app to `~/Applications`,
  Homebrew to `/Applications`, so a Mac can end up with two. An installed
  copy now notices the other at launch and offers, once, to move it to the
  Trash; if the other one is newer, it tells you to open that instead.

### Changed

- **Copy Install Command** copies the Homebrew command.
- README, SECURITY, PRIVACY and the architecture notes describe the app as it
  now installs and connects: Homebrew, Connect, self-update.

## [0.4.1] - 2026-11-29

### Fixed

- **Disconnect leaves an untouched settings file alone.** When none of
  Unibrow's hooks were in `~/.claude/settings.json`, disconnecting (also on
  `brew uninstall`) rewrote the file with the same content in another key
  order. Now the file is not written at all unless something changes.
- The Homebrew cask no longer prints a deprecation warning about the
  macOS requirement.

## [0.4.0] - 2026-11-29

### Added

- **Check for Updates.** A menu item asks GitHub for the latest release and
  says whether you have it. It is the only request the app makes, and only
  when you click it.
- **Connect Claude Code from the app, without the plugin.** An app installed
  on its own offers once, on first launch, to add its hooks to
  `~/.claude/settings.json`. Your other settings and hooks stay as they are,
  a copy of the file is kept beside it (`settings.json.before-unibrow`), and
  **Disconnect from Claude Code** in the menu removes exactly what was added.
  If the app is removed, hooks left behind do nothing. With the plugin
  installed nothing changes: its hooks are used and the app adds none.
- **Homebrew.** `brew install --cask andriitk/unibrow/unibrow` installs the
  app; `brew uninstall` takes its hooks out of Claude Code's settings first.
  From a script: `Unibrow connect`, `disconnect`, `status`.
- **GitHub's mark on GitHub projects.** In the list, a project whose
  repository has its `origin` on GitHub shows GitHub's mark instead of the
  folder. Read from the repository's own `.git/config`; `git` is not run.

### Changed

- Releases are signed with a Developer ID certificate and notarized by
  Apple, so the app opens after any download, not only the plugin's own
  (`docs/RELEASING.md`).

## [0.3.2] - 2026-11-26

### Fixed

- **"Still running" that never ends.** A session that had published a
  claude.ai artifact showed every reply as an update, "1 background task
  still running", and never as finished. Claude Code keeps a watch on that
  artifact for the whole session; Unibrow no longer counts it (or any task
  Claude Code marks as its own) as background work. Real background agents,
  shells and monitors still make an update.

## [0.3.1] - 2026-11-24

### Fixed

- **No broken words in the notch.** A narrow row could squeeze a button's
  label into two lines ("Termin / al"). Button labels are now always one
  line. The project line of alert and finished rows drops detail instead:
  first the branch chip, then the app's name on the open button (the arrow
  and the tooltip stay), and only then truncates the project name.

## [0.3.0] - 2026-11-23

### Added

- **Updates.** A turn that ends while background agents or background
  shells still run is no longer shown as finished: it shows under
  **Updates** in blue, "Claude Code replied · 2 agents still working", and
  turns into a **Finished** row once the follow-up turn ends with nothing
  running. Read from the `Stop` payload's `background_tasks`; no delay.
  The right wing gets a fourth state, a calm blue mark, below red, orange
  and green. No sound. **Show Finished Sessions** covers updates too.

### Changed

- The notch shows the Claude Code pixel glyph on its left and on every
  row, instead of the pulsing dot and per-row symbols. The right side shows
  the count, ✓, ! or the update mark. Cards always use the two-row header
  with the tool as the first chip.
- **Deny always stops the turn**, as a refusal in the terminal does. The
  "Deny Stops the Turn" setting is gone and its stored value is deleted.
  Rejecting a plan still keeps Claude planning.
- For apps that embed the notch view: `notchArtwork` is no longer optional
  (the default is the glyph), and its slots carry their data:
  `.failure(SessionAlert)`, `.needsInput(SessionAlert)`,
  `.finished(FinishedSession)` and the new `.update(FinishedSession)`.
  `NotchIndicator` has a new `.update` case. See docs/ARCHITECTURE.md.

## [0.2.15] - 2026-11-20

### Fixed

- With artwork, the chips row under a card's title starts at the card's left
  edge like the rest of the card, instead of indented under the title.

## [0.2.14] - 2026-11-20

### Changed

- While an embedding app draws artwork, a card's header has two rows: the
  drawing leads like an avatar beside the title, host app and age, and the
  tool's symbol is the first chip on the row under it. Peek rows show the
  drawing alone. Without artwork the header is unchanged.

## [0.2.13] - 2026-11-20

### Fixed

- A `Write` of an empty file says "Empty file" instead of opening an empty
  box.

### Changed

- The `notchArtwork` request slot carries the request, so an embedding app
  can draw a different mark per kind of request.

## [0.2.12] - 2026-11-20

### Added

- An app that embeds the notch view can draw its own marks in it through the
  optional `notchArtwork` environment value. Unibrow sets none, so the notch
  looks exactly as before.

## [0.2.8] - 2026-11-16

### Changed

- The request card reads in plain words. A command's settings are named, not
  shown as fields: "Runs outside the sandbox", "Runs in the background", and
  "Stops after 15 min" under the opened command. The opened detail is the
  whole command, wrapped, instead of the request as JSON; the "N lines" and
  "N more fields" chips are gone ("Show full command (6 lines)" says how much
  there is). A field the card does not know is still named and still turns
  the detail into the full input.

## [0.2.7] - 2026-11-10

### Changed

- The dot and the count beside the notch turn red while a session that
  stopped on an error (rate limit, overload, sign-in, billing and others) is
  shown, the same red as its card. Requests and other alerts keep them
  orange.

## [0.2.6] - 2026-11-06

### Added

- MCP server requests (elicitations) in the notch. A form shows as native
  fields (text, email, URL, date, numbers, yes/no, single and multiple
  choice) with the server's rules checked before Submit; password- and
  token-like fields are hidden. Sign-in links show the full URL with the real
  host highlighted (international names as punycode) and open only when you
  click Open; links with a user name before the host, an encoded host or
  characters browsers read differently are shown but not opened. Submit,
  Decline and Cancel answer the server. Claude Code shows no dialog while
  the card waits, so the card counts down and after about two minutes (110
  seconds) the request moves to Claude Code's own dialog; forms the notch
  cannot show and a paused or closed app go there right away.
- An alert when a turn stops on an API error (rate limit, overload, sign-in,
  billing and others), with the details one click away, and when a
  background agent needs your input. Click to jump to the session.
- The plugin leaves `Unibrow.app` alone (no install, update or start) while
  a compatible host app serves the same socket and says so in
  `~/Library/Application Support/cc-unibrow/host.json`. Removing that app
  brings Unibrow back at the next session. Contract in
  `docs/ARCHITECTURE.md`.
- `SubagentStart` and `SubagentStop` hooks: the relay passes them, with
  `agent_id` and `agent_type`, to the app.
- An **Impact** line on permission cards for risky shell commands: a force
  push shows the remote's host and repository, the branch and how many
  commits on the remote would be overwritten (as of the last fetch);
  `git reset --hard`, `git checkout -- .`, `git restore` and `git clean -f`
  show how many files would be lost; `rm -r` shows each target's real path,
  whether it exists, how many items it holds (up to 10,000) and whether it is
  outside the project, the home folder or a top-level folder; `gh pr
  create|merge`, `gh repo delete|archive`, `gh release create|delete` and
  `gh api -X DELETE` show the account and repository. Read-only lookups,
  at most 0.3 s; an unclear command gets no line. Allow is unaffected.
- Cards, alerts and finished notices show how many subagents are running in
  that session ("2 agents", types on hover), without pulsing or opening the
  notch.
- README and SECURITY.md: other plugins' hooks and Claude Code mods can
  answer a permission request before or instead of Unibrow; mods run
  unsandboxed with your permissions.

### Changed

- The "Finished" header in the notch drops its check icon (the rows already
  show one), and a project header shows its count in parentheses:
  `my-project (2)`. The README has a new demo video and a link to the
  website.
- For developers: the notch views are now the `UnibrowNotchUI` library,
  and `UnibrowCore` and `UnibrowNotchUI` are library products, so another
  app can show the same notch by depending on this package. The views
  talk to the app only through the `NotchHost` protocol. Nothing changes
  in the app. See "Notch UI library" in `docs/ARCHITECTURE.md`.
- The relay protocol is at version 2 (adds the subagent events). The app
  accepts versions 1 and 2, and reads a message without a version as 1.
  The impact note travels as a new optional `impact` field, so it needs no
  new version.
- The plugin's shell scripts moved from `plugin/bin/` to `plugin/scripts/`:
  they are hook scripts, not commands for the Bash tool. The hooks call them
  by their new path; nothing else changes.
- The plugin's own messages and README no longer suggest piping the
  installer into a shell; they link to the install and uninstall
  instructions in the main README instead.
- The hook script prints its one-line JSON message with a single command,
  checks version numbers before printing them, and keeps the bootstrap's
  output and errors in its log without merging the two streams.

### Security

- Without the app, the plugin's hook script now reads its whole input before
  exiting, so Claude Code 2.1.299+ never sees a hook it "could not hand its
  input" (which it may answer with a refusal) and keeps asking as usual.

- The notch shows when a request is not fully visible. A long or multi-line
  command, an edit, file contents or a plan is marked (line count, cut or
  escaped content) with "Show full …"; Allow and Always stay one click.
  Control characters, ANSI escapes, bidi overrides and invisible characters
  are shown escaped.
- Input with fields the card does not show (for example `timeout` or
  `dangerouslyDisableSandbox`, which is highlighted) and commands with
  non-ASCII characters are flagged; the detail then shows the full input.
  MCP arguments are shown as JSON values (`repo: "a/b"`).

### Fixed

- A card now leaves the notch as soon as Claude Code reports that its request
  was decided elsewhere, in more cases: an `AskUserQuestion` answered or a
  plan accepted in the terminal (their input changes when answered, so the
  card used to wait for the end of the turn), and a request refused in the
  terminal with feedback (new `PostToolBatch` hook). A subagent's tool calls
  no longer drop the main conversation's identical request. Claude Code
  keeps the hook running after a terminal or auto-mode approval and fires no
  event until the tool ends, so a long command approved in the terminal
  still keeps its card until it finishes.
- `make install` no longer stops before launching the app when macOS has no
  Accessibility grant to reset (for example on the first install, or after
  the app was removed).

## [0.2.5] - 2026-10-22

### Added

- The menu shows the running app version, so you can tell whether an update
  arrived.

## [0.2.4] - 2026-10-22

### Fixed

- A plugin update that arrives while its release is still being built no
  longer blocks the app update for an hour. The plugin keeps the current app
  and tries again at the next session.

### Changed

- Releases are cut by merging a version bump into `main`; CI tags and
  publishes them. The contributing guide describes the pull request flow.

## [0.2.3] - 2026-10-22

### Fixed

- Pause now silences the notch completely: "finished" notices no longer show
  while paused, and requests already waiting in the notch go back to the
  terminal the moment you pause.

## [0.2.2] - 2026-10-22

### Fixed

- After an app update, Exact Window Focus could look enabled in System
  Settings but not work, because macOS ties the Accessibility permission to
  the old build. The update now clears Unibrow's old entry, so the menu shows
  the feature as off and one click grants it to the new build.

## [0.2.1] - 2026-10-21

### Added

- The plugin keeps the app up to date: when a session starts and the installed
  app is older than the plugin, it downloads the matching release, verifies it
  like the first install (SHA-256, code signature, bundle ID, version), quits
  the old app and starts the new one. It never downgrades and only replaces
  Unibrow itself. Set `UNIBROW_NO_AUTO_UPDATE=1` to opt out.
- Demo video, privacy policy and a plugin README for Anthropic's plugin
  directory.

### Changed

- Hooks other than `SessionStart` reach the app with one less process.

## [0.2.0] - 2026-10-21

### Added

- Install with one command inside Claude Code: on first start the plugin
  downloads the matching Unibrow.app from GitHub Releases, verifies its
  SHA-256 and code signature, installs it to `~/Applications` and starts it.
  No Swift or Command Line Tools needed. Set `UNIBROW_NO_AUTO_INSTALL=1` to
  opt out.
- Universal (Apple silicon and Intel) app builds attached to every release by
  CI.

### Fixed

- The repository lookup could loop forever outside a git repository on some
  macOS versions.

## [0.1.0] - 2026-10-21

First public release.

### Added

- Notch island with collapsed, peek and expanded states; a virtual notch on
  displays without one.
- Pending permission requests from every Claude Code session, grouped by
  project, with Allow, Always and Deny.
- Answers to Claude's questions (`AskUserQuestion`), including free text, and
  plan approval (`ExitPlanMode`) with Approve and Keep Planning.
- Quiet green "finished" notices when a session completes its turn.
- Project, git branch, session tag, subagent and host app on every card; jump
  to the session's app, or its exact window with Accessibility access.
- Requests answered in the terminal leave the list (hook closed, later hook
  events, orphaned relay, expiry).
- Claude Code plugin and marketplace; `unibrow-hook` relay that always falls
  back to the terminal prompt.
- One-command installer, in-app plugin check and install, and a hint from the
  plugin when the app is missing.
- Menu bar settings: pause, deny stops the turn, sound, finished notices,
  launch at login, exact window focus.
