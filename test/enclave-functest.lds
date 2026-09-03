/* Shared by every functional test. These are SDK runtime symbols urts needs to
 * load and patch any enclave, not test symbols -- ECALLs are dispatched through
 * the edger8r-generated g_ecall_table, so adding one never changes this file. */
enclave.so
{
    global:
        g_global_data_sim;
        g_global_data;
        enclave_entry;
        g_peak_heap_used;
        g_peak_rsrv_mem_committed;
    local:
        *;
};
