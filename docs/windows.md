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
   git clone https://github.com/samjackson24816/friend-rec.git ~/friend-rec && ~/friend-rec/scripts/setup-wsl.sh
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

Install the Claude desktop app on Windows. Start a new Code session, open the **Runs on** menu, choose **Other machines**, then Ubuntu, and open `~/friend-rec`. Claude then works inside Linux.

Keep the project in the Linux home folder. Under `C:` it is slow, and the site doesn't refresh when files change.

## Each day

```bash
cd ~/friend-rec && git pull && cd web && npm install && npm run db:start && npm run dev
```

Open http://localhost:5173 in a Windows browser. The other commands are in [the website README](../web/README.md).
