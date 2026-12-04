# Fetching CBRD-28623 from https://jira.cubrid.org ...
Fetching CBRD-28623 (depth 0)...
  Saved -> /home/vimkim/.local/share/cubrid-jira/issues/CBRD-28623.md
# [CBRD-28623] [Regression] Core dumped in logtb_allocate_tran_index at src/transaction/log_tran_table.c:999

<https://jira.cubrid.org/browse/CBRD-28623>

## Metadata

| Field | Value |
|---|---|
| Status | Resolved |
| Priority | Minor |
| Type | Correct Error |
| Assignee | cubrid todo |
| Reporter | Won-ryong song |
| Resolution | Duplicate |
| Components | CUBRID |
| Affects Version | guava |
| Created | 2026-12-04 |
| Updated | 2026-12-04 |

## Description

**Test Build:** CUBRID 11.5.0 (11.5.0.3208-fd397a5) (64bit debug build for Linux) (Dec 3 2026 19:35:28)\
**Test OS:** Linux 64bit\
**Description:** Core dumped in logtb_allocate_tran_index at src/transaction/log_tran_table.c:999\
**Core Files:**

    core.3966103: ELF 64-bit LSB core file, x86-64, version 1 (SYSV), SVR4-style, from 'cub_server c27240_p1', real uid: 1001, effective uid: 1001, real gid: 1001, effective gid: 1001, execfn: '/home/shell/CUBRID/bin/cub_server', platform: 'x86_64'
    core.3966613: ELF 64-bit LSB core file, x86-64, version 1 (SYSV), SVR4-style, from 'cub_server c27240_p1', real uid: 1001, effective uid: 1001, real gid: 1001, effective gid: 1001, execfn: '/home/shell/CUBRID/bin/cub_server', platform: 'x86_64'

**Call Stack Info:**

    core.3966103

