ifeq ($(wildcard .env),)
$(error Missing .env; create it from .env.example with: cp .env.example .env)
endif

include .env

export PROJECT_ROOT ARTIFACTS_DIR CONFIGS_DIR SSH_PUBLIC_KEY_DIR SSH_PRIVATE_KEY_DIR
export ROUTEROS_VERSION ROUTEROS_VDI_FILENAME ROUTEROS_VDI_PATH ROUTEROS_BOX_NAME ROUTEROS_BOX_FILE
export VBOX_ROOT_GROUP VM_ROUTERS_GROUP VM_TEMPLATES_GROUP VBOXMANAGE_BIN

BASH_DIR := $(PROJECT_ROOT)/infrastructure/bash
BOOTSTRAP_DIR := $(PROJECT_ROOT)/automation/scripts/bootstrap

.PHONY: help deploy-routers delete-routers reset-routers reset_routers ssh-keys routeros-box

help:
	@printf '%s\n' \
	  'Targets:' \
	  '  deploy-routers  Create and configure the router VMs' \
	  '  delete-routers  Delete the router VM group' \
	  '  reset-routers   Delete and redeploy the router VMs' \
	  '  ssh-keys        Generate the project SSH keys' \
	  '  routeros-box    Build the RouterOS Vagrant box'

deploy-routers:
	"$(BASH_DIR)/deploy_routers.sh"

delete-routers:
	"$(BASH_DIR)/del_vbox_group.sh" --routers

reset-routers:
	"$(BASH_DIR)/del_vbox_group.sh" --routers
	"$(BASH_DIR)/deploy_routers.sh"

# Keep the original target name available for existing callers.
reset_routers: reset-routers

ssh-keys:
	"$(BOOTSTRAP_DIR)/create_ssh_keys.sh"

routeros-box:
	"$(BOOTSTRAP_DIR)/create_mikrotik_box.sh"

# ---- Activitat 2: plantilles i equips ----
.PHONY: create_templates deploy_equipment validate_equipment delete_equipment delete_templates

create_templates:
	bash infrastructure/bash/create_templates.sh

deploy_equipment:
	bash infrastructure/bash/deploy_equipment.sh

validate_equipment:
	bash infrastructure/bash/validate_equipment.sh

delete_equipment:
	bash infrastructure/bash/delete_equipment.sh

delete_templates:
	DELETE_TEMPLATES=1 bash infrastructure/bash/delete_equipment.sh

# ---- Activitat 3: Ansible i VPN ----
ANSIBLE_DIR := $(PROJECT_ROOT)/automation/ansible
ROUTER_MGMT_IPS := 10.24.0.226 10.24.0.230 10.24.0.234
.PHONY: ansible_requirements start_routers stop_routers trust_routers configure_vpn

ansible_requirements:
	cd "$(ANSIBLE_DIR)" && ansible-galaxy collection install -r requirements.yml

start_routers:
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/start_routers.yml

stop_routers:
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/stop_routers.yml

trust_routers: start_routers
	"$(BOOTSTRAP_DIR)/trust_routers.sh" $(ROUTER_MGMT_IPS)

configure_vpn: ansible_requirements trust_routers
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/configure_wireguard.yml

# ---- DHCP: Terraform i Kea ----
TF_DIR := $(PROJECT_ROOT)/infrastructure/terraform/proxmox
PVE_API := $(PROJECT_ROOT)/automation/scripts/with_pve_api.sh
.PHONY: prepare_proxmox terraform_plan terraform_apply deploy_dhcp validate_dhcp

prepare_proxmox: ansible_requirements trust_routers
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/prepare_proxmox.yml

terraform_plan:
	cd "$(TF_DIR)" && terraform init -input=false && "$(PVE_API)" terraform plan -input=false -var-file=terraform.local.tfvars

# Desa el pla, el mostra i aplica exactament aquell pla
terraform_apply:
	cd "$(TF_DIR)" && terraform init -input=false && terraform validate \
	  && "$(PVE_API)" sh -c 'trap "rm -f deploy.tfplan" EXIT; umask 077; terraform plan -input=false -var-file=terraform.local.tfvars -out=deploy.tfplan && terraform apply -input=false deploy.tfplan'

deploy_dhcp: prepare_proxmox
	$(MAKE) terraform_apply
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/configure_dhcp_dns.yml --tags dhcp

validate_dhcp:
	"$(PROJECT_ROOT)/automation/scripts/validate_dhcp.sh" $(VMS)

# ---- DNS: BIND9 ----
.PHONY: deploy_dns validate_dns

# Inclou el DHCP: dns01 necessita la seva reserva de Kea abans de configurar BIND9
deploy_dns: prepare_proxmox
	$(MAKE) terraform_apply
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/configure_dhcp_dns.yml

validate_dns:
	"$(PROJECT_ROOT)/automation/scripts/validate_dns.sh" $(VMS)

# ---- Laboratori sencer ----
.PHONY: start_lab stop_lab dhcp_dns

start_lab:
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/start_lab.yml

stop_lab:
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/stop_lab.yml

# Rapid (~50 s): nomes Kea i BIND9, sense Terraform ni routers. Per a canvis
# d'IP, reserves, pools o registres DNS quan els contenidors ja existeixen.
dhcp_dns:
	cd "$(ANSIBLE_DIR)" && ansible-playbook playbooks/configure_dhcp_dns.yml --limit dhcp01,dns01
