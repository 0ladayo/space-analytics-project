{{
    config(
        materialized = "table",
        partition_by = {
            "field": "net",
            "data_type": "timestamp",
            "granularity": "year",
        },
        cluster_by = ["agency_sector", "agency_country", "orbit_regime"],
    )
}}

with fleet_counts as (
    select
        *,
        count(launch_id) over (partition by rocket_name) as vehicle_launch_count,
        count(launch_id) over () as global_launch_count
    from {{ ref('int_launches__enriched') }}
)

select
    *,
    round(
        100.0 * safe_divide(vehicle_launch_count, global_launch_count),
        2
    ) as vehicle_concentration_pct
from fleet_counts
