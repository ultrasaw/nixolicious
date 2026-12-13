# OpenCode tab status

Launch OpenCode with `oc` to show a status symbol followed by the first
word of the conversation title and any number immediately after it (e.g. `MVP 2`).
Labels longer than 20 Unicode code points are truncated.

- Hammer: the selected conversation or any descendant is working or retrying.
- Bell: waiting for a permission or question, including subagent prompts.
- Hourglass: agents are idle, but a shell command or background shell job is still running.
- Clock (🕒): an automation is enabled for this conversation or a descendant.
  A clock alone means the conversation is waiting; it appears beside live work or failure when both apply.
- Checkmark: no agents, shells, or automations are active for this conversation.
- Exclamation mark: no work remains and the root conversation failed or was interrupted.
- Middle dot: no conversation has started yet.

The bell takes priority over working indicators. A completed root does not hide
running children or their shell commands, including descendants in other worktrees.
The plugin checks both the worktree's shell list and the conversation's live
background jobs, so a managed `gh run watch` keeps the hourglass after the agent replies.
Only OpenCode-managed command lifetimes are tracked: a detached daemon launched
with `nohup ... &` can outlive its shell and is not a tracked job.

The existing Zellij bar is unchanged; OpenCode's own session tabs are disabled
by Home Manager (`tabs.mode = "off"`). Use one OpenCode TUI per Zellij tab.
`ocw` uses the same launcher and explicitly opens the current directory.
Direct `opencode` launches and commands such as `oc run` and `oc mini` do not
enable the Zellij indicator. Outside Zellij, `oc` works normally.

The integration is a **CLI-only plugin**, auto-discovered at
`opencode/plugins/zellij-status/tui.js`. It follows the viewed conversation's
root family, not unrelated activity on the same server. It synchronizes existing
descendants, prompts, and shells on attachment and reconnection, then follows live
UI data. It refreshes automations every five seconds while a conversation is selected.
Zellij rendering is debounced independently of events.

On tower, `oc`, `ocw`, and the phone web UI use the same managed OpenCode
server at `127.0.0.1:4096`. The systemd unit is `opencode-web.service`, and
the existing private Tailscale proxy still targets port 4096. The first
switch replaces both old server processes, so wait for active OpenCode work
to finish before activating. Reopen existing terminal clients through `oc`;
the web UI may ask you to sign in again using the managed service password.
Explicit choices such as `oc --standalone` and `oc --server URL` still work.

At the default **Low** transcript verbosity, successful background shell and
subagent notices appear in expandable activity summaries. Failures remain
visible. Use **Open settings → Session → Verbosity** to show each notice inline.

Normal exits restore the previous tab name. The launcher also attempts cleanup
after a TUI crash; killing the entire process group forcibly can leave the last
label behind. Tab moves are detected on the next status/title update. The
ownership journal is written atomically before renaming; manual names are
preserved on cleanup, or adopted as the new restoration target on the next update.

Home Manager installs the launcher and auto-discovered plugin from `dotfiles`.
After activating the configuration, start a fresh shell and restart OpenCode
through `oc`. No npm packages or additional Zellij plugins are required.

The plugins use the v2 `id`/`setup` API (checked against OpenCode 2.0.32 and
Zellij 0.45.1). Context limiting covers OpenAI and
ChatGPT GPT models, with a 320k input cap and 20k compaction buffer. Paste and
thinking and tab preferences are merged into writable `~/.config/opencode/cli.json`;
the first existing file is backed up as `cli.json.before-nix-v2`.

Run the mocked plugin and launcher tests from the repository root:

```sh
node --test tests/*.test.mjs
```
