# ==============================================================================
# 01_clean_fargo_moorhead.R
# ==============================================================================
# DESCRIPTION
#   Cleans the combined Fargo-Moorhead crash file so it is ready to analyze and plot.
#
#   The raw file stacks two sources in one layout:
#     * North Dakota (Cass County): Fargo and West Fargo, Jan 1, 2023 - Dec 31, 2025
#     * Minnesota (Clay County): Moorhead, Dilworth, Glyndon, Jan 1, 2025 - Oct 28, 2026
#   Some columns were only recorded for the Minnesota crashes (road name, road type,
#   posted speed limit, distraction, contributing factors, vehicle types, report
#   date). They are blank for North Dakota crashes. This script keeps those
#   columns but leaves them NA for North Dakota; it never fills them in.
#
#   NO ROWS ARE DROPPED. Every crash in the raw file is kept (8,406 in, 8,406 out).
#   The script only (a) checks that the raw file is internally consistent,
#   (b) converts text columns to proper types, (c) recodes "missing" codes to NA,
#   (d) adds grouped / derived columns used by the charts, and (e) drops columns
#   that are constant, duplicated, or only database bookkeeping.
#
#   Each cleaning decision is explained in the numbered sections below, and the
#   resulting columns are described in docs/data_dictionary.md.
#
# INPUT
#   data/raw/fargo_moorhead_crashes_moorhead_layout.csv
#       (comma-separated text, one row per crash, 44 columns)
#
# OUTPUT
#   data/processed/fargo_moorhead_crashes_clean.csv   readable anywhere (factors saved
#                                                     as text, date-times as local-time text)
#   data/processed/fargo_moorhead_crashes_clean.rds   same data for R; keeps factor ordering
#
# HOW TO RUN
#   Open fargo-moorhead-crash-analysis.Rproj in RStudio, then run:
#       source("src/01_clean_fargo_moorhead.R")
#   Needs: tidyverse (dplyr 1.1.0 or newer), lubridate, here
#          install.packages(c("tidyverse", "here"))
# ==============================================================================

library(tidyverse)
library(lubridate)
library(here)

raw_file <- here("data", "raw", "fargo_moorhead_crashes_moorhead_layout.csv")
out_csv  <- here("data", "processed", "fargo_moorhead_crashes_clean.csv")
out_rds  <- here("data", "processed", "fargo_moorhead_crashes_clean.rds")

# Stop with a clear message if a sanity check fails; otherwise print a short "ok".
check <- function(ok, msg) {
  if (!isTRUE(ok)) stop("CHECK FAILED: ", msg, call. = FALSE)
  message("ok: ", msg)
}

# ------------------------------------------------------------------------------
# 1. Read the raw file
#    IDs are read as text, not numbers. The raw Minnesota rows write "N/A" (as
#    text) in roadway_type for crashes that did not happen on a roadway, so "N/A"
#    is read as missing, along with blank cells.
# ------------------------------------------------------------------------------
raw <- read_csv(
  raw_file,
  na = c("", "NA", "N/A"),
  col_types = cols(acn = col_character(), incident_id = col_character(),
                   ObjectId = col_character(), source_crash_id = col_character(),
                   .default = col_guess())
)
message("Raw file: ", nrow(raw), " rows x ", ncol(raw), " columns")

# ------------------------------------------------------------------------------
# 2. Sanity checks on the raw data (nothing is changed here)
# ------------------------------------------------------------------------------
check(!anyDuplicated(raw$source_crash_id), "source_crash_id is unique: one row per crash")
check(all(raw$x == raw$longitude) && all(raw$y == raw$latitude),
      "x/y columns are exact copies of longitude/latitude")
check(all((raw$state == "North Dakota") == (raw$county == "Cass")) &&
        all((raw$state == "Minnesota") == (raw$county == "Clay")),
      "North Dakota crashes are all in Cass County; Minnesota crashes all in Clay County")

# crash_timestamp is stored in UTC (e.g., 06:00 UTC = 00:00 Central in winter),
# while crash_date / crash_time / crash_hour are Central (local) time. We use the
# local columns and confirm they agree with the UTC timestamp.
local_dt <- ymd_hms(paste(raw$crash_date, as.character(raw$crash_time)),
                    tz = "America/Chicago")
check(!anyNA(local_dt), "crash_date + crash_time parse to a valid local date-time")
check(all(with_tz(raw$crash_timestamp, "America/Chicago") == local_dt),
      "crash_timestamp (UTC) matches local crash_date + crash_time")
check(all(hour(local_dt) == raw$crash_hour), "crash_hour matches crash_time")
check(all(month(raw$crash_date) == raw$crash_month), "crash_month matches crash_date")

