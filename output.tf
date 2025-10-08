output "container_instance_id" {
  value = azurerm_container_group.acg.id
}

output "container_instance_ip" {
  value = azurerm_container_group.acg.ip_address
}

output "container_instance_redis_port" {
  value = local.redis_port
}

output "container_instance_proxy_upstream_port" {
  value = var.proxy_upstream_port
}
