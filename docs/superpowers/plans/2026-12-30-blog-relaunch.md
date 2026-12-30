# Blog Relaunch Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Relaunch the blog empty, on current Chirpy, at `https://cloufish.xyz`, hosted on Azure Static Web Apps, with new posts listed in the GitHub profile README.

**Architecture:** Jekyll builds in GitHub Actions, which checks the result and uploads `_site` to an Azure Static Web App. Terraform in `infra/` describes the Azure side and is run by the author. DNS stays in Cloudflare and is edited by hand.

**Tech Stack:** Jekyll 4, jekyll-theme-chirpy 7.6, html-proofer 5, GitHub Actions, Terraform with azurerm 5.x, Azure CLI, Bash.

**Spec:** `docs/superpowers/specs/2026-12-30-blog-relaunch-design.md`

## Global Constraints

- No AI-written post text anywhere: no sample, placeholder or "hello world" post. Tests that need a post use one of the author's old posts from commit `b848cb0`, in a temporary copy that is never committed.
- This repo is public. Never commit Terraform state, the deployment token, the subscription ID, the state storage account name, or a homelab hostname or address. Never print a found hostname in a log.
- Do not touch any DNS record except the root and `www` of `cloufish.xyz`.
- Azure: Static Web Apps `Free`, region `eastus2` (West Europe takes no new customers), preview environments off.
- `url: "https://cloufish.xyz"`, `baseurl: ""`.
- Steps marked **[author]** need the author's sign-in or decision. Stop and wait there.
- Ask before each push to `main`, each `terraform apply`, and each action in Task 7.
- Pin every action outside `actions/*` to a commit SHA, with the version in a comment.
- End commit messages with `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.

## Review Focus

1. A post mentions a real homelab hostname: the commit is blocked before it reaches GitHub, and the name is not echoed (Task 1).
2. A file name Windows cannot store, like the old `...Professional?.md`: the build fails and names the file (Task 1).
3. A post dated in the future, or with the wrong time zone, silently does not appear: the build shows a warning (Task 3).
4. A German or French title or file name (`ü`, `é`, `&`): the page exists and the feed stays valid XML (Task 2).
5. A visitor opens an unknown address: they get the site's 404 page with status 404, and no `includeSubDomains` header (Tasks 4 and 5).

## Before starting

- [ ] **[author]** In Ubuntu (WSL): `sudo apt update && sudo apt install -y ruby-full build-essential zlib1g-dev libcurl4 libxml2-utils`. This lets the site build and preview on this PC. `ruby -v` must show 3.1 or newer, but below 4.
- [ ] **[author]** Have an Azure account with an active subscription.
- [ ] Install the Azure CLI: `winget install -e --id Microsoft.AzureCLI`, then open a new terminal.

---

### Task 1: Branch and safety checks

**Files:**
- Create: `tools/check-hostnames.sh`, `tools/check-filenames.sh`, `tools/hooks/pre-commit`
- Test: `tools/test-checks.sh`

**Interfaces:**
- Produces: `tools/check-hostnames.sh PATH...` searches files and folders. Exit 0 if clean, 1 if it finds any `<name>.cloufish.xyz` other than `www`, 2 without arguments. Prints `path:line`, never the hostname.
- Produces: `tools/check-filenames.sh` checks all tracked paths in the current git repo. Exit 1 and print the path if one contains any of `< > : " \ | ? *`, or has a part ending in a dot or space.

- [ ] **Step 1:** `git switch -c relaunch`, then commit `docs/` with message `docs: add relaunch design and plan`.
- [ ] **Step 2: Write the failing tests** in `tools/test-checks.sh`. Each case runs in a `mktemp -d` folder. Build hostnames from `D="cloufish.xyz"` so that the test file itself passes the check.

```bash
expect 0 "root and www allowed"      check_host "https://$D and https://www.$D"
expect 1 "subdomain found"           check_host "see https://private-app.$D/x"
expect 1 "nested and upper case"     check_host "A.B.${D^^}"
expect 0 "similar domain ignored"    check_host "mycloufish.xyz"
expect 0 "wildcard text allowed"     check_host "*.$D"
refute_output "private-app"          check_host "https://private-app.$D"
expect 2 "no arguments"              tools/check-hostnames.sh
expect 1 "question mark in name"     check_name 'a?.md'     # add with: git -c core.protectNTFS=false update-index --add --cacheinfo
expect 0 "accented name allowed"     check_name 'über-été.md'
expect 1 "hook blocks staged name"   commit_with_hook "https://private-app.$D"
expect 0 "hook allows clean commit"  commit_with_hook "https://$D"
```