``` java
#0  0x00007fef2511252f in raise () from /lib64/libc.so.6
No symbol table info available.
#1  0x00007fef250e5e65 in abort () from /lib64/libc.so.6
No symbol table info available.
#2  0x000055b09cb11dd8 in abort_handler (signo=6, siginfo=0x7fee377f92b0, 
    dummyp=0x7fee377f9180)
    at /home/jenkins/workspace/cubrid_develop/src/executables/server.c:264
        local_clients_pid = 0x7fede4002560
        i = 11
        num_clients = 11
        client_pid = 3966486
        __PRETTY_FUNCTION__ = "void abort_handler(int, siginfo_t*, void*)"
#3  <signal handler called>
No symbol table info available.
#4  0x00007fef2511252f in raise () from /lib64/libc.so.6
No symbol table info available.
#5  0x00007fef250e5e65 in abort () from /lib64/libc.so.6
No symbol table info available.
#6  0x00007fef270a0d03 in er_log (err_id=-831)
    at /home/jenkins/workspace/cubrid_develop/src/base/error_manager.c:1819
        severity = 0
        nlevels = 1
        line_no = 999
        file_name = 0x7fef2812d600 "/home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c"
        msg = 0x7fef24c4b55c "All transaction descriptors(11) are in use. Raise up max_clients parameter."
        er_time = 1796314568
        er_tm = {tm_sec = 8, tm_min = 16, tm_hour = 1, tm_mday = 4, 
          tm_mon = 11, tm_year = 126, tm_wday = 5, tm_yday = 337, 
          tm_isdst = 0, tm_gmtoff = 32400, tm_zone = 0x55b09eb58bd0 "KST"}
        er_tm_p = 0x7fee377fb360
        tv = {tv_sec = 1796314568, tv_usec = 60961}
        time_array = "12/04/26 01:16:08.060\000\000\000h\r\000\000\000\000\000\000`\030I%\357\177\000\000`$I%\357\177\000\000\000\000\000\000\000\000\000\000 \235\t(\357\177\000\000\003\016\000\000\000\000\000\000\000\305\361T\272H\302Q\000\000\000\000\357\177\000\000\314\000\000\000\000\000\000\000\020\264\177\067\356\177\000\000N*\367\227\375\177\000\000O*\367\227\375\177\000\000\310*\023%\357\177\000\000\030\000\000\000\060\000\000\000\260\263\177\067\356\177\000\000\360\262\177\067\356\177\000\000\000\305\361T\272H\302Q\311\020\r(\357\177\000\000\000\000\000\000\357\177\000\000\v\000\000\000\000\000\000\000\345@\204(\357\177\000\000\034", '\000' <repeats 15 times>...
        tran_index = 0
        more_info_p = 0x7fee377fa100 ", CLIENT = :(0), EID = 14"
        ret = 25
        more_info = ", CLIENT = :(0), EID = 14", '\000' <repeats 303 times>...
        log_file_name = 0x7fef28805fa0 <er_Msglog_filename_buff> "/home/shell/CUBRID/log/server/c27240_p1_20261204_0115.err"
        log_file_suffix = 0x7fef27f61895 ".err"
        log_fh = 0x7fef28806fa8 <er_Msglog_fh>
#7  0x00007fef270a0452 in er_set_internal (severity=0, 
    file_name=0x7fef2812d600 "/home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c", line_no=999, err_id=-831, num_args=1, 
    include_os_error=false, fp=0x0, ap_ptr=0x7fee377fc508)
    at /home/jenkins/workspace/cubrid_develop/src/base/error_manager.c:1546
        log_file_lock = {_M_device = 0x7fef28805e40 <er_Log_file_mutex>, 
          _M_owns = true}
        ap = {{gp_offset = 40, fp_offset = 48, 
            overflow_arg_area = 0x7fee377fc5e0, 
            reg_save_area = 0x7fee377fc520}}
        os_error = 0x0
        new_size = 97
        er_fmt = 0x7fef288440b8 <er_Fmt_list+245976>
        ret_val = 0
        need_stack_pop = false
        __PRETTY_FUNCTION__ = "int er_set_internal(int, const char*, int, int, int, bool, FILE*, __va_list_tag (*)[1])"
        tl_context = @0x7fef24c4b528: {m_base_level = {err_id = -831, 
            severity = 0, 
            file_name = 0x7fef2812d600 "/home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c", line_no = 999, msg_area_size = 256, 
            msg_area = 0x7fef24c4b55c "All transaction descriptors(11) are in use. Raise up max_clients parameter.", args = 0x7fee08002040, nargs = 4, 
            msg_buffer = "All transaction descriptors(11) are in use. Raise up max_clients parameter.\000\070'. (transaction index 11)", '\000' <repeats 153 times>, m_logging = @0x7fef24c4b6b9}, m_stack = {
            c = {<std::_Deque_base<cuberr::er_message, std::allocator<cuberr::er_message> >> = {
                _M_impl = {<std::allocator<cuberr::er_message>> = {<__gnu_cxx::new_allocator<cuberr::er_message>> = {<No data fields>}, <No data fields>}, 
                  _M_map = 0x55b0af587a10, _M_map_size = 8, _M_start = {
                    _M_cur = 0x55b0af587a60, _M_first = 0x55b0af587a60, 
                    _M_last = 0x55b0af587ba0, _M_node = 0x55b0af587a28}, 
                  _M_finish = {_M_cur = 0x55b0af587a60, 
                    _M_first = 0x55b0af587a60, _M_last = 0x55b0af587ba0, 
                    _M_node = 0x55b0af587a28}}}, <No data fields>}}, 
          m_automatic_registration = false, m_logging = false, 
          m_destroyed = false}
        prev_err = @0x7fef24c4b528: {err_id = -831, severity = 0, 
          file_name = 0x7fef2812d600 "/home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c", line_no = 999, msg_area_size = 256, 
          msg_area = 0x7fef24c4b55c "All transaction descriptors(11) are in use. Raise up max_clients parameter.", args = 0x7fee08002040, nargs = 4, 
          msg_buffer = "All transaction descriptors(11) are in use. Raise up max_clients parameter.\000\070'. (transaction index 11)", '\000' <repeats 153 times>, m_logging = @0x7fef24c4b6b9}
        crt_error = @0x7fef24c4b528: {err_id = -831, severity = 0, 
          file_name = 0x7fef2812d600 "/home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c", line_no = 999, msg_area_size = 256, 
          msg_area = 0x7fef24c4b55c "All transaction descriptors(11) are in use. Raise up max_clients parameter.", args = 0x7fee08002040, nargs = 4, 
          msg_buffer = "All transaction descriptors(11) are in use. Raise up max_clients parameter.\000\070'. (transaction index 11)", '\000' <repeats 153 times>, m_logging = @0x7fef24c4b6b9}
#8  0x00007fef2709fc35 in er_set (severity=0, 
    file_name=0x7fef2812d600 "/home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c", line_no=999, err_id=-831, num_args=1)
    at /home/jenkins/workspace/cubrid_develop/src/base/error_manager.c:1276
        ap = {{gp_offset = 40, fp_offset = 48, 
            overflow_arg_area = 0x7fee377fc5e0, 
            reg_save_area = 0x7fee377fc520}}
#9  0x00007fef278a345f in logtb_allocate_tran_index (thread_p=0x7fef24c4b188, 
    trid=-1, state=TRAN_ACTIVE, client_credential=0x0, current_state=0x0, 
    wait_msecs=-1, isolation=TRAN_READ_COMMITTED)
    at /home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c:999
        i = 32751
        visited_loop_start_pos = 616870280
        tdes = 0x7fef277bf01e <csect_enter(cubthread::entry*, int, int)+191>
        tran_index = -1
        save_tran_index = -1
#10 0x00007fef278a31f3 in logtb_assign_tran_index (thread_p=0x7fef24c4b188, 
    trid=-1, state=TRAN_ACTIVE, client_credential=0x0, current_state=0x0, 
    wait_msecs=-1, isolation=TRAN_READ_COMMITTED)
    at /home/jenkins/workspace/cubrid_develop/src/transaction/log_tran_table.c:863
        tran_index = 0
#11 0x00007fef27853101 in cdc_find_user_info (thread_p=0x7fef24c4b188, 
    user_name=0x7fee4c5d50fc "dba", password=0x7fee377fcbb0 "", 
    password_size=2052, is_dba_group=0x7fee377fca7f, 
    is_loginable=0x7fee377fca7e)
    at /home/jenkins/workspace/cubrid_develop/src/transaction/log_manager.c:15503
        scan = {debug_initpattern = 931122096, node = {hfid = {vfid = {
                fileid = 134222384, volid = 32750}, hpgid = 0}, class_oid = {
              pageid = 0, slotid = 16, volid = 0}, 
            classname = 0x7fee08001360 "\340\027"}, page_latch = -23091, 
          cache_last_fix_page = 222, mvcc_disabled_class = 39, 
          page_watcher = {pgptr = 0x0, next = 0x0, prev = 0x7fef2820dcc8, 
            group_id = {pageid = 134222772, volid = 32750}, latch_mode = 12, 
            page_was_unfixed = 0, initial_rank = 8, curr_rank = 12, 
            magic = 32750, 
            watched_at = "\000\000\000\000\000\000\000\000\004", '\000' <repeats 11 times>, "\020", '\000' <repeats 11 times>, "\060\022\000\b\356\177\000\000\000\000\000\000\000\000\000\000\020", '\000' <repeats 15 times>, "\240\313\177\067\356\177\000\000\000\000\000\000\000\000\000\000\232w\336'\357\177\000\000\000\022\000\b\356\177\000\000\020\000\000\000\000\000\000\000\020", '\000' <repeats 22 times>, 
            init_at = "\000\022\000\b\356\177\000\000\240\313\177\067\356\177\000\000\b\216\274'\357\177\000\000\000\000\000\000\000\000\000\000\231\215\274'\357\177\000\000\340\317\177\067\356\177\000\000\274\263\024%\000\000\000\000\006a\035(\357\177\000\000\002\000\000\000\356\177\000\000\350\310\177\067\356\177\000\000\b\000\000\000\000\000\000\000\377\377\377\377\377\377\377\377\000\305\361T\272H\302Q\320\315\177\067\356\177\000\000\000\000\001\000\000\000\000\000\006a\035(\357\177\000\000\002\000\000\000\356\177\000\000\350\310\177\067\356\177\000\000\b\000\000\000\000\000\000\000\b", '\000' <repeats 47 times>...}, 
          num_btids = 666672297, m_index_stats = 0x0, file_type = 666672321, 
          mvcc_snapshot = 0x100000000, last_version_unseen = false, 
          partition_list = 0x1, local_cache_handle = 0x55b09eb75c90, 
          local_cache_vpid = {pageid = 931121616, volid = 32750}, 
          insert_hint_vpid = {pageid = 655873351, volid = 32751}, 
          insert_hint_l1_pos = 1, read_mode = HEAP_SCAN_READ_COPY, 
          m_area = 0x55b09eb75c90}
        recdes = {area_size = 1, length = 0, type = -14324, 
          data = 0x7fee08001230 ""}
        attr_info = {class_oid = {pageid = -1814406163, slotid = 18055, 
            volid = -24773}, last_cacheindex = -101361067, 
          read_cacheindex = -92530277, last_classrepr = 0x9f3b468793da5bed, 
          read_classrepr = 0xfb7c199bf9f55a55, inst_oid = {
            pageid = -1814406163, slotid = 18055, volid = -24773}, 
          inst_chn = -101361067, num_values = -58975845, 
          values = 0x1e123a95f28caef3, lazy_recdes = 0x401d17207e13dbf1, 
          lazy_layout = {
            var_table = 0xbb37da51a915e623 <error: Cannot access memory at address 0xbb37da51a915e623>, 
            fixed_base = 0xda822fdc28b4c59d <error: Cannot access memory at address 0xda822fdc28b4c59d>, 
            bound_bits = 0xea1aa3b8dad8800f <error: Cannot access memory at address 0xea1aa3b8dad8800f>, offset_size = -706156695}, lazy_rows = 0, 
          lazy_deferred = 931121392, lazy_decoded = 16, lazy_disabled = 160}
        value = 0x7fef2717c580 <ATOMIC_CAS<int, int, int>(int volatile*, int, int)+38>
        user_oid = {pageid = 134224912, slotid = 32750, volid = 0}
        dba_oid = {pageid = 625550976, slotid = 48, volid = 0}
        saved_tran_index = -1
        dba_found = false
        borrowed_tran = false
        scan_started = false
        attrinfo_started = false
        result = -1
        __PRETTY_FUNCTION__ = "int cdc_find_user_info(THREAD_ENTRY*, const char*, char*, int, bool*, bool*)"
#12 0x00007fef2716a4b9 in cdc_auth_lookup (thread_p=0x7fef24c4b188, 
    user_name=0x7fee4c5d50fc "dba", stored=0x7fee377fcbb0 "", 
    stored_size=2052, is_dba=0x7fee377fca7f, is_loginable=0x7fee377fca7e)
    at /home/jenkins/workspace/cubrid_develop/src/communication/network_interface_sr.cpp:12781
        error = 0
#13 0x00007fef2716b0d5 in sau_challenge (thread_p=0x7fef24c4b188, rid=131076, 
    request=0x7fee4c5d50f8 "", reqlen=8)
    at /home/jenkins/workspace/cubrid_develop/src/communication/network_interface_sr.cpp:13025
        a_reply = {dummy = 6.9495822190587947e-310, 
          buf = "\340\323\177\067\356\177\000\000\372\303|'\357\177\000\000\350A\000\344\355\177\000\000\350A\000\344\355\177\000\000\000\324\177\067\356\177\000\000V\304|'\357\177\000\000\350A\000\344\355\177\000\000 |X\257\260U\000\000 \324\177\067\356\177\000\000\026\277|'\357\177\000\000\350A\000\344\355\177\000\000\350A\000\344\355\177\000\000@\324\177\067\356\177\000\000B\236w'\357\177\000\000p\324\177\067\356\177\000\000\350A\000\344\355\177\000\000`\324\177\067\356\177\000\000\362\225w'\357\177\000\000 |X\257\260U\000\000\340A\000\344\355\177\000\000\220\324\177\067\356\177\000\000\205\217w'\357\177\000\000 |X\257\260U\000\000 |X\257\260U\000\000\340A\000\344\355\177\000\000"...}
        reply = 0x7fee377fd3c0 "\340\323\177\067\356\177"
        ptr = 0x7fee377fd500 "`\325\177\067\356\177"
        user_name = 0x7fee4c5d50fc "dba"
        stored = '\000' <repeats 2051 times>
        nonce_bytes = "Ǔ\243\250$\376^ҳ8z\031\321\335\371K"
        nonce = "C793A3A824FE5ED2B3387A19D1DDF94B"
        tag = '\000' <repeats 64 times>
        salt = '\000' <repeats 64 times>
        stored_name = '\000' <repeats 64 times>
        issued_at = 0
        is_dba = false
        is_loginable = true
        scheme = 0
        error = 931124496
