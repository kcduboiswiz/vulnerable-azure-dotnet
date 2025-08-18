variable "location" {
  description = "Azure region to deploy resources"
  type        = string
  default     = "eastus"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "demo"
}
variable "subscription_id" {
  description = "Subscription ID"
  type        = string
}
