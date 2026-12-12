#!/usr/bin/env bash
# 从仓库根目录执行 bash iosApp/prepare-ios-deps.sh，准备 Gradle 复合构建的同级依赖。
set -euo pipefail
script_dir="$(cd "$(dirname "$0")" && pwd)"

prepare_ios_dependency() {
    local name="$1" repo="$2" tag="$3" sha="$4"
    local dir="$script_dir/../../$name" patch="$script_dir/$name.patch" status
    if [[ ! -e "$dir" && ! -L "$dir" ]]; then
        git -c advice.detachedHead=false clone --depth 1 --branch "$tag" \
            "https://github.com/HaoZai000/$repo.git" "$dir"
    fi
    if [[ -L "$dir" || ! -e "$dir/.git" ]] || [[ "$(git -C "$dir" rev-parse HEAD)" != "$sha" ]]; then
        echo "拒绝修改 ${dir}，预期 $repo $tag ($sha) 的独立检出目录。" >&2
        return 1
    fi

    # 只接受干净目录或完整的未暂存补丁，反向 apply --check 无法识别额外改动。
    status="$(git -C "$dir" status --porcelain --untracked-files=all)"
    if [[ -z "$status" ]]; then
        git -C "$dir" apply --whitespace=error "$patch"
    elif ! grep -qv '^ M ' <<< "$status" &&
         git -C "$dir" diff --no-ext-diff --no-textconv --no-color --src-prefix=a/ \
             --dst-prefix=b/ --full-index -U1 | cmp -s - "$patch"; then
        echo "$repo $tag 已应用补丁，跳过。"
        return
    else
        echo "拒绝覆盖 $dir 的本地更改，请先检查 git status。" >&2
        return 1
    fi
    echo "$repo $tag 已准备好。"
}

prepare_ios_dependency softglass SoftGlass 0.1.7 e15c2690192f1ce2cb735232076e4fad39c84ece
prepare_ios_dependency nexioui NexioUI 0.1.8 0bf1db95953f35cbb4ba8a876d4da10bd129115d
