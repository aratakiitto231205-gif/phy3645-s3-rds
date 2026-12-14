# PHY3645 – Đẩy dữ liệu lớn lên S3 qua thư mục mount, nạp vào RDS và so sánh truy vấn

## Đề bài
Dựa vào các bài tập trước, đẩy dữ liệu đủ lớn lên S3 thông qua mount folder, viết script để nạp dữ liệu từ S3 vào RDS (hoặc Redshift) và so sánh performance của các truy vấn WHERE, GROUP BY, HAVING.

## Kiến trúc
```
EC2 (t3.medium, Amazon Linux 2023)
  ├─ gen_data.py  → 8 file CSV × 1.25 triệu dòng (10 triệu dòng)
  ├─ mount-s3 (Mountpoint for Amazon S3): s3://<bucket>/data  ⇄  /mnt/s3data
  ├─ cp *.csv /mnt/s3data   → file nằm trên S3
  └─ psql \copy đọc file từ /mnt/s3data (tức là từ S3) → RDS PostgreSQL (db.t3.micro)
```

## Các file
| File | Việc làm |
|---|---|
| `setup.sh` | Tạo S3 bucket, security group, RDS PostgreSQL, EC2 (chạy trong AWS CloudShell của AWS Academy Sandbox) |
| `worker_template.sh` | Script chạy tự động trên EC2: cài mount-s3 + psql, sinh dữ liệu, mount S3, copy, nạp RDS, đo truy vấn |
| `gen_data.py` | Sinh dữ liệu bán hàng giả lập (CSV) |
| `load_to_rds.sh` | Nạp tất cả CSV từ thư mục mount S3 vào bảng `sales` bằng `\copy` |
| `queries.sql` | 3 truy vấn WHERE / GROUP BY / HAVING với `EXPLAIN ANALYZE` |
| `run_benchmark.sh` | Chạy truy vấn khi chưa có index và khi đã có index, ghi `ket_qua.txt` |
| `results/` | Log nạp dữ liệu, tóm tắt thời gian và các dòng chính của EXPLAIN ANALYZE |
| `screenshots/` | Ảnh chụp các bước trên AWS Console và CloudShell |

## Cách chạy lại
1. Mở AWS Academy Learner Lab / Sandbox, bấm **Start Lab**, vào **AWS Console** (vùng us-east-1).
2. Mở **CloudShell**, tải các file trong repo này lên (Actions → Upload file) vào cùng một thư mục.
3. Chạy:
   ```bash
   bash setup.sh 2>&1 | tee setup.log
   ```
   Script tạo bucket `phy3645-s3-rds-<account-id>`, RDS `phy3645-db`, máy EC2 `phy3645-worker`. Máy EC2 tự chạy `worker_template.sh` khi khởi động.
4. Chờ khoảng 10–15 phút, rồi xem kết quả:
   ```bash
   B=phy3645-s3-rds-$(aws sts get-caller-identity --query Account --output text)
   aws s3 ls s3://$B/results/          # có file DONE là xong
   aws s3 cp s3://$B/results/load.log -
   aws s3 cp s3://$B/results/tom_tat.txt -
   ```
5. Làm xong thì xóa tài nguyên (hoặc để Sandbox tự xóa khi hết phiên).

## Kết quả (chạy ngày 14/12/2026, RDS PostgreSQL 18.3 db.t3.micro)

**Đẩy lên S3 qua thư mục mount:** 8 file, tổng 534,6 MiB, mất 4,45 giây.

**Nạp vào RDS bằng `\copy` từ thư mục mount:**

| File | Số dòng | Thời gian (giây) |
|---|---|---|
| sales_part1.csv | 1.250.000 | 4,07 |
| sales_part2.csv | 1.250.000 | 2,86 |
| sales_part3.csv | 1.250.000 | 2,56 |
| sales_part4.csv | 1.250.000 | 2,60 |
| sales_part5.csv | 1.250.000 | 3,02 |
| sales_part6.csv | 1.250.000 | 2,87 |
| sales_part7.csv | 1.250.000 | 3,11 |
| sales_part8.csv | 1.250.000 | 2,97 |
| **Tổng** | **10.000.000** | **24,06** |

**Thời gian truy vấn (Execution Time của EXPLAIN ANALYZE):**

| Truy vấn | Không index (ms) | Có index (ms) | So sánh | Kế hoạch khi có index |
|---|---|---|---|---|
| Q1 WHERE | 6.146,6 | 4.089,1 | nhanh hơn 1,5 lần | Bitmap Index Scan trên `idx_region_date` |
| Q2 GROUP BY | 5.579,0 | 5.881,9 | gần như không đổi | vẫn quét toàn bảng |
| Q3 GROUP BY + HAVING | 14.203,2 | 3.589,2 | nhanh hơn 4,0 lần | Index Only Scan trên `idx_customer` |

Tạo index: `idx_region_date` 27,3 s, `idx_customer` 16,1 s, ANALYZE 3,9 s.

## Nhận xét
- **Q1:** index tìm ra 53.086 dòng cần lấy chỉ trong 12,6 ms, nhưng các dòng nằm rải rác trên đĩa nên việc đọc chúng vẫn mất khoảng 4 giây. Kết quả nhanh hơn 1,5 lần.
- **Q2:** phải đọc mọi dòng để tính 8 nhóm, index không giúp được; chênh lệch 5% là dao động giữa các lần chạy.
- **Q3:** không có index thì phải sắp xếp 200.000 khách hàng và tràn ra đĩa (khoảng 18 MB mỗi luồng). Index trên `customer_id` kèm `amount` cho phép đọc sẵn theo thứ tự và gom nhóm ngay, nhanh hơn khoảng 4 lần.
- **Kết luận:** mount S3 làm việc đẩy và nạp dữ liệu đơn giản như với file thường. Index có ích rõ khi lọc ít dòng hoặc gom nhóm đúng cột được index, không có tác dụng khi phải đọc cả bảng, và phải trả giá bằng thời gian tạo cùng dung lượng.

## Ảnh chụp màn hình
| Ảnh | Nội dung |
|---|---|
| ![S3](screenshots/01_s3_bucket_data.png) | Bucket S3, thư mục `data/` có 8 file CSV khoảng 66–67 MB |
| ![RDS](screenshots/02_rds_instance.png) | RDS `phy3645-db` (PostgreSQL, db.t3.micro) ở trạng thái Available |
| ![EC2](screenshots/03_ec2_instance.png) | Máy EC2 `phy3645-worker` (t3.medium) đang chạy |
| ![Load](screenshots/04_load_va_ket_qua.png) | Log nạp 8 file vào RDS, tổng 10.000.000 dòng, và bảng tóm tắt thời gian |
| ![Plan 1](screenshots/05_plan_khong_index.png) | Kế hoạch truy vấn khi chưa có index |
| ![Plan 2](screenshots/06_plan_co_index.png) | Kế hoạch truy vấn khi đã có index |