#14 0x00007fef27185c45 in net_server_request (thread_p=0x7fef24c4b188, 
    rid=131076, request=204, size=8, buffer=0x7fee4c5d50f8 "")
    at /home/jenkins/workspace/cubrid_develop/src/communication/network_sr.c:1013
        func = 0x7fef2716addf <sau_challenge(cubthread::entry*, unsigned int, char*, int)>
        status = 0
        error_code = 32751
        lost_tran_index = -1
        conn = 0x55b09eb75c70
        __PRETTY_FUNCTION__ = "int net_server_request(THREAD_ENTRY*, unsigned int, int, int, char*)"
#15 0x00007fef271f1844 in css_internal_request_handler (thread_ref=..., 
    conn_ref=...)
    at /home/jenkins/workspace/cubrid_develop/src/connection/server_support.c:565
        rid = 4
        eid = 131076
        request = 204
        rc = 1
        size = 8
        buffer = 0x7fee4c5d50f8 ""
        local_tran_index = -1
        status = 1
        __PRETTY_FUNCTION__ = "int css_internal_request_handler(THREAD_ENTRY&, CSS_CONN_ENTRY&)"
#16 0x00007fef271f49de in css_server_task::execute (this=0x7fede4001d60, 
    thread_ref=...)
    at /home/jenkins/workspace/cubrid_develop/src/connection/server_support.c:2204
        session_p = 0x0
        __PRETTY_FUNCTION__ = "virtual void css_server_task::execute(cubthread::task<cubthread::entry>::context_type&)"
