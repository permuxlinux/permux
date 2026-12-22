/* Runs four instructions in a virtual machine: proves that KVM works without installing QEMU. As root on the Chromebook.
 *   aarch64-linux-gnu-gcc -O2 -static -o kvm-check scripts/remote/kvm-check.c */
#include <fcntl.h>
#include <linux/kvm.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>

#define CHECK(what, x) ({ long r_ = (long)(x); if (r_ == -1) { perror(what); return 1; } r_; })

int main(void)
{
	static const unsigned int code[] = {
		0xd2800540,	/* mov x0, #42 */
		0xd2a20001,	/* mov x1, #0x10000000 */
		0xb9000020,	/* str w0, [x1]: no memory there, so the program gets it */
		0x14000000,	/* b . */
	};
	unsigned long long pc = 0x40000000;
	int kvm = CHECK("/dev/kvm", open("/dev/kvm", O_RDWR | O_CLOEXEC));
	int vm = CHECK("KVM_CREATE_VM", ioctl(kvm, KVM_CREATE_VM, 0));
	void *memory = (void *)CHECK("mmap", mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0));
	struct kvm_userspace_memory_region region = { .guest_phys_addr = pc, .memory_size = 4096, .userspace_addr = (unsigned long)memory };
	struct kvm_one_reg reg = {
		.id = KVM_REG_ARM64 | KVM_REG_SIZE_U64 | KVM_REG_ARM_CORE | KVM_REG_ARM_CORE_REG(regs.pc), .addr = (unsigned long)&pc
	};
	struct kvm_vcpu_init init;
	struct kvm_run *run;
	int cpu;

	memcpy(memory, code, sizeof(code));
	CHECK("KVM_SET_USER_MEMORY_REGION", ioctl(vm, KVM_SET_USER_MEMORY_REGION, &region));
	cpu = CHECK("KVM_CREATE_VCPU", ioctl(vm, KVM_CREATE_VCPU, 0));
	CHECK("KVM_ARM_PREFERRED_TARGET", ioctl(vm, KVM_ARM_PREFERRED_TARGET, &init));
	CHECK("KVM_ARM_VCPU_INIT", ioctl(cpu, KVM_ARM_VCPU_INIT, &init));
	CHECK("KVM_SET_ONE_REG", ioctl(cpu, KVM_SET_ONE_REG, &reg));
	run = (void *)CHECK("mmap", mmap(NULL, CHECK("KVM_GET_VCPU_MMAP_SIZE", ioctl(kvm, KVM_GET_VCPU_MMAP_SIZE, 0)),
					 PROT_READ | PROT_WRITE, MAP_SHARED, cpu, 0));
	CHECK("KVM_RUN", ioctl(cpu, KVM_RUN, 0));
	if (run->exit_reason == KVM_EXIT_MMIO && run->mmio.is_write && run->mmio.phys_addr == 0x10000000 && run->mmio.data[0] == 42) {
		puts("PASS the virtual machine wrote 42 where it was told to");
		return 0;
	}
	printf("FAIL exit reason %u, address %#llx, value %u\n", run->exit_reason, run->mmio.phys_addr, run->mmio.data[0]);
	return 1;
}