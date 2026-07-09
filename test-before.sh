
cd $(dirname ${BASH_SOURCE[0]})

alias cz='chezmoi --source ./source-dir --destination ./destination-dir'

bash ./create-files.sh
