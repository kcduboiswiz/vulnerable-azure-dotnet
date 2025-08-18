# Load Balancer Public IP
resource "azurerm_public_ip" "lb_pip" {
  name                = "pip-lb-${var.environment}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method   = "Static"
  sku                 = "Standard" # Required for Standard load balancer
}

# Load Balancer
resource "azurerm_lb" "frontend" {
  name                = "lb-frontend-${var.environment}"
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  sku                 = "Standard" # Required for zone redundancy

  frontend_ip_configuration {
    name                 = "lb-frontend-ip-${var.environment}"
    public_ip_address_id = azurerm_public_ip.lb_pip.id
  }
}

# Backend Address Pool
resource "azurerm_lb_backend_address_pool" "vm_pool" {
  name            = "vm-backend-pool-${var.environment}"
  loadbalancer_id = azurerm_lb.frontend.id
}

# Health Probe
resource "azurerm_lb_probe" "http_probe" {
  name                = "http-probe-${var.environment}"
  loadbalancer_id     = azurerm_lb.frontend.id
  protocol            = "Http"
  port                = 5000
  request_path        = "/"
  interval_in_seconds = 15
  number_of_probes    = 2
}

# Load Balancing Rule
resource "azurerm_lb_rule" "http_rule" {
  name                           = "http-rule-${var.environment}"
  loadbalancer_id                = azurerm_lb.frontend.id
  frontend_ip_configuration_name = "lb-frontend-ip-${var.environment}"
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 5000
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.vm_pool.id]
  probe_id                       = azurerm_lb_probe.http_probe.id
  enable_floating_ip             = false
  idle_timeout_in_minutes        = 4
}

# Associate VM NIC with Load Balancer Backend Pool
resource "azurerm_network_interface_backend_address_pool_association" "vm_pool_association" {
  network_interface_id    = azurerm_network_interface.vm_nic.id
  ip_configuration_name   = "internal"
  backend_address_pool_id = azurerm_lb_backend_address_pool.vm_pool.id
}
