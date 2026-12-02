# Space Launch Analytics Project

A Google Cloud data pipeline and live dashboard tracking global space launches, launchpad activity, and market share from January 2026 to date, using data from The Space Devs Launch Library 2 API.

[Live Dashboard](https://dashboard-service-5ttp5ofdwq-ew.a.run.app/)

![Dashboard Screenshot](./assets/dashboard_screenshot.png)

## Tech Stack

| Layer | Tech |
| --- | --- |
| Ingestion & Loading | Python, Cloud Run, Cloud Scheduler, Eventarc |
| Transformation & Testing | dbt, Cloud Run |
| Storage & Warehouse | Google Cloud Storage, BigQuery |
| Dashboard | Evidence.dev, Cloud Run |
| Infrastructure & CI/CD | Terraform, Google Cloud Build |

## Architecture

```mermaid
flowchart LR
    API["Launch Library 2 API"]

    subgraph EL["Extract & Load"]
        SCHED(["Cloud Scheduler
        every 12 hours"])
        ING["Cloud Run Job
        Ingestion"]
        GCS[("Google Cloud Storage
        Raw JSON & state")]
        EV(["Eventarc"])
        LOAD["Cloud Run Service
        Loading"]
        BQ_RAW[("BigQuery
        Raw Launches")]

        SCHED -.->|triggers| ING
        ING -->|saves files| GCS
        GCS -.->|file uploaded| EV
        EV -.->|triggers| LOAD
        GCS -->|reads new files| LOAD
        LOAD -->|merges rows| BQ_RAW
    end

    subgraph TS["Transform & Serve"]
        DBT["Cloud Run Job
        dbt (Models & 75 Tests)"]
        BQ_MARTS[("BigQuery
        Analytics Marts")]
        DASH["Cloud Run Service
        Evidence Dashboard"]

        DBT -->|builds & tests| BQ_MARTS
        BQ_MARTS -->|live queries| DASH
    end

    subgraph OPS["Infrastructure & CI/CD"]
        GH["GitHub (main)"] -->|auto-deploy| CB["Google Cloud Build"]
        TF["Terraform
        Cloud Infrastructure"]
    end

    API -->|API pull| ING
    LOAD -.->|triggers if new data| DBT
    BQ_RAW -->|reads raw data| DBT
```

## How the Pipeline Works

1. **Ingestion (`ingestion/`):** Every 12 hours, Cloud Scheduler runs a Cloud Run Job that fetches new or updated past launches from the Launch Library 2 API, saves the raw JSON files to Google Cloud Storage, and updates a state file (`state/state.json`).
2. **Loading (`loading/`):** Eventarc watches the bucket for uploads. When `state/state.json` updates, a Cloud Run service reads only the new raw files, removes duplicate launches, merges the updates into BigQuery (`space_analytics_raw.launches`), and triggers dbt if any rows changed.
3. **Transformation (`transformation/`):** A Cloud Run Job runs `dbt build` to turn the raw data into 4 analytics tables and validates the results with 75 dbt tests (schema, singular, and unit).
4. **Dashboard (`dashboard/`):** An Evidence.dev app on Cloud Run queries those BigQuery tables live to power the filters, headline metrics, 3D launchpad globe, market share and monthly launch charts, and anomaly table.

## Key Highlights

- **Incremental updates:** Ingestion and loading each track their last run in GCS state files so only new data is processed, and BigQuery `MERGE` updates existing records instead of creating duplicates.
- **No overlapping runs:** Loading and dbt only run when new data arrives, and the loader is limited to one run at a time so parallel events cannot write duplicate rows.
- **Fast, tested tables:** Launch-level BigQuery tables are partitioned by year, analytics marts are clustered, and 75 dbt tests check the data on every run. Dashboard queries only select the columns they need.
- **Read-only dashboard access:** The public dashboard runs on its own service account with read-only access limited to the analytics dataset in BigQuery.
- **Auto-deploy on push:** Terraform manages the core GCP resources and triggers. Pushing to `main` rebuilds and deploys only the folder that changed (`ingestion/`, `loading/`, `transformation/`, or `dashboard/`) through Cloud Build.

## Project Structure

```text
space-analytics-project/
├── ingestion/        # Cloud Run Job that pulls new API data into GCS
├── loading/          # Cloud Run service that merges new JSON files into BigQuery
├── transformation/   # dbt models (staging, intermediate, marts) and 75 tests
├── dashboard/        # Evidence.dev dashboard deployed on Cloud Run
├── terraform/        # Terraform config for core GCP resources and triggers
└── assets/           # Dashboard screenshot for this README
```
