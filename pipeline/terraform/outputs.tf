output "eks_cluster_endpoint" {
  value       = aws_eks_cluster.eks.endpoint
  description = "EKS cluster endpoint URL"
}

output "database_endpoint" {
  value       = aws_db_instance.postgresql.endpoint
  description = "PostgreSQL DB instance endpoint string"
}

output "redis_endpoint" {
  value       = aws_elasticache_replication_group.redis.configuration_endpoint_address
  description = "Redis replication cluster endpoint address"
}

output "rabbitmq_endpoint" {
  value       = aws_mq_broker.rabbitmq.instances[0].console_url
  description = "RabbitMQ broker console interface web endpoint"
}
