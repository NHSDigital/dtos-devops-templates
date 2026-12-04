variable "name" {
  type        = string
  description = "Name of the Logic App workflow."
}

variable "resource_group_name" {
  type        = string
  description = "Resource group in which to create the Logic App."
}

variable "location" {
  type        = string
  description = "Azure region in which to create the Logic App."
}

variable "slack_webhook_url" {
  type        = string
  description = "Slack incoming webhook URL. Stored as a SecureString workflow parameter."
  sensitive   = true
}

variable "query_exceptions" {
  type        = bool
  description = "Query Application Insights for exceptions when an alert fires and include them, aggregated by message, in the Slack message. Requires application_insights_id."
  default     = false
}

variable "application_insights_id" {
  description = "Application Insights resource id to query for exceptions. Mandatory when query_exceptions is true."
  type        = string
  default     = null

  validation {
    condition     = var.application_insights_id == null ? true : can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/microsoft\\.insights/components/[^/]+$", var.application_insights_id))
    error_message = "application_insights_id must be a complete Application Insights resource ID."
  }
}
