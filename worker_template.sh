#!/bin/bash
# Script chay tu dong tren may ao EC2 (user-data).
exec > /var/log/phy3645.log 2>&1
set -x
export AWS_DEFAULT_REGION=us-east-1
BUCKET=__BUCKET__
export PGPASSWORD='__PW__' PGUSER=postgres PGDATABASE=salesdb
W=/opt/phy3645; mkdir -p $W; cd $W
dnf install -y postgresql16 || dnf install -y postgresql15
dnf install -y wget
wget -q https://s3.amazonaws.com/mountpoint-s3-release/latest/x86_64/mount-s3.rpm
dnf install -y ./mount-s3.rpm
echo __FILES_B64__ | base64 -d | tar xz
chmod +x *.sh
# 1) Sinh du lieu: 8 file CSV, moi file 1.25 trieu dong (tong 10 trieu)
python3 gen_data.py local_data 8 1250000 | tee gen.log
# 2) Mount S3 bucket vao thu muc va copy file vao thu muc mount
mkdir -p /mnt/s3data
mount-s3 $BUCKET /mnt/s3data --prefix data/ --allow-other
mount | grep s3data | tee mount.log
{ t0=$(date +%s.%N); cp -v local_data/*.csv /mnt/s3data/; echo "copy len S3 mat $(awk "BEGIN{print $(date +%s.%N) - $t0}") giay"; } 2>&1 | tee upload.log
ls -la /mnt/s3data | tee -a upload.log
aws s3 ls s3://$BUCKET/data/ --human-readable | tee -a upload.log
aws s3 cp upload.log s3://$BUCKET/results/upload.log
# 3) Cho RDS san sang
until aws s3 cp s3://$BUCKET/config/endpoint.txt ep.txt; do sleep 20; done
export PGHOST=$(cat ep.txt)
until pg_isready -h $PGHOST; do sleep 10; done
# 4) Nap du lieu tu thu muc mount S3 vao RDS
./load_to_rds.sh /mnt/s3data 2>&1 | tee load.log
# 5) Do hieu nang truy van
./run_benchmark.sh 2>&1 | tee bench.log
psql -c "SELECT version();" | tee version.log
cp /var/log/phy3645.log full.log
aws s3 cp $W s3://$BUCKET/results/ --recursive --exclude "local_data/*" --exclude "*.rpm"
echo done > DONE && aws s3 cp DONE s3://$BUCKET/results/DONE
