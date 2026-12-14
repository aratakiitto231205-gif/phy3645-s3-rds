\timing on
-- Q1: WHERE
EXPLAIN ANALYZE SELECT count(*), sum(amount) FROM sales WHERE region = 'HaiPhong' AND order_date BETWEEN '2025-01-01' AND '2025-01-31';
-- Q2: GROUP BY
EXPLAIN ANALYZE SELECT category, count(*), sum(amount) FROM sales GROUP BY category;
-- Q3: GROUP BY + HAVING
EXPLAIN ANALYZE SELECT customer_id, count(*) AS so_don, sum(amount) AS tong FROM sales GROUP BY customer_id HAVING sum(amount) > 50000 ORDER BY tong DESC LIMIT 10;
