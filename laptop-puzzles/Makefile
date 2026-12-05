NVCC ?= nvcc
CXX ?= g++
ARCH ?= sm_75
BUILD := build
NVFLAGS := -std=c++17 -O2 -lineinfo -arch=$(ARCH)
CXXFLAGS := -std=c++17 -O2 -Wall -Wextra -Wconversion -pedantic

.PHONY: all clean
all: $(BUILD)/reduction_tail $(BUILD)/pitched_rows $(BUILD)/vector_tail $(BUILD)/pinned_lifetime $(BUILD)/cross_stream_order $(BUILD)/allocation_size $(BUILD)/transpose_bank_conflict

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/reduction_tail: 01-reduction-tail/reduction_tail.cu | $(BUILD)
	$(NVCC) $(NVFLAGS) $< -o $@

$(BUILD)/pitched_rows: 02-pitched-rows/pitched_rows.cu | $(BUILD)
	$(NVCC) $(NVFLAGS) $< -o $@

$(BUILD)/vector_tail: 03-vector-tail/vector_tail.cu | $(BUILD)
	$(NVCC) $(NVFLAGS) $< -o $@

$(BUILD)/pinned_lifetime: 04-pinned-buffer-lifetime/pinned_lifetime.cu | $(BUILD)
	$(NVCC) $(NVFLAGS) $< -o $@

$(BUILD)/cross_stream_order: 05-cross-stream-order/cross_stream_order.cu | $(BUILD)
	$(NVCC) $(NVFLAGS) $< -o $@

$(BUILD)/allocation_size: 06-allocation-size-wrap/allocation_size.cpp | $(BUILD)
	$(CXX) $(CXXFLAGS) $< -o $@

$(BUILD)/transpose_bank_conflict: 07-shared-memory-bank-conflict/transpose_bank_conflict.cu | $(BUILD)
	$(NVCC) $(NVFLAGS) $< -o $@

clean:
	rm -rf $(BUILD)
