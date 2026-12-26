# Working on Windows

The website and database run on Windows inside WSL, which is Ubuntu Linux running within Windows. The iOS app can only be built on the Mac.

| Where | What |
|---|---|
| Windows (WSL) | Website, database, privacy tests, docs |
| Mac | iOS app, App Store uploads |

GitHub connects the two. Run `git pull` before starting on either computer, and push when you stop.

## Set up

You need Windows 11, or Windows 10 version 2004 or later, about 20 GB free, and permission to install software.

1. Open PowerShell as administrator, run this, and restart:

   ```powershell
   wsl --install
   ```

2. Open **Ubuntu** from the Start menu and choose a Linux username and password.

3. In Ubuntu, download the project and set everything up. It asks for the Linux password, and the first run downloads several GB:

   ```bash
   git clone https://github.com/samjackson24816/friend-rec.git ~/projects/friend-rec && ~/projects/friend-rec/scripts/setup-wsl.sh
   ```

   It installs Node, Docker and the GitHub tool, builds the website, starts the test database and runs the privacy tests. If something fails, it's safe to run again.

4. In PowerShell, run `wsl --shutdown`, then open Ubuntu again.

5. Let Ubuntu push to GitHub. Choose GitHub.com, HTTPS, and sign in with the browser:

   ```bash
   gh auth login
   ```

6. Use the same name and email as on the Mac, so commits match:

   ```bash
   git config --global user.name "Your name"
   git config --global user.email "Your email"
   ```

## Work with Claude

Install the Claude desktop app on Windows. Start a new Code session, open the **Runs on** menu, choose **Other machines**, then Ubuntu, and open `~/projects/friend-rec`. Claude then works inside Linux.

Keep the project in the Linux home folder. Under `C:` it is slow, and the site doesn't refresh when files change.

## Each day

```bash
cd ~/projects/friend-rec && git pull && cd web && npm install && npm run db:start && npm run dev
```

Open http://localhost:5173 in a Windows browser. The other commands are in [the website README](../web/README.md).

## Keep agents running all day

Windows holds the games, SolidWorks and the Claude app. All code stays in `~/projects` in Ubuntu, with one GitHub repository per project.

1. In a normal PowerShell window, run this. It keeps the computer awake while plugged in, leaves half the memory and four threads for Windows, and starts agents when you sign in:

   ```powershell
   irm https://raw.githubusercontent.com/samjackson24816/friend-rec/main/scripts/pc/windows.ps1 | iex
   ```

2. In Ubuntu, run this. It installs Claude Code and stops Ubuntu from opening Windows files and programs:

   ```bash
   ~/projects/friend-rec/scripts/pc/ubuntu.sh
   ```

3. In PowerShell, run `wsl --shutdown`, then open Ubuntu again.

4. Sign in to Claude, add the project, and answer the first-time questions. To leave without stopping it, press Ctrl+B, then D:

   ```bash
   claude auth login
   agents add ~/projects/friend-rec
   agents open
   ```

The project then appears under Code in the Claude phone app and at claude.ai/code. Other commands are `agents list`, `agents stop` and `agents start`.

- **Restarts:** agents come back after you sign in to Windows, not before. In Windows Update, set active hours to when you use the computer.
- **Before a game:** run `agents stop`. If the game still needs memory, run `wsl --shutdown`, which also stops the database.
- **If the Claude app can't open Ubuntu folders:** in `/etc/wsl.conf`, change `enabled = false` to `true` under `interop` and `automount`, then run `wsl --shutdown`. Blocking Windows files prevents accidents, but an agent that can use Docker could get around it.

## Local models

These run on the graphics card, cost nothing per use and work offline. They are weaker than Claude's own models, so use them for small, clear tasks. They need an NVIDIA card:

| Graphics memory | Suggestion |
|---|---|
| 24 GB or more | `qwen3.8` |
| 12 to 23 GB | `nemotron-3.5-lightning`, partly in normal memory, so slower |
| 8 to 11 GB, with 32 GB of normal memory | Qwen3.6-35B-A3B, mostly in normal memory |
| Less than 8 GB | Not worth it for coding |

```bash
~/projects/friend-rec/scripts/pc/local-models.sh
```

It checks the card, installs what the model needs and prints the commands to download a model and start Claude Code with it. Remote Control needs a Claude account, so local agents can't be used from the phone app this way. Stop them before gaming, because both need the graphics card.

### On an 8 GB card

Ubuntu needs a 20 GB memory limit for this. In `.wslconfig` in your Windows user folder, set `memory=20GB`, then run `wsl --shutdown`.

| Command | What it does |
|---|---|
| `local-model download` | First time only, about 18 GB |
| `local-model start` | Starts it, which takes a minute or two. Needed after each restart |
| `claude-local` | Opens Claude Code with the local model. The normal `claude` command doesn't change |
| `local-model key` | Shows the key for chatting at http://localhost:8081 |
| `local-model stop` | Frees the graphics card and memory |

On the Dell Pro Max 16, with an 8 GB RTX PRO 2000, it writes about 32 tokens a second and the first reply starts after about 30 seconds. Windows had only about 3 GB of memory free while it ran, so stop it when you aren't using it.

## If the computer freezes

If PowerShell takes minutes to open, or File Explorer and the taskbar stop responding, look for a network drive that can't be reached, such as a school drive when you're at home. Press Ctrl+Shift+Esc, choose **Run new task** and open `cmd`. This lists the saved drives:

```bat
reg query HKCU\Network /s
```

This removes one, here `X:`, without touching the files on it. Restart afterwards:

```bat
reg delete HKCU\Network\X /f
```
