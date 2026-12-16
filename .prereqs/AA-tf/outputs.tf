output "resource_group_name" {
  value = azurerm_resource_group.my_resource_group.name
}

output "ai_gateway" {
  value = module.ai_gateway.ai_gateway
}

output "mslearn_mcp_server_gatewayed_url" {
  description = "Assigned runtime URL of the gated Microsoft Learn MCP tool server."
  value       = module.mcplimiterdemo.mslearn_gatewayed_url
}
