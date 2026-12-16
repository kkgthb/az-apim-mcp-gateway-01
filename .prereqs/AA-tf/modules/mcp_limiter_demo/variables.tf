variable "ai_gateway" {
  description = "The parent AI Gateway resource."
  type = object({
    id           = string
    principal_id = string
  })
  nullable = false
}
