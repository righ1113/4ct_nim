NIM ?= nim
DEG ?= 5
BUILD_DIR := build
BINARY := $(BUILD_DIR)/my_discharge

.PHONY: build run sanitize clean

build:
	mkdir -p $(BUILD_DIR)
	$(NIM) c --forceBuild:on --out:$(BINARY) src/my_discharge.nim

run: build
	./$(BINARY) $(DEG)

sanitize:
	mkdir -p $(BUILD_DIR)
	$(NIM) c \
		--passC:'-fsanitize=address,undefined' \
		--passC:-fno-omit-frame-pointer \
		--passL:'-fsanitize=address,undefined' \
		--out:$(BUILD_DIR)/my_discharge_san \
		src/my_discharge.nim

clean:
	rm -rf $(BUILD_DIR)
