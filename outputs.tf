output "alb_dns_name" {
  value = module.network.alb_dns_name
}

output "application_url" {
  value = local.usar_https ? "https://${var.domain_name}" : "http://${module.network.alb_dns_name}"
}

output "ecr_repository_url" {
  value = module.application.ecr_repository_url
}

output "ecs_cluster_name" {
  value = module.application.cluster_name
}

output "rds_endpoint" {
  value = module.application.rds_endpoint
}

output "rds_master_secret_arn" {
  value = module.application.rds_master_secret_arn
}

output "sqs_queue_url" {
  value = module.services.queue_url
}

output "sns_topic_arn" {
  value = module.services.sns_topic_arn
}

output "lambda_function_name" {
  value = module.services.lambda_function_name
}
