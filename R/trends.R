# Pull Google Trends interest for each Substack niche (demand proxy).
# Run once from the project folder:  source("R/trends.R")
# The report reads the saved CSVs, so it doesn't contact Google on every render.

library(gtrendsR)
library(tidyverse)

# Settings ------------------------------------------------------------------
geo    <- "US"                      # US searches only
window <- "2025-10-01 2026-09-29"   # same 12 months as the Substack data
anchor <- "podcast"                 # shared keyword included in every query

# Specific, reader-intent keywords per niche (edit these to change what "demand" means)
niche_keywords <- list(
  "Technology & AI"            = c("AI", "big data", "algorithms", "AGI", "machine learning"),
  "Culture, Arts & Literature" = c("book recommendations", "poetry", "movie reviews", "art history"),
  "Politics & News"            = c("Trump", "Supreme Court", "Congress", "foreign policy"),
  "Personal Essays & Stories"  = c("memoir", "life lessons", "relationship advice", "self improvement"),
  "Food & Travel"              = c("dinner recipes", "travel tips", "things to do in", "best restaurants"),
  "Finance & Crypto"           = c("stock market", "personal finance", "bitcoin", "how to invest"),
  "Health & Wellness"          = c("anxiety", "workout plan", "healthy recipes", "longevity"),
  "Business & Startups"        = c("small business", "startup ideas", "marketing strategy", "side hustle"),
  "Sports"                     = c("NFL", "NBA", "fantasy football", "soccer"),
  "Science & Environment"      = c("NASA", "climate change", "space news", "science news")
)

keywords <- enframe(niche_keywords, name = "category", value = "keyword") |>
  unnest(keyword)

# Google allows at most 5 terms per query: 4 keywords + the anchor
groups <- split(keywords$keyword, ceiling(seq_along(keywords$keyword) / 4))

# Pull each query ------------------------------------------------------------
pull_group <- function(terms, query_id) {
  message("Query ", query_id, ": ", paste(terms, collapse = ", "))
  # skip related queries (avoids error 429); if Google still blocks us,
  # wait a minute and try again (up to 3 tries)
  res <- NULL
  for (attempt in 1:3) {
    res <- tryCatch(
      gtrends(c(terms, anchor), geo = geo, time = window, onlyInterest = TRUE),
      error = \(e) { message("  failed (", conditionMessage(e), "), waiting 60s"); NULL }
    )
    if (!is.null(res)) break
    Sys.sleep(60)
  }
  if (is.null(res)) stop("Google Trends kept refusing query ", query_id)
  Sys.sleep(10)                         # pause so Google doesn't block us
  res$interest_over_time |>
    as_tibble() |>
    transmute(query_id, date = as.Date(date), keyword,
              hits = as.numeric(str_replace(hits, "<1", "0.5")))  # "<1" means tiny
}

raw <- imap(groups, \(terms, i) pull_group(terms, as.integer(i))) |> list_rbind()

dir.create("data/raw/trends", recursive = TRUE, showWarnings = FALSE)
write_csv(raw, "data/raw/trends/trends_raw.csv")

# Rescale every query to query 1 using the anchor -----------------------------
# Each query is scaled 0-100 on its own, so the anchor's average in query 1
# divided by its average in query q puts all queries on the same scale.
anchor_means <- raw |>
  filter(keyword == anchor) |>
  summarize(anchor_mean = mean(hits), .by = query_id)

ref <- anchor_means$anchor_mean[anchor_means$query_id == 1]

weekly <- raw |>
  filter(keyword != anchor) |>
  left_join(anchor_means, join_by(query_id)) |>
  mutate(interest = hits * ref / anchor_mean) |>
  left_join(keywords, join_by(keyword)) |>
  select(category, keyword, date, interest)

write_csv(weekly, "data/processed/trends_weekly.csv")

# One demand number per niche: mean weekly interest, averaged over its keywords
demand <- weekly |>
  summarize(interest = mean(interest), .by = c(category, keyword)) |>
  summarize(demand = mean(interest), .by = category) |>
  arrange(desc(demand))

write_csv(demand, "data/processed/trends_demand.csv")
demand
