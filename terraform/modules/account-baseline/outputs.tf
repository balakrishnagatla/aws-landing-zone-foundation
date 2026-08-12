output "cloudtrail_arn" {
  value = try(aws_cloudtrail.this[0].arn, null)
}

output "cloudtrail_bucket" {
  value = try(aws_s3_bucket.cloudtrail[0].id, null)
}

output "config_recorder_name" {
  value = try(aws_config_configuration_recorder.this[0].name, null)
}

output "guardduty_detector_id" {
  value = try(aws_guardduty_detector.this[0].id, null)
}
