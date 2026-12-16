data "azurerm_client_config" "current_azurerm_config" {
  provider = azurerm.demo
  lifecycle {
    postcondition {
      condition     = (coalesce(self.client_id, "") == "04b07795-8ddb-461a-bbee-02f9e1bf7b46")
      error_message = "AzureRM login state client ID is not the well-known Azure CLI GUID."
    }
    postcondition {
      condition     = (coalesce(self.subscription_id, "") == var.az_sub_id)
      error_message = "AzureRM login state subscription ID is not as passed in."
    }
    postcondition {
      condition     = (coalesce(self.object_id, "") != "")
      error_message = "AzureRM login state does not bear a logged-in user object ID."
    }
  }
}

data "azapi_client_config" "current_azapi_config" {
  provider = azapi.demo
  lifecycle {
    postcondition {
      condition     = (coalesce(self.subscription_id, "") == var.az_sub_id)
      error_message = "AzAPI login state subscription ID is not as passed in."
    }
    postcondition {
      condition     = (coalesce(self.object_id, "") != "")
      error_message = "AzAPI login state does not bear a logged-in user object ID."
    }
  }
}

data "azuread_client_config" "current_azuread_config" {
  provider = azuread.demo
  lifecycle {
    postcondition {
      condition     = (coalesce(self.tenant_id, "") == var.entra_tenant_id)
      error_message = "AzureAD login state tenant ID is not as passed in."
    }
    postcondition {
      condition     = (coalesce(self.object_id, "") != "")
      error_message = "AzureAD login state does not bear a logged-in user object ID."
    }
  }
}

data "azuread_service_principal" "regression_test_global_guid_proof_of_life" {
  # Proof that yes, universal Microsoft GUIDs are findable, once they exist in this Entra tenant.
  # (I happen to be running this in an Entra tenant where ADO's GUID is already present.)
  client_id = "499b84ac-1321-427f-aa17-267ca6975798"
  lifecycle {
    postcondition {
      condition     = (coalesce(self.client_id, "") == "499b84ac-1321-427f-aa17-267ca6975798")
      error_message = "Global ADO is not represented in this Entra tenant yet, per missing/wrong client ID."
    }
    postcondition {
      condition     = (coalesce(self.object_id, "") != "")
      error_message = "Global ADO is not represented in this Entra tenant yet, per missing object ID."
    }
  }
}

data "azuread_service_principals" "regression_test_global_guid_proof_of_life" {
  # Proof that yes, universal Microsoft GUIDs are findable, once they exist in this Entra tenant.
  # (I happen to be running this in an Entra tenant where ADO's GUID is already present.)
  client_ids     = ["499b84ac-1321-427f-aa17-267ca6975798"]
  ignore_missing = true
  lifecycle {
    postcondition {
      condition     = (length(self.service_principals) == 1)
      error_message = "Global ADO should resolve to exactly one service principal in this Entra tenant."
    }
    postcondition {
      condition     = (length(self.service_principals) == 1 ? coalesce(self.service_principals[0].client_id, "") == "499b84ac-1321-427f-aa17-267ca6975798" : false)
      error_message = "Global ADO is not represented in this Entra tenant yet, per missing/wrong first-in-list client ID."
    }
    postcondition {
      condition     = (length(self.service_principals) == 1 ? coalesce(self.service_principals[0].object_id, "") != "" : false)
      error_message = "Global ADO is not represented in this Entra tenant yet, per missing first-in-list object ID."
    }
  }
}

resource "azurerm_resource_group" "my_resource_group" {
  provider = azurerm.demo
  name     = "${var.workload_nickname}-rg-demo"
  location = "eastus2"
}

module "ai_gateway" {
  source = "./modules/shared_ai_gateway"
  providers = {
    azapi  = azapi.demo
    random = random
  }
  resource_group = azurerm_resource_group.my_resource_group
}

module "mcplimiterdemo" {
  source = "./modules/mcp_limiter_demo"
  providers = {
    azapi   = azapi.demo
    azuread = azuread.demo
  }
  ai_gateway = module.ai_gateway.ai_gateway
}
