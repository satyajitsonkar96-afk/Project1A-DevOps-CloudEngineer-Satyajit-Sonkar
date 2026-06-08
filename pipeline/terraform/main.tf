# Terraform Infrastructure configuration for NovaPay EKS Cluster and services

terraform {
  required_version = ">= 1.7.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.0"
    }
  }
  backend "local" {
    path = "terraform.tfstate"
  }
}

provider "aws" {
  region = var.aws_region
}

# --- VPC & Network Segmentation for PCI-DSS Scope ---
resource "aws_vpc" "novapay_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = "novapay-banking-vpc"
    Environment = var.environment
  }
}

resource "aws_subnet" "private_subnet_a" {
  vpc_id            = aws_vpc.novapay_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${var.aws_region}a"
  tags              = { Name = "novapay-private-a" }
}

resource "aws_subnet" "private_subnet_b" {
  vpc_id            = aws_vpc.novapay_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "${var.aws_region}b"
  tags              = { Name = "novapay-private-b" }
}

# --- EKS Cluster Configuration ---
resource "aws_iam_role" "eks_cluster_role" {
  name = "novapay-eks-cluster-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
    }]
  })
}

resource "aws_eks_cluster" "eks" {
  name     = "novapay-eks-cluster"
  role_arn = aws_iam_role.eks_cluster_role.arn

  vpc_config {
    subnet_ids = [aws_subnet.private_subnet_a.id, aws_subnet.private_subnet_b.id]
  }
}

# --- PostgreSQL Primary Instance with pgBouncer Connection Pooler ---
resource "aws_db_subnet_group" "db_subnets" {
  name       = "novapay-db-subnet-group"
  subnet_ids = [aws_subnet.private_subnet_a.id, aws_subnet.private_subnet_b.id]
}

resource "aws_db_instance" "postgresql" {
  identifier             = "novapay-primary-db"
  allocated_storage      = 100
  engine                 = "postgres"
  engine_version         = "16"
  instance_class         = "db.r6g.xlarge"
  db_name                = "novapay_db"
  username               = "db_admin"
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.db_subnets.name
  skip_final_snapshot    = true
  storage_encrypted      = true
  multi_az               = true

  tags = {
    Name = "novapay-postgresql"
  }
}

# --- Redis 7 Cache Cluster ---
resource "aws_elasticache_subnet_group" "redis_subnets" {
  name       = "novapay-redis-subnets"
  subnet_ids = [aws_subnet.private_subnet_a.id, aws_subnet.private_subnet_b.id]
}

resource "aws_elasticache_replication_group" "redis" {
  replication_group_id        = "novapay-redis-cluster"
  description                 = "Redis session store cluster"
  node_type                   = "cache.m6g.large"
  num_cache_clusters          = 3
  port                        = 6379
  subnet_group_name           = aws_elasticache_subnet_group.redis_subnets.name
  transit_encryption_enabled  = true
  at_rest_encryption_enabled   = true
  auth_token                  = var.redis_auth_token
  automatic_failover_enabled  = true

  tags = {
    Name = "novapay-redis"
  }
}

# --- RabbitMQ Message Broker ---
resource "aws_mq_broker" "rabbitmq" {
  broker_name        = "novapay-rabbitmq-broker"
  engine_type        = "RabbitMQ"
  engine_version     = "3.13"
  host_instance_type = "mq.m5.large"
  publicly_accessible = false
  subnet_ids         = [aws_subnet.private_subnet_a.id]

  user {
    username = "mq_admin"
    password = var.rabbitmq_password
  }
}
