# 一键执行完整验证Demo，自动输出执行顺序结果
mkdir -p ./source-dir && cd ./source-dir && \
# 生成run_before脚本
cat > run_before_01.sh <<'EOF'
#!/usr/bin/env bash
echo "[$(date +%H:%M:%S)] 执行 run_before_01.sh" >> ./chezmoi-exec-order.log
EOF
# 生成无前缀run脚本
cat > run_02.sh <<'EOF'
#!/usr/bin/env bash
echo "[$(date +%H:%M:%S)] 执行 无前缀 run_02.sh" >> ./chezmoi-exec-order.log
EOF
# 生成run_after脚本
cat > run_after_03.sh <<'EOF'
#!/usr/bin/env bash
echo "[$(date +%H:%M:%S)] 执行 run_after_03.sh" >> ./chezmoi-exec-order.log
EOF
# 生成带渲染日志的测试模板文件
cat > dot_test-demo-file.tmpl <<EOF
---
{{ echo "[$(date +%H:%M:%S)] 完成模板预渲染 test-demo-file" >> "$HOME/chezmoi-exec-order.log" }}
---
这是 chezmoi 最终写入家目录的测试文件内容
{{ echo "[$(date +%H:%M:%S)] 开始写入目标文件 test-demo-file" >> "$HOME/chezmoi-exec-order.log" }}
EOF
# 给所有脚本加执行权限
chmod +x run_*.sh && \
# 清空旧日志避免干扰
rm -f ./chezmoi-exec-order.log && \
# 隔离模式运行apply
mkdir -p ./destination-dir
chezmoi --source . --destination ./destination-dir apply -v && \
# 输出最终执行顺序结果
echo -e "\n✅ 验证完成，执行先后顺序如下：" && cat ./chezmoi-exec-order.log && \
# 自动清理所有测试残留
rm -rf ./source-dir ./destination-dir #./chezmoi-exec-order.log
