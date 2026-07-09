#!/usr/bin/env gawk -f
# 分析 chezmoi 执行顺序日志
# 用法: gawk -f analyze.awk chezmoi-exec-order.log

BEGIN {
    # 检查是否为 gawk
    if (PROCINFO["version"] == "") {
        print "⚠ 警告: 此脚本需要 gawk（GNU awk）才能正确处理中文字符" > "/dev/stderr"
        print "  安装: brew install gawk" > "/dev/stderr"
        print "  运行: gawk -f analyze.awk <日志文件>" > "/dev/stderr"
        print "" > "/dev/stderr"
    }

    prev_phase = ""
    prev_files = ""
    seq = 0
    prev_filename = ""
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
    buf_prev_filename = ""
    buf_is_phase_first = 0
    phase_first = 0
    COL_WIDTH = 42
}

function action_icon(act) {
    if (act == "模版渲染") return "⚙渲染"
    else if (act == "开始") return "▶开始"
    else if (act == "结束") return "■结束"
    else return act
}

# 去掉 chezmoi 前缀和 .tmpl 后缀，得到排序用的目标名
function strip_for_compare(s,    t) {
    t = s
    sub(/^run_before_/, "", t)
    sub(/^run_after_/, "", t)
    sub(/^run_/, "", t)
    sub(/\.tmpl$/, "", t)
    return t
}

# 将字符串拆为字符数组
function split_chars(s, arr) {
    return split(s, arr, "")
}

# 计算字符串的显示宽度（中文等宽字符占2列）
function display_width(s,    arr, n, i, w) {
    n = split_chars(s, arr)
    w = 0
    for (i = 1; i <= n; i++) {
        # ASCII可打印字符占1列，其他（中文等）占2列
        if (arr[i] ~ /^[\x20-\x7e]$/) w += 1
        else w += 2
    }
    return w
}

# 输出 n 个空格
function pad(n,    i) {
    for (i = 1; i <= n; i++) printf " "
}

# 找公共前缀的字符数
function common_prefix_len(a, b,    arr_a, arr_b, la, lb, lmin, i) {
    la = split_chars(a, arr_a)
    lb = split_chars(b, arr_b)
    lmin = (la < lb) ? la : lb
    for (i = 1; i <= lmin; i++) {
        if (arr_a[i] != arr_b[i]) return i - 1
    }
    return lmin
}

# 计算前缀长度（被strip掉的部分）
function prefix_len(s,    t) {
    t = s
    if (sub(/^run_before_/, "", t)) return length(s) - length(t)
    t = s
    if (sub(/^run_after_/, "", t)) return length(s) - length(t)
    t = s
    if (sub(/^run_/, "", t)) return length(s) - length(t)
    return 0
}

# 输出文件名，高亮前缀（阶段首个）或差异首字符
function print_filename_with_diff(fname, prev_fname, is_phase_first,    \
    s_cur, s_prev, cplen, plen, diff_pos, arr, n, i) {

    plen = prefix_len(fname)

    # 阶段首个文件：高亮前缀
    if (is_phase_first) {
        n = split_chars(fname, arr)
        if (plen > 0) {
            printf MAGENTA
            for (i = 1; i <= plen; i++) printf "%s", arr[i]
            printf RESET
            for (i = plen + 1; i <= n; i++) printf "%s", arr[i]
        } else {
            printf "%s", fname
        }
        return
    }

    if (prev_fname == "" || prev_fname == fname) {
        printf "%s", fname
        return
    }

    # 去前缀后缀后比较
    s_cur = strip_for_compare(fname)
    s_prev = strip_for_compare(prev_fname)
    cplen = common_prefix_len(s_cur, s_prev)

    # 映射回原文件名中的位置：前缀长度 + 差异位置
    plen = prefix_len(fname)
    diff_pos = plen + cplen + 1

    n = split_chars(fname, arr)
    if (diff_pos > n || diff_pos < 1) {
        printf "%s", fname
        return
    }

    # 输出：前部分 + 高亮首字符 + 剩余部分
    for (i = 1; i < diff_pos; i++) printf "%s", arr[i]
    printf MAGENTA "%s" RESET, arr[diff_pos]
    for (i = diff_pos + 1; i <= n; i++) printf "%s", arr[i]
}

function flush_buf(    dw, padding) {
    if (buf_filename == "") return
    if (buf_filename ~ /\.tmpl$/) {
        type_tag = DIM "[tmpl]" RESET
    } else {
        type_tag = "[file]"
    }
    printf "%2d %s ", buf_seq, type_tag
    print_filename_with_diff(buf_filename, buf_prev_filename, buf_is_phase_first)
    # 对齐：计算文件名显示宽度，补足空格
    dw = display_width(buf_filename)
    padding = COL_WIDTH - dw
    if (padding < 2) padding = 2
    pad(padding)
    printf "%s\n", DIM buf_actions RESET
    buf_filename = ""
    buf_actions = ""
    buf_seq = 0
}

function print_change(added) {
    printf GREEN "   + 部署文件: [%s]" RESET "\n", added
}

{
    # 解析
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

    # 判断阶段
    if (filename ~ /^run_before_/) phase = "run_before"
    else if (filename ~ /^run_after_/) phase = "run_after"
    else if (filename ~ /^run_/) phase = "apply_run"
    else phase = "apply_file"

    # 检测文件变化
    file_change = ""
    if (files_str != prev_files && files_str != "*") {
        if (prev_files == "*" || prev_files == "") {
            file_change = files_str
        } else {
            n_prev = split(prev_files, prev_arr, " ")
            n_curr = split(files_str, curr_arr, " ")
            delete seen
            for (i = 1; i <= n_prev; i++) seen[prev_arr[i]] = 1
            added = ""
            for (i = 1; i <= n_curr; i++) {
                if (!(curr_arr[i] in seen)) {
                    if (added != "") added = added " "
                    added = added curr_arr[i]
                }
            }
            if (added != "") file_change = added
        }
    }
    prev_files = files_str

    # 同一文件合并处理
    if (filename == buf_filename) {
        if (file_change != "") {
            print_change(file_change)
        }
        buf_actions = buf_actions " -> " action_icon(action)
    } else {
        # 新文件，先输出缓存
        flush_buf()

        # 阶段变化标题
        if (phase != prev_phase) {
            if (prev_phase != "") printf "\n"
            if (phase == "run_before") {
                printf BOLD YELLOW "--- run_before（前置脚本）---" RESET "\n"
            } else if (phase == "apply_run" || phase == "apply_file") {
                if (prev_phase != "apply_run" && prev_phase != "apply_file") {
                    printf BOLD GREEN "--- apply（主处理）---" RESET "\n"
                    phase_first = 1
                }
            }
            if (phase == "run_after" && prev_phase != "run_after") {
                printf BOLD CYAN "--- run_after（后置脚本）---" RESET "\n"
            }
            if (phase != "apply_run" && phase != "apply_file") {
                phase_first = 1
            }
            prev_phase = phase
        }

        # 文件变化在当前行前面输出
        if (file_change != "") {
            print_change(file_change)
        }

        # 开始缓存新文件
        seq++
        buf_prev_filename = prev_filename
        buf_is_phase_first = phase_first
        phase_first = 0
        prev_filename = filename
        buf_filename = filename
        buf_actions = action_icon(action)
        buf_seq = seq
    }
}

END {
    flush_buf()
    printf "\n" BOLD "--- 统计 ---" RESET "\n"
    printf "总条目数: %d\n", seq
    n_final = split(prev_files, fa, " ")
    printf "最终文件数: %d\n", n_final
}
