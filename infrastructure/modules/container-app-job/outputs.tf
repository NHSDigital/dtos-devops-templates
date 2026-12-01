output "id" {
  description = "The ID of the Container App Job."
  value       = azurerm_container_app_job.this.id
}

output "name" {
  description = "The name of the Container App Job."
  value       = azurerm_container_app_job.this.name
}

output "identity_id" {
  description = "Resource ID of the module user-assigned managed identity."
  value       = module.container_app_identity.id
}

output "identity_principal_id" {
  description = "Principal ID of the module user-assigned managed identity."
  value       = module.container_app_identity.principal_id
}
