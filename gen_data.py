#!/usr/bin/env python3
"""Sinh du lieu ban hang gia lap: nhieu file CSV, moi file > 1 trieu dong.
Cach dung: python3 gen_data.py <thu_muc_ra> [so_file] [so_dong_moi_file]
"""
import csv, os, random, sys, datetime

out = sys.argv[1] if len(sys.argv) > 1 else "data"
n_files = int(sys.argv[2]) if len(sys.argv) > 2 else 3
rows = int(sys.argv[3]) if len(sys.argv) > 3 else 1_200_000
os.makedirs(out, exist_ok=True)

regions = ["HaNoi", "HaiPhong", "DaNang", "HCM", "CanTho", "Hue", "NhaTrang", "VungTau"]
cats = ["Electronics", "Books", "Clothing", "Food", "Toys", "Sports", "Beauty", "Home"]
start = datetime.date(2024, 1, 1)
oid = 0
for f in range(1, n_files + 1):
    rnd = random.Random(f)
    path = os.path.join(out, f"sales_part{f}.csv")
    with open(path, "w", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["order_id", "order_date", "customer_id", "region", "category", "quantity", "unit_price", "amount"])
        for _ in range(rows):
            oid += 1
            d = start + datetime.timedelta(days=rnd.randrange(730))
            q = rnd.randint(1, 10)
            p = round(rnd.uniform(1, 500), 2)
            w.writerow([oid, d.isoformat(), rnd.randint(1, 200_000), rnd.choice(regions),
                        rnd.choice(cats), q, p, round(q * p, 2)])
    print(path, os.path.getsize(path) // 1_000_000, "MB")