- [ ] **Step 3:** Run `bash tools/test-checks.sh`. Expected: failures, because the scripts do not exist.
- [ ] **Step 4:** Implement both scripts. `check-filenames.sh` reads `git ls-files -z`.
- [ ] **Step 5:** Implement `tools/hooks/pre-commit`: export the staged versions of added and changed files with `git checkout-index` to a temporary folder, then run `check-hostnames.sh` on it.
- [ ] **Step 6:** Run `bash tools/test-checks.sh`. Expected: all pass, exit 0.
- [ ] **Step 7:** Turn the hook on with `git config core.hooksPath tools/hooks`, set the scripts executable with `git update-index --chmod=+x`, and commit: `feat: block homelab hostnames and invalid file names`.

---

### Task 2: Rebuild the site

**Files:**
- Copy from `cotes2020/chirpy-starter`: `.gitignore`, `.gitattributes`, `.editorconfig`, `Gemfile`, `index.html`, `_plugins/posts-lastmod-hook.rb`, `_data/share.yml`, `_tabs/{archives,categories,tags}.md`, `tools/run.sh`, `tools/test.sh`
- Create: `_config.yml` (from the starter), `_data/contact.yml`, `_tabs/about.md`, `_posts/.gitkeep`, `README.md`, `staticwebapp.config.json`, `Gemfile.lock`
- Create in `assets/img/favicons/`: `favicon.ico`, `favicon-96x96.png`, `favicon.svg`, `apple-touch-icon.png` (180), `web-app-manifest-192x192.png`, `web-app-manifest-512x512.png`
- Delete: `_posts-bak/`, `app.js`, `sw.js`, `feed.xml`, `robots.txt`, `404.html`, `tools/deploy.sh`, `assets/css/style.scss`, `_tabs/resources.md`, `_tabs/contribute.md`, `_data/{date_format,label,rights}.yml`, all old favicon files, `.github/workflows/pages-deploy.yml`

**Interfaces:**
- Produces: `bundle exec jekyll b` writes a deployable `_site/` that includes `staticwebapp.config.json`.

- [ ] **Step 1:** Delete the files above. `_posts-bak` holds one file hidden with skip-worktree, so use `git rm -r --sparse _posts-bak`. Check: `git ls-files _posts-bak | wc -l` prints `0`, and `tools/check-filenames.sh` exits 0.
- [ ] **Step 2:** Copy the starter files. Remove `Gemfile.lock` from `.gitignore` and add `infra/.terraform/`, `*.tfstate*`, `*.tfplan`, `*.tfvars` and `infra/backend.hcl`.
- [ ] **Step 3:** Fill in `_config.yml` from the starter with these values. Everything else keeps the starter's default.

| Key | Value |
|---|---|
| `timezone` | `Europe/Warsaw` |
| `title` | `Cloufish's Blog` |
| `tagline` | `My own internet corner :)` |
| `description` | `Notes on DevOps, homelabs, language learning and linguistics.` |
| `url` / `baseurl` | `https://cloufish.xyz` / empty |
| `github.username` | `Cloufish` |
| `twitter`, `social.email` | removed |
| `social.name` | `Bartholomew Mokrzycki` |
| `social.links` | `https://github.com/Cloufish`, `https://www.linkedin.com/in/cloufish` |
| `theme_mode` | `dark` |
| `avatar` | `/avatar.jpg` |
| `exclude` | starter list plus `infra` |

- [ ] **Step 4:** `_data/contact.yml`: `github`, then `linkedin` with `url: "https://www.linkedin.com/in/cloufish"`, then `rss`.
- [ ] **Step 5:** Write `_tabs/about.md` with the starter's front matter and this text, adapted from the author's GitHub profile:

```markdown
I'm Bartholomew, also known as Cloufish. I'm into DevOps and DevSecOps, and most of what I learn ends up running in my homelab: a Kubernetes cluster that I build and manage from Git.

I'm also learning German and French, mostly by listening.

This blog is where I share what I learn about both.

You can find my projects on [GitHub](https://github.com/Cloufish) and me on [LinkedIn](https://www.linkedin.com/in/cloufish).
```

- [ ] **Step 6:** Write `staticwebapp.config.json`: `responseOverrides.404.rewrite` is `/404.html`; `mimeTypes` maps `.webmanifest` to `application/manifest+json`; `globalHeaders` are exactly:

```json
{
  "Strict-Transport-Security": "max-age=31536000",
  "X-Content-Type-Options": "nosniff",
  "X-Frame-Options": "DENY",
  "Referrer-Policy": "strict-origin-when-cross-origin"
}
```