#17 0x00007fef27207e23 in cubthread::worker_pool_impl<(cubthread::stats_t)1>::wrapped_task::execute (this=0x55b0b0b21948, thread_ref=...)
    at /home/jenkins/workspace/cubrid_develop/src/thread/thread_worker_pool_impl.hpp:2099
        __PRETTY_FUNCTION__ = "void cubthread::worker_pool_impl<Stats>::wrapped_task::execute(cubthread::worker_pool::context_type&) [with cubthread::stats_t Stats = (cubthread::stats_t)1; cubthread::worker_pool::context_type = cub"...
#18 0x00007fef27206bca in cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::execute_current_task (this=0x55b0b0b21930)
    at /home/jenkins/workspace/cubrid_develop/src/thread/thread_worker_pool_impl.hpp:1853
        __PRETTY_FUNCTION__ = "void cubthread::worker_pool_impl<Stats>::core_impl::worker_impl::execute_current_task() [with cubthread::stats_t Stats = (cubthread::stats_t)1]"
#19 0x00007fef27205754 in cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::run (this=0x55b0b0b21930)
    at /home/jenkins/workspace/cubrid_develop/src/thread/thread_worker_pool_impl.hpp:1747
        __PRETTY_FUNCTION__ = "void cubthread::worker_pool_impl<Stats>::core_impl::worker_impl::run() [with cubthread::stats_t Stats = (cubthread::stats_t)1]"
