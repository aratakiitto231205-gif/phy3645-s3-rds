#!/bin/bash
# Nap tat ca file CSV tu thu muc mount S3 vao RDS PostgreSQL.
# Can bien moi truong: PGHOST, PGUSER, PGPASSWORD, PGDATABASE
# Cach dung: ./load_to_rds.sh /mnt/s3data
set -e
DIR=${1:-/mnt/s3data}
psql -v ON_ERROR_STOP=1 -c "DROP TABLE IF EXISTS sales;
CREATE TABLE sales(order_id bigint, order_date date, customer_id int, region text,
 category text, quantity int, unit_price numeric(10,2), amount numeric(12,2));"
for f in "$DIR"/*.csv; do
  echo "Nap $f ..."
  t0=$(date +%s.%N)
  psql -v ON_ERROR_STOP=1 -c "\copy sales FROM '$f' WITH (FORMAT csv, HEADER true)"
  echo "  xong sau $(awk "BEGIN{print $(date +%s.%N) - $t0}") giay"
done
psql -c "ANALYZE sales;" -c "SELECT count(*) AS tong_so_dong FROM sales;"
