#!/usr/bin/awk -f
# 分析 chezmoi 执行顺序日志
# 用法: awk -f analyze.awk chezmoi-exec-order.log

BEGIN {
    prev_phase = ""
    prev_files = ""
    seq = 0
    YELLOW = "\033[33m"
    GREEN = "\033[32m"
    CYAN = "\033[36m"
    RED = "\033[31m"
    DIM = "\033[2m"
    BOLD = "\033[1m"
    RESET = "\033[0m"

    buf_filename = ""
    buf_actions = ""
    buf_seq = 0
}

function action_icon(act) {
    if (act == "模版渲染") return "⚙渲染"
    else if (act == "开始") return "▶开始"
    else if (act == "结束") return "■结束"
    else return act
}

function flush_buf() {
    if (buf_filename == "") return
    if (buf_filename ~ /\.tmpl$/) {
        type_tag = DIM "[tmpl]" RESET
    } else {
        type_tag = "[file]"
    }
    printf "%2d %s %s  %s\n", buf_seq, type_tag, buf_filename, DIM buf_actions RESET
    buf_filename = ""
    buf_actions = ""
    buf_seq = 0
}

function print_change(added) {
    printf GREEN "   ＋ 部署文件: [%s]" RESET "\n", added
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
        buf_actions = buf_actions " → " action_icon(action)
    } else {
        # 新文件，先输出缓存
        flush_buf()

        # 阶段变化标题
        if (phase != prev_phase) {
            if (prev_phase != "") printf "\n"
            if (phase == "run_before") {
                printf BOLD YELLOW "━━━ run_before（前置脚本）━━━" RESET "\n"
            } else if (phase == "apply_run" || phase == "apply_file") {
                if (prev_phase != "apply_run" && prev_phase != "apply_file") {
                    printf BOLD GREEN "━━━ apply（主处理）━━━" RESET "\n"
                }
            }
            if (phase == "run_after" && prev_phase != "run_after") {
                printf BOLD CYAN "━━━ run_after（后置脚本）━━━" RESET "\n"
            }
            prev_phase = phase
        }

        # 文件变化在当前行前面输出
        if (file_change != "") {
            print_change(file_change)
        }

        # 开始缓存新文件
        seq++
        buf_filename = filename
        buf_actions = action_icon(action)
        buf_seq = seq
    }
}

END {
    flush_buf()
    printf "\n" BOLD "━━━ 统计 ━━━" RESET "\n"
    printf "总条目数: %d\n", seq
    n_final = split(prev_files, fa, " ")
    printf "最终文件数: %d\n", n_final
}
