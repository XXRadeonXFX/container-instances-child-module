variable "init_container_instances" {
  description = "A list of container instances to create."
  type = list(object({
    name     = string
    image    = string
    commands = optional(list(string))
    volumes = list(object({
      name                 = string
      mount_path           = string
      read_only            = bool
      empty_dir            = optional(bool)
      secrets              = optional(map(string))
      share_name           = optional(string)
      storage_account_name = optional(string)
      storage_account_key  = optional(string)
      git_repo = optional(object({
        url       = string
        directory = string
        revision  = string
      }))
    }))
  }))
}

variable "container_instances" {
  description = "A list of container instances to create."
  type = list(object({
    name     = string
    image    = string
    cpu      = string
    memory   = string
    commands = optional(list(string))
    ports = list(object({
      port     = number
      protocol = string
    }))
    volumes = list(object({
      name                 = string
      mount_path           = string
      read_only            = bool
      empty_dir            = optional(bool)
      secrets              = optional(map(string))
      share_name           = optional(string)
      storage_account_name = optional(string)
      storage_account_key  = optional(string)
      git_repo = optional(object({
        url       = string
        directory = string
        revision  = string
      }))
    }))
    readiness_probe = optional(object({
      exec                  = optional(list(string))
      http_get              = optional(object({
        path   = optional(string)
        port   = optional(number)
        scheme = optional(string)
      }))
      initial_delay_seconds = optional(number)
      period_seconds        = optional(number)
      success_threshold     = optional(number)
      failure_threshold     = optional(number)
      timeout_seconds       = optional(number)
    }))
    liveness_probe = optional(object({
      exec                  = optional(list(string))
      http_get              = optional(object({
        path   = optional(string)
        port   = optional(number)
        scheme = optional(string)
      }))
      initial_delay_seconds = optional(number)
      period_seconds        = optional(number)
      success_threshold     = optional(number)
      failure_threshold     = optional(number)
      timeout_seconds       = optional(number)
    }))
    environment_variables = list(object({
      name  = string
      value = string
    }))
    secure_environment_variables = list(object({
      name  = string
      value = string
    }))
  }))
}

variable "name" {
  type        = string
  description = "Name of container registry"
}

variable "resource_group" {
  type        = string
  description = "Resource group name of container registry"
}

variable "location" {
  type        = string
  default     = "West Europe"
  description = "Location of the resource"
}

variable "sku" {
  type        = string
  default     = "Premium"
  description = "SKU of container registry"
}

variable "ip_address_type" {
  type        = string
  default     = "Public"
  description = "Type of IP address used by the instance"
}

variable "dns_config" {
  type = object({
    nameservers    = list(string)
    search_domains = list(string)
  })
  default = {
    nameservers    = []
    search_domains = []
  }
  description = "The DNS configuration for the instance"
}
variable "exposed_port" {
  type = list(object({
    port     = number
    protocol = string
  }))
  default     = []
  description = "Ports to expose"
}

variable "os_type" {
  type    = string
  default = "Linux"
}

variable "key_vault_user_assigned_identity_id" {
  type    = string
  default = null
}

variable "key_vault_key_id" {
  type    = string
  default = null
}

variable "restart_policy" {
  type    = string
  default = "OnFailure"
}

variable "subnet_ids" {
  type    = list(string)
  default = []
}

variable "customer_managed_key_enabled" {
  type        = bool
  default     = false
  description = "If customer managed keys to set up for the resource"
}

variable "user_identity" {
  type        = string
  description = "User assigned identity name"
}

variable "image_registries" {
  type = list(object({
    server      = string
    identity_id = string
  }))
  default     = []
  description = "Container registries to use when pulling images"
}

variable "key_vault_uri" {
  type        = string
  default     = null
  description = "Key vault uri for customer managed key"
}

variable "default_init_container_enabled" {
  type        = bool
  default     = true
  description = "If default init container should be enabled"
}

variable "proxy_enabled" {
  type        = bool
  default     = true
  description = "If proxy should be enabled"
}

variable "proxy_client_id" {
  type        = string
  default     = null
  description = "The OIDC client ID used by the proxy"
}

variable "proxy_client_secret" {
  type        = string
  default     = null
  description = "The OIDC client secret used by the proxy"
}

variable "proxy_redirect_url" {
  type        = string
  default     = null
  description = "URL proxy should redirect to"
}

variable "proxy_upstream_port" {
  type        = number
  default     = 8000
  description = "Upstream server port"
}

variable "proxy_cookie_secret" {
  type        = string
  default     = null
  description = "Proxy cookie secret. Changing value will void all current sessions!"
}

variable "redis_enabled" {
  type        = bool
  default     = true
  description = "If Redis should be enabled"
}

variable "redis_storage_enabled" {
  type        = bool
  default     = false
  description = "If Storage Account file share should be mounted as volume for Redis"
  validation {
    condition     = var.redis_enabled == false || var.redis_storage_enabled != null
    error_message = "redis_storage_enabled is required when redis_enabled is true."
  }
}

variable "redis_storage_share_name" {
  type        = string
  default     = null
  description = "The name of the Storage Account share used for Redis file storage"
  validation {
    condition     = var.redis_storage_enabled == false || var.redis_storage_share_name != null
    error_message = "redis_storage_share_name is required when redis_storage_enabled is true."
  }
}

variable "storage_account_name" {
  type        = string
  default     = null
  description = "The name of the Storage Account used for file storage"
  validation {
    condition     = var.redis_storage_enabled == false || var.storage_account_name != null
    error_message = "storage_account_name is required when redis_storage_enabled is true."
  }
}

variable "storage_account_key" {
  type        = string
  default     = null
  description = "The key used to connect to the Storage Account"
  validation {
    condition     = var.redis_storage_enabled == false || var.storage_account_key != null
    error_message = "storage_account_key is required when redis_storage_enabled is true."
  }
}

variable "shared_volume_config" {
  type = list(object({
    name                 = string
    share_name           = string
    storage_account_name = string
    storage_account_key  = string
    read_only            = optional(bool, false)
  }))
  default = []
}

variable "containers" {
  type = list(object({
    name  = string
    image = string
    cpu   = number
    memory = number
    volume_mounts = optional(list(object({
      name       = string
      mount_path = string
      read_only  = optional(bool, false)
    })), [])
  }))
}