day_names <- c("Monday", "Tuesday", "Wednesday", "Thursday", "Friday",
               "Saturday", "Sunday")
check(all(day_names[wday(raw$crash_date, week_start = 1)] == raw$crash_day_of_week),
      "crash_day_of_week matches crash_date")

# Fields recorded only for Minnesota crashes are blank for every North Dakota crash
nd <- raw$state == "North Dakota"
mn_only <- c("roadway_type", "road_name", "posted_speed_limit", "distraction_related",
             "acn", "crash_report_date")
check(all(sapply(mn_only, function(col) all(is.na(raw[[col]][nd])))),
      "road name, road type, speed limit, distraction and report date are blank for ALL North Dakota crashes")

# In the Minnesota rows, "-- NOT ON ROADWAY --" is exactly the rows with no roadway_type
mn <- raw$state == "Minnesota"
check(all((raw$road_name[mn] == "-- NOT ON ROADWAY --") == is.na(raw$roadway_type[mn])),
      "Minnesota: missing roadway_type = crashes recorded as NOT ON ROADWAY")

# ------------------------------------------------------------------------------
# 3. Clean and add columns
# ------------------------------------------------------------------------------
yes_no <- function(x) x == "Yes"   # "Yes"/"No" text -> TRUE/FALSE

d <- raw %>%
  mutate(
    # --- IDs and place ---------------------------------------------------------
    crash_id = source_crash_id,
    state    = factor(state, levels = c("North Dakota", "Minnesota")),
    city     = factor(city, levels = c("Fargo", "West Fargo", "Moorhead", "Glyndon", "Dilworth")),

    # --- Date and time (all LOCAL / Central time unless named "_utc") ----------
    crash_datetime_local = local_dt,
    crash_timestamp_utc  = crash_timestamp,
    year        = year(crash_date),
    month       = month(crash_date),
    month_name  = factor(month.abb[month], levels = month.abb, ordered = TRUE),
    day_of_week = factor(crash_day_of_week, levels = day_names, ordered = TRUE),
    day_type    = if_else(crash_day_of_week %in% c("Saturday", "Sunday"),
                          "Weekend", "Weekday"),
    hour        = crash_hour,
    # Exactly 00:00:00 is far more common than any other minute of the day in the
    # North Dakota crashes: 304 crashes (3.9%), about five times the next most common
    # minute (5:00 pm, 63 crashes). This suggests "time not recorded" was stored as
    # midnight. The time is kept as given, but flagged so hour-of-day charts can
    # leave these out. (305 crashes in all, 1 of them in Minnesota.)
    time_likely_default = crash_time == hms::as_hms("00:00:00"),
    # Meteorological seasons: Dec-Feb winter, Mar-May spring, Jun-Aug summer,
    # Sep-Nov fall
    season = case_when(
      month %in% c(12, 1, 2) ~ "Winter",
      month %in% 3:5         ~ "Spring",
      month %in% 6:8         ~ "Summer",
      month %in% 9:11        ~ "Fall"
    ),
    season = factor(season, levels = c("Winter", "Spring", "Summer", "Fall")),

    # --- Report date (Minnesota only) ----------------------------------------
    # When the report was filed. Kept as a date only. Two Minnesota crashes have a
    # report date BEFORE the crash date (likely data-entry errors). They are flagged,
    # not corrected, because the true dates are unknown.
    report_date = as_date(crash_report_date),
    report_lag_days = as.integer(report_date - crash_date),
    report_date_before_crash = report_lag_days < 0,

    # --- Severity ------------------------------------------------------------
    crash_severity = factor(
      crash_severity,
      levels = c("No Apparent Injury", "Possible Injury", "Suspected Minor Injury",
                 "Suspected Serious Injury", "Killed"),
      ordered = TRUE
    ),
    injury_crash = crash_severity != "No Apparent Injury",
    # KSI = killed or suspected serious injury (the focus of Metro COG's safety plan)
    ksi = crash_severity %in% c("Killed", "Suspected Serious Injury"),

    # --- Location (Minnesota only: road name, road type) ---------------------
    # "-- NOT ON ROADWAY --" is a placeholder, not a road name -> NA
    road_name = na_if(road_name, "-- NOT ON ROADWAY --"),
    roadway_class = case_when(
      state == "North Dakota"                           ~ NA_character_,   # not recorded
      is.na(roadway_type)                               ~ "Not on roadway",
      roadway_type == "Interstate Trunk Highway - ISTH" ~ "Interstate",
      roadway_type == "U.S. Trunk Highway - USTH"       ~ "U.S. highway",
      roadway_type == "State Trunk Highway - MNTH"      ~ "State highway",
      roadway_type == "Ramp or Connector"               ~ "Ramp / connector",
      roadway_type %in% c("County State Aid Highway - CSAH",
                          "County Road - CNTY")         ~ "County road",
      roadway_type == "Municipal State Aid Street - MSAS" ~ "City street (state aid)",
      roadway_type == "Local (or City) Street - MUN"      ~ "City street (local)",
      roadway_type %in% c("Township Road",
                          "Private Road Open to Public")  ~ "Township / private road",
      .default = "UNMAPPED"
    ),
    # Intersection information IS recorded for both states
    intersection_group = case_when(
      intersection_type %in% c("Four-Way Intersection", "T Intersection",
                               "Intersection Related", "Roundabout") ~ "Intersection",
      intersection_type %in% c("Interchange off Ramp", "Interchange on Ramp",
                               "Entrance/Exit Ramp", "Interchange Other Areas",
                               "Acceleration / Deceleration Lane") ~ "Interchange / ramp",
      intersection_type == "Not at Intersection, Interchange or Junction" ~
        "Not at intersection",
      intersection_type %in% c("Other", "Unknown", "Driveway Access Related",
                               "Crossover Related", "Railway Grade Crossing") ~
        "Other / unknown",
      .default = "UNMAPPED"
    ),

    # --- Road and weather conditions ----------------------------------------
    in_workzone = yes_no(in_workzone),
    roadway_surface_condition = na_if(roadway_surface_condition, "Unknown"),
    surface_group = case_when(
      is.na(roadway_surface_condition)                       ~ NA_character_,
      roadway_surface_condition == "Dry"                     ~ "Dry",
      roadway_surface_condition == "Wet"                     ~ "Wet",
      roadway_surface_condition %in% c("Snow", "Ice/Frost", "Slush") ~
        "Snow / ice / slush",
      roadway_surface_condition %in% c("Mud/Dirt/Gravel", "Oil", "Sand") ~ "Other",
      .default = "UNMAPPED"
    ),
    weather = na_if(condition_weather_1, "Unknown"),
    weather_group = case_when(
      is.na(weather)                                  ~ NA_character_,
      weather == "Clear"                              ~ "Clear",
      weather == "Cloudy"                             ~ "Cloudy",
      weather == "Rain"                               ~ "Rain",
      weather %in% c("Snow", "Sleet/Hail",
                     "Blowing Sand/Soil/Dirt/Snow")   ~ "Snow / sleet",
      weather %in% c("Blowing Sand/Soil/Dirt", "Fog/Smog/Smoke",
                     "Severe Crosswinds")             ~ "Other",
      .default = "UNMAPPED"
    ),

    # --- Speed limit (Minnesota only) ----------------------------------------
    # A posted speed limit of 0 mph is not a real limit; it is a "not recorded"
    # code (33 Minnesota crashes) -> NA
    posted_speed_limit = na_if(as.integer(posted_speed_limit), 0L),
    speed_limit_group = case_when(
      is.na(posted_speed_limit)  ~ NA_character_,
      posted_speed_limit <= 30   ~ "30 mph or less",
      posted_speed_limit <= 45   ~ "35-45 mph",
      posted_speed_limit <= 55   ~ "50-55 mph",
      .default                   = "60-70 mph"
    ),
    speed_limit_group = factor(
      speed_limit_group,
      levels = c("30 mph or less", "35-45 mph", "50-55 mph", "60-70 mph")
    ),

    # --- Behaviors and people involved ---------------------------------------
    speed_related       = yes_no(speed_related),
    distraction_related = yes_no(distraction_related),       # Minnesota only
    alcohol_or_drug_related = impairment_related != "Not alcohol- or drug-related",
    driver_gender = case_when(
      driver_gender == "Male driver involved"                  ~ "Male only",
      driver_gender == "Female driver involved"                ~ "Female only",
      driver_gender == "Male driver and female driver involved" ~ "Male and female",
      driver_gender == "Unknown driver gender"                 ~ NA_character_,
      .default = "UNMAPPED"
    ),
    teen_driver_involved   = yes_no(teen_driver_involved),
    senior_driver_involved = yes_no(senior_driver_involved),
    nonmotorist_involved = case_match(
      nonmotorist_involved,
      "No pedestrian or bicyclist involved" ~ "None",
      "Bicyclist-involved"                  ~ "Bicyclist",
      "Pedestrian-involved"                 ~ "Pedestrian"
    ),

    # --- Vehicles ------------------------------------------------------------
    commercial_vehicle_involved = commercial_vehicle_count > 0,
    # vehicle_types_involved (Minnesota only) ends with a stray " | " -> removed
    vehicle_types = str_remove(vehicle_types_involved, "\\s*\\|\\s*$"),
    heavy_truck_involved = str_detect(vehicle_types, "Medium / Heavy Trucks"),

    # --- Missing person detail -----------------------------------------------
    # person_count is blank for 140 crashes (133 ND, 7 MN), all "No Apparent
    # Injury". 7 Minnesota crashes also lack injured_count and fatality_count.
    # They are kept with NA (NOT filled in with 0) and flagged.
    person_count_missing = is.na(person_count)
  )

