#include "DNSResolverC.h"

#include <resolv.h>
#include <string.h>

size_t channel3_copy_dns_search_domain(size_t index, char *buffer, size_t buffer_size) {
    if (buffer == NULL || buffer_size == 0 || index >= MAXDNSRCH) {
        return 0;
    }

    struct __res_state state = {0};
    if (res_ninit(&state) != 0) {
        return 0;
    }

    const char *domain = state.dnsrch[index];
    if (domain == NULL || domain[0] == '\0') {
        res_ndestroy(&state);
        return 0;
    }

    size_t length = strlen(domain);
    if (length >= buffer_size) {
        res_ndestroy(&state);
        return 0;
    }

    memcpy(buffer, domain, length + 1);
    res_ndestroy(&state);
    return length;
}
