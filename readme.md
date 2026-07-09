# 测试chezmoi加载顺序

## 操作顺序

```bash
source /path/to/test-before.sh
bash cz-test-again.sh

# 无如下配置
# [status]
# exclude = ["scripts"]
cz status | sort

# 从日志获取顺序

```
