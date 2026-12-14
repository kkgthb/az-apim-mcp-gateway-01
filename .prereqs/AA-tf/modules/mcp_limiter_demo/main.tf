locals {
  allowed_tools = [
    "microsoft_docs_search",
    "microsoft_docs_fetch",
  ]
  blocked_tools = [
    "microsoft_code_sample_search",
  ]
}

resource "azapi_resource" "mslearn_mcp_tool_server" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/toolServers@2026-11-01"
  name      = "mslearn-tools"
  parent_id = "${var.ai_gateway.id}/workspaces/default"
  body = {
    properties = {
      name                 = "Microsoft Learn MCP (gated)"
      description          = "Gated proxy of the public Microsoft Learn MCP server. Only an allow-listed subset of its tools is exposed."
      toolServerType       = "mcp"
      allowList            = local.allowed_tools
      blockList            = local.blocked_tools
      subscriptionRequired = false
      endpoints = [
        {
          id   = "microsoft-learn"
          kind = "mcp"
          mcp = {
            endpoint = {
              url = "https://learn.microsoft.com/api/mcp"
            }
            transport = "streamableHttp"
          }
        }
      ]
    }
  }
  response_export_values = ["*"]
  schema_validation_enabled = false
}

data "azapi_client_config" "current_azapi_login_state" {}
resource "azapi_resource" "rbac_assignment" {
  type = "Microsoft.Authorization/roleAssignments@2022-04-01"
  # The name MUST be a valid, unique GUID. 
  # uuidv5 guarantees consistency so it doesn't try to recreate on every run.
  name = uuidv5(
    "${data.azapi_client_config.current_azapi_login_state.subscription_id}",
    "dce03f8d-857f-4e40-a90d-67770fa6ecd2-${azapi_resource.mslearn_mcp_tool_server.id}-${data.azapi_client_config.current_azapi_login_state.object_id}"
  )
  parent_id = azapi_resource.mslearn_mcp_tool_server.id # target scope to MCP server itself, for starters
  body = {
    properties = {
      # Okay, well, I ... guess ... I will admit that one handy thing about not being able to turn auth off 
      # is that it makes "AI Gateway Tools User" 
      # potentially a way to do authZ against MCP servers at large.
      # (Seems sloppy and side-effect-reliance-ey, though, since that'll likely be granted one level up, in reality.)
      roleDefinitionId = "/subscriptions/${data.azapi_client_config.current_azapi_login_state.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/dce03f8d-857f-4e40-a90d-67770fa6ecd2" # AI Gateway Tools User
      principalType    = "User"
      principalId      = "${data.azapi_client_config.current_azapi_login_state.object_id}" # Me
    }
  }
}