#20 0x00007fef27204465 in cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::run_in_thread (this=0x55b0b0b21930)
    at /home/jenkins/workspace/cubrid_develop/src/thread/thread_worker_pool_impl.hpp:1763
        pool = 0x55b0b0b1b2d0
#21 0x00007fef27205951 in std::__invoke_impl<void, void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(), cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl*> (
    __f=@0x55b0b0b21b00: (void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl * const)) 0x7fef27204422 <cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::run_in_thread()>, 
    __t=@0x55b0b0b21af8: 0x55b0b0b21930)
    at /opt/rh/devtoolset-8/root/usr/include/c++/8/bits/invoke.h:73
No locals.
#22 0x00007fef272044de in std::__invoke<void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(), cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl*> (
    __fn=@0x55b0b0b21b00: (void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl * const)) 0x7fef27204422 <cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::run_in_thread()>, 
    __args#0=@0x55b0b0b21af8: 0x55b0b0b21930)
    at /opt/rh/devtoolset-8/root/usr/include/c++/8/bits/invoke.h:95
No locals.
#23 0x00007fef2720c683 in std::thread::_Invoker<std::tuple<void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(), cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl*> >::_M_invoke<0ul, 1ul> (this=0x55b0b0b21af8)
    at /opt/rh/devtoolset-8/root/usr/include/c++/8/thread:244
No locals.
#24 0x00007fef2720b262 in std::thread::_Invoker<std::tuple<void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(), cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl*> >::operator() (this=0x55b0b0b21af8)
    at /opt/rh/devtoolset-8/root/usr/include/c++/8/thread:253
