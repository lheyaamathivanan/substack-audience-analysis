# Where Should a New Substack Writer Start? Niche Supply, Demand and Opportunity
Lheyaa
2026-12-01

- [1. Introduction](#1-introduction)
- [2. Data](#2-data)
  - [Sources](#sources)
  - [Data checks](#data-checks)
  - [When were the articles
    published?](#when-were-the-articles-published)
  - [Categories](#categories)
  - [The 12-month window](#the-12-month-window)
- [3. Supply: how crowded is each
  niche?](#3-supply-how-crowded-is-each-niche)
- [4. Demand: how much do people search for each
  niche?](#4-demand-how-much-do-people-search-for-each-niche)
- [5. Opportunity: demand relative to
  supply](#5-opportunity-demand-relative-to-supply)
- [6. Next steps](#6-next-steps)
- [7. Reproducibility and ethics](#7-reproducibility-and-ethics)

## 1. Introduction

I’m planning to start my own Substack, and before picking a topic I want
some data behind the choice. Some niches are packed with writers, and
some get a lot of reader interest. Ideally I’d find one with both:
plenty of interest and not too many people already writing about it.

**Research question:** *Which Substack niches offer the best opportunity
for a new writer (high reader demand relative to writer supply), and
what publishing formats are typical in those niches?*

This report covers the first part so far: **supply** (how many
publications write in each niche), **demand** (how much people search
for each niche’s topics) and an **opportunity index** that combines the
two. Format benchmarks and models come next.

## 2. Data

### Sources

1.  **Substack articles.** Karim, Rejaul (2026). *Substack Articles &
    Newsletter Metadata Dataset*, Mendeley Data, V1. DOI:
    [10.17632/btvzfpd33f.1](https://doi.org/10.17632/btvzfpd33f.1).
    License CC BY 4.0. It’s built from public Substack RSS feeds and
    site indices. One row is one article.
2.  **Google Trends** (pulled with `gtrendsR`, script in `R/trends.R`).
    Weekly US search interest for 41 keywords, 4–5 per niche, from Oct 1
    2025 to Sep 29 2026.

The Substack data has **no subscriber, like or view counts**, so it can
tell me how crowded a niche is but not how successful the writers in it
are.

``` r
library(tidyverse)
library(arrow)

theme_set(
  theme_minimal(base_size = 12) +
    theme(panel.grid.minor = element_blank(),
          panel.grid.major.y = element_blank(),
          plot.title.position = "plot",
          plot.title = element_text(face = "bold"))
)
bar_col <- "#257de0"   # one colour for all single-series charts

articles <- open_dataset(
  "data/raw/Substack Articles & Newsletter Metadata Dataset/substack_v1.parquet"
)
articles
```

    FileSystemDataset with 1 Parquet file
    10 columns
    publication_domain: string
    post_title: string
    article_url: string
    author_name: string
    publish_date: timestamp[us]
    subtitle_summary: string
    title_char_length: int64
    title_word_count: int64
    has_subtitle: int32
    category: string

The file has 10 columns and 3,513,881 rows. It’s about 628 MB, so I use
Arrow: `open_dataset()` only connects to the file, dplyr code runs
lazily, and `collect()` brings back only small results.

### Data checks

``` r
# Duplicate article URLs (should be none)
n_dupes <- articles |>
  count(article_url) |>
  filter(n > 1) |>
  collect() |>
  nrow()

# Missing values per column
missing <- articles |>
  summarize(across(everything(), ~ sum(is.na(.x)))) |>
  collect()

# Empty strings / "Unknown" placeholders, which is.na() doesn't catch
placeholders <- articles |>
  summarize(
    empty_title    = sum(post_title == ""),
    empty_subtitle = sum(subtitle_summary == ""),
    unknown_author = sum(author_name == "Unknown")
  ) |>
  collect()

n_dupes
```

    [1] 0

``` r
missing |> pivot_longer(everything(), names_to = "column", values_to = "n_missing")
```

    # A tibble: 10 × 2
       column             n_missing
       <chr>                  <dbl>
     1 publication_domain         0
     2 post_title                 0
     3 article_url                0
     4 author_name                0
     5 publish_date               0
     6 subtitle_summary           0
     7 title_char_length          0
     8 title_word_count           0
     9 has_subtitle               0
    10 category                   0

``` r
placeholders
```

    # A tibble: 1 × 3
      empty_title empty_subtitle unknown_author
            <dbl>          <dbl>          <dbl>
    1         141            680         115441

There are 0 duplicate URLs and no `NA` values in any column. `is.na()`
misses placeholder text, though: 680 articles have an empty subtitle and
115,441 have “Unknown” as the author. Neither matters much for this
analysis, since I don’t use author names and `has_subtitle` already
records whether a subtitle exists.

### When were the articles published?

``` r
by_year <- articles |>
  mutate(year = year(publish_date)) |>
  count(year) |>
  collect() |>
  arrange(year)

n_before_2017 <- by_year |> filter(year < 2017) |> pull(n) |> sum()

by_year |>
  filter(year >= 2017) |>
  ggplot(aes(x = factor(year), y = n)) +
  geom_col(fill = bar_col, width = 0.7) +
  scale_y_continuous(labels = scales::label_comma(), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Most articles in the dataset are from 2025–2026",
       x = NULL, y = "Articles") +
  theme(panel.grid.major.y = element_line(), panel.grid.major.x = element_blank())
```

<div id="fig-years">

![](analysis_files/figure-commonmark/fig-years-1.png)

Figure 1: Articles per year in the dataset (2017 onward).

</div>

The data is very lopsided toward recent posts. 2,071,080 articles (59%)
are from 2026, even though 2026 only runs through September. Some of
that is probably real growth, but most of it likely comes from how the
data was collected: RSS feeds usually only list a publication’s most
recent posts, so older posts mostly fall out. There are also 650
articles dated before 2017, the year Substack launched, including some
with impossible years like 0001. These are either broken dates or posts
imported from other platforms.

Because of this, I **don’t** look at growth over time. Instead I compare
niches within one recent window: **the last 12 months, Oct 1 2025 to Sep
29 2026**.

### Categories

Each article has a `category`, assigned by the dataset author’s keyword
rules applied to the title, subtitle and publication name.

``` r
cat_counts <- articles |>
  count(category, sort = TRUE) |>
  collect() |>
  mutate(share = scales::percent(n / sum(n), accuracy = 0.1))

knitr::kable(cat_counts, format.args = list(big.mark = ","),
             col.names = c("Category", "Articles", "Share"))
```

| Category                   |  Articles | Share |
|:---------------------------|----------:|:------|
| General & Uncategorized    | 1,299,846 | 37.0% |
| Technology & AI            |   774,230 | 22.0% |
| Culture, Arts & Literature |   417,911 | 11.9% |
| Politics & News            |   247,472 | 7.0%  |
| Finance & Crypto           |   202,112 | 5.8%  |
| Personal Essays & Stories  |   182,959 | 5.2%  |
| Food & Travel              |   151,753 | 4.3%  |
| Health & Wellness          |    84,162 | 2.4%  |
| Business & Startups        |    67,295 | 1.9%  |
| Sports                     |    57,200 | 1.6%  |
| Science & Environment      |    28,941 | 0.8%  |

The README lists 10 topics, but there’s an 11th: **General &
Uncategorized**, the articles that matched no keyword rule. It’s the
largest group (37.0% of articles). It isn’t a niche, so I drop it from
the niche comparisons. This means about a third of Substack writing
isn’t represented in the rest of this report.

### The 12-month window

``` r
recent <- articles |>
  filter(
    publish_date >= as.POSIXct("2025-10-01", tz = "UTC"),
    category != "General & Uncategorized"
  )
```

``` r
monthly <- recent |>
  mutate(month = floor_date(publish_date, "month")) |>
  count(month) |>
  collect() |>
  mutate(month = as.Date(month)) |>
  arrange(month)

monthly |>
  ggplot(aes(x = month, y = n)) +
  geom_line(colour = bar_col, linewidth = 1) +
  geom_point(colour = bar_col, size = 2) +
  scale_y_continuous(labels = scales::label_comma(), limits = c(0, NA)) +
  scale_x_date(date_labels = "%b %Y", date_breaks = "2 months") +
  labs(title = "Even within the last year, newer months have far more articles",
       x = NULL, y = "Articles") +
  theme(panel.grid.major.y = element_line(), panel.grid.major.x = element_blank())
```

<div id="fig-monthly">

![](analysis_files/figure-commonmark/fig-monthly-1.png)

Figure 2: Labeled articles per month in the 12-month window.

</div>

Even inside the window, the most recent month has about 5 times as many
articles as the first. That’s the same RSS effect again. It affects
every niche, so comparing niches *to each other* is still reasonable,
but the absolute numbers below are best read as relative sizes, not as
true totals for the year.

## 3. Supply: how crowded is each niche?

I measure supply in two ways: the number of different **publications**
that posted in a niche during the window, and the number of
**articles**. A niche’s article count can be high just because a few
publications post a lot, so I treat the publication count as the main
measure of how many writers you’d be competing with.

``` r
supply <- recent |>
  summarize(
    articles     = n(),
    publications = n_distinct(publication_domain),
    .by = category
  ) |>
  collect() |>
  mutate(posts_per_pub = articles / publications) |>
  arrange(desc(publications))

write_csv(supply, "data/processed/supply_12m.csv")

knitr::kable(supply, digits = 1, format.args = list(big.mark = ","),
             col.names = c("Niche", "Articles", "Publications", "Articles per publication"))
```

| Niche                      | Articles | Publications | Articles per publication |
|:---------------------------|---------:|-------------:|-------------------------:|
| Technology & AI            |  524,766 |      130,969 |                      4.0 |
| Culture, Arts & Literature |  285,390 |       95,965 |                      3.0 |
| Politics & News            |  157,187 |       66,182 |                      2.4 |
| Personal Essays & Stories  |  126,013 |       60,033 |                      2.1 |
| Food & Travel              |  102,076 |       51,149 |                      2.0 |
| Finance & Crypto           |  127,237 |       43,223 |                      2.9 |
| Health & Wellness          |   56,756 |       26,798 |                      2.1 |
| Business & Startups        |   41,069 |       22,088 |                      1.9 |
| Sports                     |   37,737 |       19,253 |                      2.0 |
| Science & Environment      |   18,469 |       12,098 |                      1.5 |

``` r
supply |>
  ggplot(aes(x = publications, y = fct_reorder(category, publications))) +
  geom_col(fill = bar_col, width = 0.7) +
  scale_x_continuous(labels = scales::label_comma(), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Technology & AI has by far the most publications",
       x = "Publications (last 12 months)", y = NULL) +
  theme(panel.grid.major.x = element_line(), panel.grid.major.y = element_blank())
```

<div id="fig-supply">

![](analysis_files/figure-commonmark/fig-supply-1.png)

Figure 3: Publications that posted at least once in each niche, Oct 2025
– Sep 2026.

</div>

**Technology & AI** is the most crowded niche by a wide margin: 130,969
publications, about 1.4 times as many as the next niche (Culture, Arts &
Literature). Tech publications also post the most, at about 4 articles
each in the window. The least crowded niches are **Science &
Environment**, **Sports**, **Business & Startups** and **Health &
Wellness**, each with under 30,000 publications.

Two caveats. First, `category` is assigned per article, so a publication
that writes about both tech and finance counts once in each. Second, the
articles-per-publication numbers are low (2–4 a year) because the RSS
feeds only capture recent posts, so they’re useful for comparing niches,
not as real posting rates.

## 4. Demand: how much do people search for each niche?

The Substack data says nothing about readers, so I use **Google Trends**
search interest as a rough measure of reader demand. For each niche I
chose 4–5 specific keywords that someone looking to *read or learn*
about that topic might search for (all keywords are listed in
`R/trends.R`).

Google Trends only gives *relative* numbers (0–100), scaled separately
in each search, and allows 5 terms per search. So every search included
the same anchor keyword, **“podcast”**, and I rescaled all searches to a
common scale using it. A niche’s demand score is the average of its
keywords’ mean weekly interest. The numbers only mean something compared
with each other.

``` r
trends_weekly <- read_csv("data/processed/trends_weekly.csv")
demand        <- read_csv("data/processed/trends_demand.csv")

keyword_means <- trends_weekly |>
  summarize(interest = mean(interest), .by = c(category, keyword))
```

``` r
keyword_means |>
  mutate(category = fct_reorder(category, interest, .fun = max, .desc = TRUE)) |>
  ggplot(aes(x = interest, y = fct_reorder(keyword, interest))) +
  geom_segment(aes(x = 0.05, xend = interest, yend = keyword), colour = "grey80") +
  geom_point(colour = bar_col, size = 2.5) +
  scale_x_log10(breaks = c(0.1, 1, 10, 100), labels = c("0.1", "1", "10", "100"),
                expand = expansion(mult = c(0.02, 0.08))) +
  facet_wrap(~ category, ncol = 2, scales = "free_y") +
  labs(title = "One big keyword drives most niches' demand",
       x = "Search interest (log scale)", y = NULL) +
  theme(panel.grid.major.x = element_line(), strip.text = element_text(face = "bold", hjust = 0))
```

<div id="fig-keywords">

![](analysis_files/figure-commonmark/fig-keywords-1.png)

Figure 4: Mean weekly search interest per keyword (US, Oct 2025 – Sep
2026), rescaled to a common anchor. Log scale.

</div>

Search interest varies hugely between keywords, by about 1,000 times
from the smallest to the largest, so the chart uses a log scale. In most
niches **one broad keyword dominates**: “AI” for Technology, “NFL” and
“NBA” for Sports, “Trump” for Politics. The more specific keywords, like
“AGI”, “machine learning” or “personal finance”, are tiny by comparison.
Values under about 1 are imprecise, because Google rounds to whole
numbers within each search.

``` r
demand |>
  ggplot(aes(x = demand, y = fct_reorder(category, demand))) +
  geom_col(fill = bar_col, width = 0.7) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Sports, Technology & AI and Politics get the most search interest",
       x = "Demand score (relative)", y = NULL) +
  theme(panel.grid.major.x = element_line(), panel.grid.major.y = element_blank())
```

<div id="fig-demand">

![](analysis_files/figure-commonmark/fig-demand-1.png)

Figure 5: Niche demand score: mean of the niche’s keyword interest.

</div>

``` r
trends_weekly |>
  summarize(interest = mean(interest), .by = c(category, date)) |>
  ggplot(aes(x = date, y = interest)) +
  geom_line(colour = bar_col, linewidth = 0.8) +
  facet_wrap(~ category, ncol = 2, scales = "free_y") +
  scale_x_date(date_labels = "%b", date_breaks = "2 months") +
  scale_y_continuous(limits = c(0, NA)) +
  labs(title = "Some niches are seasonal",
       x = NULL, y = "Search interest") +
  theme(panel.grid.major.y = element_line(), panel.grid.major.x = element_blank(),
        strip.text = element_text(face = "bold", hjust = 0))
```

<div id="fig-weekly">

![](analysis_files/figure-commonmark/fig-weekly-1.png)

Figure 6: Weekly demand per niche (mean of its keywords). Each panel has
its own y-axis.

</div>

**Sports**, **Technology & AI** and **Politics & News** have much higher
demand than the rest. **Culture, Arts & Literature** and **Personal
Essays & Stories** come out lowest. Over the year, some niches move with
outside events: Sports follows the NFL and NBA seasons, and Politics
jumps around news events. A niche’s score is therefore an average over
very different weeks.

The biggest limitation here is that **the demand score depends on which
keywords I picked**. In an earlier version I used broader words (“books”
instead of “book recommendations”), and Culture’s score was much higher.
Personal Essays is especially hard to measure, because people don’t
search for “a personal essay” when they want to read one. So these
scores separate the clearly big niches from the clearly small ones, but
small differences (for example, Finance vs. Food & Travel) don’t mean
much.

## 5. Opportunity: demand relative to supply

To combine the two sides, I compute an **opportunity index**: demand
score per 1,000 publications. A high value means lots of search interest
for each publication already writing in that niche.

``` r
opportunity <- supply |>
  inner_join(demand, join_by(category)) |>
  mutate(opportunity = demand / (publications / 1000)) |>
  arrange(desc(opportunity))

write_csv(opportunity, "data/processed/opportunity_12m.csv")

opportunity |>
  select(category, publications, demand, opportunity) |>
  knitr::kable(digits = 3, format.args = list(big.mark = ","),
               col.names = c("Niche", "Publications", "Demand score",
                             "Opportunity (demand per 1,000 publications)"))
```

| Niche | Publications | Demand score | Opportunity (demand per 1,000 publications) |
|:---|---:|---:|---:|
| Sports | 19,253 | 31.339 | 1.628 |
| Politics & News | 66,182 | 11.527 | 0.174 |
| Science & Environment | 12,098 | 1.521 | 0.126 |
| Technology & AI | 130,969 | 16.017 | 0.122 |
| Finance & Crypto | 43,223 | 3.831 | 0.089 |
| Health & Wellness | 26,798 | 2.348 | 0.088 |
| Food & Travel | 51,149 | 3.759 | 0.074 |
| Business & Startups | 22,088 | 1.308 | 0.059 |
| Culture, Arts & Literature | 95,965 | 0.838 | 0.009 |
| Personal Essays & Stories | 60,033 | 0.221 | 0.004 |

``` r
opportunity |>
  ggplot(aes(x = publications, y = demand)) +
  geom_point(colour = bar_col, size = 3) +
  # put the label below the point for Food & Travel so it doesn't overlap Finance
  geom_text(aes(label = category,
                vjust = if_else(category == "Food & Travel", 2, -1)),
            size = 3.3, colour = "grey20") +
  scale_x_log10(labels = scales::label_comma(), expand = expansion(mult = 0.15)) +
  scale_y_log10(expand = expansion(mult = c(0.1, 0.2))) +
  labs(title = "Sports stands out: high demand, few publications",
       x = "Publications (log scale)", y = "Demand score (log scale)") +
  theme(panel.grid.major.y = element_line())
```

<div id="fig-opportunity">

![](analysis_files/figure-commonmark/fig-opportunity-1.png)

Figure 7: Demand vs. supply per niche (both axes log scale). Niches
toward the top-left have high demand and few publications.

</div>

**Sports** has the highest opportunity index by far (1.63), about 9
times the next niche (Politics & News). It has some of the highest
search interest but one of the smallest writer pools. **Politics &
News**, **Science & Environment** and **Technology & AI** come next.
Tech has huge demand, but also by far the most competition. **Culture,
Arts & Literature** and **Personal Essays & Stories** rank last: lots of
writers and little measurable search demand.

These results should be read carefully:

- Search interest isn’t the same as wanting to *read a newsletter*. Many
  NFL searches are people checking scores, not looking for something to
  subscribe to.
- The ranking is sensitive to keywords (see section 4). Sports’ lead is
  large enough that it’s probably not just a keyword artifact, but the
  order of the middle niches could easily change.
- Having fewer publications doesn’t guarantee less competition for
  readers, since a few big publications could dominate a niche.

## 6. Next steps

- **Format benchmarks** for the top niches: title length, subtitle use,
  and posting day and hour.
- **Uncertainty:** bootstrap the supply counts.
- **Models:** compare posting frequency across niches (`lm`), and look
  at what’s associated with publications staying active (`glm`).
- **Context:** add published Substack audience statistics, with sources.

## 7. Reproducibility and ethics

- **Packages:** tidyverse, arrow, gtrendsR, knitr, scales. R 4.6.2.
- **To reproduce:** download the Mendeley dataset into `data/raw/` (not
  committed, since it’s 628 MB), run `source("R/trends.R")` once to pull
  Google Trends into `data/processed/`, then
  `quarto render analysis.qmd`.
- **No scraping:** Substack’s Terms of Use prohibit crawling or scraping
  the site, or copying significant portions of its content. I didn’t
  scrape Substack. All article data comes from the published, CC BY 4.0
  Mendeley dataset.
- **Privacy:** the dataset includes author names, but I only use
  aggregate counts by niche and don’t report any individual’s name or
  posts.
- **Data citation:** Karim, R. (2026). *Substack Articles & Newsletter
  Metadata Dataset* (V1). Mendeley Data.
  https://doi.org/10.17632/btvzfpd33f.1
