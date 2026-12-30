# Privacy policy

_Last updated: 2026-12-25_

Unibrow (the macOS app and the hooks it adds to Claude Code) is built to keep
everything on your Mac, unless you pair an iPhone. Then the two sync through your
own private iCloud: see [If you pair an iPhone](#if-you-pair-an-iphone).

This page covers the macOS app. The
[full privacy policy](https://getunibrow.app/privacy/) also covers the iPhone app.

## What it collects

The app collects nothing, for the author or any third party. It has no account,
no analytics, no telemetry and no crash reporting. The project’s website is
separate and counts visits and clicks: see [This website](#this-website).

## What it processes, and where

- **Permission requests, questions and plans** that Claude Code sends to its
  hooks: the tool name and input (for example a command or a file diff), the
  session ID, the working directory, the git branch, and the last assistant
  message when a turn finishes. They go from the hook to the Unibrow app on the
  same Mac over a Unix socket that only your user can open.
  To tell when a request was answered somewhere else, the hook also passes
  the tool calls that ran or were refused (tool name, input and ID); for a
  batch of calls the hook drops their output first. The app only compares
  them with waiting requests and keeps nothing.
- **MCP server requests** (elicitations): the server name, its message, the
  form it asks you to fill in or the link it asks you to open, and the values
  you submit, which go back to Claude Code only. **Alerts**: the API error
  type and message when a turn fails, and the text of an "agent needs input"
  notification. None of it is logged or written to disk.
- **Impact lines** for risky shell commands: the hook looks up, on your Mac
  and read-only, the git remote (host and repository path only, never user
  names or tokens), branches, how many commits or changed files are involved,
  and how many items a folder to be removed holds. Only the resulting short
  lines go to the app with the request. **Subagents**: their IDs and types,
  to show how many are running. **Background work** when a turn ends: the
  list of the session's background tasks that Claude Code passes to the
  `Stop` hook (type, status, description and, for a shell, its command).
  The app shows the running ones under the "update" line and keeps nothing
  else of it. For one that started before the app did, it reads the date of
  the file Claude Code keeps for it, to show its age, never the task's output.
- **Process IDs and window titles**, used only to find and raise the window a
  session runs in. Window titles are read only if you turn on *Exact Window
  Focus* and grant Accessibility access.
- **Claude Code’s session history** (`~/.claude/projects`, with the files of
  its subagents, and the same folder of your other accounts, such as
  `~/.claude-work`), for the **Activity** grid in the menu. The app reads these
  files on this Mac and takes four numbers per day from them: prompts you
  typed, tool calls, sessions, tokens. No text of a prompt, a reply or a command is kept or shown.
- **The projects of your sessions**, for **Claude Code Projects** in the menu. The app
  takes the folder, the date and whether there was a git branch from Claude
  Code’s session files. It does not search your folders. Of a project outside
  Documents, Desktop and similar places it checks whether the folder is still
  there, whether it has a `.git` and, in its `config`, whether the remote is on
  GitHub; a project in those places only when you open it. Nothing else is
  kept, and the list lives only in the app’s memory.

## If you pair an iPhone

Pairing is optional. Without it, nothing in this section happens, and the rest
of this page is the whole story.

With it, your Mac puts what the phone shows into your own private iCloud
database: your projects and sessions, session content, requests that wait for
an answer, and your plan’s usage limits. Until the purchase is confirmed, only
the pairing records and the list of your projects go there. The iPhone puts
there the messages and files you send, and your answers.

That database belongs to your Apple Account. Apple stores it; the author has no
access to it and no copy of it. What exactly is stored, for how long and how to
remove it: [What goes through iCloud](https://getunibrow.app/privacy/).

## Retention

This section is about your Mac.

Requests live in the app’s memory until they are answered, or for at most one
hour. Running-subagent entries are dropped when the agent or session ends, or
after six hours without news from them. “Update” and “finished” notices are kept in memory for at most 30 minutes. Nothing
from your sessions is written to disk, except the Activity grid’s daily
numbers (below). Quitting the app clears everything else.

The Activity grid’s daily numbers are kept for up to three years in
`~/Library/Application Support/Unibrow/activity.json`, readable by you
only. To count nothing twice, the file also holds a number derived from the id
of each counted line, session and answer for the last 60 days, and for each
history file a number derived from its path and how far it was read. Nothing of
the lines themselves. Delete the file to start the count again.

The app stores only its own settings (macOS user defaults). If you use Claude
Code with other configuration folders (`CLAUDE_CONFIG_DIR`), their paths are
among them, so **Projects** knows them after a restart. So are the paths of
projects you clicked that were deleted, the app you last opened one in and those
you added with **Other App…**.

## Files it changes

When you choose **Connect** (or **Connect Claude Code** in the menu), the app
adds its hooks to `~/.claude/settings.json` and keeps a copy of the file as it
was (`settings.json.before-unibrow`). **Disconnect from Claude Code** removes
them. macOS keeps the app’s settings with those of your other apps (user
defaults). Nothing else outside the app’s own folder
(`~/Library/Application Support/Unibrow`) is written.

## Network

Apart from the iCloud sync with a paired iPhone, the app makes one kind of
request on its own: once a day it asks GitHub’s
public API for the latest release of this project, to show an orange dot when
a newer version is out. **Check for Updates…** in the menu asks the same right
away. Only when you choose **Install Update** or **Update to 0.x.y** is that
release downloaded from GitHub. None of these requests carries an identifier
or anything from your sessions; the app keeps only the time of the last
answer, in its settings. To turn the daily check off:
`defaults write dev.andriitk.unibrow checksForUpdatesAutomatically -bool false`.
GitHub may log these requests and downloads under
[GitHub’s privacy statement](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement).

## This website

The project’s website, [getunibrow.app](https://getunibrow.app), is separate
from the app: nothing the app does reaches it. The site is served by GitHub
Pages and counts visits with Cloudflare Web Analytics. A script from
Cloudflare reports each page view: the page, where the visitor came from, the
browser and device type, the country and how fast the page loaded. Cloudflare
says it sets no cookies, stores nothing in the browser and does not
fingerprint visitors; see
[Cloudflare’s privacy policy](https://www.cloudflare.com/privacypolicy/). The
author sees totals only. A content blocker that stops the script changes
nothing on the site.

The site also counts, with GoatCounter, page views and a few clicks: the
download, iPhone app and Copy buttons, links to this repository, whether a demo
or the video was used, and which FAQ questions were opened. The download and
iPhone buttons in the README, and its QR code, go through a short page of the
site that counts the press the same way and takes you on. Each report holds
the name of the page or button, the address of the site you came from, and the
campaign name if the project’s own link carried one. As with any web request,
GoatCounter also receives your IP address and browser type, and derives the
country, browser and system from them. GoatCounter says it keeps the IP address
in memory for up to 8 hours, to count repeated visits once, does not save it,
and sets no cookies; see
[GoatCounter’s privacy policy](https://www.goatcounter.com/help/privacy). Here
too the author sees totals only, and the site works the same if the reports are
blocked.

## Contact

[GitHub Issues](https://github.com/andriitk/unibrow/issues), or a
[private security advisory](https://github.com/andriitk/unibrow/security/advisories/new)
for anything sensitive.
