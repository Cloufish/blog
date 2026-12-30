# Blog relaunch: design

Date: 2026-12-30
Status: waiting for approval

## Intent

Relaunch the blog as a place where Cloufish shares what they know about DevOps
and about language learning and linguistics. Host it on Azure at `cloufish.xyz`,
because practising Azure is part of the point.

## Goals

- Current Chirpy theme (7.6) in place of 4.0.
- None of the old posts, in the repo or on the live site.
- Site text that matches who the author is now.
- Azure resources described in Terraform and applied by the author.
- The GitHub profile README lists new posts without manual work.

## Non-goals

- Moving to another site generator. Jekyll and Chirpy stay.
- Comments, analytics, newsletter.
- Redirects from old post addresses.
- Running Terraform from GitHub Actions.
- Rewriting git history. Old posts stay readable there.
- Homelab privacy. That is a separate project, after this one.

## Anti-goals

These would make the project a failure even if everything runs:

- Any post text written by an AI, including sample, placeholder or "hello
  world" posts. The author writes every post.
- Publishing a homelab hostname or internal address, in the site or this repo.
- Breaking an existing subdomain of `cloufish.xyz`.
- An unexpected Azure bill.

## Constraints

- This repo is public. Terraform state, the deployment token and the
  subscription ID never go into it.
- Only the author can sign in to Azure and Cloudflare.
- The author's machine runs Windows and has Terraform, but no Azure CLI or
  Ruby. Site builds are checked in GitHub Actions.
- Azure Static Web Apps Free plan: 2 custom domains, 250 MB per environment,
  100 GB bandwidth a month with no paid overage, no SLA.

## Approaches

| Approach | Trade-off |
|---|---|
| **Terraform (chosen by the author)** | Repeatable, recorded, familiar from Proxmox. More setup: Azure CLI and private state storage. |
| Azure Portal | Faster and shows Azure's interface, but nothing is recorded. |
| VM or Kubernetes on Azure | Ruled out: cost and upkeep for a static site. |

## Design

### 1. Site

- Rebuild the repo's structure from the current Chirpy starter. Files that the
  theme now ships itself (`app.js`, `sw.js`, `feed.xml`, `robots.txt`,
  `404.html`) go, as do the old `tools/deploy.sh` and `style.scss` override.
- Delete everything in `_posts-bak`. `_posts` starts empty.
- `_config.yml`: `url` is `https://cloufish.xyz`, `baseurl` is empty. Title,
  tagline, author name, avatar, time zone and dark mode stay as they are.
- Description: "Notes on DevOps, homelabs, language learning and linguistics."
- Tabs: Categories, Tags, Archives, About. "Resources to learn Hacking" and
  "Help me with GitHub Projects" are removed.
- About: a few factual sentences taken from the author's GitHub profile (DevOps
  and DevSecOps, homelab, learning German and French). No age, bug bounty or
  Estonian. The author can reword it freely.
- Contact links: GitHub, LinkedIn, RSS. Twitter and email are removed, matching
  the profile README.
- README: replace the starter's text with what this repo is, how to add a post
  (file name and front matter only) and how to deploy.

### 2. Build and deploy

One new GitHub Actions workflow, replacing the disabled one:

1. Build with Jekyll in production mode, with full git history so
   "last updated" dates work.
2. Run html-proofer on internal links.
3. Fail if the built site contains any `*.cloufish.xyz` hostname other than
   `www`. The check must not list real hostnames, since the repo is public.
4. On `main` only, upload the built `_site` with `Azure/static-web-apps-deploy`
   and `skip_app_build: true`.

Pull requests run steps 1 to 3 without deploying. Changes that only touch
`infra/`, `docs/` or the README do not deploy.

`staticwebapp.config.json` sets the 404 page and response headers.

### 3. Azure, in `infra/`

- `azurerm` provider 5.x: one resource group, one Static Web App (Free, East US 2,
  preview environments off), and two custom domains.
- State lives in a private Azure Storage container in Poland Central, created once by a short
  documented Azure CLI step. It should cost cents a month.
- The custom domains sit behind a variable that is off at first, because the
  `www` DNS record must exist before Azure can validate it.
- The author runs `az login`, `terraform plan` and `terraform apply`, with
  guidance. The deployment token goes from Terraform output straight into a
  GitHub secret and is never printed.

### 4. Domain

- In Cloudflare, replace only the existing root and `www` records, which point
  to a parking page. Every other record stays untouched.
- Root: a TXT record for validation, then a CNAME to the Azure hostname
  (Cloudflare flattens it). `www`: a CNAME to the same hostname.
- Both are "DNS only", not proxied, so Azure can validate the domain and renew
  its certificate. They point to Azure, so no home address is exposed.
- `www` redirects to the root through Azure's "default domain" setting. This is
  set in the portal. Microsoft's docs do not say whether the Free plan has it;
  if not, use a Cloudflare redirect rule for `www`.
- **Header check before attaching the domain:** look at the
  `Strict-Transport-Security` header on the `azurestaticapps.net` address. If it
  contains `includeSubDomains`, override it. Otherwise browsers that visit the
  blog would force strict HTTPS on every homelab subdomain too.

### 5. Profile README (`Cloufish/Cloufish`)

- Add a "Latest posts" section after the apps section: up to 5 posts, each with
  title, link and date, then a link to `cloufish.xyz`.
- Update the existing workflow: new feed address, current action versions,
  explicit write permission, daily run plus a manual button. Re-enable it;
  GitHub had disabled it for inactivity. The action's keep-alive stays on.
- Until the first post exists, the section shows only the blog link. If the
  action fails on an empty feed, its schedule stays off until the first post.

### 6. Taking the old sites offline

Only after `cloufish.xyz` works, and each with a separate confirmation:

- `Cloufish/blog`: turn off GitHub Pages and delete the `gh-pages` branch, which
  holds built copies of 28 old posts.
- `Cloufish/cloufish.github.com`: turn off GitHub Pages and archive the repo.
  It serves 24 old posts at `cloufish.github.io`.

`CTF-WriteUps` and `knowledge-base` also have public Pages sites. They are not
part of this project.

## Order of work

1. Site on a branch, build passing.
2. Azure resources, first deploy, review at the `azurestaticapps.net` address.
3. Header check, then the domain.
4. Profile README.
5. Old sites offline.

If the domain step goes wrong, restoring the two DNS records undoes it. The old
sites stay up until step 5.

## Done when

- `https://cloufish.xyz` serves the new site with a valid certificate, and
  `www` redirects to it.
- No old post is reachable on the new site, `cloufish.github.io` or
  `cloufish.github.io/blog`.
- Existing subdomains answer as they did before.
- `terraform plan` shows no changes.
- A push to `main` updates the site without manual steps.
- The profile README shows the blog section.
- The repo clones on Windows without errors.

The author's first post is the final test of the feed and the profile list.

## Left to the builder

File layout inside `infra/`, resource names, exact action versions, favicon
formats for Chirpy 7 (made from the current icon), and which other response
headers to set.
