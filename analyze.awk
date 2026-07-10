#!/usr/bin/env gawk -f
# 分析 chezmoi 执行顺序日志
# 用法: gawk -f analyze.awk chezmoi-exec-order.log

BEGIN {
    if (PROCINFO["version"] == "") {
        print "⚠ 警告: 此脚本需要 gawk（GNU awk）才能正确处理中文字符" > "/dev/stderr"
        print "  安装: brew install gawk" > "/dev/stderr"
        print "  运行: gawk -f analyze.awk <日志文件>" > "/dev/stderr"
        print "" > "/dev/stderr"
    }

    prev_phase = ""
    prev_files = ""
    seq = 0
    YELLOW = "\033[33m"
    GREEN = "\033[32m"
    CYAN = "\033[36m"
    MAGENTA = "\033[35m"
    DIM = "\033[2m"
    BOLD = "\033[1m"
    RESET = "\033[0m"

    buf_filename = ""
    buf_actions = ""
    buf_seq = 0
    buf_is_phase_first = 0
    phase_first = 0
    COL_WIDTH = 42
    n_entries = 0
}

function action_icon(act) {
    if (act == "模版渲染") return "⚙渲染"
    else if (act == "开始") return "▶开始"
    else if (act == "结束") return "■结束"
    else return act
}

function strip_for_compare(s,    t) {
    t = s
    sub(/^run_before_/, "", t)
    sub(/^run_after_/, "", t)
    sub(/^run_/, "", t)
    sub(/\.tmpl$/, "", t)
    return t
}

function split_chars(s, arr) {
    return split(s, arr, "")
}

function display_width(s,    arr, n, i, w) {
    n = split_chars(s, arr)
    w = 0
    for (i = 1; i <= n; i++) {
        if (arr[i] ~ /^[\x20-\x7e]$/) w += 1
        else w += 2
    }
    return w
}

function pad(n,    i) {
    for (i = 1; i <= n; i++) printf " "
}

function common_prefix_len(a, b,    arr_a, arr_b, la, lb, lmin, i) {
    la = split_chars(a, arr_a)
    lb = split_chars(b, arr_b)
    lmin = (la < lb) ? la : lb
    for (i = 1; i <= lmin; i++) {
        if (arr_a[i] != arr_b[i]) return i - 1
    }
    return lmin
}

function prefix_len(s,    t) {
    t = s
    if (sub(/^run_before_/, "", t)) return length(s) - length(t)
    t = s
    if (sub(/^run_after_/, "", t)) return length(s) - length(t)
    t = s
    if (sub(/^run_/, "", t)) return length(s) - length(t)
    return 0
}

function print_filename_with_diff(fname, next_fname, is_phase_first,    \
    s_cur, s_next, cplen, plen, diff_pos, arr, n, i) {

    plen = prefix_len(fname)

    if (is_phase_first) {
        n = split_chars(fname, arr)
        # 高亮 -before 或 -after 子串
        hl_start = 0; hl_len = 0
        if (match(fname, /-before/)) { hl_start = RSTART; hl_len = RLENGTH }
        else if (match(fname, /-after/)) { hl_start = RSTART; hl_len = RLENGTH }
        if (hl_start > 0) {
            for (i = 1; i < hl_start; i++) printf "%s", arr[i]
            printf MAGENTA
            for (i = hl_start; i < hl_start + hl_len; i++) printf "%s", arr[i]
            printf RESET
            for (i = hl_start + hl_len; i <= n; i++) printf "%s", arr[i]
        } else {
            printf "%s", fname
        }
        return
    }

    if (next_fname == "" || next_fname == fname) {
        printf "%s", fname
        return
    }

    s_cur = strip_for_compare(fname)
    s_next = strip_for_compare(next_fname)
    cplen = common_prefix_len(s_cur, s_next)

    plen = prefix_len(fname)
    diff_pos = plen + cplen + 1

    n = split_chars(fname, arr)
    if (diff_pos > n || diff_pos < 1) {
        printf "%s", fname
        return
    }

    for (i = 1; i < diff_pos; i++) printf "%s", arr[i]
    printf MAGENTA "%s" RESET, arr[diff_pos]
    for (i = diff_pos + 1; i <= n; i++) printf "%s", arr[i]
}

# --- 条目收集 ---

function add_header(text) {
    n_entries++
    etype[n_entries] = "header"
    etext[n_entries] = text
}

function add_blank() {
    n_entries++
    etype[n_entries] = "blank"
}

function add_main(fname, seq_num, actions, is_pf) {
    n_entries++
    etype[n_entries] = "main"
    efname[n_entries] = fname
    eseq[n_entries] = seq_num
    eactions[n_entries] = actions
    ephase_first[n_entries] = is_pf
}

function add_deploy(fname) {
    n_entries++
    etype[n_entries] = "deploy"
    efname[n_entries] = fname
}

function flush_buf() {
    if (buf_filename == "") return
    add_main(buf_filename, buf_seq, buf_actions, buf_is_phase_first)
    buf_filename = ""
    buf_actions = ""
    buf_seq = 0
}

function sort_array(arr, n,    i, j, tmp) {
    for (i = 2; i <= n; i++) {
        tmp = arr[i]
        j = i - 1
        while (j >= 1 && arr[j] > tmp) {
            arr[j+1] = arr[j]
            j--
        }
        arr[j+1] = tmp
    }
}

function find_next_filename(from_idx,    j) {
    for (j = from_idx + 1; j <= n_entries; j++) {
        if (etype[j] == "main" || etype[j] == "deploy") {
            return efname[j]
        }
    }
    return ""
}

