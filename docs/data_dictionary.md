# Data dictionary: `crashes_clean` (53 columns)

Created by `src/01_clean_crashes.R` from `data/raw/moorhead_dil_glyn_crashes_2025_2026.txt`.
One row per crash. All times are Central (local) time unless the name ends in `_utc`.
Logical columns are `TRUE`/`FALSE`. `NA` means missing / not recorded.

## Identifiers
| Column | Description |
|---|---|
| `crash_id` | Crash number (raw `acn`). Unique per row. |
| `incident_id` | Incident number from the raw file. |

## When
| Column | Description |
|---|---|
| `crash_date` | Date of the crash (local). |
| `crash_datetime_local` | Date and time of the crash (local, America/Chicago). |
| `crash_timestamp_utc` | Same moment in UTC (raw `crash_timestamp`). |
| `year`, `month` | Year and month number from `crash_date`. |
| `month_name` | Month abbreviation (ordered factor Jan to Dec). |
| `day_of_week` | Monday to Sunday (ordered factor). |
| `day_type` | `Weekday` or `Weekend` (Saturday/Sunday). |
| `hour` | Hour of day, 0 to 23 (raw `crash_hour`). |
| `season` | Meteorological season: Winter = Dec-Feb, Spring = Mar-May, Summer = Jun-Aug, Fall = Sep-Nov. |
| `report_date` | Date the crash report was filed (date part of raw `crash_report_date`). |
| `report_lag_days` | `report_date` minus `crash_date`, in days. |
| `report_date_before_crash` | `TRUE` for 2 crashes whose report date is before the crash date. Flagged, not corrected. |

## Outcome
| Column | Description |
|---|---|
| `crash_severity` | Worst injury in the crash (ordered factor): No Apparent Injury < Possible Injury < Suspected Minor Injury < Suspected Serious Injury < Killed. |
| `injury_crash` | `TRUE` if severity is anything other than No Apparent Injury. |
| `ksi` | `TRUE` if killed or suspected serious injury (21 crashes). |
| `injured_count`, `fatality_count` | Number injured / killed. `NA` for the 7 crashes with missing person detail. |

## What happened and where
| Column | Description |
|---|---|
| `crash_type` | First harmful event or manner (e.g., Motor Vehicle in Transport, Sign, Pedestrian). Raw values. |
| `city` | Moorhead, Dilworth or Glyndon. |
| `road_name` | Road where the crash occurred. `NA` for crashes recorded as not on a roadway. |
| `roadway_type` | Raw roadway type text. `NA` for not-on-roadway crashes (raw file wrote `N/A`). |
| `roadway_class` | Shorter road groups: Interstate, U.S. highway, State highway, Ramp / connector, County road, City street (state aid), City street (local), Township / private road, Not on roadway. |
| `intersection_type` | Raw intersection type. |
| `intersection_group` | Intersection (four-way, T, intersection related, roundabout); Interchange / ramp; Not at intersection; Other / unknown (other, unknown, driveway, crossover, rail crossing). |
| `agency_district` | Agency code as given in the raw file (its meaning is not documented in the file). |
| `latitude`, `longitude` | Crash location in decimal degrees. |

## Conditions
| Column | Description |
|---|---|
| `in_workzone` | Crash occurred in a work zone. |
| `roadway_surface_condition` | Raw surface condition. `Unknown` set to `NA` (3 crashes). |
| `surface_group` | Dry; Wet; Snow / ice / slush (Snow, Ice/Frost, Slush); Other (mud/dirt/gravel). |
| `weather` | Raw primary weather. `Unknown` set to `NA` (8 crashes). |
| `weather_group` | Clear; Cloudy; Rain; Snow / sleet (Snow, Sleet/Hail, Blowing snow); Other (blowing sand/soil/dirt, fog, crosswinds). |
| `posted_speed_limit` | Posted limit in mph. A raw value of 0 means "not recorded" and is set to `NA` (33 crashes). |
| `speed_limit_group` | 30 mph or less; 35-45 mph; 50-55 mph; 60-70 mph (ordered factor). |

## People and behaviors
| Column | Description |
|---|---|
| `speed_related`, `distraction_related` | Crash flagged as speed- / distraction-related by the reporting officer. |
| `impairment_related` | Raw text: Not alcohol- or drug-related; Alcohol-related only; Drug-related only; Both. |
| `alcohol_or_drug_related` | `TRUE` unless "Not alcohol- or drug-related". |
| `driver_gender` | Male only; Female only; Male and female (multi-vehicle). `NA` if unknown (8). |
| `teen_driver_involved`, `senior_driver_involved` | A teen / senior driver was involved. |
| `nonmotorist_involved` | None, Bicyclist or Pedestrian (factor). |
| `contributing_factor_list` | Contributing factors, separated by `\|`, one or more per driver (so factors can repeat). Raw text. |

## Vehicles and people counts
| Column | Description |
|---|---|
| `vehicle_count`, `commercial_vehicle_count` | Number of vehicles / commercial vehicles. |
| `vehicle_types` | Vehicle types involved, separated by ` \| ` (trailing separator removed from raw `vehicle_types_involved`). |
| `heavy_truck_involved` | `TRUE` if vehicle types include Medium / Heavy Trucks. |
| `person_count`, `nonmotorist_count` | Number of people / pedestrians and bicyclists. |
| `person_data_missing` | `TRUE` for the 7 crashes with blank injury, person, vehicle-type and contributing-factor fields. |

## Raw columns removed
| Raw column | Why |
|---|---|
| `acn` | Renamed `crash_id`. |
| `crash_timestamp` | Renamed `crash_timestamp_utc`. |
| `crash_month`, `crash_day_of_week`, `crash_hour`, `crash_time` | Verified identical to values derived from `crash_date` / `crash_datetime_local`; replaced by `month`, `month_name`, `day_of_week`, `hour`. |
| `crash_report_date` | Replaced by `report_date`. |
| `condition_weather_1`, `vehicle_types_involved` | Replaced by `weather` and `vehicle_types`. |
| `county` | Constant (Clay) for every row. |
| `tzd_region` | Constant (West Central) for every row. |
| `x`, `y` | Exact copies of `longitude` and `latitude`. |
| `ObjectId` | Database row number, not meaningful for analysis. |
