FROM python:3.12-slim

ENV DBT_SEND_ANONYMOUS_USAGE_STATS=false

WORKDIR /app

RUN pip install --no-cache-dir "dbt-bigquery>=1.10,<2.0"

COPY . .

CMD ["dbt", "build", "--profiles-dir", "."]
