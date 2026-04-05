.PHONY: help build clean size

# Default target
help:
	@echo "Nutty — Client-side BDHKE (Alice) for Cashu, compiled to WASM"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Build:"
	@echo "  build    Compile release WASM binary"
	@echo "  size     Show WASM binary size"
	@echo ""
	@echo "Cleanup:"
	@echo "  clean    Remove build artifacts"

# Build
build:
	cargo build --target wasm32-unknown-unknown --release

size: build
	@ls -lh target/wasm32-unknown-unknown/release/nutty.wasm | awk '{print $$5, $$9}'

# Cleanup
clean:
	cargo clean
