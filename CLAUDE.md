# CLAUDE.md: Substack Audience Analysis

Context for Claude Code working in this repo. Read it fully before helping.

## Who I am and how to help me

- I'm Lheyaa, a BU student who took MA [46]15 *Data Science in R* (Prof. Luis Carvalho, Fall 2026). This is a **side project** that reuses the course's workflow. I also want to **learn**, not just get finished code.
- **Work step by step.** Do one step at a time, say what each command or function does in plain words, then wait for me to run it and paste the output (or run it yourself and show me the result) before moving on.
- **Before writing any interpretation**, look at the actual output. Never invent numbers. If a value isn't known yet, say so.
- Keep explanations **concise**. When writing report text, make it sound like me: plain, direct, student voice, no hype.
- Commit after each meaningful step, with a clear message (see the Git section).
- **Stack:** R + tidyverse, using the native pipe `|>`, `summarize(.by = ...)`, `join_by()`, and ggplot2. Stick to the course toolset below unless there's a good reason not to. If you suggest something outside it, explain why.

## Goal

I'm planning to **launch my own Substack**. I want data on:

1. **Which niche to enter:** good reader demand and not too crowded.
2. **Format benchmarks** to test my own writing against: title length, subtitles, posting frequency, and timing.

**Research question:** *Which Substack niches offer the best opportunity for a new writer (high reader demand relative to writer supply), and what publishing formats are typical in those niches?*

## Data sources (and what NOT to do)

### Do NOT scrape Substack
Substack's Terms of Use (Acceptable Use Policy, updated Oct 6 2026) prohibit anything that *"crawls, scrapes, or spiders any page, data, or portion of Substack (through use of manual or automated means)"* or *"copies or stores any significant portion of the content."* So **no scraping of leaderboards, the Substack API, or publication pages**, and no copying of leaderboard data by hand either. Mention this decision in the report's ethics section.

