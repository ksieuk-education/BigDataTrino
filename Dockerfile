FROM python:3.11-slim
RUN pip install --no-cache-dir 'trino==0.333.0' 'psycopg[binary]==3.2.6' 'clickhouse-connect==0.8.17'
WORKDIR /app
COPY scripts /app/scripts
COPY producer /app/producer
COPY sql /app/sql
ENV PYTHONPATH=/app
ENTRYPOINT ["python3", "/app/scripts/run.py"]
