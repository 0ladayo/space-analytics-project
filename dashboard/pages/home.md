---
title: Overview
---

# Global Space Launch Operations (2026 – Present)

Orbital launch cadence, spaceport throughput, and market share from January 2026 to date.

{% row %}
  {% dropdown
    id="agency_sector"
    data="space_analytics.fct_launches"
    value_column="agency_sector"
    title="Sector"
    placeholder="All"
    multiple=true
  /%}
  {% dropdown
    id="agency_country"
    data="space_analytics.fct_launches"
    value_column="agency_country"
    title="Country"
    placeholder="All"
    multiple=true
  /%}
  {% dropdown
    id="orbit_regime"
    data="space_analytics.fct_launches"
    value_column="orbit_regime"
    title="Orbit"
    placeholder="All"
    multiple=true
  /%}
{% /row %}

```sql kpi_summary
with filtered as (
  select
    rocket_name,
    is_anomaly,
    agency_sector
  from space_analytics.fct_launches
  where {{agency_sector.filter}}
    and {{agency_country.filter}}
    and {{orbit_regime.filter}}
),
vehicle_shares as (
  select
    rocket_name,
    count(*) as vehicle_launches
  from filtered
  where rocket_name != 'Unknown'
  group by 1
),
totals as (
  select
    count(*) as total_launches,
    safe_divide(countif(not is_anomaly), count(*)) as launch_success_rate,
    safe_divide(countif(agency_sector = 'Commercial'), count(*)) as commercial_launch_share
  from filtered
)
select
  t.total_launches,
  t.launch_success_rate,
  t.commercial_launch_share,
  safe_divide((select max(vehicle_launches) from vehicle_shares), t.total_launches) as top_vehicle_share
from totals as t
```

{% row %}
  {% big_value
    data="kpi_summary"
    value="any_value(total_launches)"
    title="Total Launches"
    fmt="num0"
    info="Total orbital launches matching the active filters since January 2026."
  /%}
  {% big_value
    data="kpi_summary"
    value="any_value(launch_success_rate)"
    title="Launch Success Rate"
    fmt="pct1"
    info="Percentage of orbital launches completed without a failure, partial failure, or hold."
  /%}
  {% big_value
    data="kpi_summary"
    value="any_value(commercial_launch_share)"
    title="Commercial Launch Share"
    fmt="pct1"
    info="Percentage of orbital launches flown by commercial launch providers."
  /%}
  {% big_value
    data="kpi_summary"
    value="any_value(top_vehicle_share)"
    title="Top Vehicle Share"
    fmt="pct1"
    info="Share of orbital launches flown by the single most active rocket configuration."
  /%}
{% /row %}

## Spaceport Cadence

```sql spaceport_map
with filtered_launches as (
  select
    pad_id,
    pad_turnaround_hours,
    percentile_cont(pad_turnaround_hours, 0.5) over (partition by pad_id) as median_turnaround_hours
  from space_analytics.fct_launches
  where pad_id is not null
    and {{agency_sector.filter}}
    and {{agency_country.filter}}
    and {{orbit_regime.filter}}
),
pad_stats as (
  select
    pad_id,
    count(*) as launch_volume,
    round(avg(pad_turnaround_hours), 1) as avg_turnaround_hours,
    round(safe_divide(any_value(median_turnaround_hours), 24.0), 1) as median_turnaround_days
  from filtered_launches
  group by pad_id
)
select
  b.pad_name,
  b.location_name,
  b.latitude,
  b.longitude,
  b.primary_agency_name,
  p.launch_volume,
  p.avg_turnaround_hours,
  p.median_turnaround_days
from pad_stats as p
inner join space_analytics.mart_spaceport_bottlenecks as b
  on p.pad_id = b.pad_id
where b.latitude is not null
  and b.longitude is not null
```

{% map
  title="Global Launch Pads"
  subtitle="Drag to rotate globe — bubble size = launches; color = avg turnaround (hours)"
  projection="globe"
  initial_position=[20, -15]
  zoom=1.3
  height=440
%}
  {% point_layer
    data="spaceport_map"
    lat="latitude"
    lng="longitude"
    point_title="pad_name"
    point_subtitle="location_name"
    size_value="launch_volume"
    size_value_fmt="num0"
    color_value="avg_turnaround_hours"
    color_value_fmt="num1"
    color_palette=["#22c55e", "#f59e0b", "#ef4444"]
    max=1500
    tooltip_fields=["primary_agency_name", "median_turnaround_days"]
  /%}
{% /map %}

## Orbital Market Share

```sql top_vehicles
with vehicle_counts as (
  select
    rocket_name,
    sum(launch_count) as launches
  from space_analytics.mart_orbital_market_share
  where {{agency_sector.filter}}
    and {{agency_country.filter}}
    and {{orbit_regime.filter}}
  group by 1
),
with_share as (
  select
    rocket_name,
    launches,
    safe_divide(launches, sum(launches) over ()) as launch_share
  from vehicle_counts
)
select
  rocket_name,
  launch_share
from with_share
where rocket_name != 'Unknown'
order by launches desc
limit 5
```

{% row %}
  {% bar_chart
    data="space_analytics.mart_orbital_market_share"
    x="orbit_regime"
    y="sum(launch_count) as Launches"
    series="agency_sector"
    stacked="100%"
    filters=["agency_sector", "agency_country", "orbit_regime"]
    x_sort=["LEO", "SSO", "GTO", "TLI", "Other"]
    title="Orbit Regime by Sector"
    height=320
  /%}
  {% horizontal_bar_chart
    data="top_vehicles"
    y="rocket_name"
    x="any_value(launch_share) as `Share of Launches`"
    x_fmt="pct1"
    order="any_value(launch_share) desc"
    title="Top 5 Launch Vehicles"
    height=320
  /%}
{% /row %}

## Launch Cadence & Anomalies

{% bar_chart
  data="space_analytics.fct_launches"
  x="launch_date"
  date_grain="month"
  x_fmt="mmm-yy"
  y="count(*) as Launches"
  y_fmt="num0"
  series="agency_sector"
  filters=["agency_sector", "agency_country", "orbit_regime"]
  title="Monthly Launch Cadence by Sector"
  height=320
  echarts_options={
    yAxis=[{ minInterval=1 }]
  }
/%}

```sql anomaly_log
select
  launch_date,
  launch_name,
  rocket_name,
  status_abbrev,
  anomaly_reason
from space_analytics.mart_launch_reliability
where is_anomaly = true
  and {{agency_sector.filter}}
  and {{agency_country.filter}}
  and {{orbit_regime.filter}}
```

{% table
  data="anomaly_log"
  title="Launch Anomalies"
  order="launch_date desc"
  wrap=true
  subtotals=false
  page_size=10
%}
  {% dimension value="launch_date" title="Date" fmt="shortdate" /%}
  {% dimension value="launch_name" title="Launch" /%}
  {% dimension value="rocket_name" title="Vehicle" /%}
  {% dimension value="status_abbrev" title="Status" /%}
  {% dimension value="anomaly_reason" title="Reason" /%}
{% /table %}
