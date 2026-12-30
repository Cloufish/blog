# Cloufish's Blog

The source of [blog.cloufish.xyz](https://blog.cloufish.xyz), a blog about DevOps and language learning. It is built with [Jekyll](https://jekyllrb.com) and the [Chirpy](https://github.com/cotes2020/jekyll-theme-chirpy) theme, and hosted on Azure Static Web Apps. The Azure setup is in [`infra/`](infra/).

## Add a post

Create `_posts/YYYY-MM-DD-title.md`. The part after the date becomes the address: `/posts/title/`. Start the file with:

```yaml
---
title:
date: YYYY-MM-DD HH:MM:SS +0100
categories: []
tags: []
---
```

Use `+0200` in summer. A post dated in the future is left out until the site is built after that date.

Push to `main` to publish.

## Preview on your PC

In Ubuntu (WSL), from this folder:

```bash
bundle config set --local path ~/.cache/blog-bundle   # first time only
bundle install                                        # first time and after updates
bash tools/run.sh
```

Then open <http://127.0.0.1:4000>.

## Checks

This repo is public, so a Git hook stops commits that contain a private `cloufish.xyz` hostname. Turn it on after each fresh clone:

```bash
git config core.hooksPath tools/hooks
```

The hook does not run for edits made on github.com. There, the build still refuses to publish the site, but the text is already public in the repo.

The build also fails on broken internal links and on file names that Windows cannot store.

## Latest posts on the GitHub profile

A workflow in [Cloufish/Cloufish](https://github.com/Cloufish/Cloufish) reads the blog's feed once a day and lists the five newest posts on the profile. GitHub pauses scheduled workflows after 60 days without a commit in that repo, and the workflow only prevents that once the feed has a post. If the list stops updating, turn it on again:

```bash
gh workflow enable blog-post-workflow.yml -R Cloufish/Cloufish
```