No locals.
#25 0x00007fef27209150 in std::thread::_State_impl<std::thread::_Invoker<std::tuple<void (cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl::*)(), cubthread::worker_pool_impl<(cubthread::stats_t)1>::core_impl::worker_impl*> > >::_M_run (this=0x55b0b0b21af0)
    at /opt/rh/devtoolset-8/root/usr/include/c++/8/thread:196
No locals.
#26 0x00007fef27ed328f in execute_native_thread_routine ()
   from /home/shell/CUBRID/lib/libcubrid.so.11.5
No symbol table info available.
#27 0x00007fef2680f1ca in start_thread () from /lib64/libpthread.so.0
No symbol table info available.
#28 0x00007fef250fd8d3 in clone () from /lib64/libc.so.6
No symbol table info available.
```

## Comments (3 total)

### Won-ryong song — 2026-12-04

**Test Server:**\
user\@IP: ssh -p 22 shell\@192.168.2.128\
pwd: \<please use general password>\
**All Info**: /home/shell/ERROR_BACKUP/AUTO_11.5.0.3208-fd397a5_20261204_011630\
**Core Location:** /home/shell/ERROR_BACKUP/AUTO_11.5.0.3208-fd397a5_20261204_011630/./cbrd_27240/cases/core.3966103\
**DB-Volume Location:** /home/shell/ERROR_BACKUP/AUTO_11.5.0.3208-fd397a5_20261204_011630/./cbrd_27240/cases/c27240_p2\
**Error Log Location:** /home/shell/ERROR_BACKUP/AUTO_11.5.0.3208-fd397a5_20261204_011630/CUBRID/log\
**Related Case:** <https://github.com/CUBRID/cubrid-testcases-private-ex/blob/develop/shell/_06_issues/_26_2h/cbrd_27240/>

### MyungHwan Oh — 2026-12-04

[\~byungwook.kim](~byungwook.kim){.user-account} [\~joykevin](~joykevin){.user-account}

회귀가 아니라, CBRD-27240 의 TC 가 엔진 수정보다 먼저 머지되어 수정 전 결함이 그대로 드러난 것으로 보입니다.

-   TC PR [cubrid-testcases-private-ex#5352](https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5352) (`shell/_06_issues/_26_2h/cbrd_27240`)은 2026-12-03 16:50 KST 에 develop 에 머지되었지만, 엔진 PR [#8886](https://github.com/CUBRID/cubrid/pull/8886) 은 아직 Open 이고 develop 에 CBRD-27240 커밋이 없습니다. 이번 일일빌드 11.5.0.3208-fd397a5 에도 수정이 없습니다.

-   TC 시나리오 1 은 `max_clients=10` 인 `c27240_p1` 에 미결 2PC 브랜치 12개를 만듭니다. 수정 후에는 1개만 prepare 되고 나머지는 -1428 로 거절되어야 하지만, 수정 전에는 브랜치가 트랜잭션 자리를 모두 채웁니다(CBRD-27240 의 결함).

-   자리가 다 차면 `logtb_allocate_tran_index ()`(log_tran_table.c:999)가 -831(`ER_TM_TOO_MANY_CLIENTS`)을 `ER_FATAL_ERROR_SEVERITY` 로 설정하고, debug 빌드는 FATAL 오류에서 `er_log ()` 가 abort 합니다. 첨부된 스택과 일치합니다.

-   두 번째 core(`core.3966613`)는 스택을 확인하지 못했지만, 시나리오 2(미결 브랜치를 남긴 채 재기동)에서 CBRD-27223 이 드러난 것으로 추정합니다.

제안:

-   이 이슈는 CBRD-27240 의 Duplicate 로 정리합니다.

-   #8886 이 머지되기 전까지 일일 테스트에서 같은 core 가 반복되므로, TC 를 엔진 머지 뒤로 미룰지(되돌리거나 제외 목록에 넣기) 결정이 필요합니다.

### Byungwook Kim — 2026-12-04

CBRD-27240 TC가 엔진 PR보다 먼저 머지가 되어 TC를 revert합니다.\
<https://github.com/CUBRID/cubrid-testcases-private-ex/pull/5404>


## Related Issues

- **Duplicate (outward)**: [CBRD-27240](https://jira.cubrid.org/browse/CBRD-27240)
- **Relates (outward)**: [CBRD-27223](https://jira.cubrid.org/browse/CBRD-27223)
