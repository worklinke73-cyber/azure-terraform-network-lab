# Sahab Tech – Azure Hub-and-Spoke Network Infrastructure

## 1. Project Overview

This project, named **Sahab Tech**, focuses on designing and deploying a cloud network infrastructure in Microsoft Azure using **Terraform** (`azurerm` provider `~>3.0`, Infrastructure as Code).

The architecture consists of three Virtual Networks (VNets) organized in a **Hub-and-Spoke** topology. All resources are deployed within the same Azure Resource Group, `rglab1`, unless otherwise specified.

The project implements secure network connectivity, centralized traffic inspection, network segmentation, custom routing, private DNS resolution, and Linux virtual machines for testing and web hosting.

## 2. Azure Resource Group

* **Resource Group:** `rglab1`
* **Location:** `denmarkeast` (Denmark East — default in `var.location`; update `variables.tf` if deploying to another region such as UAE North)

## 3. Virtual Network Architecture

### 3.1 Vnet1 – Hub Network

* **Azure Name:** `Vnetlab1`
* **Location:** `denmarkeast`
* **Address Space:** `10.20.0.0/21`
* **Role:** Central network (Hub)

| Subnet (Terraform Name) | Address Prefix | Purpose / Notes |
| :--- | :--- | :--- |
| `devsub` (Development) | `10.20.0.0/24` | Development workload network; associated with NSG `nsg-dev-sub` |
| `sales` (Sales) | `10.20.1.0/25` | Sales department network |
| `manag` (Management) | `10.20.1.128/25` | Management department network |
| `GatewaySubnet` | `10.20.2.0/27` | Reserved for Azure VPN Gateway or hybrid connectivity |
| `AzureFirewallSubnet` | `10.20.3.0/24` | Hosts Azure Firewall (`sahab_fw`) |

### 3.2 Vnet2 – Spoke 1

* **Azure Name:** `Vnetlab2`
* **Location:** `denmarkeast`
* **Address Space:** `10.30.0.0/16`
* **Role:** Spoke network

| Subnet Name | Address Prefix | Connected Resources |
| :--- | :--- | :--- |
| `subnet21` | `10.30.0.0/24` | `vm-test-spoke1` (`nic-vm-test`, `pip-vm-test`), associated with route table `routtable1` |

### 3.3 Vnet3 – Spoke 2

* **Azure Name:** `Vnetlab3`
* **Location:** `denmarkeast`
* **Address Space:** `10.40.0.0/16`
* **Role:** Spoke network

| Subnet Name | Address Prefix | Connected Resources |
| :--- | :--- | :--- |
| `sub-app` | `10.40.0.0/24` | `web-vm` (`netint1`, static private IP `10.40.0.10`), associated with route table `routetable2` |

## 4. Network Connectivity, Compute, and Security

### 4.1 Virtual Network Peering

Bidirectional VNet Peering is configured with `allow_forwarded_traffic = true`:

* `Vnet1ToVnet2` / `v2to1` between `Vnetlab1` (Hub) and `Vnetlab2` (Spoke 1)
* `Vnet1ToVnet3` / `Vnet3ToVnet1` between `Vnetlab1` (Hub) and `Vnetlab3` (Spoke 2)

### 4.2 Azure Firewall

* **Name:** `sahab_fw`
* **SKU / Tier:** Standard (`AZFW_VNet`)
* **Subnet:** `AzureFirewallSubnet`
* **Public IP:** `publicIP` (Static, Standard)
* **Role:** Centralized traffic inspection and filtering between Spoke networks

### 4.3 User Defined Routes (UDRs)

* **Route Table 1 (`routtable1`):** Associated with `subnet21` (`bgp_route_propagation_enabled = false`).
  * `route1`: Destination `10.40.0.0/16` → Next Hop `VirtualAppliance` (`sahab_fw` private IP)
* **Route Table 2 (`routetable2`):** Associated with `sub-app` (`bgp_route_propagation_enabled = false`).
  * `route11`: Destination `10.30.0.0/16` → Next Hop `VirtualAppliance` (`sahab_fw` private IP)

### 4.4 Network Security Group (NSG)

* **NSG:** `nsg-dev-sub` associated with `devsub` (`nsg-ass-dev`).
* **Rule (`sec-rule-1-nsg-dev`):** Priority `100`, Inbound, Allow TCP on destination port `80` from `*` to `*`.

### 4.5 Azure Firewall Network Rules

* `allow-vnet2-to-vnet3` (Priority `100`): Allow TCP port `80` from `10.30.0.0/16` to `10.40.0.0/16`
* `allow-vnet3-to-vnet2` (Priority `110`): Allow TCP port `80` from `10.40.0.0/16` to `10.30.0.0/16`

### 4.6 Virtual Machines

* **`web-vm` (Spoke 2):** Ubuntu 22.04 LTS (`Standard_B1s`), admin user `ahmed` (password via `var.pass`), attached to `netint1` with static private IP `10.40.0.10`. Bootstraps **Nginx** via `custom_data` serving `"Hello from Sahab WebServer (10.40.0.10)"`.
* **`vm-test-spoke1` (Spoke 1):** Ubuntu 22.04 LTS (`Standard_B1s`), admin user `azureuser`, attached to `nic-vm-test` (dynamic private IP) with Standard static public IP `pip-vm-test` for SSH access.

## 5. Private DNS

* **Private DNS Zone:** `sahab.internal`
* **Virtual Network Links** (`registration_enabled = false`): `link-hub` (`Vnetlab1`), `link-spoke1` (`Vnetlab2`), `link-spoke2` (`Vnetlab3`)
* **DNS A Record:** `webserver.sahab.internal` → `10.40.0.10` (TTL `3600`)

## 6. Infrastructure as Code, Variables, and Outputs

* **Variables:**
  * `location` (string, default `"denmarkeast"`)
  * `pass` (string, sensitive — password for `web-vm`)
* **Outputs:**
  * `test_vm_public_ip` — Public IP address of `vm-test-spoke1`
* **Provisioned Resource Types:** Resource Groups, Virtual Networks, Subnets, Network Security Groups & Associations, VNet Peerings, Public IPs, Azure Firewall, Route Tables/Routes/Associations, Firewall Network Rule Collections, Private DNS Zones/Links/A Records, Network Interfaces, and Linux Virtual Machines.

## 7. Operational Notes & Cleanup Warnings

* **Terraform syntax fixes needed in current config:** Close `output "test_vm_public_ip"` with `}` before `resource "azurerm_network_security_group" "nsg-dev"`, and remove trailing text after `variable "location"`.
* **Secrets hygiene:** Move `vm_test`'s hardcoded `admin_password` to a variable or local secret file excluded by `.gitignore` before pushing to GitHub.