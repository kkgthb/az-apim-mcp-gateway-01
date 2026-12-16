Push-Location "$PsScriptRoot"

# # https://katiekodes.com/package-consumption-starter/#installation-from-lockfiles
# # BEGIN:  uncomment me when trying to upgrade the package-lock.json in this repo
# # npm install --save-dev --save-exact --min-release-age=7 '@modelcontextprotocol/sdk' '@types/node' 'typescript' 'vitest' # FIRST TIME
# # REMAINING TIMES BELOW
# npm update --package-lock-only --save-exact --min-release-age=7
# npm audit
# npm audit signatures
# # END:  uncomment me when trying to upgrade the package-lock.json in this repo

# # BEGIN:  Run if haven't yet
# npm ci
# # END:  Run if haven't yet

$terraform_root = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', 'AA-tf'))
$gateway_scope = 'https://azure-api.net/aigateway/Data.All'
$gateway_token = $null
$ado_raw_server_scope = 'https://mcp.dev.azure.com/.default'
$ado_raw_server_token = $null
try {
    $gateway_token = az account get-access-token --scope $gateway_scope --query accessToken --output tsv
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($gateway_token)) {
        throw "Could not acquire the AI Gateway token. Sign in with consent for '$gateway_scope' using az login --scope '$gateway_scope'."
    }
    $gateway_token = $gateway_token.Trim()

    $mslearn_mcp_gatewayed_url = (terraform "-chdir=$terraform_root" output -raw mslearn_mcp_server_gatewayed_url).Trim()
    if ($LASTEXITCODE -ne 0) {
        throw "Could not read mslearn_mcp_server_gatewayed_url from Terraform output."
    }

    [Environment]::SetEnvironmentVariable('MSLEARN_MCP_GATEKEPT_BASE_URL', $mslearn_mcp_gatewayed_url, 'Process')
    [Environment]::SetEnvironmentVariable('MSLEARN_MCP_GATEKEPT_BEARER_TOKEN', $gateway_token, 'Process')

    # Fascinating that '2a72489c-aab2-4b65-b93a-a91edccf33b8' is not yet an Entra Service Principal 
    # in the Entra tenant that ADO_MCP_RAW_BEARER_TOKEN belongs to (12/16/2026), 
    # yet I am able to get that Entra tenant to issue me 
    # a working token that's scoped to 'https://mcp.dev.azure.com/.default'.
    $ado_raw_server_token = az account get-access-token --scope $ado_raw_server_scope --query accessToken --output tsv
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($ado_raw_server_token)) {
        throw "Could not acquire the ADO MCP server token. Sign in with consent for '$ado_raw_server_scope' using az login --scope '$ado_raw_server_scope'."
    }
    $ado_raw_server_token = $ado_raw_server_token.Trim()

    [Environment]::SetEnvironmentVariable('ADO_MCP_RAW_BEARER_TOKEN', $ado_raw_server_token, 'Process')

    npm run test
}
finally {
    $terraform_root = $null
    $mslearn_mcp_gatewayed_url = $null
    $ado_raw_server_scope = $null
    $ado_raw_server_token = $null
    [Environment]::SetEnvironmentVariable('ADO_MCP_RAW_BEARER_TOKEN', $null, 'Process')
    $gateway_scope = $null
    $gateway_token = $null
    [Environment]::SetEnvironmentVariable('MSLEARN_MCP_GATEKEPT_BASE_URL', $null, 'Process')
    [Environment]::SetEnvironmentVariable('MSLEARN_MCP_GATEKEPT_BEARER_TOKEN', $null, 'Process')
    Pop-Location
}