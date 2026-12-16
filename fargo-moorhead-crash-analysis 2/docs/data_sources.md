# Data sources: combined Fargo-Moorhead crash data

> **Merge note:** this file covers the combined Fargo + Moorhead crash dataset only.
> If the repo's existing `docs/data_sources.md` already has entries (for example, the
> Moorhead / Dilworth / Glyndon file), add the sections below to it instead of replacing it.

## Raw data

### `data/raw/fargo_moorhead_crashes_moorhead_layout.csv`

| Item | Detail |
|---|---|
| **Description** | Police-reported motor vehicle crashes for the Fargo-Moorhead area, one row per crash, 44 columns, in the column layout of the Moorhead file. Two sources are stacked in one file (see below). Includes date/time, severity, location (latitude/longitude, city, state), road and weather conditions, and flags such as speed-related, alcohol/drug-related, teen driver and pedestrian/bicyclist involved. |
| **North Dakota rows** | 7,755 crashes in Fargo (6,477) and West Fargo (1,278), Cass County, Jan 1, 2023 to Dec 31, 2025. |
| **Minnesota rows** | 651 crashes in Moorhead (514), Glyndon (87) and Dilworth (50), Clay County, Jan 1, 2025 to Oct 28, 2026. These are the same 651 crashes as `moorhead_dil_glyn_crashes_2025_2026.txt`. |
| **File format** | Comma-separated text (UTF-8), one header row. |
| **Rows / columns** | 8,406 rows x 44 columns |
| **MD5 checksum** | `662097b57a24c5a1f58bae5fcfd012e5` (confirms the file has not been edited) |
| **Citation** | **TODO: fill in before submitting.** For each source (North Dakota and Minnesota): publisher / agency: ______. Dataset title: ______. URL: ______. Date downloaded: ______. Filters used: ______. |
| **Who combined the two sources** | **TODO** (the file's `state` and `source_crash_id` columns show which source each row came from) |
| **Raw file is never edited.** All cleaning happens in `src/01_clean_fargo_moorhead.R`. | |

**Known issues in the raw file** (all handled or flagged in `src/01_clean_fargo_moorhead.R`):

- **Different years for each state.** North Dakota covers 2023 to 2025 and Minnesota covers 2025 to Oct 28, 2026, so only 2025 has both. Totals mix different time spans; the charts use per-day rates and percentages.
- **Different cities, different details.** The North Dakota crashes have no `road_name`, `roadway_type`, `posted_speed_limit`, `distraction_related`, `contributing_factor_list`, `vehicle_types_involved`, report date or agency fields (blank for all 7,755). Charts that need those fields use Minnesota crashes only.
- **Timestamps:** `crash_timestamp` is in **UTC**; `crash_date`, `crash_time` and `crash_hour` are **Central (local) time**. The cleaning script confirms they agree (all 8,406 rows) and uses the local columns.
- **Likely default time:** 305 crashes (304 North Dakota, 1 Minnesota) have a time of exactly `00:00:00`. That is about five times as many as the next most common minute of the day, so it probably means "time not recorded." They are flagged and left out of the hour-of-day chart only.
- `roadway_type` contains the text `N/A` for 8 Minnesota crashes recorded as `-- NOT ON ROADWAY --`.
- `posted_speed_limit` is `0` for 33 Minnesota crashes. This is a "not recorded" code, not a real limit.
- `person_count` is blank for 140 crashes (133 North Dakota, 7 Minnesota), all "No Apparent Injury". 7 Minnesota crashes also lack injury and fatality counts.
- 2 Minnesota crashes have a report date earlier than the crash date (likely data-entry errors).
- Some values are `Unknown`: weather (138), road surface (3), driver gender (549).
- `x`, `y` are exact copies of `longitude`, `latitude`; `acn` equals `source_crash_id` for Minnesota crashes.

## Processed data

| File | Created by | Description |
|---|---|---|
| `data/processed/fargo_moorhead_crashes_clean.rds` | `src/01_clean_fargo_moorhead.R` | Cleaned crash data for R (keeps factor ordering). 8,406 rows x 55 columns. |
| `data/processed/fargo_moorhead_crashes_clean.csv` | `src/01_clean_fargo_moorhead.R` | Same data as CSV. Factors are plain text; date-times are text in local time. |

Column definitions: `docs/data_dictionary.md`. No rows were dropped during cleaning.

## Figures

| File | Created by | Input |
|---|---|---|
| `outputs/figures/fm_fig01` through `fm_fig12` (PNG) | `src/02_visualize_fargo_moorhead.R` | `data/processed/fargo_moorhead_crashes_clean.rds` |

The hotspot map (`fm_fig08`) also uses satellite imagery from Esri World Imagery, downloaded when the script runs (credit: Esri, Maxar, Earthstar Geographics, and the GIS User Community). The imagery is not stored in the repo.

## Scripts

| Script | Input | Output | Description |
|---|---|---|---|
| `src/01_clean_fargo_moorhead.R` | `data/raw/fargo_moorhead_crashes_moorhead_layout.csv` | `data/processed/fargo_moorhead_crashes_clean.rds`, `.csv` | Checks the raw file, fixes types and missing-value codes, adds grouped columns and flags, saves the cleaned data. |
| `src/02_visualize_fargo_moorhead.R` | `data/processed/fargo_moorhead_crashes_clean.rds` (+ satellite imagery downloaded for fig08) | `outputs/figures/fm_fig01_...` to `fm_fig12_...` (PNG) | Makes twelve descriptive charts: month, season, day x hour, snow/ice surface, severity by city and intersection type, factors tied to serious/fatal crashes, satellite hotspot map, deaths per day and crashes per day (histograms), and two Minnesota-only charts (road type, speed limit). |
