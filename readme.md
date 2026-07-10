# 测试chezmoi加载顺序

## 操作顺序

```bash
source /path/to/test-before.sh
bash cz-test-again.sh
# all-overwrite

# 从日志获取顺序，请使用gawk（macOS、Ubuntu都未内置）
gawk -f analyze.awk chezmoi-exec-order.log
```

![analyze-view](./analyze-view.png)