- [ ] **Step 7:** Make the icons from `avatar.jpg` with PowerShell and `System.Drawing`, cropped to a centred 639×639 square. `favicon.svg` is a small SVG that embeds the 96 px PNG; without it, browsers would show Chirpy's own logo.
- [ ] **Step 8:** Write `README.md` with four short parts: what this repo is; adding a post (file name `_posts/YYYY-MM-DD-title.md` and the front matter keys `title`, `date` with time zone, `categories`, `tags`, but no example prose); previewing with `bash tools/run.sh` in WSL; and turning on the hook after a fresh clone. Say that the hook does not run for edits made on github.com.
- [ ] **Step 9:** In WSL: `bundle config set --local path ~/.cache/blog-bundle`, `bundle lock --add-platform x86_64-linux`, `bundle install`, then `bash tools/test.sh`. Expected: build and html-proofer both succeed.
- [ ] **Step 10: Check the built site.** Expected results:

```bash
grep -c '<entry>' _site/feed.xml                                   # 0
ls _site/posts _site/resources _site/contribute                    # none exist
grep -rlE 'github\.io|Bug ?Bounty|Estonian|cloufisz' _site         # no output
grep -o 'rel="canonical" href="[^"]*"' _site/about/index.html      # https://cloufish.xyz/about/
ls _site/404.html _site/robots.txt _site/staticwebapp.config.json  # all exist
bash tools/check-hostnames.sh _site; echo $?                       # 0
```

- [ ] **Step 11: Check accented names.** Copy the repo to a temporary folder. Add `b848cb0:_posts-bak/2021-06-12-How-To-Take-Better-Notes.md` as `_posts/2021-06-12-über-notizen.md`, with its title changed to `Über l'été & mehr`. Build. Expected: `_site/posts/über-notizen/index.html` exists, `xmllint --noout _site/feed.xml` exits 0, and the feed has one `<entry>`. Delete the temporary folder.
- [ ] **Step 12:** Serve the site with `tools/run.sh` and have the author look at Home and About. Commit: `feat: relaunch on Chirpy 7.6 with a clean slate`.

---

### Task 3: Build and deploy workflow

**Files:**
- Create: `.github/workflows/site.yml`

**Interfaces:**
- Consumes: the scripts from Task 1 and `_site/` from Task 2.
- Produces: jobs `build` and `deploy`. `deploy` reads the secret `AZURE_STATIC_WEB_APPS_API_TOKEN`, which Task 4 sets.

- [ ] **Step 1:** Write `site.yml`.
  - Triggers: `pull_request`; `push` to `main` with `paths-ignore` for `infra/**`, `docs/**` and `README.md`; `workflow_dispatch`. Permissions: `contents: read`. Concurrency group `site`.
  - `build`: `actions/checkout@v7` with `fetch-depth: 0`; `ruby/setup-ruby` (`34b365e1e32b15356c6b9ac5c747c8bcfc9ffd5b`, v1) with Ruby 3.4 and `bundler-cache: true`; `tools/test-checks.sh`; `tools/check-filenames.sh`; `tools/test.sh`; `tools/check-hostnames.sh _site`; upload `_site` as an artifact.
  - Future dates: save the output of `tools/test.sh` with `tee` and `pipefail`. For each line containing `has a future date`, print `::warning::` followed by that line.
  - `deploy`: needs `build`, runs only when `github.ref == 'refs/heads/main'` and the event is not `pull_request`. Uses `Azure/static-web-apps-deploy` (`4d27395796ac319302594769cfe812bd207490b1`, v1) with `action: upload`, `app_location: _site`, `output_location: ""` and `skip_app_build: true`.
- [ ] **Step 2: Test the future-date warning** in a temporary copy: add the same old post dated `2099-01-01`, run the build step's commands, and expect one `::warning::` line and exit 0.
- [ ] **Step 3:** Commit `ci: build, check and deploy to Azure`. Push `relaunch` and open a pull request. End its description with the Claude Code line.
- [ ] **Step 4:** Run `gh pr checks --watch`. Expected: `build` passes and `deploy` is skipped. Do not merge yet, because the deploy secret does not exist.

---

### Task 4: Azure resources and first deploy

**Files:**
- Create: `infra/versions.tf`, `infra/variables.tf`, `infra/main.tf`, `infra/outputs.tf`, `infra/backend.hcl.example`, `infra/README.md`, `infra/.terraform.lock.hcl`

