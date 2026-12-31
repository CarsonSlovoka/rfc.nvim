SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.ONESHELL:

.PHONY: fmt


fmt:
	nvim --server "$$NVIM" --remote-send '<C-\><C-N>:ar `fd -e lua -e vim` | argdo w<CR>'

