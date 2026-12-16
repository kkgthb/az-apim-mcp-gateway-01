output "mslearn_tool_server_name" {
  value = azapi_resource.mslearn_mcp_tool_server.name
}

output "mslearn_gatewayed_url" {
  value = azapi_resource.mslearn_mcp_tool_server.output.properties.gatewayEndpoints[0].url
}