**Interfaces:**
- Produces variables: `location` (string, `"eastus2"`), `domain` (string, `"cloufish.xyz"`), `custom_domains_enabled` (bool, `false`).
- Produces resources: `azurerm_resource_group.blog` (`rg-blog`), `azurerm_static_web_app.blog` (`swa-blog`), and `azurerm_static_web_app_custom_domain.apex` and `.www`, both with `count = var.custom_domains_enabled ? 1 : 0`.
- Produces outputs: `default_host_name`, `deployment_token` (sensitive), `apex_validation_token` (null until domains are on).

- [ ] **Step 1:** Write the Terraform files.
  - `required_version = ">= 1.10"`, `azurerm ~> 5.16`, and an empty `backend "azurerm" {}` block filled from `backend.hcl`.
  - Set `resource_providers_to_register = ["Microsoft.Web"]`. Version 5 of the provider registers nothing by default, so a new subscription would fail without it.
  - The app sets `lifecycle { ignore_changes = [repository_branch, repository_url] }`, because deploys change both in Azure.
  - `apex` uses `validation_type = "dns-txt-token"`, and `www` uses `"cname-delegation"`.
- [ ] **Step 2:** Run `terraform -chdir=infra fmt -check`, `terraform -chdir=infra init -backend=false` and `terraform -chdir=infra validate`. Expected: `Success! The configuration is valid.`
- [ ] **Step 3:** Write `infra/README.md` as a PowerShell runbook, with one sentence on what each command does and why. State setup:

```powershell
az login
az account show --query "{name:name, id:id}"
az provider register --namespace Microsoft.Storage --wait
az group create -n rg-tfstate -l polandcentral
$sa = "stblogtf" + (Get-Random -Minimum 100000 -Maximum 999999)
az storage account create -n $sa -g rg-tfstate -l polandcentral --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 --allow-blob-public-access false --allow-shared-key-access false
az storage account blob-service-properties update -n $sa -g rg-tfstate --enable-versioning true
az role assignment create --assignee (az ad signed-in-user show --query id -o tsv) --role "Storage Blob Data Contributor" --scope (az storage account show -n $sa -g rg-tfstate --query id -o tsv)
az storage container create -n tfstate --account-name $sa --auth-mode login
```

  `backend.hcl` holds `storage_account_name`, `container_name = "tfstate"`, `key = "blog.tfstate"`, `use_azuread_auth = true` and `use_cli = true`. The role can take a few minutes to work; if the last command is refused, wait and run it again.
- [ ] **Step 4:** Commit `feat: describe Azure hosting in Terraform`, including `.terraform.lock.hcl`. Check with `git ls-files infra` that no state file or `backend.hcl` is tracked.
- [ ] **Step 5: [author]** Run the state setup, then `terraform -chdir=infra init -backend-config="backend.hcl"` and `terraform -chdir=infra plan`. Expected: `2 to add, 0 to change, 0 to destroy`.
- [ ] **Step 6: [author]** Run `terraform -chdir=infra apply`. Then `az staticwebapp show -n swa-blog -g rg-blog --query sku.tier` prints `"Free"`.
- [ ] **Step 7:** In Git Bash, store the token without showing it: `terraform -chdir=infra output -raw deployment_token | gh secret set AZURE_STATIC_WEB_APPS_API_TOKEN -R Cloufish/blog`.
- [ ] **Step 8: [author]** Approve merging the pull request. Then watch the run on `main`. Expected: `build` and `deploy` pass.
- [ ] **Step 9: Check the live Azure address** (`H` is `default_host_name`):

```bash
curl -s -o /dev/null -w '%{http_code}\n' "https://$H/"          # 200
curl -s -o /dev/null -w '%{http_code}\n' "https://$H/nope"      # 404
curl -s "https://$H/nope" | grep -c "misplaced that URL"        # 1 or more
for p in / /nope /feed.xml; do curl -sI "https://$H$p" | grep -i strict-transport; done
```

  Every `Strict-Transport-Security` line must be `max-age=31536000`, without `includeSubDomains`. **If it is still there, stop: do not start Task 5.** Attaching the domain would force HTTPS on every homelab subdomain for anyone who visits the blog.

---

### Task 5: Connect cloufish.xyz

**Files:**
- Modify: `infra/variables.tf` (default of `custom_domains_enabled` becomes `true`), `infra/README.md` (DNS steps)

**Interfaces:**
- Consumes: `default_host_name` and `apex_validation_token` from Task 4.

