# Publishing

GitHub holds the source and builds the ZIP. CurseForge hosts the addon for its app. No updater runs inside WoW, and updating the addon keeps the character data in `WTF`.

## First release

1. Commit and push the repo changes to GitHub. Check that **Actions → Check addon** passes.
2. In GitHub, open **Releases → Draft a new release**. Create the tag `v0.4.5` against the commit containing these changes, add release notes, and publish. Leave CurseForge configuration empty for this first run: **Publish addon** will attach `ProfitAndLoss-0.4.5.zip` to the release and skip the CurseForge upload. A tag push alone does not publish a release.
3. [Create a CurseForge project](https://authors.curseforge.com/#/projects/create/choose-game) under **World of Warcraft**. Use **Profit & Loss** if the name is available. Add a summary, description, logo, relevant categories, and your chosen license. The repo currently has no license file; make that choice before publication. Add the GitHub repository as the source link and its Issues page as the support link. ElvUI is not a dependency.
4. Upload the attached `ProfitAndLoss-0.4.5.zip` to the project. Use **Release**, select the compatible **Forever** game version, and submit it for review. The current TOC targets interface `16001` (client `1.60.1`). Check that CurseForge offers that client; stop and check its support if it does not. Use the installable addon ZIP, rather than GitHub's “Source code (zip)”.

CurseForge requires an approved project and a Release file for app availability. [Submission details](https://support.curseforge.com/support/solutions/articles/9000197241-creating-and-submitting-a-project).

Suggested summary:

> A small session gold tracker for WoW Forever, with seven days of profit and loss history.

Use [logo.png](logo.png) for the project logo. The README's opening description and preview images can be used for the listing. Add a real in-game screenshot if you have one.

## Connect future updates

In **GitHub → Settings → Secrets and variables → Actions**, add:

| Kind | Name | Value |
| --- | --- | --- |
| Repository variable | `CURSEFORGE_PROJECT_ID` | Numeric ID shown on your CurseForge project |
| Repository variable | `CURSEFORGE_GAME_VERSION_ID` | API ID for the supported Forever version |
| Repository secret | `CF_API_TOKEN` | Your CurseForge author upload token |

Create the token on the [CurseForge API Tokens page](https://authors.curseforge.com/account/api-tokens). This uses the [author upload API](https://support.curseforge.com/support/solutions/articles/9000197321-curseforge-upload-api), not a third-party catalog API key.

Find the game version ID from the repo with Python 3.10 or newer. In Bash, this prompts for the token without putting it in command history:

```bash
read -rsp 'CurseForge token: ' CF_API_TOKEN
export CF_API_TOKEN
python3 scripts/curseforge.py versions
unset CF_API_TOKEN
```

Use the ID in the first column. This is **not** the TOC interface number `16001`. The command filters by both version and Forever's version type, using the same type ID as the [BigWigs packager](https://github.com/BigWigsMods/packager/blob/master/release.sh). If the client changes, update the TOC interface and this repository variable together.

The workflow adds `X-Curse-Project-ID` to the packaged TOC using the repository variable. It checks the release tag, project ID, and game version before uploading. Tokens stay in GitHub Secrets; they are never bundled with the addon.

## Subsequent releases

1. Change `## Version` in `ProfitAndLoss/ProfitAndLoss.toc`, for example to `0.4.6`. Add release notes to `CHANGELOG.md`.
2. Run the checks and build the manual-download ZIP:

   ```bash
   lua5.1 tests/run.lua
   python3 -m unittest discover -s tests -p 'test_*.py'
   python3 scripts/package.py
   ```

3. Update the README's ZIP link, commit the changes and new ZIP, and push.
4. Publish a GitHub release tagged `v0.4.6` with the relevant notes. **Publish addon** tests the tagged code, builds one ZIP, attaches it to GitHub, and sends it to CurseForge. A GitHub prerelease becomes a CurseForge **Beta**; a normal release becomes **Release**.
5. Check the GitHub workflow and CurseForge file status. After approval, check installation and updates in the CurseForge app with the Forever game installation selected.

The manually uploaded `0.4.5` is already on CurseForge: start automation with the next version. Do not rerun the first release after configuring uploads, or rerun a successful upload job. If an upload times out, check the CurseForge file list before retrying to avoid a duplicate file.

With all three settings absent, releases publish only to GitHub. Partial configuration fails the workflow instead of silently skipping CurseForge.

For a local check against the API without uploading, build with the project ID, then use a saved GitHub release event JSON:

```bash
python3 scripts/package.py --output-dir .release --tag v0.4.5 --curse-project-id YOUR_PROJECT_ID
python3 scripts/curseforge.py upload --archive .release/ProfitAndLoss-0.4.5.zip --event release-event.json --dry-run
```

The dry run needs the same three environment variables as the workflow. Live upload and app availability can only be checked once the CurseForge project and credentials exist.