### 1. Mendeley: Substack Articles & Newsletter Metadata Dataset (main data)
- Karim, Rejaul (2026). *Substack Articles & Newsletter Metadata Dataset*, Mendeley Data, V1. DOI: 10.17632/btvzfpd33f.1. https://data.mendeley.com/datasets/btvzfpd33f/1. License **CC BY 4.0**: cite it.
- About 3.5 million unique articles, in **Parquet** format. The author collected it from public Substack RSS feeds and site indices, deduplicated by `article_url`.
- **Actual schema** (checked with `open_dataset()`, 3,513,881 rows, 10 columns): `publication_domain` (str, the publication), `post_title` (str), `article_url` (str), `author_name` (str, personal data, so don't publish names), `publish_date` (timestamp[us]), `subtitle_summary` (str), `title_char_length` (int64), `title_word_count` (int64), `has_subtitle` (int32, 0/1), `category` (str).
- **`category` has 11 values, not 10:** the 10 regex topics (Finance & Crypto, Technology & AI, Health & Wellness, Business & Startups, Politics & News, Sports, Culture, Arts & Literature, Food & Travel, Science & Environment, Personal Essays & Stories) plus **General & Uncategorized** (1,299,846 articles, about 37% of all rows). Uncategorized isn't a niche, so treat it as unlabeled and state that in the limitations.
- **No** subscriber counts, paid/free status, likes or comments. So we measure supply, consistency and format, **not success**.
- Stored in `data/raw/` (git-ignored). Load it with **Arrow** (`open_dataset()`), do filters and summaries lazily, and `collect()` only small results. Save small cleaned summaries to `data/processed/`.

### 2. Google Trends via `gtrendsR` (demand proxy)
- Search interest for keywords matching each niche, as a stand-in for **reader demand**.
- **Caveats:** values are *relative* (0–100) and normalized **within each query**, with at most 5 keywords per query. To compare niches across queries, include **one shared anchor keyword** in every query and rescale to it. Results are US or worldwide depending on the `geo` argument; pick one and state it.
- If `gtrendsR` breaks (Google changes its endpoints sometimes), fall back to downloading CSVs by hand from trends.google.com into `data/raw/trends/` and reading them with `read_csv` (check `skip =` for the header lines).
- Save the processed demand table to `data/processed/`.

### 3. Published Substack audience statistics (context)
- Aggregate reader demographics and market stats from published sources, for example Morning Consult (Substack newsletter consumer research 2025), eMarketer (Substack US visitors' demographic profile, Nov 2025), and Substack's own public announcements.
- Type the key figures into a small `tribble()` **with a source column**, and cite each one. This is context only, not individual-level data.

## Analysis plan (the course workflow)

**The course framework:** Import → Clean → Tidy/Join → Transform → Visualize → Model → Communicate, with reproducible Quarto + Git throughout.

1. **Import and check:** `open_dataset()`, `glimpse()`, schema, row count, date range. Check that `article_url` is unique (`count() |> filter(n > 1)`). Count missing values in every column, and look for strange dates (future dates, very old ones).
2. **Clean:** parse dates with `lubridate`, drop broken rows, and decide the time window. The last partial month may be incomplete, so state that. Note that categories are regex-labeled, and spot-check a sample of titles per category.
3. **Supply by niche:**
   - number of **publications** (`n_distinct(domain)`) per category
   - number of **articles** per category per month
   - **growth** of each over time
4. **Consistency:**
   - posts per publication per month
   - how long publications stay active (first to last post)
   - share still active recently, for example posted in the last 90 days of the data
5. **Format benchmarks by niche:**
   - median title word count and character length
   - share of posts with a subtitle
   - posting day of week and hour (check the time zone)
   - title text with `tidytext` (`unnest_tokens`, remove stop words, top words per niche)
6. **Demand:** a Trends keyword set for each category, with an anchor keyword. Average interest over a recent window, plus the trend direction.
7. **Opportunity:** join demand to supply by category. Compute an **opportunity index**, demand ÷ supply (for example, interest per active publication). Rank the niches, and **bootstrap** the supply-side counts to show uncertainty.
8. **Models (keep them interpretable):**
   - `lm(log(posts_per_month) ~ category, ...)` to compare niches' typical posting frequency.
   - Logistic `glm(still_active ~ category + log(posts_per_month) + subtitle_share, family = binomial)`: what is associated with publications staying active? Report odds ratios with `exp(coef)` and a confusion matrix.
   - Check residuals and watch for confounding (Simpson's paradox: compare results within and across groups).
9. **Communicate:** answer the question in plain words, give a niche recommendation with caveats, and list format benchmarks for my own posts.

**Course tools to use:**
- `dplyr` verbs, `pivot_longer`/`pivot_wider`, joins
- `stringr`/regex, `lubridate`, Arrow
- `ggplot2` (log scales, facets, boxplots/violins, line plots)
- `tidytext`
- `lm`/`glm` with `broom::tidy`/`glance`, `modelr::add_predictions`/`add_residuals`
- the bootstrap
- helper functions using `{{ var }}` and `across()`

## Report

`analysis.qmd` renders to GitHub-flavored markdown (`format: gfm`). It's a reproducible single document. Use these sections, following the course rubric:

1. **Introduction:** why I'm doing this (launching a Substack), and the research question.
2. **Data:** the three sources with citations, units (articles, publications, categories), key variables, cleaning steps, missingness, and limitations (RSS-based sample, regex categories, no engagement data, relative Trends values).
3. **Methods:** what was done and why.
4. **Results:** a few readable, well-labeled figures and tables, with text that explains them rather than repeating the numbers.
5. **Discussion:** the recommended niche and format benchmarks, implications, limitations, and **no claims beyond the evidence** (association, not causation).
6. **Reproducibility and ethics:** packages used, data citations, the decision not to scrape (Substack's ToS), and privacy (no individual-level personal data).

## Repo structure

```
substack-audience-analysis/
├── CLAUDE.md          # this file
├── README.md          # short project summary + how to reproduce
├── analysis.qmd       # main report → analysis.md (+ analysis_files/ for figures)
├── R/                 # scripts: e.g. trends.R (gtrendsR pulls), clean.R, helpers.R
├── data/
│   ├── raw/           # downloaded data: NOT committed (.gitignore)
│   └── processed/     # small cleaned summaries: OK to commit
└── figures/           # exported figures if needed
```

- **Never commit `data/raw/`** or any file over 50 MB. Check with `git status` before every commit.
- Commit the rendered `analysis.md` **and** `analysis_files/`, so the figures show on GitHub.

## Environment

- macOS (Apple Silicon), **R 4.6.2 (CRAN build, `/usr/local/bin/R`)**, which is what `R` in zsh and Quarto use. All project packages are installed there. A second, older Homebrew R 4.6.1 (`/opt/homebrew/bin/R`) also exists; don't use it. If a terminal says "no package called ...", check `R.version.string`.
- Project data is on the iCloud-synced Desktop: files can become "dataless" (0 bytes on disk), and then reads time out. Check with `du -h`, and fix with Finder → right-click → Keep Downloaded.
- Editor: **VS Code** with the R extension (REditorSupport), the Quarto extension, and Claude Code. Positron is also installed.
- R packages likely needed: `tidyverse`, `arrow`, `lubridate`, `gtrendsR`, `tidytext`, `stopwords`, `broom`, `modelr`, `knitr`. `languageserver` and `httpgd` are for VS Code.
- `arrow` built from source can take about 10 minutes the first time.

## Git routine (I'm still learning; explain if I seem confused)

```bash
git status                       # what changed?
git add <specific files>         # stage (never data/raw)
git commit -m "Clear message of what I did"
git push
```
- Use **small commits, one per step** (for example "Import Mendeley data with arrow", "Add supply-by-niche plot").
- Pull first if working from another machine: `git pull`.

## Status

- [x] Repo created on GitHub and cloned locally. VS Code being set up with R + Quarto.
- [x] Data plan decided: Mendeley + gtrendsR + published stats. No Substack scraping.
- [x] Add a `.gitignore` line for `data/raw/`. Create `data/raw`, `data/processed`, `R/`, `figures/`, `analysis.qmd`.
- [x] Download the Mendeley data (Download All → unzip) into `data/raw/`. Check the file names and sizes. → one file, `data/raw/Substack Articles & Newsletter Metadata Dataset/substack_v1.parquet` (628 MB), plus the dataset's README.md.
- [x] Step 1: import with Arrow and inspect the schema. No duplicate URLs, no NAs (empty strings and "Unknown" not yet checked), and 12 broken dates (years 1, 2, 24, 1924).
- **Decision (Dec 1 2026):** article counts are heavily skewed toward recent posts (about 59% from 2026; monthly counts still rise steeply within the last year), most likely because RSS feeds only show recent posts. So **no growth-over-time or "how long publications stay active" analysis**. Instead, compare niches within the **last 12 months: 2025-10-01 to 2026-09-29** (Sep 2026 ends on the 29th). Exclude "General & Uncategorized". The rising monthly counts are a collection artifact; mention this in the limitations.
- Note: `category` is per *article*, so one publication can count in several niches.
- Note: timestamps print in local time (EDT/EST). Set `tz = "UTC"` explicitly before any day-of-week/hour analysis.
- [x] `analysis.qmd` sections 1–5 written and rendered (data checks, supply, Trends demand with 41 keywords and "podcast" as the anchor, opportunity index). Sports ranks top by a wide margin. Figures render to `analysis_files/figure-commonmark/`.
- [ ] Next: format benchmarks (title length, subtitles, day/hour in UTC), bootstrap supply, lm/glm models, published audience stats.
