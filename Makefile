SHELL := /bin/bash

## Format and validate the module
lint:
	terraform fmt -check -recursive
	terraform init -backend=false
	terraform validate
