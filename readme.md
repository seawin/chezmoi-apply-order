# 测试chezmoi加载顺序

## 操作顺序

```bash
source /path/to/test-before.sh
bash cz-test-again.sh
# all-overwrite

# 从日志获取顺序，请使用gawk（非macOS默认）
awk -f analyze.awk chezmoi-exec-order.log
```