{
    sep_pos = index($0, " : ")
    if (sep_pos == 0) next
    files_str = substr($0, sep_pos + 3)
    front = substr($0, 1, sep_pos - 1)
    sub(/^\[[^\]]+\] 执行 /, "", front)

    if (match(front, / (开始|结束|模版渲染)$/)) {
        action = substr(front, RSTART + 1)
        filename = substr(front, 1, RSTART - 1)
    } else {
        action = ""
        filename = front
    }
    sub(/^无前缀 /, "", filename)

    if (filename ~ /-before/) phase = "run_before"
    else if (filename ~ /-after/) phase = "run_after"
    else if (filename ~ /^run_/) phase = "apply_run"
    else phase = "apply_file"

    # 检测文件变化
    file_change = ""
    if (files_str != prev_files && files_str != "*") {
        if (prev_files == "*" || prev_files == "") {
            # 过滤掉 * 等非实际文件
            n_curr = split(files_str, curr_arr, " ")
            added = ""
            for (i = 1; i <= n_curr; i++) {
                if (curr_arr[i] !~ /\*/) {
                    if (added != "") added = added " "
                    added = added curr_arr[i]
                }
            }
            file_change = added
        } else {
            n_prev = split(prev_files, prev_arr, " ")
            n_curr = split(files_str, curr_arr, " ")
            delete seen
            for (i = 1; i <= n_prev; i++) seen[prev_arr[i]] = 1
            added = ""
            for (i = 1; i <= n_curr; i++) {
                if (!(curr_arr[i] in seen) && curr_arr[i] !~ /\*/) {
                    if (added != "") added = added " "
                    added = added curr_arr[i]
                }
            }
            if (added != "") file_change = added
        }
    }
    prev_files = files_str

    if (filename == buf_filename) {
        # 同文件合并：部署文件收集到条目队列
        if (file_change != "") {
            n_change = split(file_change, change_arr, " ")
            sort_array(change_arr, n_change)
            for (ci = 1; ci <= n_change; ci++) {
                add_deploy(change_arr[ci])
            }
        }
        buf_actions = buf_actions " -> " action_icon(action)
    } else {
        # 新文件：刷出缓存
        flush_buf()

        # 部署文件归属判断：
        # - 进入 after 阶段的部署文件 → 属于 apply 阶段末尾
        # - before 阶段开头的部署文件 → 属于初始状态（放在 header 前）
        # - apply 阶段开头的部署文件 → 保持现状（放在 header 后）
        deploy_before_header = 0
        if (phase != prev_phase && file_change != "") {
            if (phase == "run_after") deploy_before_header = 1
            if (phase == "run_before" && prev_phase == "") deploy_before_header = 1
        }

        # 阶段头之前的部署文件
        if (deploy_before_header) {
            n_change = split(file_change, change_arr, " ")
            sort_array(change_arr, n_change)
            for (ci = 1; ci <= n_change; ci++) {
                add_deploy(change_arr[ci])
            }
            file_change = ""
        }

        # 阶段变化
        if (phase != prev_phase) {
            if (prev_phase != "") add_blank()
            if (phase == "run_before") {
                add_header(BOLD YELLOW "--- run_before（前置脚本）---" RESET)
                phase_first = 1
            } else if (phase == "apply_run" || phase == "apply_file") {
                if (prev_phase != "apply_run" && prev_phase != "apply_file") {
                    add_header(BOLD GREEN "--- apply（主处理）---" RESET)
                    phase_first = 1
                }
            }
            if (phase == "run_after" && prev_phase != "run_after") {
                add_header(BOLD CYAN "--- run_after（后置脚本）---" RESET)
                phase_first = 1
            }
            prev_phase = phase
        }

        # 阶段头之后的部署文件（apply 开头等）
        if (file_change != "") {
            n_change = split(file_change, change_arr, " ")
            sort_array(change_arr, n_change)
            for (ci = 1; ci <= n_change; ci++) {
                add_deploy(change_arr[ci])
            }
        }

        # 缓存新文件
        seq++
        buf_is_phase_first = phase_first
        phase_first = 0
        buf_filename = filename
        buf_actions = action_icon(action)
        buf_seq = seq
    }
}

END {
    flush_buf()

    # 遍历所有条目，按"与下一个比较"逻辑输出
    for (i = 1; i <= n_entries; i++) {
        if (etype[i] == "header") {
            printf "%s\n", etext[i]
        } else if (etype[i] == "blank") {
            printf "\n"
        } else if (etype[i] == "deploy") {
            next_fname = find_next_filename(i)
            printf GREEN "  +[部署] " RESET
            print_filename_with_diff(efname[i], next_fname, 0)
            printf "\n"
        } else if (etype[i] == "main") {
            next_fname = find_next_filename(i)
            if (efname[i] ~ /\.tmpl$/) {
                type_tag = DIM "[tmpl]" RESET
            } else {
                type_tag = "[file]"
            }
            printf "%2d %s ", eseq[i], type_tag
            print_filename_with_diff(efname[i], next_fname, ephase_first[i])
            dw = display_width(efname[i])
            padding = COL_WIDTH - dw
            if (padding < 2) padding = 2
            pad(padding)
            printf "%s\n", DIM eactions[i] RESET
        }
    }

    printf "\n" BOLD "--- 统计 ---" RESET "\n"
    printf "总条目数: %d\n", seq
    n_final = split(prev_files, fa, " ")
    printf "最终文件数: %d\n", n_final
}
