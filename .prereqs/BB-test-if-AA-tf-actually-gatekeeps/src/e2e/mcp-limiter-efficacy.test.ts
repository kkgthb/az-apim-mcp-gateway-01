/**
 * "Hello world"-level smoke tests confirming:
 *
 *  1. The public Microsoft Learn MCP server exposes all of its tools when called directly.
 *  2. The AI Gateway MCP tool server in front of it only exposes the allow-listed subset.
 *
 * This intentionally does NOT try to validate full MCP protocol correctness, streaming
 * behavior, or realistic in-LLM tool usage - it just confirms the right tools show up (or
 * don't) via tools/list, and that calling them succeeds or is blocked with the expected
 * JSON-RPC error. That's enough to prove the gateway's allow-list is actually doing something.
 *
 * No real/private resource identifiers are hardcoded here - the gateway URL is supplied via
 * an environment variable so this file is safe to keep in a public repo. Get the value from:
 *
 *     terraform -chdir=.prereqs/AA-tf output -raw mcp_server_gateway_url
 *
 * Usage:
 *     $env:MSLEARN_MCP_GATEKEPT_BASE_URL = "<the mcp_server_gateway_url Terraform output>"
 *     $env:MSLEARN_MCP_GATEKEPT_BEARER_TOKEN = "<Entra access token with Data.All scope>"
 *     npm test
 */

import { describe, it, expect, beforeAll, afterAll } from "vitest";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StreamableHTTPClientTransport, StreamableHTTPError } from "@modelcontextprotocol/sdk/client/streamableHttp.js";
import { env } from "node:process";

const MSLEARN_MCP_DIRECT_BASE_URL = "https://learn.microsoft.com/api/mcp";
const MSLEARN_MCP_GATEKEPT_BASE_URL = env.MSLEARN_MCP_GATEKEPT_BASE_URL;
const MSLEARN_MCP_GATEKEPT_BEARER_TOKEN = env.MSLEARN_MCP_GATEKEPT_BEARER_TOKEN;
const ADO_MCP_RAW_BEARER_TOKEN = env.ADO_MCP_RAW_BEARER_TOKEN;

async function connect(baseUrl: string, bearerToken?: string): Promise<{ client: Client; transport: StreamableHTTPClientTransport }> {
  const transport = new StreamableHTTPClientTransport(
    new URL(baseUrl),
    bearerToken ? { requestInit: { headers: { Authorization: `Bearer ${bearerToken}` } } } : undefined,
  );
  const client = new Client({ name: "vitest-mcp-smoke-test", version: "1.0.0" }, { capabilities: {} });
  await client.connect(transport);
  return { client, transport };
}

async function expectToolCallError(client: Client, toolName: string, args: Record<string, unknown>): Promise<StreamableHTTPError> {
  try {
    await client.callTool({ name: toolName, arguments: args });
  } catch (error) {
    expect(error).toBeInstanceOf(StreamableHTTPError);
    return error as StreamableHTTPError;
  }
  throw new Error(`Expected calling "${toolName}" to be rejected with a StreamableHTTPError error, but it succeeded.`);
}

describe("Direct Microsoft Learn MCP server (baseline: nothing is blocked)", () => {
  let client: Client;
  let transport: StreamableHTTPClientTransport;

  beforeAll(async () => {
    ({ client, transport } = await connect(MSLEARN_MCP_DIRECT_BASE_URL));
  });

  afterAll(async () => {
    await transport.close();
  });

  it("exposes all three known Microsoft Learn MCP tools via tools/list", async () => {
    const { tools } = await client.listTools();
    const toolNames = tools.map((t) => t.name);

    expect(toolNames).toContain("microsoft_docs_search");
    expect(toolNames).toContain("microsoft_docs_fetch");
    expect(toolNames).toContain("microsoft_code_sample_search");
  });

  it("microsoft_docs_search succeeds when called directly", async () => {
    const result = await client.callTool({
      name: "microsoft_docs_search",
      arguments: { query: "Azure API Management MCP server" },
    });

    expect(result).toBeDefined();
    expect(result.isError).not.toBe(true);
  });

  it("microsoft_docs_fetch succeeds when called directly", async () => {
    const result = await client.callTool({
      name: "microsoft_docs_fetch",
      arguments: { url: "https://learn.microsoft.com/azure/api-management/mcp-server-overview" },
    });

    expect(result).toBeDefined();
    expect(result.isError).not.toBe(true);
  });

  it("microsoft_code_sample_search succeeds when called directly (i.e. it is NOT blocked upstream)", async () => {
    const result = await client.callTool({
      name: "microsoft_code_sample_search",
      arguments: { query: "azapi_resource example", language: "terraform" },
    });

    expect(result).toBeDefined();
    expect(result.isError).not.toBe(true);
  });
});


