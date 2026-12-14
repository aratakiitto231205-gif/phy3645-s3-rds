#!/bin/bash
# Do thoi gian 3 truy van WHERE / GROUP BY / HAVING truoc va sau khi tao index.
set -e
cd "$(dirname "$0")"
psql -c "DROP INDEX IF EXISTS idx_region_date, idx_customer;" >/dev/null
psql -f queries.sql >/dev/null 2>&1   # chay nong may (warm-up) 1 lan, khong tinh
echo "=== KHONG INDEX ===" | tee ket_qua.txt
psql -f queries.sql 2>&1 | tee -a ket_qua.txt
echo "=== TAO INDEX ===" | tee -a ket_qua.txt
psql -c "\timing on" -c "CREATE INDEX idx_region_date ON sales(region, order_date);" -c "CREATE INDEX idx_customer ON sales(customer_id) INCLUDE (amount);" -c "ANALYZE sales;" 2>&1 | tee -a ket_qua.txt
echo "=== CO INDEX ===" | tee -a ket_qua.txt
psql -f queries.sql 2>&1 | tee -a ket_qua.txt
echo; echo "TOM TAT (Q1=WHERE, Q2=GROUP BY, Q3=GROUP BY+HAVING):"
grep -E "(===|Execution Time)" ket_qua.txt | tee tom_tat.txt
