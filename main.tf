terraform {
  required_providers {
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

# CG
resource "azurerm_container_group" "acg" {
  name                                = var.name
  location                            = var.location
  resource_group_name                 = var.resource_group
  ip_address_type                     = var.ip_address_type
  os_type                             = var.os_type
  sku                                 = var.sku
  key_vault_key_id                    = var.key_vault_uri
  key_vault_user_assigned_identity_id = var.key_vault_user_assigned_identity_id
  restart_policy                      = var.restart_policy
  subnet_ids                          = var.subnet_ids
  exposed_port                        = var.exposed_port

  dns_config {
    nameservers    = var.dns_config.nameservers
    search_domains = var.dns_config.search_domains
  }

  dynamic "init_container" {
    for_each = var.default_init_container_enabled == true ? [1] : []

    content {
      name     = "asset-setup"
      image    = "basewe1.azurecr.io/assets:latest"
      commands = ["cp", "-r", "/assets/oauth2-proxy", "/mnt/assets/"]
      dynamic "security" {
        for_each = var.customer_managed_key_enabled == true ? [1] : []
        content {
          privilege_enabled = true
        }
      }
      volume {
        name       = "assets"
        mount_path = "/mnt/assets"
        empty_dir  = true
        read_only  = false
      }
    }
  }

  dynamic "init_container" {
    for_each = var.init_container_instances

    content {
      name                         = init_container.value.name
      image                        = init_container.value.image
      commands                     = try(init_container.value.commands, null)
      environment_variables        = init_container.value.environment_variables
      secure_environment_variables = init_container.value.secure_environment_variables

      dynamic "volume" {
        for_each = init_container.value.volumes

        content {
          name       = volume.value.name
          mount_path = volume.value.mount_path
          read_only  = volume.value.read_only

          empty_dir            = try(volume.value.empty_dir, null)
          share_name           = try(volume.value.share_name, null)
          storage_account_name = try(volume.value.storage_account_name, null)
          storage_account_key  = try(volume.value.storage_account_key, null)

          secret = { for key, value in lookup(volume.value, "secrets", {}) : key => base64encode(value) }

          dynamic "git_repo" {
            for_each = try(volume.value.git_repo != null, false) ? [1] : []

            content {
              url       = volume.value.git_repo.url
              directory = volume.value.git_repo.directory
              revision  = volume.value.git_repo.revision
            }
          }
        }
      }
    }
  }

  dynamic "container" {
    for_each = var.redis_enabled == true ? [1] : []

    content {
      name     = "redis"
      image    = "crdmppbasewe1.azurecr.io/redis:bookworm"
      cpu      = "0.3"
      memory   = "0.8"
      commands = ["redis-server", "--dir", "/data", "--appendonly", "yes", "--appendfsync", "everysec"]

      dynamic "security" {
        for_each = var.customer_managed_key_enabled == true ? [1] : []
        content {
          privilege_enabled = true
        }
      }

      dynamic "volume" {
        for_each = var.redis_storage_enabled == true ? [1] : []

        content {
          name                 = "redis-data"
          mount_path           = "/data"
          read_only            = false
          storage_account_name = var.storage_account_name
          storage_account_key  = var.storage_account_key
          share_name           = var.redis_storage_share_name
        }
      }

      readiness_probe {
        exec                  = ["redis-cli", "-h", "localhost", "ping"]
        initial_delay_seconds = 5
        period_seconds        = 10
        success_threshold     = 1
        failure_threshold     = 3
        timeout_seconds       = 5
      }

      environment_variables        = {}
      secure_environment_variables = {}
    }
  }

  dynamic "container" {
    for_each = var.proxy_enabled == true ? [1] : []

    content {
      name   = "oauth2-proxy"
      image  = "basewe1.azurecr.io/oauth:latest"
      cpu    = "0.2"
      memory = "0.8"

      dynamic "security" {
        for_each = var.customer_managed_key_enabled == true ? [1] : []
        content {
          privilege_enabled = true
        }
      }

      volume {
        name       = "assets"
        mount_path = "/mnt/assets"
        empty_dir  = true
        read_only  = true
      }

      liveness_probe {
        http_get {
          path   = "/ping"
          port   = 4180
          scheme = "HTTP"
        }
        initial_delay_seconds = 5
        period_seconds        = 20
        success_threshold     = 1
        failure_threshold     = 3
        timeout_seconds       = 5
      }

      environment_variables = {
        OAUTH2_PROXY_PROVIDER                  = "oidc"
        OAUTH2_PROXY_PROVIDER_DISPLAY_NAME     = "AD Account"
        OAUTH2_PROXY_SKIP_PROVIDER_BUTTON      = "false"
        OAUTH2_PROXY_CLIENT_ID                 = "${var.proxy_client_id}"
        OAUTH2_PROXY_AZURE_TENANT              = "${local.oidc_tenant}"
        OAUTH2_PROXY_OIDC_ISSUER_URL           = "${local.oidc_issuer_url}"
        OAUTH2_PROXY_REDIRECT_URL              = "${var.proxy_redirect_url}"
        OAUTH2_PROXY_SCOPE                     = "openid profile User.Read User.Read.All email offline_access"
        OAUTH2_PROXY_UPSTREAMS                 = "http://localhost:${var.proxy_upstream_port}/"
        OAUTH2_PROXY_COOKIE_SECURE             = "true"
        OAUTH2_PROXY_COOKIE_EXPIRE             = "24h0m0s"
        OAUTH2_PROXY_COOKIE_REFRESH            = "0h59m0s"
        OAUTH2_PROXY_COOKIE_DOMAIN             = ".tetrapak.com"
        OAUTH2_PROXY_EMAIL_DOMAINS             = "*"
        OAUTH2_PROXY_REVERSE_PROXY             = "true"
        OAUTH2_PROXY_PASS_BASIC_AUTH           = "false"
        OAUTH2_PROXY_PASS_USER_HEADERS         = "true"
        OAUTH2_PROXY_PASS_ACCESS_TOKEN         = "true"
        OAUTH2_PROXY_PASS_AUTHORIZATION_HEADER = "true"
        OAUTH2_PROXY_SET_AUTHORIZATION_HEADER  = "true"
        OAUTH2_PROXY_SET_XAUTHREQUEST          = "true"
        OAUTH2_PROXY_SILENCE_PING_LOGGING      = "true"
        OAUTH2_PROXY_SESSION_STORE_TYPE        = "redis"
        OAUTH2_PROXY_REDIS_CONNECTION_URL      = "redis://${local.redis_host}:${local.redis_port}/2"
        OAUTH2_PROXY_FOOTER                    = "-"
        OAUTH2_PROXY_CUSTOM_TEMPLATES_DIR      = "/mnt/assets/oauth2-proxy"
        OAUTH2_PROXY_AUTH_LOGGING              = "true"
        OAUTH2_PROXY_REQUEST_LOGGING           = "true"
      }
      secure_environment_variables = {
        OAUTH2_PROXY_CLIENT_SECRET = "${var.proxy_client_secret}"
        OAUTH2_PROXY_COOKIE_SECRET = "${var.proxy_cookie_secret}"
      }
    }
  }

  dynamic "container" {
    for_each = var.container_instances

    content {
      name     = container.value.name
      image    = container.value.image
      cpu      = container.value.cpu
      memory   = container.value.memory
      commands = try(container.value.commands, null)

      environment_variables        = { for v in container.value.environment_variables : v.name => v.value }
      secure_environment_variables = { for v in container.value.secure_environment_variables : v.name => v.value }

      dynamic "ports" {
        for_each = container.value.ports

        content {
          port     = ports.value.port
          protocol = ports.value.protocol
        }
      }

      dynamic "volume" {
        for_each = container.value.volumes

        content {
          name       = volume.value.name
          mount_path = volume.value.mount_path
          read_only  = volume.value.read_only

          empty_dir            = try(volume.value.empty_dir, null)
          share_name           = try(volume.value.share_name, null)
          storage_account_name = try(volume.value.storage_account_name, null)
          storage_account_key  = try(volume.value.storage_account_key, null)

          secret = { for key, value in lookup(volume.value, "secrets", {}) : key => base64encode(value) }

          dynamic "git_repo" {
            for_each = try(volume.value.git_repo != null, false) ? [1] : []

            content {
              url       = volume.value.git_repo.url
              directory = volume.value.git_repo.directory
              revision  = volume.value.git_repo.revision
            }
          }
        }
      }

      dynamic "readiness_probe" {
        for_each = try(container.value.readiness_probe != null, false) ? [1] : []

        content {
          exec = try(readiness_probe.value.exec, null)
          dynamic "http_get" {
            for_each = try(readiness_probe.value.http_get != null, false) ? [1] : []

            content {
              path   = try(readiness_probe.value.http_get.path, null)
              port   = try(readiness_probe.value.http_get.port, null)
              scheme = try(readiness_probe.value.http_get.scheme, null)
            }
          }
          initial_delay_seconds = try(readiness_probe.value.initial_delay_seconds, null)
          period_seconds        = try(readiness_probe.value.period_seconds, null)
          success_threshold     = try(readiness_probe.value.success_threshold, null)
          failure_threshold     = try(readiness_probe.value.failure_threshold, null)
          timeout_seconds       = try(readiness_probe.value.timeout_seconds, null)
        }
      }

      dynamic "liveness_probe" {
        for_each = try(container.value.liveness_probe != null, false) ? [1] : []

        content {
          exec = try(liveness_probe.value.exec, null)
          dynamic "http_get" {
            for_each = try(liveness_probe.value.http_get != null, false) ? [1] : []

            content {
              path   = liveness_probe.value.http_get.path
              port   = liveness_probe.value.http_get.port
              scheme = liveness_probe.value.http_get.scheme
            }
          }
          initial_delay_seconds = try(liveness_probe.value.initial_delay_seconds, null)
          period_seconds        = try(liveness_probe.value.period_seconds, null)
          success_threshold     = try(liveness_probe.value.success_threshold, null)
          failure_threshold     = try(liveness_probe.value.failure_threshold, null)
          timeout_seconds       = try(liveness_probe.value.timeout_seconds, null)
        }
      }

      dynamic "security" {
        for_each = var.customer_managed_key_enabled == true ? [1] : []

        content {
          privilege_enabled = true
        }
      }
    }
  }

  dynamic "image_registry_credential" {
    for_each = var.image_registries

    content {
      server                    = image_registry_credential.value.server
      user_assigned_identity_id = image_registry_credential.value.identity_id
    }
  }

  dynamic "identity" {
    for_each = var.customer_managed_key_enabled == true ? [1] : []

    content {
      type         = "UserAssigned"
      identity_ids = [var.user_identity]
    }
  }

  # Containers that mount shared Azure File volumes
  dynamic "container" {
    for_each = var.containers
    content {
      name     = container.value.name
      image    = container.value.image
      cpu      = container.value.cpu
      memory   = container.value.memory
      commands = try(container.value.commands, try(container.value.command, null))

      environment_variables        = try({ for v in container.value.environment_variables : v.name => v.value }, {})
      secure_environment_variables = try({ for v in container.value.secure_environment_variables : v.name => v.value }, {})

      # CRITICAL: Ports must be defined for at least one container that matches exposed_port
      dynamic "ports" {
        for_each = lookup(container.value, "ports", [])

        content {
          port     = ports.value.port
          protocol = ports.value.protocol
        }
      }

      # Mount Azure File volumes by matching names from shared_volume_config
      dynamic "volume" {
        for_each = lookup(container.value, "volume_mounts", [])
        content {
          name       = volume.value.name
          mount_path = volume.value.mount_path
          read_only  = try(volume.value.read_only, false)
          
          # Look up the corresponding shared volume configuration
          share_name           = lookup({ for v in var.shared_volume_config : v.name => v.share_name }, volume.value.name, null)
          storage_account_name = lookup({ for v in var.shared_volume_config : v.name => v.storage_account_name }, volume.value.name, null)
          storage_account_key  = lookup({ for v in var.shared_volume_config : v.name => v.storage_account_key }, volume.value.name, null)
        }
      }

      dynamic "security" {
        for_each = var.customer_managed_key_enabled == true ? [1] : []
        content {
          privilege_enabled = true
        }
      }
    }
  }
}