#!/bin/bash
# Chay trong terminal cua Sandbox (da co AWS CLI): dung S3, RDS, EC2.
set -e
export AWS_DEFAULT_REGION=us-east-1
cd ~/phy3645
ACC=$(aws sts get-caller-identity --query Account --output text)
BUCKET=phy3645-s3-rds-$ACC
aws s3 mb s3://$BUCKET
VPC=$(aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text)
EC2SG=$(aws ec2 create-security-group --group-name phy3645-ec2-sg --description "EC2 worker" --vpc-id $VPC --query GroupId --output text)
RDSSG=$(aws ec2 create-security-group --group-name phy3645-rds-sg --description "RDS postgres" --vpc-id $VPC --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id $RDSSG --protocol tcp --port 5432 --source-group $EC2SG >/dev/null
PW=$(openssl rand -hex 12)
aws rds create-db-instance --db-instance-identifier phy3645-db --db-instance-class db.t3.micro \
  --engine postgres --master-username postgres --master-user-password $PW --db-name salesdb \
  --allocated-storage 20 --storage-type gp2 --vpc-security-group-ids $RDSSG --no-publicly-accessible \
  --backup-retention-period 0 --no-multi-az --monitoring-interval 0 --query 'DBInstance.DBInstanceStatus'
FILES_B64=$(tar cz gen_data.py load_to_rds.sh queries.sql run_benchmark.sh | base64 -w0)
sed -e "s|__BUCKET__|$BUCKET|" -e "s|__PW__|$PW|" -e "s|__FILES_B64__|$FILES_B64|" worker_template.sh > userdata.sh
aws ec2 run-instances --image-id resolve:ssm:/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 \
  --instance-type t3.medium --iam-instance-profile Name=LabInstanceProfile --key-name vockey \
  --security-group-ids $EC2SG --user-data file://userdata.sh \
  --block-device-mappings 'DeviceName=/dev/xvda,Ebs={VolumeSize=20,VolumeType=gp2}' \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=phy3645-worker}]' \
  --query 'Instances[0].InstanceId' --output text
echo "Cho RDS khoi tao (5-10 phut)..."
aws rds wait db-instance-available --db-instance-identifier phy3645-db
EP=$(aws rds describe-db-instances --db-instance-identifier phy3645-db --query 'DBInstances[0].Endpoint.Address' --output text)
echo -n $EP > endpoint.txt
aws s3 cp endpoint.txt s3://$BUCKET/config/endpoint.txt
echo "RDS san sang: $EP"
