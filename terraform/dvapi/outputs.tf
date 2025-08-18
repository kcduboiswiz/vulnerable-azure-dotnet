output "public_endpoint" {
  value       = azurerm_public_ip.lb_pip.ip_address
  description = "FQDN of the frontend LB"
}

output "windows_password" {
  value     = random_password.vm.result
  sensitive = true
}


output "sql_password" {
  value     = random_password.sql_password.result
  sensitive = true
}
