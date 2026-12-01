variable "subscription_name" {
  description = "The name of the Event Grid event subscription."
  type        = string
  validation {
    condition     = can(regex("^[a-zA-Z0-9_][a-zA-Z0-9-_]{0,62}[a-zA-Z0-9_]$", var.subscription_name))
    error_message = "The Event Grid Subscription name must be between 1 and 64 characters and can only contain alphanumeric characters, hyphens, and underscores."
  }
}

variable "resource_group_name" {
  type        = string
  description = "The name of the resource group in which to create the Event Grid. Changing this forces a new resource to be created."
}

variable "function_endpoint" {
  type        = string
  description = "The Azure Function resource ID for delivery. Mutually exclusive with storage_queue_endpoint; exactly one must be set."
  default     = null
}

variable "storage_queue_endpoint" {
  description = <<-EOT
    Storage Queue destination for Event Grid delivery. Mutually exclusive with function_endpoint; exactly one must be set.
    Grant the Event Grid topic identity Storage Queue Data Message Sender on the storage account.
  EOT
  type = object({
    storage_account_id = string
    queue_name         = string
  })
  default = null
}

variable "principal_id" {
  type        = string
  description = "The principal id of the function app. Required when function_endpoint is set; unused for storage queue delivery."
  default     = null
}

variable "azurerm_eventgrid_id" {
  description = "The azurerm Event Grid id to link to."
  type        = string
}

variable "tags" {
  description = "A mapping of tags to assign to the Event Grid topic."
  type        = map(string)
  default     = {}
}

variable "dead_letter_storage_account_container_name" {
  description = "The name of storage account container for the Dead Letter queue."
  type        = string
}

variable "dead_letter_storage_account_id" {
  description = "The name of storage account container id for the Dead Letter queue."
  type        = string
}

variable "included_event_types" {
  description = <<-EOT
    Optional list of Event Grid event types to deliver. When null, all event types are included.
    For blob uploads use ["Microsoft.Storage.BlobCreated"].
  EOT
  type        = list(string)
  default     = null
}

variable "subject_filter" {
  description = <<-EOT
    Optional subject filter for the subscription. Use to limit events by container and/or file type.
    Container: subject_begins_with = "/blobServices/default/containers/uploads/"
    File type: subject_ends_with = ".csv"
  EOT
  type = object({
    subject_begins_with = optional(string)
    subject_ends_with   = optional(string)
    case_sensitive      = optional(bool)
  })
  default = null
}