# Every grouped column must have mapped every raw value
for (col in c("roadway_class", "intersection_group", "surface_group",
              "weather_group", "driver_gender")) {
  check(!"UNMAPPED" %in% d[[col]], paste0(col, ": every raw value was mapped"))
}
check(!anyNA(d$nonmotorist_involved), "nonmotorist_involved: every raw value was mapped")

d <- d %>%
  mutate(
    nonmotorist_involved = factor(nonmotorist_involved,
                                  levels = c("None", "Bicyclist", "Pedestrian")),
    roadway_class      = factor(roadway_class),
    intersection_group = factor(intersection_group)
  )

# ------------------------------------------------------------------------------
# 4. Keep the final columns (dropped columns are explained in the data dictionary)
# ------------------------------------------------------------------------------
crashes <- d %>%
  select(
    # identifiers and place
    crash_id, state, county, city,
    # when
    crash_date, crash_datetime_local, crash_timestamp_utc, year, month, month_name,
    day_of_week, day_type, hour, time_likely_default, season,
    report_date, report_lag_days, report_date_before_crash,
    # outcome
    crash_severity, injury_crash, ksi, injured_count, fatality_count,
    # what happened
    crash_type,
    # where
    road_name, roadway_type, roadway_class, intersection_type, intersection_group,
    latitude, longitude,
    # conditions
    in_workzone, roadway_surface_condition, surface_group, weather, weather_group,
    posted_speed_limit, speed_limit_group,
    # behaviors / people
    speed_related, distraction_related, impairment_related, alcohol_or_drug_related,
    driver_gender, teen_driver_involved, senior_driver_involved, nonmotorist_involved,
    contributing_factor_list,
    # vehicles
    vehicle_count, commercial_vehicle_count, commercial_vehicle_involved,
    vehicle_types, heavy_truck_involved,
    person_count, nonmotorist_count, person_count_missing
  )

