# container-app

Deploy an [Azure container app job](https://learn.microsoft.com/en-us/azure/container-apps/jobs) to a [Container app environment](https://learn.microsoft.com/en-us/azure/container-apps/environment) in order to run container workloads that do not require ingress or web access. The container app job can be triggered manually or via an event source, such as a timer or message queue. The job will not automatically run following deployment or update of the resources and the job can stop upon completion if the application code contains an exit code. It can be run again on demand via the Azure portal, CLI, or API.

Integrates with the [container-app-environment module](../container-app-environment/).

See also the following ADO template step that can be used to trigger a container app job run: [app-container-job-start.yaml](../../../.azuredevops/templates/steps/app-container-job-start.yaml).

## Terraform documentation

For the list of inputs, outputs, resources... check the [terraform module documentation](tfdocs.md).

## Usage

Create the common container app environment:

```hcl
module "container-app-environment" {
  source = "../../../dtos-devops-templates/infrastructure/modules/container-app-environment"

  name                       = "manage-breast-screening-${var.environment}"
  resource_group_name        = var.resource_group_name
  location                   = var.location
  log_analytics_workspace_id = data.terraform_remote_state.audit.outputs.log_analytics_workspace_id
  vnet_integration_subnet_id = module.container_app_subnet.id
}
```

Create a container app job to run an image pulled from Azure Container Registry (ACR). The job will run in the container app environment and can be triggered manually, via a cron schedule or via an event source:

```hcl
module "container-app-job" {

  source = "../../../dtos-devops-templates/infrastructure/modules/container-app-job"

  name                         = "ca-workload-name-${var.environment}"
  resource_group_name          = var.resource_group_name
  location                     = var.location
  container_app_environment_id = module.container-app-environment.id

  # List of user assigned managed identities to assign to the container app job so it can authenticate against e.g. database, key vault, etc:
  user_assigned_identity_ids   = var.user_assigned_identity_ids

  acr_login_server        = data.azurerm_container_registry.acr.login_server
  acr_managed_identity_id = var.acr_managed_identity_id
  docker_image            = "${data.azurerm_container_registry.acr.login_server}/${var.docker_image}:${var.docker_env_tag}"

  environment_variables = {
    "ENVIRONMENT_VAR" = var.environment_var
  }
}
```

## Key vault secrets

The container app job can be mapped to Azure Key Vaults for secret management:

- **App Key Vault:**
  - All secrets from the app key vault are fetched and mapped to secret environment variables if `fetch_secrets_from_app_key_vault = true` and `app_key_vault_id` is provided.
  - Secret names in Key Vault must use hyphens (e.g., `SECRET-KEY`). These are mapped to environment variables with underscores (e.g., `SECRET_KEY`).
  - Secrets are updated when Terraform runs, or automatically within 30 minutes.

**Warning:** The module cannot read from the app key vault if it doesn't exist yet. Recommended workflow:

1. Create the key vault(s) using the [key-vault module](../key-vault/).
2. Deploy the container app with `fetch_secrets_from_app_key_vault = false` (default).
3. Manually add the required secrets to the key vault(s).
4. Set `fetch_secrets_from_app_key_vault = true`, then re-run Terraform to populate the app with secret environment variables and enable authentication.

Example (app secrets):

```hcl
module "job" {
  source                           = "../../../modules/dtos-devops-templates/infrastructure/modules/container-app-job"
  ...
  app_key_vault_id                 = module.app-key-vault.key_vault_id
  fetch_secrets_from_app_key_vault = true
}
```

## Generic private registry authentication

The module can authenticate to any private container registry by providing the registry server URL, username and a Key Vault secret URI containing the password. The module will create a container registry credential in the container app referencing the Key Vault secret for secure authentication.

Example:

```hcl
module "container-app-job" {

  source = "../../../dtos-devops-templates/infrastructure/modules/container-app-job"

  name                         = "ca-workload-name-${var.environment}"
  resource_group_name          = var.resource_group_name
  location                     = var.location
  container_app_environment_id = module.container-app-environment.id

  container_registry_server     = "ghcr.io"
  container_registry_username   = "github-username"
  container_registry_secret_uri = module.app-key-vault.secrets["ghcr-token"].versionless_id

}
```

## Event-driven trigger (Event Grid → Storage Queue)

Container App Jobs cannot scale directly from Event Grid. Deliver events to a Storage Queue, then configure an `event_trigger` with `custom_rule_type = "azure-queue"`.

Compose with:

- [storage](../storage/) (`queues`)
- [event-grid-subscription](../event-grid-subscription/) (`storage_queue_endpoint`)

RBAC (no connection strings for the scale rule):

- Event Grid topic identity → **Storage Queue Data Message Sender** on the storage account
- Job module identity (`identity_principal_id`) → **Storage Queue Data Reader** (and **Storage Blob Data Reader** if the job reads blobs)

```hcl
module "storage" {
  source = "../../../dtos-devops-templates/infrastructure/modules/storage"
  # ...
  queues = ["job-trigger"]
}

module "event-grid-subscription" {
  source = "../../../dtos-devops-templates/infrastructure/modules/event-grid-subscription"

  subscription_name    = "job-trigger-sub"
  resource_group_name  = var.resource_group_name
  azurerm_eventgrid_id = azurerm_eventgrid_system_topic.storage.id

  storage_queue_endpoint = {
    storage_account_id = module.storage.storage_account_id
    queue_name         = "job-trigger"
  }

  included_event_types = ["Microsoft.Storage.BlobCreated"]

  dead_letter_storage_account_id             = module.storage.storage_account_id
  dead_letter_storage_account_container_name = "deadletter"
}

module "container-app-job" {
  source = "../../../dtos-devops-templates/infrastructure/modules/container-app-job"

  name                         = "ca-workload-name-${var.environment}"
  resource_group_name          = var.resource_group_name
  location                     = var.location
  container_app_environment_id = module.container-app-environment.id
  docker_image                 = "${data.azurerm_container_registry.acr.login_server}/${var.docker_image}:${var.docker_env_tag}"

  event_trigger = {
    name             = "queue-trigger"
    custom_rule_type = "azure-queue"
    metadata = {
      accountName = module.storage.storage_account_name
      queueName   = "job-trigger"
      queueLength = "1"
    }
  }
}

module "job_queue_reader" {
  source = "../../../dtos-devops-templates/infrastructure/modules/ -assignment"

  scope                = module.storage.storage_account_id
  role_definition_name = "Storage Queue Data Reader"
  principal_id         = module.container-app-job.identity_principal_id
}

module "job_blob_reader" {
  source = "../../../dtos-devops-templates/infrastructure/modules/rbac-assignment"

  scope                = module.storage.storage_account_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = module.container-app-job.identity_principal_id
}
```

`event_trigger` and `cron_expression` are mutually exclusive. When both are null, the job uses a manual trigger.
