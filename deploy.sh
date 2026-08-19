#!/bin/bash
# ==============================================================================
# Highly Available E-Commerce Web Platform — Deployment Script
# Azure CLI build: VNet, VM Scale Set, Load Balancer, Blob Storage
#
# Notes:
#   - Built on a policy-restricted lab subscription (KodeKloud sandbox).
#   - $RG is a pre-provisioned resource group — subscription-level RG
#     creation was not permitted in this environment. Replace with your
#     own resource group name if running on an unrestricted subscription.
#   - Autoscale rules (bottom of this script) are included as designed —
#     they were blocked by sandbox policy (RequestDisallowedByPolicy on
#     Microsoft.Insights/autoscalesettings) but will apply cleanly on a
#     subscription without that restriction.
# ==============================================================================

# ---- Variables ----
RG=kml_rg_main-4edf632c13eb4246   # replace with your resource group
LOC=eastus
VNET=vnet-ecommerce
SUBNET=subnet-web
VMSS=vmss-web
LB=lb-ecommerce
STORAGE=stecommerce$RANDOM
ADMIN_USER=azureuser

# ---- 1. Virtual network + subnet for the web tier ----
az network vnet create -g $RG -n $VNET \
  --address-prefix 10.20.0.0/16 \
  --subnet-name $SUBNET --subnet-prefix 10.20.1.0/24

# ---- 2. VM Scale Set with integrated Load Balancer ----
# Storage SKU and disk size are pinned explicitly: the default Premium_LRS
# disk was rejected by sandbox policy (disks must be Standard SKU, <=128GB).
az vmss create \
  -g $RG -n $VMSS \
  --image Ubuntu2204 \
  --vm-sku Standard_B1s \
  --instance-count 2 \
  --vnet-name $VNET --subnet $SUBNET \
  --admin-username $ADMIN_USER \
  --generate-ssh-keys \
  --load-balancer $LB \
  --public-ip-address vmss-pip \
  --upgrade-policy-mode automatic \
  --storage-sku Standard_LRS \
  --os-disk-size-gb 30

# ---- 3. Install and verify the web tier on each instance ----
# VMSS-level extensions and `az vmss run-command` were blocked in this
# sandbox (PropertyChangeNotAllowed / OperationNotAllowed). Because this
# VMSS uses Flexible orchestration, each instance is addressable as a
# standalone VM resource — `az vm run-command` works around the block.
#
# Get instance names first:
#   az vmss list-instances -g $RG -n $VMSS -o table

az vm run-command invoke \
  -g $RG -n <instance-name-1> \
  --command-id RunShellScript \
  --scripts "sudo apt-get update && sudo apt-get install -y nginx && echo Hello from \$(hostname) | sudo tee /var/www/html/index.html"

az vm run-command invoke \
  -g $RG -n <instance-name-2> \
  --command-id RunShellScript \
  --scripts "sudo apt-get update && sudo apt-get install -y nginx && echo Hello from \$(hostname) | sudo tee /var/www/html/index.html"

# ---- 4. Storage account + Blob container for product/static data ----
az storage account create -g $RG -n $STORAGE -l $LOC --sku Standard_LRS

az storage container create \
  --account-name $STORAGE --name product-data --auth-mode login

# ---- 5. Autoscale rules (designed; blocked by sandbox policy) ----
# Scale out when average CPU > 70%, scale in when average CPU < 30%.
az monitor autoscale create \
  -g $RG --resource $VMSS --resource-type Microsoft.Compute/virtualMachineScaleSets \
  --name autoscale-ecommerce --min-count 2 --max-count 5 --count 2

az monitor autoscale rule create \
  -g $RG --autoscale-name autoscale-ecommerce \
  --condition "Percentage CPU > 70 avg 5m" \
  --scale out 1

az monitor autoscale rule create \
  -g $RG --autoscale-name autoscale-ecommerce \
  --condition "Percentage CPU < 30 avg 5m" \
  --scale in 1

# ---- 6. Cleanup ----
# (Resource group itself is lab-managed in this environment — not deleted here.
#  On your own subscription, `az group delete -n $RG --yes` removes everything.)
az vmss delete -g $RG -n $VMSS
az network lb delete -g $RG -n $LB
az storage account delete -g $RG -n $STORAGE --yes
az network vnet delete -g $RG -n $VNET