check(nrow(crashes) == nrow(raw), "no rows were dropped")
check(!anyDuplicated(crashes$crash_id), "crash_id is still unique")

# ------------------------------------------------------------------------------
# 5. Save
#    CSV: date-times are written as text in LOCAL time (write_csv would otherwise
#    convert them to UTC). RDS keeps all column types exactly as built above.
# ------------------------------------------------------------------------------
saveRDS(crashes, out_rds)

crashes %>%
  mutate(
    crash_datetime_local = format(crash_datetime_local, "%Y-%m-%d %H:%M:%S"),
    crash_timestamp_utc  = format(crash_timestamp_utc, "%Y-%m-%d %H:%M:%S")
  ) %>%
  write_csv(out_csv)

message("Saved ", nrow(crashes), " rows x ", ncol(crashes), " columns to:")
message("  ", out_csv)
message("  ", out_rds)

# ------------------------------------------------------------------------------
# 6. Quick summary of what was recoded (printed for the record)
# ------------------------------------------------------------------------------
message("\nCrashes by state: ",
        paste(names(table(crashes$state)), table(crashes$state), collapse = ", "))
message("Recoded to NA:")
message("  posted_speed_limit 0 -> NA (MN):  ", sum(raw$posted_speed_limit == 0, na.rm = TRUE))
message("  weather 'Unknown' -> NA:          ", sum(raw$condition_weather_1 == "Unknown"))
message("  road surface 'Unknown' -> NA:     ", sum(raw$roadway_surface_condition == "Unknown"))
message("  driver gender 'Unknown' -> NA:    ", sum(raw$driver_gender == "Unknown driver gender"))
message("  road_name NOT ON ROADWAY -> NA:   ", sum(raw$road_name == "-- NOT ON ROADWAY --", na.rm = TRUE))
message("Flagged (not changed):")
message("  time exactly 00:00:00:            ", sum(crashes$time_likely_default))
message("  report date before crash date:    ", sum(crashes$report_date_before_crash, na.rm = TRUE))
message("  person_count missing:             ", sum(crashes$person_count_missing))
