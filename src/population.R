command::use_renv()

suppressPackageStartupMessages({
  library(dplyr)
  library(agetime)
  library(command)
})

cmd_assign(.database = "../ukmig/out/ukmig.duckdb",
           .out = "out/england-region-migration-2026-12-03.work/population.rds")

## Extract --------------------------------------------------------------------

# Every mid-year population endpoint needed by the migration series, including
# 30 June of the year before the first migration year.
con <- DBI::dbConnect(duckdb::duckdb(), dbdir = .database, read_only = TRUE,
                      config = list(memory_limit = "2GB", threads = "2"))
tryCatch({
  regions <- DBI::dbGetQuery(con, "SELECT DISTINCT region FROM region_lookup ORDER BY region")$region
  years <- DBI::dbGetQuery(con, "SELECT DISTINCT time FROM mig ORDER BY time")$time
  stopifnot(length(regions) == 9L, !anyNA(regions), length(years) > 0L,
            identical(years, seq.int(min(years), max(years))))
  population <- DBI::dbGetQuery(con, "SELECT r.region, m.age, m.sex, m.time,
    SUM(m.value) AS popn
    FROM mye AS m INNER JOIN region_lookup AS r ON m.ladcode23 = r.lad23cd
    WHERE m.time BETWEEN ? AND ?
    GROUP BY r.region, m.age, m.sex, m.time",
    params = list(min(years) - 1L, max(years)))

}, finally = DBI::dbDisconnect(con, shutdown = TRUE))

target_ages <- age_labels_one(lower_last = 90)
age_assert(target_ages, no_overlap = TRUE, no_gap = TRUE,
           no_total = TRUE, no_na = TRUE, has_open_right = TRUE)

population_totals <- population |>
  group_by(time, sex) |> summarise(value = sum(popn), .groups = "drop") |>
  arrange(time, sex)
population <- population |>
  mutate(age = age_coarsen_to(age, to = target_ages)) |>
  group_by(region, age, sex, time) |>
  summarise(popn = sum(popn), .groups = "drop")

## Assert ---------------------------------------------------------------------

coarsened_population <- population |>
  group_by(time, sex) |> summarise(value = sum(popn), .groups = "drop") |>
  arrange(time, sex)
stopifnot(isTRUE(all.equal(population_totals, coarsened_population, tolerance = 1e-10)),
          setequal(population$time, seq.int(min(years) - 1L, max(years))),
          is.factor(population$age), identical(levels(population$age), target_ages),
          setequal(population$age, target_ages),
          setequal(population$sex, c("Female", "Male")),
          nrow(population) == length(regions) * length(target_ages) * 2L * (length(years) + 1L),
          !anyNA(population), all(is.finite(population$popn)), all(population$popn >= 0),
          !anyDuplicated(population[c("region", "age", "sex", "time")]),
          setequal(population$region, regions))

## Write ----------------------------------------------------------------------

population <- population |> arrange(time, region, sex, age)
dir.create(dirname(.out), recursive = TRUE, showWarnings = FALSE)
saveRDS(population, .out)
