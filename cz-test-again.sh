cd $(dirname $0)
[[ -d ./destination-dir ]] && rm -rf ./destination-dir 
[[ -f ./chezmoi-exec-order.log ]] && rm ./chezmoi-exec-order.log
mkdir -p ./destination-dir
chezmoi --source ./source-dir --destination ./destination-dir apply #-v