- [ ] **Step 1: [author]** In Cloudflare, export the DNS records and keep the file outside this repo. It is the backup and the list to compare with afterwards. Note which subdomains answer now.
- [ ] **Step 2: [author]** Replace the `www` record with a CNAME to `default_host_name`, set to DNS only.
- [ ] **Step 3:** Set `custom_domains_enabled` to `true`. **[author]** runs `plan` (expected: `2 to add`) and `apply`.
- [ ] **Step 4: [author]** Add a TXT record at the root (`@`) with the value of `terraform -chdir=infra output -raw apex_validation_token`. Terraform does not wait for this check, so repeat `az staticwebapp hostname list -n swa-blog -g rg-blog -o table` until both names show `Ready`.
- [ ] **Step 5: [author]** Replace the root record with a CNAME to `default_host_name`, set to DNS only.
- [ ] **Step 6: [author]** In the Azure Portal, open the app's Custom domains page and set `cloufish.xyz` as default. If the Free plan does not allow it, set the `www` record to proxied and add a Cloudflare redirect rule from `www.cloufish.xyz/*` to `https://cloufish.xyz/`, keeping the path, with status 301.
- [ ] **Step 7: Check the domain:**

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://cloufish.xyz/                                     # 200
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' https://www.cloufish.xyz/about/           # 301 or 302 https://cloufish.xyz/about/
curl -s -o /dev/null -w '%{http_code}\n' http://cloufish.xyz/                                      # 301 or 302
for u in https://cloufish.xyz/ https://cloufish.xyz/nope https://www.cloufish.xyz/; do curl -sI "$u" | grep -i strict-transport; done   # never includeSubDomains
```

- [ ] **Step 8: [author]** Compare a new Cloudflare export with the first one. Only root and `www` may differ. Check that the subdomains noted in Step 1 still answer.
- [ ] **Step 9:** Run `apply` once more so that Terraform records the cleared validation token, then `plan`. Expected: `No changes.` Commit `feat: serve the blog at cloufish.xyz` through a pull request.

---

### Task 6: Latest posts in the profile README

**Files (repo `Cloufish/Cloufish`, cloned next to this one):**
- Modify: `README.md`, `.github/workflows/blog-post-workflow.yml`

- [ ] **Step 1:** In `README.md`, insert this between "Apps I build for myself" and "What I work with":

```markdown
### ✍️ Latest blog posts

<!-- BLOG-POST-LIST:START -->
<!-- BLOG-POST-LIST:END -->

➡️ [Read the blog](https://cloufish.xyz)
```

- [ ] **Step 2:** Update the workflow: `cron: "0 5 * * *"` plus `workflow_dispatch`; `permissions: contents: write`; `actions/checkout@v7`; `gautamkrishnar/blog-post-workflow` (`7d88c6958c21b0d0032567cd37f0eb93f1afce8b`, v1) with:

| Input | Value |
|---|---|
| `feed_list` | `https://cloufish.xyz/feed.xml` |
| `max_post_count` | `5` |
| `date_format` | `UTC:d mmm yyyy` |
| `template` | `- [$title]($url) · $date$newline` |

- [ ] **Step 3: [author]** Review the diff and approve the push, since this page is public.
- [ ] **Step 4:** Run `gh workflow enable blog-post-workflow.yml -R Cloufish/Cloufish`, then start it with `gh workflow run`. Expected: it succeeds, logs `0 blog posts fetched`, and leaves the README unchanged.
- [ ] **Step 5:** Add to this repo's `README.md`: GitHub pauses scheduled workflows after 60 days without commits, and the action's keep-alive only works once the feed has a post. If the first post comes later than that, run the enable command again.

---

### Task 7: Take the old sites offline

Start only when every check in Task 5 has passed. **[author]** confirms each step separately.

- [ ] **Step 1:** Show the author the current `gh-pages` commit SHA, so it can be restored, then `gh api -X DELETE repos/Cloufish/blog/pages` and `git push origin --delete gh-pages`.
- [ ] **Step 2:** `gh api -X DELETE repos/Cloufish/cloufish.github.com/pages`, then `gh repo archive Cloufish/cloufish.github.com`.
- [ ] **Step 3:** After GitHub's cache clears, check that `https://cloufish.github.io/` and `https://cloufish.github.io/blog/` return 404, and that `/CTF-WriteUps/` and `/knowledge-base/` answer as before.
- [ ] **Step 4:** Clone `Cloufish/blog` into a new temporary folder on Windows. Expected: no checkout error. Delete that folder.

## Finished when

Every "Done when" line in the spec holds. The author's first post is the last check of the feed, the site and the profile list.
