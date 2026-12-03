## Contents and coverage

`data.csv` contains estimated migration between different English regions, and
the population exposure of each origin region. A row is an origin, destination,
age group, sex and migration year. All nine English regions and all 72 directed
region pairs are included. Moves within a region, and moves into or out of
England, are excluded. Zeros are kept.

The year in `time` is the year ending 30 June. Thus `time = 2012` describes the
period from 30 June 2011 to 30 June 2012. Geography uses 2023 local authority
boundaries, with local authorities assigned to regions by the ONS April 2023
lookup.

## Columns

| Column | Type | Values | Definition |
| --- | --- | --- | --- |
| `reg_orig` | Text | Region names, listed below | Origin region |
| `reg_dest` | Text | Region names, listed below | Destination region |
| `age` | Text | `0`, `1`, …, `89`, `90+` | Age at 30 June at the end of the migration year |
| `sex` | Text | `Female`, `Male` | Sex |
| `time` | Integer | 2012–2024 | Year ending 30 June |
| `mig` | Numeric | Whole numbers ≥ 0 | Estimated moves from `reg_orig` to `reg_dest` during the year, rounded to the nearest whole number |
| `exposure` | Numeric | ≥ 0, not rounded | Person-years lived in `reg_orig` during the year by the cohort that is aged `age` at 30 June of `time` |

Regions, in the order used for sorting: North East; North West; Yorkshire and
The Humber; East Midlands; West Midlands; East of England; London; South East;
South West.

The unique key is `reg_orig`, `reg_dest`, `age`, `sex`, `time`. There are 72
region pairs × 91 age groups × 2 sexes × 13 years = 170,352 rows, sorted by
`time`, `reg_orig`, `reg_dest`, `sex`, then `age`, using the orders above.

The CSV is UTF-8 and comma-delimited, with a header row and no row-name column.
There are no missing values; `NA` would mark one. Read geography, age and sex as
text (so that ages such as `"0"` and `"90+"` stay labels), `time` as an integer,
and `mig` and `exposure` as numeric.

## Ages, population and exposure

Migration age is age at 30 June at the end of the migration year. In the source
data, individual ages from 90 upwards, including an open interval `100+` in later
years, are combined into `90+`. Some older migration files lack some high-age
columns: only the counts supplied are added up, and missing ages are not
imputed or treated as zeros. Population is already in single years 0–89 and
`90+` in the source.

Migration estimates were rounded to whole numbers after aggregating local
authorities to regions and ages to the groups above. Exact halves (15 cells)
were rounded to the even number.

Exposure is the person-years lived in the origin region by the cohort that has
that age at the end of the year; destination population is not used. With \(P\)
the origin population at 30 June and \(B\) the origin births during the year
(by mother's usual residence), for year \(t\):

- age 0: \(0.25 \times (B_t + P_{0,t})\)
- ages 1–89: \(0.5 \times (P_{a-1,t-1} + P_{a,t})\)
- age 90+: \(0.5 \times (P_{89,t-1} + P_{90+,t-1} + P_{90+,t})\)

These are linear approximations (assuming births evenly spread over the year,
at age 0), not measured person-time. Births include infants who die before
30 June. For migration years 2012–2024, the calculation uses populations at
30 June 2011 to 30 June 2024, and births in each migration year.

### Exposure repeats across destinations

Exposure belongs to the origin, so each origin-age-sex-year value appears eight
times, once for each destination. Remove the duplicates before adding exposure
up; otherwise origin person-years are counted eight times. For example, in R,
out-migration rates by origin, age, sex and year are:

```r
library(dplyr)
data |>
  group_by(reg_orig, age, sex, time) |>
  summarise(mig = sum(mig), exposure = first(exposure), .groups = "drop") |>
  mutate(rate = mig / exposure)
```

## Sources

Publisher: Office for National Statistics (ONS).

- Migration: [Internal migration in England and Wales](https://www.ons.gov.uk/peoplepopulationandcommunity/populationandmigration/populationestimates/datasets/internalmigrationinenglandandwales), detailed local-authority estimates on 2023 boundaries. The 2022 and 2023 workbooks contain revisions published on 30 July 2025.
- Population: [Estimates of the population for England and Wales](https://www.ons.gov.uk/peoplepopulationandcommunity/populationandmigration/populationestimates/datasets/estimatesofthepopulationforenglandandwales), `myebtablesenglandwales20112024.xlsx`, sheet `MYEB1`.
- Births: the same workbook, sheet `MYEB2`, years ending 30 June, by sex of child and mother's usual residence.
- Region lookup: [Local Authority District to Region (April 2023) Lookup in EN](https://geoportal.statistics.gov.uk/datasets/ecc34decb1e5465b96bf055b4524edbf), ONS Open Geography Portal, downloaded 2 March 2026 under the title "Local Authority District to Region (December 2023) Lookup in England".

ONS may since have revised these datasets. The `ukmig` commit recorded above
identifies the copies of the inputs that were used.

## Licence and attribution

Source: Office for National Statistics licensed under the Open Government
Licence v.3.0.

The data have been adapted from the originals: cleaned, restricted to moves
between English regions, aggregated to regions and age groups, rounded
(migration), and combined into exposure estimates.

## Provenance

The header above records the database build commit of
[`ukmig`](https://github.com/bayesiandemography/ukmig), which holds copies of the
original inputs and the code that cleaned them, and the commit of the extraction
code, [`england-migration-extraction`](https://github.com/bayesiandemography/england-migration-extraction),
which produced this file.
