target triple = "nvptx64-nvidia-cuda"

define ptx_kernel void @stack(ptr addrspace(1) %out, i32 %value) {
entry:
  %slot = alloca i32, align 4
  store i32 1, ptr %slot, align 4
  %pair = cmpxchg ptr %slot, i32 1, i32 %value monotonic monotonic, align 4
  %old = extractvalue { i32, i1 } %pair, 0
  store i32 %old, ptr addrspace(1) %out, align 4
  ret void
}

define void @local(ptr addrspace(5) %slot, i32 %value) {
entry:
  %pair = cmpxchg ptr addrspace(5) %slot, i32 1, i32 %value monotonic monotonic, align 4
  ret void
}
