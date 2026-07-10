rm -rf ./source-dir destination-dir
mkdir source-dir

path=$(realpath $(dirname $0))
# echo  path: $path

for((i=0;i<5;i++)); do
  cat > source-dir/0$i-普通文本文件<<EOF
123
EOF
  cat > source-dir/0$i-普通文本模版文件.tmpl<<EOF
# {{- output "bash" "$path/lib.sh" "0$i-普通文本模版文件.tmpl 模版渲染" }}
EOF
  cat > source-dir/0$i-普通sh文件.sh<<EOF
123
EOF
  cat > source-dir/0$i-普通sh模版文件.sh.tmpl<<EOF
# {{- output "bash" "$path/lib.sh" "0$i-普通sh模版文件.sh.tmpl 模版渲染" }}
EOF


  cat > source-dir/run_0$i-run文件-无前缀.sh<<EOF
#!/usr/bin/env bash
source $path/lib.sh run_0$i-run文件-无前缀.sh 开始
source $path/lib.sh run_0$i-run文件-无前缀.sh 结束
EOF
  cat > source-dir/run_0$i-run模版文件-无前缀.sh.tmpl<<EOF
#!/usr/bin/env bash
# {{- output "bash" "$path/lib.sh" "run_0$i-run模版文件-无前缀.sh.tmpl 模版渲染" }}
source $path/lib.sh run_0$i-run模版文件-无前缀.sh.tmpl 开始
source $path/lib.sh run_0$i-run模版文件-无前缀.sh.tmpl 结束
EOF
  cat > source-dir/run_before_0$i-run文件-before.sh<<EOF
#!/usr/bin/env bash
source $path/lib.sh run_before_0$i-run文件-before.sh 开始
source $path/lib.sh run_before_0$i-run文件-before.sh 结束
EOF
  cat > source-dir/run_before_0$i-run模版文件-before.sh.tmpl<<EOF
#!/usr/bin/env bash
# {{- output "bash" "$path/lib.sh" "run_before_0$i-run模版文件-before.sh.tmpl 模版渲染" }}
source $path/lib.sh run_before_0$i-run模版文件-before.sh.tmpl 开始
source $path/lib.sh run_before_0$i-run模版文件-before.sh.tmpl 结束
EOF
  cat > source-dir/run_after_0$i-run文件-after.sh<<EOF
#!/usr/bin/env bash
source $path/lib.sh run_after_0$i-run文件-after.sh 开始
source $path/lib.sh run_after_0$i-run文件-after.sh 结束
EOF
  cat > source-dir/run_after_0$i-run模版文件-after.sh.tmpl<<EOF
#!/usr/bin/env bash
# {{- output "bash" "$path/lib.sh" "run_after_0$i-run模版文件-after.sh.tmpl 模版渲染" }}
source $path/lib.sh run_after_0$i-run模版文件-after.sh.tmpl 开始
source $path/lib.sh run_after_0$i-run模版文件-after.sh.tmpl 结束
EOF

  mkdir -p source-dir/0$i
  cat > source-dir/0$i/run_02-run文件-无前缀.sh<<EOF
#!/usr/bin/env bash
source $path/lib.sh 0$i/run_02-run文件-无前缀.sh
EOF
done

mkdir destination-dir