describe.skipIf(!MSLEARN_MCP_GATEKEPT_BASE_URL)("Gated AI Gateway MCP tool server", () => {
  let client: Client;
  let transport: StreamableHTTPClientTransport;

  beforeAll(async () => {
    if (!MSLEARN_MCP_GATEKEPT_BEARER_TOKEN) {
      throw new Error("MSLEARN_MCP_GATEKEPT_BEARER_TOKEN is required when the gateway URL is set.");
    }
    ({ client, transport } = await connect(MSLEARN_MCP_GATEKEPT_BASE_URL as string, MSLEARN_MCP_GATEKEPT_BEARER_TOKEN));
  });

  afterAll(async () => {
    if (transport) {
      await transport.close();
    }
  });

  it("tools/list exposes only the allow-listed tools", async () => {
    const { tools } = await client.listTools();
    const toolNames = tools.map((t) => t.name);

    expect(toolNames).toContain("microsoft_docs_search");
    expect(toolNames).toContain("microsoft_docs_fetch");
    expect(toolNames).not.toContain("microsoft_code_sample_search");
  });

  it("microsoft_docs_search still works end-to-end through the gateway", async () => {
    const result = await client.callTool({
      name: "microsoft_docs_search",
      arguments: { query: "Azure API Management MCP server" },
    });

    expect(result).toBeDefined();
    expect(result.isError).not.toBe(true);
  });

  it("microsoft_docs_fetch still works end-to-end through the gateway", async () => {
    const result = await client.callTool({
      name: "microsoft_docs_fetch",
      arguments: { url: "https://learn.microsoft.com/azure/api-management/mcp-server-overview" },
    });

    expect(result).toBeDefined();
    expect(result.isError).not.toBe(true);
  });

  it("microsoft_code_sample_search is hard-blocked with a 400 unknown tool error", async () => {
    const error = await expectToolCallError(client, "microsoft_code_sample_search", {
      query: "azapi_resource example",
      language: "terraform",
    });
    expect(error.code).toBe(400);
    expect(error.message).toContain("Unknown tool");
  });
});

if (!MSLEARN_MCP_GATEKEPT_BASE_URL) {
  // eslint-disable-next-line no-console
  console.warn(
    "MSLEARN_MCP_GATEKEPT_BASE_URL is not set - skipping the gated-gateway describe block. " +
    "Set it to the mcp_server_gateway_url Terraform output (see the header comment in this file) to run those tests.",
  );
}

describe("Direct ADO MCP tool server", () => {
  let client: Client;
  let transport: StreamableHTTPClientTransport;

  beforeAll(async () => {
    if (!ADO_MCP_RAW_BEARER_TOKEN) {
      throw new Error("ADO_MCP_RAW_BEARER_TOKEN is required to authenticate into the ADO MCP server directly.");
    }
    ({ client, transport } = await connect("https://mcp.dev.azure.com", ADO_MCP_RAW_BEARER_TOKEN));
  });

  afterAll(async () => {
    if (transport) {
      await transport.close();
    }
  });

  it("tools/list exposes the expected tools for the raw ADO bearer token scope", async () => {
    const { tools } = await client.listTools();
    const toolNames = tools.map((t) => t.name);

    expect(toolNames).toContain("core_list_orgs"); // Should be part of ".default", which is what the PowerShell currently logs in as
  });

  it("core_list_orgs succeeds when called directly", async () => {
    const result = await client.callTool({
      name: "core_list_orgs",
      arguments: {},
    });

    expect(result).toBeDefined();
    expect(result.isError).not.toBe(true);
    const the_orgs = JSON.parse(result.content[0].text) // TODO:  sloppy return value assumptions; fix
    expect(the_orgs.length).toBeGreaterThan(0); // In this particular tenant, yes, I have access to at least 1 ADO org
  });

});