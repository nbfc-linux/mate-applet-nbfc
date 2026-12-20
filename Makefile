README.md: README.md.in
	./tools/update_readme.py README.md.in > README.md

.PHONY: all
all:
	@echo 'Targets: README.md'