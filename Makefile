# Windows no define HOME en PowerShell/cmd: se usa USERPROFILE.
ifeq ($(OS),Windows_NT)
export KUBECONFIG := $(subst \,/,$(USERPROFILE))/.kube/lab
else
export KUBECONFIG := $(HOME)/.kube/lab
endif

.PHONY: up status down

up:
	terraform -chdir=infra init -upgrade
	terraform -chdir=infra apply -auto-approve

status:
	cilium status --wait
	kubectl get nodes

down:
	terraform -chdir=infra destroy -auto-approve
