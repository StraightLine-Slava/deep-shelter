#include <stddef.h>
/* Cloud-only workaround: CPUID advertises a newer model but masks AVX512-FP16.
 * LLVM 19 infers that feature from its model name; Mesa 25 does not negate it.
 * Preserve detected feature flags, select an older compatible JIT CPU model. */
struct StringRef { const char *data; size_t length; };
struct StringRef compatible_cpu(void) __asm__("_ZN4llvm3sys14getHostCPUNameEv");
struct StringRef compatible_cpu(void) {
  static const char model[] = "skylake-avx512";
  return (struct StringRef){model, sizeof(model)-1};
}
