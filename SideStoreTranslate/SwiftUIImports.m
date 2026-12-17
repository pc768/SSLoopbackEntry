// Rebind only the built-in guest's SwiftUI Text/LocalizedStringKey imports.
// This self-contained slot scanner replaces the former litehook dependency.
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach/mach.h>
#import <string.h>
#import <stdint.h>

extern void STSwiftUITextStringProtocol(void);
extern void STOriginalTextStringProtocol(void)
    __asm__("_$s7SwiftUI4TextVyACxcSyRzlufC");
extern void STSwiftUIKeyLiteral(void);
extern void STOriginalKeyLiteral(void)
    __asm__("_$s7SwiftUI18LocalizedStringKeyV13stringLiteralACSS_tcfC");
extern void STSwiftUIKeyValue(void);
extern void STOriginalKeyValue(void)
    __asm__("_$s7SwiftUI18LocalizedStringKeyVyACSScfC");
extern void STSwiftUIAppendLiteral(void);
extern void STOriginalAppendLiteral(void)
    __asm__("_$s7SwiftUI18LocalizedStringKeyV0D13InterpolationV13appendLiteralyySSF");

static void STRebindSlots(const struct mach_header *header, intptr_t slide) {
    Dl_info image;
    if (!dladdr(header, &image) || !image.dli_fname ||
        !strstr(image.dli_fname, "/SideStoreApp.framework/")) {
        return;
    }

    const struct mach_header_64 *mh = (const struct mach_header_64 *)header;
    if (mh->magic != MH_MAGIC_64) return;

    static const struct { void *original; void *replacement; } pairs[] = {
        { (void *)STOriginalTextStringProtocol, (void *)STSwiftUITextStringProtocol },
        { (void *)STOriginalKeyLiteral, (void *)STSwiftUIKeyLiteral },
        { (void *)STOriginalKeyValue, (void *)STSwiftUIKeyValue },
        { (void *)STOriginalAppendLiteral, (void *)STSwiftUIAppendLiteral },
    };

    const uint8_t *ptr = (const uint8_t *)(mh + 1);
    for (uint32_t command = 0; command < mh->ncmds; command++) {
        const struct load_command *lc = (const void *)ptr;
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const void *)ptr;
            const struct section_64 *section = (const void *)(seg + 1);
            for (uint32_t j = 0; j < seg->nsects; j++, section++) {
                if (strcmp(section->sectname, "__la_symbol_ptr") &&
                    strcmp(section->sectname, "__got")) {
                    continue;
                }
                void **slots = (void **)(section->addr + slide);
                for (uint64_t k = 0; k < section->size / sizeof(void *); k++) {
                    for (size_t p = 0; p < sizeof(pairs) / sizeof(pairs[0]); p++) {
                        // arm64e GOT slots may carry PAC signatures in the
                        // top bits; compare the stripped user-space address.
                        uintptr_t slotAddr = (uintptr_t)slots[k] & 0x00007fffffffffffULL;
                        uintptr_t origAddr = (uintptr_t)pairs[p].original & 0x00007fffffffffffULL;
                        if (slotAddr != origAddr) continue;
                        vm_address_t page = (vm_address_t)&slots[k] & ~0x3fffULL;
                        vm_protect(mach_task_self(), page, 0x4000, false,
                                   VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
                        slots[k] = pairs[p].replacement;
                        vm_protect(mach_task_self(), page, 0x4000, false, VM_PROT_READ);
                    }
                }
            }
        }
        ptr += lc->cmdsize;
    }
}

__attribute__((constructor))
static void STRegisterSwiftUIImports(void) {
    _dyld_register_func_for_add_image(STRebindSlots);
}
