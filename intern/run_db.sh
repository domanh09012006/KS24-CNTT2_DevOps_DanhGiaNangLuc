#!/bin/sh
# Mục 4.1.3 – chạy PostgreSQL bằng image có sẵn. Viết lệnh bên dưới.
# Script phải chạy được nhiều lần liên tiếp mà không lỗi.
set -e

docker rm -f  pg-tim-kiem >/dev/null 2>&1 || true

docker run -d \
  --name  pg-tim-kiem \
  --restart unless-stopped \
  -e POSTGRES_DB=timkiem \
  -e POSTGRES_USER=tk \
  -e POSTGRES_PASSWORD=tk2026 \
  -p 5436:5432 \
  -v pgdata-tk:/var/lib/postgresql/data \
  postgres:16-alpine