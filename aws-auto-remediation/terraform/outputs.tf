output "alert_topic_arn" {
  value = aws_sns_topic.alerts.arn
}

output "function_name" {
  value = aws_lambda_function.remediate.function_name
}
